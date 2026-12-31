import * as T from 'three'
import { gap, height, radius, routes, sectors } from './terrain.js'
import { sceneryPlots, scenerySolids } from './scenery.js'

// Bent ribbons share a buried root, a broad shoulder and a fine tip.
export function tuft(compact, clearing=false) {
  const positions = [], indices = [], ears = []
  // Finer, denser blades: more of them per clump, each about 60% as wide.
  for (let j=0; j<(clearing?3:compact?4:8); j++) {
    const a=j*2.4, c=Math.cos(a), s=Math.sin(a), h=.62+.34*Math.cos(j*1.72)
    const n=positions.length/3, r0=.1+.09*(j%3)/2
    for (const [r,y,w] of [[r0,0,.056],[r0+.094,.56,.042]]) {
      positions.push(r*c-w*s,h*y,r*s+w*c,r*c+w*s,h*y,r*s-w*c)
    }
    positions.push((r0+.32)*c,h,(r0+.32)*s)
    ears.push(0,0,0,0,0)
    indices.push(n,n+1,n+2,n+2,n+1,n+3,n+2,n+3,n+4)
  }
  const n=positions.length/3
  positions.push(-.061,0,0,.061,0,0,-.018,.64,.04,.058,.64,.04,.19,1,.09,
                 .098,.95,.071,.21,.95,.096,.257,1.21,.121)
  ears.push(0,0,0,0,0,1,1,1)
  indices.push(n,n+1,n+2,n+2,n+1,n+3,n+2,n+3,n+4)
  if(!clearing)indices.push(n+5,n+6,n+7)
  const shape = new T.InstancedBufferGeometry()
  shape.setIndex(indices)
  shape.setAttribute('position',new T.Float32BufferAttribute(positions,3))
  shape.setAttribute('ear',new T.Float32BufferAttribute(ears,1))
  return shape
}

export function grassMaterial(day,clock,steps) {
  const mat = new T.MeshLambertMaterial({side:T.DoubleSide})
  mat.customProgramCacheKey = () => 'windblown-meadow'
  mat.onBeforeCompile = shader => {
    Object.assign(shader.uniforms,{
      meadowTime:clock, meadowSteps:{value:steps}, meadowNoon:day.midsummer,
      meadowSun:day.sunDir, meadowNight:day.night,
    })
    shader.vertexShader = `
      attribute vec4 root, shoot;
      attribute vec3 pigment;
      attribute float ear;
      uniform float meadowTime, meadowNoon, meadowNight;
      uniform vec3 meadowSun;
      uniform vec3 meadowSteps[4];
      varying vec3 bladeTone;
      varying float bladeLight, bladeMoon;

      // Swept footprint between the heel and a damped trailing point.
      // Height rejects a glider passing overhead or a swimmer far below.
      vec3 pressGrass(vec3 here, vec3 heel, vec3 trail) {
        vec3 path=trail-heel;
        float u=clamp(dot(here-heel,path)/max(.001,dot(path,path)),0.,1.);
        vec3 away=here-heel-u*path;
        float weight=(1.-smoothstep(.03,.63,dot(away,away)))*(1.-u*.90);
        return vec3(away.xz*inversesqrt(.024+dot(away.xz,away.xz))*weight,weight);
      }
    ` + shader.vertexShader.replace('#include <beginnormal_vertex>', `
      vec3 objectNormal=normalize(vec3(-shoot.z,1.,-shoot.w));
    `).replace('#include <begin_vertex>', `
      float farFade=1.-smoothstep(17.,36.,distance(root.xyz,cameraPosition));
      if(farFade<=0.) {gl_Position=vec4(2.,2.,2.,1.);return;}
      float h=position.y;
      vec2 field=root.xz;
      float gust=sin(dot(field,vec2(.32,.17))-meadowTime*1.6);
      float wave=sin(dot(field,vec2(1.2,.59))-meadowTime*2.7);
      float rustle=sin(field.y*3.2-meadowTime*4.2);
      vec3 stepA=pressGrass(root.xyz,meadowSteps[0],meadowSteps[1]);
      vec3 stepB=pressGrass(root.xyz,meadowSteps[2],meadowSteps[3]);
      vec3 foot=stepA.z>stepB.z ? stepA : stepB;
      float tall=abs(root.w)*farFade;
      vec2 local=position.xz;
      if (ear>.5 && root.w<0.) { local=vec2(.19,.09); h=1.; }
      vec2 offset=mat2(shoot.x,shoot.y,-shoot.y,shoot.x)*local;
      vec2 wind=vec2(.26+.32*gust+.13*wave+.048*rustle,.12*gust+.05*wave+.041*rustle);
      offset+=wind*h*h*(.77+.38*meadowNoon)+foot.xy*h*.79;
      float rise=h*(1.-.79*foot.z-.16*max(0.,gust)-.04*wave);
      vec3 transformed=root.xyz+vec3(offset.x,rise+dot(offset,shoot.zw),offset.y)*tall;
      transformed.y-=.046;
      bladeTone=mix(pigment*mix(vec3(.32,.56,.73),vec3(1.48,1.39,.99),h),vec3(.95,.78,.36),ear);
      float rim=max(0.,dot(normalize(root.xyz-cameraPosition),meadowSun));
      bladeLight=h*(.08+.41*rim*rim*rim+.16*meadowNoon+.084*gust)*(1.-meadowNight);
      bladeMoon=meadowNight*(.35+.65*h);
    `)
    shader.fragmentShader = `
      varying vec3 bladeTone;
      varying float bladeLight, bladeMoon;
    ` + shader.fragmentShader.replace('#include <color_fragment>', `
      diffuseColor.rgb*=bladeTone;
    `).replace('#include <normal_fragment_begin>',`
      #include <normal_fragment_begin>
      normal*=faceDirection;
    `).replace('#include <opaque_fragment>', `
      outgoingLight+=bladeTone*vec3(1.05,1.,.54)*bladeLight;
      // Moonlit blades keep the meadow readable on a phone after dark.
      outgoingLight+=bladeTone*vec3(.5,.62,.8)*.24*bladeMoon;
      #include <opaque_fragment>
    `)
  }
  return mat
}

