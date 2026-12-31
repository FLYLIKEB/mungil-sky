import * as T from 'three'

// Periodic value noise. The wrapping central differences encode the same
// relief as the pigment (A). RG are signed slopes, B is roughness variation.
export function grainTile() {
  const n=128, heights=new Float32Array(n*n), pixels=new Uint8Array(n*n*4)
  let seed=68103
  const fade=x=>x*x*(3-2*x)
  for(const [size,weight] of [[4,.44],[9,.28],[23,.18],[49,.10]]) {
    const grid=Float32Array.from({length:size*size},()=>((seed=(Math.imul(seed,1664525)+1013904223)>>>0)/4294967296))
    for(let j=0;j<n;j++)for(let i=0;i<n;i++){
      const x=i*size/n,y=j*size/n,u=Math.floor(x),v=Math.floor(y)
      const tx=fade(x-u),ty=fade(y-v),next=(u+1)%size
      const row=k=>(1-tx)*grid[k*size+u]+tx*grid[k*size+next]
      heights[j*n+i]+=weight*((1-ty)*row(v)+ty*row((v+1)%size))
    }
  }
  const at=(x,y)=>heights[((y+n)%n)*n+(x+n)%n]
  const byte=x=>Math.round(255*Math.min(1,Math.max(0,x)))
  for(let y=0;y<n;y++)for(let x=0;x<n;x++){
    const h=at(x,y), k=4*(y*n+x)
    pixels[k]=byte(.5+2*(at(x-1,y)-at(x+1,y)))
    pixels[k+1]=byte(.5+2*(at(x,y-1)-at(x,y+1)))
    pixels[k+2]=byte(.5+1.35*(.5-h))
    pixels[k+3]=byte(h)
  }
  const tile=new T.DataTexture(pixels,n,n)
  tile.wrapS=tile.wrapT=T.RepeatWrapping
  return filtered(tile)
}

function filtered(texture) {
  texture.generateMipmaps=true
  texture.minFilter=T.LinearMipmapLinearFilter
  texture.magFilter=T.LinearFilter
  texture.needsUpdate=true
  return texture
}

const atlases=new WeakMap()
let tile
function contacts(scene) {
  if(!atlases.has(scene))atlases.set(scene,filtered(new T.DataTexture(new Uint8Array(1024*1024),1024,1024,T.RedFormat)))
  return atlases.get(scene)
}

// Bake soft contact occlusion once before first upload. Distances are metres
// from the oriented footprint, independent of camera, sun and screen size.
export function contact(scene,x,z,w,d=w,c=1,s=0) {
  const data=contacts(scene).image.data
  const X=(x+128)*4-.5,Z=(z+198)*4-.5,r=Math.ceil(4*(Math.hypot(w,d)+.68))
  for(let j=Math.max(0,Math.floor(Z-r));j<=Math.min(1023,Z+r);j++)
    for(let i=Math.max(0,Math.floor(X-r));i<=Math.min(1023,X+r);i++){
      const u=(i-X)/4,v=(j-Z)/4
      const dx=Math.max(0,Math.abs(u*c-v*s)-w),dz=Math.max(0,Math.abs(u*s+v*c)-d)
      const a=Math.max(0,1-Math.hypot(dx,dz)/.68)
      data[j*1024+i]=Math.max(data[j*1024+i],Math.round(255*a*a))
    }
}

// One byte each for material and base elevation. Never split a batch or
// alter canopy normals, face order, contour coordinates or collision shapes.
export function markSurfaces(geometry,ranges) {
  const kinds=new Uint8Array(geometry.attributes.position.count*2)
  const leaves=geometry.getAttribute('canopy')
  for(const [start,end,kind,y=0] of ranges)for(let k=start;k<end;k++) {
    if(leaves?.getX(k))continue
    kinds[2*k]=kind
    kinds[2*k+1]=Math.round(y*4)
  }
  geometry.setAttribute('finishKind',new T.BufferAttribute(kinds,2))
}

