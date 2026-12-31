import { Color } from 'three'
import { gap, height } from './terrain.js'
import { skeletons } from './ez-trees.js'

const { sin, cos, hypot, PI } = Math
const needles = [0x174846,0x28624b,0x508649,0x81a44f]
const riverside = [0x355641,0x56834c,0x90b349,0xb2cd68]
const shade = [0x165950,0x327f52,0x78ac40,0xc1d955]
const petals = [0x805453,0xb66761,0xeb9e85,0xffd6ac]
const maples = [
  [0x642721,0x942e24,0xcc4727,0xf47c32],
  [0x853e21,0xbe641d,0xed9b2b,0xffcb53],
  [0x692f29,0xa1442a,0xd76a28,0xf7ab40],
]

// Store the lobe bounds until the shared mesh has computed its flat bark
// and masonry normals. Foliage alone gets continuous normals and colour.
export function lobe(xyz,tri,lobes,center,w,h,d,palette,phase,n=8,leafy=0) {
  const [x,y,z]=center, first=xyz.length/3
  // A soft, cauliflower-like puff: more rings, rounded shoulders and a
  // slightly tucked base. Lumps vary by height so the outline never repeats.
  const m=Math.round(n*1.4)
  const bottom=[x,y-.5*h,z], top=[x,y+h,z]
  let last
  for(const level of [-.38,-.08,.3,.62,.86]) {
    const e=(level-.22)/.78, radius=Math.sqrt(Math.max(.04,1-e*e))*(level<0?.92:1)
    const ring=[]
    for(let k=0;k<m;k++){
      const a=phase+k*2*PI/m
      // Leafy crowns get a finer ripple so the rim reads as leaf clusters.
      const r=radius*(1+.085*sin(a*3+phase+1.3*level)+.05*cos(5*a-phase+2*level)+leafy*.09*sin(9*a+2*phase+3*level))
      ring.push([x+w*r*cos(a),y+h*(level+.05*sin(4*a+phase)),z+d*r*sin(a)])
    }
    for(let k=0;k<m;k++) {
      const j=(k+1)%m
      if(last){
        tri(last[k],ring[k],last[j],palette[1])
        tri(last[j],ring[k],ring[j],palette[1])
      }else tri(bottom,ring[k],ring[j],palette[0])
      if(level>.8)tri(ring[k],top,ring[j],palette[2])
    }
    last=ring
  }
  lobes.push({first,end:xyz.length/3,x,y,z,w,h,d,palette,leafy})
}

export function shadeLobes(geometry,lobes) {
  const {position,normal,color}=geometry.attributes
  const tone=new Color()
  const leaves=geometry.getAttribute("canopy")
  for(const {first,end,x,y,z,w,h,d,palette,leafy} of lobes){
    if(leaves)leaves.array.fill(1,first,end)
    const shades=palette.map(c=>new Color(c))
    for(let k=first;k<end;k++){
      const u=(position.getX(k)-x)/w,v=(position.getY(k)-y)/h,t=(position.getZ(k)-z)/d
      const ny=(v-.12)*1.22, len=hypot(u,ny,t)
      normal.setXYZ(k,u/len,ny/len,t/len)
      // Sunlit and shaded leaf masses, a couple per crown, fixed in world space.
      const px=position.getX(k),py=position.getY(k),pz=position.getZ(k)
      const patch=leafy?.75*leafy*sin(px*2.3+pz*.9+py*.8)*sin(pz*2.1-px*.7+py*1.7):0
      const a=Math.min(2.99,Math.max(0,1.02+1.1*(ny/len)+.62*v-.12*t-.2*u+patch))
      const i=Math.floor(a)
      tone.copy(shades[i]).lerp(shades[i+1],a-i)
      color.setXYZ(k,tone.r,tone.g,tone.b)
    }
  }
  lobes.length=0
}