// Stamp exclusion discs once, instead of searching every footpath and
// building for each shoot. A cell covers 25 cm on the map.
function clearings(a,lines) {
  const n=512, mask=new Uint8Array(n*n)
  function mark(x,z,r) {
    const u=4*(x-a.x)+256, v=4*(z-a.z)+256, R=r*4+.74
    for(let k=Math.max(0,Math.floor(v-R));k<=Math.min(n-1,v+R);k++)
      for(let j=Math.max(0,Math.floor(u-R));j<=Math.min(n-1,u+R);j++)
        if((j-u)**2+(k-v)**2<R*R) mask[k*n+j]=1
  }
  lines.forEach((path,i)=>{
    for(const p of path) mark(p.x,p.z,[1.43,1.16,.83][i]??.9)
    const end=path.at(-1)
    mark(end.x,end.z,2.78)
  })
  for(const b of sceneryPlots) mark(b.x,b.z,b.r+.13)
  for(const b of scenerySolids) mark(b.x,b.z,Math.hypot(b.w,b.d)+.14)
  return (x,z)=>mask[(256+Math.round((z-a.z)*4))*n+256+Math.round((x-a.x)*4)]
}

export function createMeadow(scene,islands,compact=false) {
  let seed=80743
  const rand=()=>((seed=Math.imul(seed,1664525)+1013904223)>>>0)/4294967296
  const clock={value:0}, steps=Array.from({length:4},()=>new T.Vector3(0,-100,0))
  const mat=grassMaterial(scene.userData.daylight,clock,steps), batches=[]
  const shade=new T.Color(), damp=new T.Color(0x58a54f), dry=new T.Color(0xb5d557)
  const straw=new T.Color(0xd4973d), bronze=new T.Color(0xa15d26)
  // Wildflower clumps use their own hash, so the grass stream never shifts.
  let blooms=[]
  const hash=(x,z)=>{const v=Math.sin(x*127.1+z*311.7)*43758.5453;return v-Math.floor(v)}
  function bloom(parent){
    if(!blooms.length)return
    const geo=new T.BufferGeometry(), pts=[]
    for(let k=0;k<5;k++){
      const a=k*Math.PI*2/5, b=a+.5, c=a-.5
      pts.push(0,0,0, .06*Math.cos(c),.004,.06*Math.sin(c), .06*Math.cos(b),.004,.06*Math.sin(b))
    }
    geo.setAttribute('position',new T.Float32BufferAttribute(pts,3))
    geo.computeVertexNormals()
    const tones=[0xf4ecd6,0xbcb6d8,0xefd57c,0xffffff,0xd9c9e6].map(c=>new T.Color(c))
    const n=blooms.length/4*6, flowers=new T.InstancedMesh(geo,new T.MeshLambertMaterial({side:T.DoubleSide}),n)
    const m=new T.Object3D()
    let k=0
    for(let b=0;b<blooms.length;b+=4){
      const [x,y,z,h]=blooms.slice(b,b+4), tone=tones[Math.floor(h*tones.length)]
      for(let f=0;f<6;f++){
        const a=f*2.4+h*9, d=.12+.3*((f*.618+h)%1)
        m.position.set(x+d*Math.cos(a),y+.16+.13*((f*.37+h)%1),z+d*Math.sin(a))
        m.rotation.set(.25*Math.sin(a),a,.25*Math.cos(a))
        m.scale.setScalar(.8+.5*((f*.71+h)%1))
        m.updateMatrix()
        flowers.setMatrixAt(k,m.matrix)
        flowers.setColorAt(k++,tone)
      }
    }
    flowers.name='들꽃'
    flowers.receiveShadow=true
    parent.add(flowers)
    blooms=[]
  }
  islands.forEach((a,i)=>{
    if(i===5)return // Leave the snowfield and the stone-lined stream open.
    const blocked=clearings(a,routes(a)), autumn=i===2
    const roots=[], shoots=[], pigments=[], bounds=new T.Box3(), point=new T.Vector3()
    for(let k=0;k<sectors;k++){
      const angle=(k+.5)*Math.PI*2/sectors, edge=radius(a,angle)-.65, start=a.r+.5
      if(edge<=start)continue
      const area=Math.PI*(edge*edge-start*start)/sectors
      const count=Math.floor(area*(autumn?4.6:8.2)+rand())
      for(let j=0;j<count;j++) {
        const t=(k+rand())*Math.PI*2/sectors
        const d=Math.sqrt(start*start+rand()*(edge*edge-start*start))
        const x=a.x+Math.cos(t)*d, z=a.z+Math.sin(t)*d
        if(blocked(x,z)||gap(a,x,z)>-.55)continue
        const y=height(a,x,z)
        const wet=T.MathUtils.clamp(.63+(a.y-y)*.049+.23*Math.sin(.57*x+Math.cos(.28*z))+.17*Math.cos(.88*z-.31*x),0,1)
        const patch=.5+.24*Math.sin(1.4*x+Math.sin(z))+.25*Math.cos(1.08*z+.4*x)
        if(rand()>.31+.36*wet+.45*patch)continue
        const dx=(height(a,x+.095,z)-y)/.095
        const dz=(height(a,x,z+.095)-y)/.095
        const reed=rand()<(autumn?.58:.085+.17*wet*patch)
        const size=(.24+.21*wet+.17*patch)*(.64+rand()*.64)*(reed?1.49:1)
        const facing=rand()*Math.PI*2+.71*Math.sin(z*.37)
        roots.push(x,y,z,reed?size:-size)
        shoots.push(Math.cos(facing),Math.sin(facing),dx,dz)
        shade.copy(autumn?straw:dry).lerp(autumn?bronze:damp,wet*.81)
          .multiplyScalar(.71+.32*rand()+.16*patch)
        pigments.push(shade.r,shade.g,shade.b)
        bounds.expandByPoint(point.set(x,y,z))
        if(!autumn&&patch>.62&&hash(x,z)<.035)blooms.push(x,y,z,hash(z,x))
      }
    }
    if(!roots.length)return
    // Shuffle complete tufts together, so reducing the instance count never
    // removes an angular sector of the hillside or changes the collision map.
    const count=roots.length/4
    let state=719+i
    for(let n=count-1;n>0;n--) {
      state=(Math.imul(state,1664525)+1013904223)>>>0
      const k=Math.floor(state/4294967296*(n+1))
      for(const data of [roots,shoots,pigments]) {
        const width=data===pigments?3:4
        for(let c=0;c<width;c++) {
          const a=n*width+c,b=k*width+c,v=data[a]
          data[a]=data[b]
          data[b]=v
        }
      }
    }
    const shape=tuft(compact)
    shape.setAttribute('root',new T.InstancedBufferAttribute(new Float32Array(roots),4))
    shape.setAttribute('shoot',new T.InstancedBufferAttribute(new Float32Array(shoots),4))
    shape.setAttribute('pigment',new T.InstancedBufferAttribute(new Float32Array(pigments),3))
    shape.instanceCount=Math.ceil(count*(compact?.67:1))
    shape.boundingBox=bounds.expandByScalar(1.5)
    shape.boundingSphere=bounds.getBoundingSphere(new T.Sphere())
    const mesh=new T.Mesh(shape,mat)
    mesh.name='산들풀 '+i
    mesh.userData.leafLight=true
    mesh.receiveShadow=true
    scene.add(mesh)
    bloom(mesh)
    batches.push(mesh)
  })
  const foot=(k,p,blend)=>{
    const heel=steps[k],trail=steps[k+1]
    if(!p||p.ground<0)heel.set(0,-100,0)
    else heel.set(p.x,p.y,p.z)
    if(heel.distanceToSquared(trail)>16)trail.copy(heel)
    else trail.lerp(heel,blend)
  }
  const near=(box,p)=>p && p.x>=box.min.x-39 && p.x<=box.max.x+39 &&
    p.z>=box.min.z-39 && p.z<=box.max.z+39
  return function updateMeadow(t,p,q=null,split=false) {
    const blend=1-Math.exp(-6*Math.max(0,t-clock.value))
    clock.value=t
    foot(0,p,blend)
    foot(2,q,blend)
    for(const mesh of batches) {
      const g=mesh.geometry
      mesh.visible=!!(near(g.boundingBox,p)||near(g.boundingBox,q))
      g.instanceCount=Math.ceil(g.attributes.root.count*(split?.51:compact?.67:1))
    }
  }
}