// 1 meadow, 2 autumn, 3 snow, 4 path, 5 stone, 6 timber, 7 cliff, 8 rolling stone.
// Two fixed oblique planes keep vertical faces continuous at facet edges.
// Their projected gradients use the same axes as the UVs. No screen noise.
export function finish(scene,material,kind=0) {
  tile ??= grainTile()
  const previous=material.onBeforeCompile,key=material.customProgramCacheKey()
  material.customProgramCacheKey=()=>key+'/surface/'+kind
  material.onBeforeCompile=(shader,renderer)=>{
    previous.call(material,shader,renderer)
    shader.uniforms.grainTile={value:tile}
    shader.uniforms.contactTile={value:contacts(scene)}
    shader.uniforms.finishNight=scene.userData.daylight?.night??{value:0}
    const vary='varying vec3 finishPoint; varying vec2 finishInfo;\n'+
      (kind===8?'varying mat3 rockFrame;\n':'')
    shader.vertexShader=vary+(kind?'':'attribute vec2 finishKind;\n')+shader.vertexShader.replace('#include <begin_vertex>',`
      #include <begin_vertex>
      finishPoint=position;
      ${kind===8?'rockFrame=mat3(instanceMatrix);':''}
      finishInfo=${kind?'vec2('+kind+'.,0.)':'finishKind'};
    `)
    shader.fragmentShader=vary+'uniform sampler2D grainTile, contactTile;\nuniform float finishNight;\n'+shader.fragmentShader
      .replace('#include <opaque_fragment>',`
        // Ground and rocks catch a little moonlight after dusk.
        if(fk>.5&&fk<3.5 || fk==7. || fk==8.) outgoingLight+=diffuseColor.rgb*vec3(.5,.62,.8)*.17*finishNight;
        #include <opaque_fragment>`)
      .replace('#include <normal_fragment_maps>',`
        #include <normal_fragment_maps>
        float fk=floor(finishInfo.x+.5);
        float reliefAO=0., sheen=0.;
        if(fk>.5) {
          bool wood=fk==6., stone=fk==5.||fk>=7.;
          float scale=wood?1.35:stone?.44:fk==2.?.31:.25;
          vec3 axisU=vec3(1.,0.,wood?.67:.0);
          vec3 axisV=wood?vec3(-.07,.16,.07):vec3(0.,stone?.77:.0,1.);
          vec2 st=vec2(dot(finishPoint,axisU),dot(finishPoint,axisV))*scale;
          vec4 grain=texture2D(grainTile,st);
          // Sediment bands on the island cliffs, after the layered rock
          // colouring in Procedural Terrains (MIT, reference only, no code).
          if(fk==7.){
            float bed=fract(finishPoint.y*.36+grain.b*.55+.12*sin(finishPoint.x*.21+finishPoint.z*.17));
            diffuseColor.rgb*=mix(.9,1.07,smoothstep(.15,.5,bed)*(1.-smoothstep(.72,.95,bed)));
          }
          vec3 slope=axisU*(grain.r-.5)+axisV*(grain.g-.5);
          if(stone||wood){
            vec3 u=vec3(-.64,0.,1.), v=vec3(.13,wood?.22:.85,.03);
            vec4 second=texture2D(grainTile,vec2(dot(finishPoint,u),dot(finishPoint,v))*scale);
            slope=.6*(slope+u*(second.r-.5)+v*(second.g-.5));
            grain=.5*(grain+second);
          }
          float strength=wood?.96:stone?.87:fk==3.?.30:fk==4.?.43:.62;
          ${kind===8?'slope=rockFrame*slope; reliefAO=1.-smoothstep(-.56,-.16,(rockFrame*finishPoint).y);':''}
          vec3 grad=mat3(viewMatrix)*slope;
          normal=normalize(normal+strength*(grad-normal*dot(grad,normal)));
          diffuseColor.rgb*=1.+(grain.a-.5)*(wood?.85:stone?.69:fk==3.?.21:fk==4.?.29:.49);
          // Preserve a cool trough even under the existing bright snow shoulder.
          if(fk==3.) diffuseColor.rgb*=1.-vec3(.18,.095,.015)*max(0.,.55-grain.a);
          float rough=clamp((wood?.47:stone?.73:fk==3.?.81:.92)+.45*(grain.b-.5),.30,1.);
          #if NUM_DIR_LIGHTS > 0
            vec3 L=directionalLights[0].direction;
            float halfDot=max(0.,dot(normal,normalize(L+normalize(vViewPosition))));
            float rim=1.-max(0.,dot(normal,normalize(vViewPosition)));
            sheen=(1.-rough)*(pow(halfDot,mix(55.,6.,rough))*max(0.,dot(normal,L))
              + (wood||stone?.65:.08)*rim*rim);
          #endif
          if(fk<4.5) reliefAO=texture2D(contactTile,(finishPoint.xz+vec2(128.,198.))/256.).r;
          else if(fk<6.5) reliefAO=1.-smoothstep(.03,.59,finishPoint.y-finishInfo.y*.25);
        }
      `)
      .replace('#include <aomap_fragment>',`
        #include <aomap_fragment>
        reflectedLight.indirectDiffuse*=1.-.48*reliefAO;
        reflectedLight.directDiffuse+=sheen*(.36*reflectedLight.directDiffuse+.044*min(vec3(1.),8.*reflectedLight.directDiffuse));
      `)
  }
  return material
}