// Wind weights are baked into the same six island draws as the roads.
// The cloud clock is shared with the projected leaf shadows.
export function sway(material, time) {
  material.onBeforeCompile = shader => {
    shader.uniforms.groveClock = time
    shader.vertexShader = `
      attribute float flex, hiddenCrown;
      uniform float groveClock;
    ` + shader.vertexShader.replace('#include <begin_vertex>', `
      #include <begin_vertex>
      if (hiddenCrown > .5) transformed=vec3(0.);
      else if (flex > 0.) {
        float gust = sin(dot(position.xz,vec2(.32,.17))-groveClock*1.6);
        float leaf = sin(dot(position.xz,vec2(1.2,.59))-groveClock*2.7);
        transformed.xz += vec2(1.,.41)*flex*(.73*gust+.27*leaf);
      }
    `)
  }
}

function distanceToLine(x,z,a,b) {
  const dx=b.x-a.x, dz=b.z-a.z
  const t=Math.max(0,Math.min(1,((x-a.x)*dx+(z-a.z)*dz)/(dx*dx+dz*dz)))
  return hypot(x-a.x-t*dx,z-a.z-t*dz)
}

// Place old trees first, then fill gaps with saplings. No shared random
// stream with the 12 harvestable pines, buildings or campaign resources.
export function plantGrove({a,i,lines,plots,crowns,overhead,frame,xyz,tri,quad}) {
  let seed=5411+i*613
  const random=()=>((seed=Math.imul(seed,1664525)+1013904223)>>>0)/4294967296
  const road=lines.flat(), ridge=lines[0].at(-1), shelf=lines[1].at(-1)
  const trees=[], start=xyz.length/3
  const autumn=i===2, snow=i===5
  const flex=[], lobes=[]
  function plant(x,z,h,r,age,kind) {
    const y=height(a,x,z), yaw=random()*PI*2
    const {at,solid}=frame(x,z,yaw,y)
    const old=age==='old', young=age==='young'
    if ((i===1 || i===3) && !young && kind==='zelkova' && gap(a,x,z)>-8) kind='willow'
    const bark=snow?0x4d3832:autumn?0x59342b:0x543b2e
    const girth=h*(old?.062:young?.033:.045)
    const fir=kind==='fir', pine=kind==='pine'
    const palette=fir||pine?needles:autumn?maples[Math.floor(random()*3)]:kind==='cherry'?petals:kind==='willow'?riverside:shade
    // Tapered, faceted limbs. Root tips sample the hillside individually.
    function limb(A,B,w,v,n=4) {
      const dx=B[0]-A[0],dy=B[1]-A[1],dz=B[2]-A[2],d=hypot(dx,dz)
      const c=d?dz/d:1, s=d?dx/d:0, len=hypot(dx,dy,dz)
      let prev,tail
      for(let k=0;k<=n;k++){
        const u=cos(k*2*PI/n), t=sin(k*2*PI/n)/len
        const X=c*u-s*dy*t,Y=d*t,Z=-s*u-c*dy*t
        const p=[A[0]+w*X,A[1]+w*Y,A[2]+w*Z], q=[B[0]+v*X,B[1]+v*Y,B[2]+v*Z]
        if(k)quad(prev,tail,q,p,k===2?0x74503a:bark)
        prev=p;tail=q
      }
    }
    const base=at(0,-girth*.68,0), fork=at(.22*girth,h*.35,-.19*girth)
    const neck=at(-girth*.5,h*.57,.42*girth), top=at(0,h*.87,0)
    // EZ-Tree skeletons (baked offline, see ez-trees.js) replace the three
    // hand-placed trunk limbs; the seed stream below is consumed unchanged.
    const sk=!fir&&skeletons[kind], H0=h*.86, R0=r*.8
    const put=p=>at(p[0]*R0,p[1]*H0,p[2]*R0)
    if(sk){
      const rs=girth*1.15/sk.limbs[0][0][3]
      for(const pts of sk.limbs){
        if(pine&&pts!==sk.limbs[0]&&pts[0][3]*rs<girth*.2)continue
        if(young&&pts[0][3]*rs<girth*.35)continue
        // Stop boughs short of the crown edge so no bare twig pokes out.
        const end=pts===sk.limbs[0]?pts.length:pts.length-1
        for(let k=1;k<end;k++)limb(put(pts[k-1]),put(pts[k]),Math.max(.02,pts[k-1][3]*rs),Math.max(.015,pts[k][3]*rs),pts===sk.limbs[0]?5:4)
      }
    }else{
      limb(base,fork,girth*1.23,girth*.83,old?8:5)
      limb(fork,neck,girth*.84,girth*.64,5)
      limb(neck,top,girth*.66,girth*.18,5)
    }
    if(!young)for(let n=0;n<(old?6:3);n++){
      const angle=n*2.4, d=girth*(1.85+random()*1.02)
      const foot=at(d*cos(angle),0,d*sin(angle))
      foot[1]=height(a,foot[0],foot[2])-.045
      limb(at(0,girth*.83,0),foot,girth*.62,.04,4)
    }
    solid(0,0,girth*1.13,girth*1.13,-girth,h*.83)
    const first=xyz.length/3
    // Uneven edges break up the foliage silhouette without alpha textures.
    function tuft(u,v,level,w,b,phase) {
      const n=old?8:6
      // Consume the original rim samples so the next tree never moves.
      for(let k=0;k<n*2;k++)random()
      if(sk)return
      if(fir){
        // Snow sits on staggered, drooping boughs. Keep a dark gap
        // beneath each tier and leave the original trunk clearance intact.
        const frost=[0x123b41,0x205754,0xa6ced3,0xf5fbff]
        lobe(xyz,tri,lobes,at(u,level,v),w*.82,b*.91,w*.82,frost,phase,8)
        for(let j=0;j<4;j++){
          const a=phase*2.1+j*PI/2
          const c=at(u+.59*w*cos(a),level-b*(.13+.09*cos(3*a)),v+.59*w*sin(a))
          lobe(xyz,tri,lobes,c,w*.43,b*.39,w*.43,frost,a,6)
        }
      }else lobe(xyz,tri,lobes,at(u,level,v),w*1.065,b*1.06,w*1.065,palette,phase,young?7:11)
    }
    if(fir){
      const tiers=old?5:young?3:4
      for(let n=0;n<tiers;n++){
        const t=n/(tiers-1)
        tuft(0,0,h*(.28+.48*t),r*(1-.45*t),h*.24,n*.48)
      }
    }else{
      const count=old?7:young?2:4
      for(let n=0;n<count;n++){
        const t=n/count,angle=n*2.4
        const u=cos(angle)*r*.45,v=sin(angle)*r*.45
        const level=h*(.5+.34*t+random()*.04)
        if(!sk)limb(n<count*.5?fork:neck,at(u,level,v),girth*.48,girth*.14)
        tuft(u,v,level,r*.55,h*(pine?.104:.157),angle)
      }
      const cap=pine?.122:.204
      tuft(0,0,h*(1-cap),r*.57,h*cap,.3)
      // Puffy crowns sit on the clumped EZ-Tree leaf anchors.
      if(sk)sk.clumps[old?8:young?3:5].forEach((c,k)=>{
        const s=old?.86:1, w=r*.58*s, b=h*(pine?.12:.17)*s, phase=k*2.4+.3
        const centre=put(c)
        lobe(xyz,tri,lobes,centre,w,b,w,palette,phase,young?7:11,1)
        // Two small leaf clusters bud from each mass's outer shoulder.
        if(!young)for(const side of [-1,1]){
          const angle=Math.atan2(c[2],c[0])+side*.7
          const o=put([c[0]+.32*cos(angle),c[1]+(side>0?.06:-.04),c[2]+.32*sin(angle)])
          lobe(xyz,tri,lobes,o,w*.45,b*.55,w*.45,palette,phase+side,7,1)
        }
      })
    }
    // Narrow hanging leaves taper along the edge of the coastal willows.
    // Their phase is determined by branch angle, keeping the seed stream stable.
    if(kind==='willow')for(let j=0;j<32;j++) {
      const angle=j*2.4, c=cos(angle),s=sin(angle)
      const u=.72*r*c, v=.72*r*s, L=h*(.18+.08*cos(3*angle))
      const atLeaf=(t,w)=>at(u*(.7+.43*sin(t*2.3))-w*s,h*(.67+.065*sin(angle))-t*L,v*(.7+.43*sin(t*2.3))+w*c)
      for(let k=0;k<3;k++) {
        const t=k/3,b=(k+1)/3,w=r*.051
        quad(atLeaf(t,-w*(1-t)),atLeaf(t,w*(1-t)),atLeaf(b,w*(1-b)),atLeaf(b,-w*(1-b)),riverside[1+(j+k)%3])
      }
    }
    // Keep solid trunks separate from canopy-only camera blockers.
    solid(0,0,r+.13,r+.13,h*(fir?.15:.395),h+.06,overhead)
    crowns.push({x,y:y+h*.71,z,r})
    const tree={x,y,z,r,age,kind,h,girth,island:i,first,end:xyz.length/3,hidden:false}
    trees.push(tree)
    for(let k=(start+flex.length)*3+1;k<xyz.length;k+=3){
      const level=Math.max(0,(xyz[k]-y)/h)
      flex.push(level*level*(young?.097:fir?.085:.147))
    }
  }
  for(const age of ['old','adult','young']){
    const old=age==='old', young=age==='young'
    const count=old?3:young?16:autumn||snow?23:15
    let accepted=0
    for(let n=0;n<780&&accepted<count;n++){
      const tip=random()<.62?ridge:shelf
      const d=.26+random()*.77, width=(random()-.5)*29
      const dx=tip.x-a.x,dz=tip.z-a.z,length=hypot(dx,dz)
      const x=a.x+dx*d-dz*width/length,z=a.z+dz*d+dx*width/length
      const h=old?9.8+random()*3.8:young?1.65+random()*1.55:4.25+random()*3.4
      const kind=snow?'fir':autumn?'maple':i===4&&n%3===0?'cherry':(n+i)%3===0?'pine':'zelkova'
      const r=h*(snow?.217:kind==='pine'?.345:young?.316:.372)
      if(hypot(x-a.x,z-a.z)<a.r+r+.65 || gap(a,x,z)>-Math.max(1.24,r*.64))continue
      if(distanceToLine(x,z,ridge,shelf)<r+1.65 ||
        Math.min(hypot(x-ridge.x,z-ridge.z),hypot(x-shelf.x,z-shelf.z))<r+3.9)continue
      if(plots.some(p=>hypot(p.x-x,p.z-z)<p.r+r+.4))continue
      if(trees.some(p=>hypot(p.x-x,p.z-z)<Math.max(2.35,(p.r+r)*.92)))continue
      const keep=Math.max(2.35,r+1.32)
      if(road.some(p=>(p.x-x)**2+(p.z-z)**2<keep**2))continue
      if(old && [0,1,2,3,4,5,6,7].some(k=>gap(a,x+cos(k*PI/4)*2.5,z+sin(k*PI/4)*2.5)>-.1))continue
      plant(x,z,h,r,age,kind)
      accepted++
    }
  }
  return {trees,start,flex,lobes}
}

// A canopy may straddle the lens when a player looks straight down from a
// lookout. Cull only the intervening branches for this viewer, never the trunk.
export function clearCrowns(groves,eye,p) {
  const dx=eye.x-p.x, dy=eye.y-p.y-1.05, dz=eye.z-p.z
  for (const [trees,mask] of groves) for (const tree of trees) {
    const {x,y,z,r,h,first,end}=tree
    const vx=x-p.x, vz=z-p.z, vy=y+.68*h-p.y-1.05
    const stretch=(r+.38)/(.39*h+.22)
    const k=stretch*stretch
    const t=Math.max(0,Math.min(1,(vx*dx+vy*dy*k+vz*dz)/(dx*dx+dy*dy*k+dz*dz+.0001)))
    const hidden=(vx-t*dx)**2+k*(vy-t*dy)**2+(vz-t*dz)**2<(r+(tree.hidden?.52:.36))**2
    if(tree.hidden===hidden)continue
    tree.hidden=hidden
    mask.array.fill(hidden?1:0,first,end)
    mask.addUpdateRange(first,end-first)
    mask.needsUpdate=true
  }
}
