import * as T from 'three'

export function blurStrength(speed, flying, dew, reduced) {
  return flying && !reduced ? T.MathUtils.clamp((speed-(dew?3:9))/(dew?5:9),0,1) : 0
}

// Sample the translucent fringe of a crown. Reject rays passing through a
// neighbour's dense core, projecting along the same sun as the leaf shadows.
export function gapSites(crowns,sun) {
  const sites=[]
  for (const c of crowns) {
    if (c.r<1.1) continue
    for (let i=0;i<5;i++) {
      const a=c.x*3.7+i*2.4, x=c.x+.91*c.r*Math.cos(a), z=c.z+.91*c.r*Math.sin(a)
      if (crowns.some(b=>{
        const h=(b.y-c.y)/Math.max(.32,sun.y)
        return b!==c && Math.hypot(x+h*sun.x-b.x,z+h*sun.z-b.z)<b.r*.85
      })) continue
      sites.push({x,y:c.y,z,r:c.r})
      break
    }
  }
  return sites
}

const dustVertex=`
uniform vec3 anchor;
uniform float clock,season,pixels;
varying float alpha,spin,seed;
void main(){
  seed=position.z;
  float leaf=float(season==2. && seed>.24);
  float snow=float(season==5. && seed>.12);
  float wind=clock*(.13+seed*.14);
  vec2 xz=position.xy+vec2(wind+sin(wind*3.+seed*25.),.65*cos(wind*2.+seed*31.));
  xz=mod(xz-anchor.xz+10.,20.)-10.;
  float h=fract(seed*17.-clock*(.008+snow*.138+leaf*.083)*(.8+seed*.4));
  vec4 eye=viewMatrix*vec4(anchor+vec3(xz.x,h*7.-1.,xz.y),1.);
  gl_Position=projectionMatrix*eye;
  float radius=length(gl_Position.xy/max(.01,gl_Position.w));
  alpha=smoothstep(1.6,4.,-eye.z)*smoothstep(.23,.51,radius)*(1.-smoothstep(7.,10.,length(xz)))
    *smoothstep(.0,.13,h)*(1.-smoothstep(.83,1.,h));
  spin=clock*(1.+seed*2.)+seed*50.;
  gl_PointSize=clamp(pixels*(.042+.021*snow+.148*leaf)/max(1.,-eye.z),1.4,19.);
}`
const subjectMask=`
uniform vec4 viewRect;
uniform vec3 hero;
float clearSubject(){
  vec2 delta=(gl_FragCoord.xy-viewRect.xy)/viewRect.zw*2.-1.-hero.xy;
  delta.x*=viewRect.z/viewRect.w;
  return smoothstep(.75*hero.z,hero.z,length(delta));
}`
const dustFragment=`${subjectMask}
uniform float season;
varying float alpha,spin,seed;
void main(){
  vec2 q=gl_PointCoord*2.-1.;
  vec3 c=vec3(1.,.88,.5);
  float a=.54+.25*sin(spin);
  if(season==2. && seed>.24){
    q=mat2(cos(spin),sin(spin),-sin(spin),cos(spin))*q;
    q.x/=.21+.38*abs(sin(spin*.7));
    q.x+=.4*abs(q.y);
    c=mix(vec3(.89,.22,.055),vec3(1.,.74,.18),seed);
    a=.94;
  } else if(season==5. && seed>.12){c=vec3(.94,.985,1.);a=.9;}
  gl_FragColor=vec4(c,alpha*a*clearSubject()*(1.-smoothstep(.38,1.,length(q))));
}`

// A depth-tested ribbon with several narrow lobes per opening. Both ends
// feather out. No shadow-map readback or secondary scene render.
const beamVertex=`
uniform vec3 slope;
attribute vec2 corner;
varying vec2 sheet;
varying float fade;
void main(){
  sheet=corner;
  vec3 across=normalize(cross(slope,normalize(cameraPosition-position))+vec3(.00001));
  // Keep a short visible shaft on slopes. Terrain depth clips the bottom.
  float drop=clamp(position.y-29.6,3.8,6.);
  vec3 world=position-slope*corner.y*drop+across*corner.x*(.46+.49*corner.y);
  vec4 eye=viewMatrix*vec4(world,1.);
  gl_Position=projectionMatrix*eye;
  fade=smoothstep(1.,4.,-eye.z)*(1.-smoothstep(16.,30.,-eye.z));
}`
const beamFragment=`${subjectMask}
uniform float clock;
varying float fade;
varying vec2 sheet;
void main(){
  float x=sheet.x+.025*sin(clock*1.45+sheet.y);
  float bands=.32*exp(-4.*x*x)+.53*exp(-53.*x*x)+.34*exp(-135.*(x-.37)*(x-.37));
  float edge=length((gl_FragCoord.xy-viewRect.xy)/viewRect.zw*2.-1.);
  float a=fade*clearSubject()*smoothstep(.22,.62,edge)*smoothstep(.0,.24,sheet.y)*(1.-smoothstep(.54,1.,sheet.y));
  gl_FragColor=vec4(1.,.885,.54,.21*a*bands);
}`

// Sample only this viewport's display-referred pixels. The centre, shadows
// and highlights respectively have zero blur, zero lift and zero lift.
const finishFragment=`
uniform sampler2D frame;
uniform vec3 motion,tint;
uniform vec2 pixel,focal;
uniform vec3 hero;
uniform float strength;
varying vec2 screen;
void main(){
  vec2 ndc=screen*2.-1.;
  vec3 c=texture2D(frame,screen).rgb;
  float k=strength*smoothstep(.66,1.27,length(ndc));
  vec2 delta=(ndc-hero.xy)*vec2(pixel.y/pixel.x,1.);
  k*=smoothstep(hero.z,hero.z+.14,length(delta));
  if(k>.001){
    vec2 flow=-motion.xy*focal-motion.z*ndc;
    flow.x*=pixel.y/pixel.x;
    vec2 d=flow/max(1.,length(flow))*pixel*k*3.8;
    c=.62*c+.19*(texture2D(frame,screen+d).rgb+texture2D(frame,screen-d).rgb);
  }
  float y=dot(c,vec3(.2126,.7152,.0722));
  float mid=smoothstep(.06,.46,y)*(1.-smoothstep(.56,.98,y));
  c+=mid*(tint+abs(tint.r)*1.4*(c-y));
  gl_FragColor=vec4(c,1.);
}`

export function createAtmosphere(renderer,scene,trees) {
  const off=new Set((new URLSearchParams(location.search).get('airOff')||'').split(','))
  const reduced=matchMedia('(prefers-reduced-motion: reduce)')
  const coarse=matchMedia('(pointer: coarse)')
  const day=scene.userData.daylight, rect=new T.Vector4(), origin=new T.Vector2()
  const air=new T.Scene(), finish=new T.Scene()
  const anchor=new T.Vector3(), slope=new T.Vector3(), motion=new T.Vector3()
  const hero=new T.Vector3(), tint=new T.Vector3(), focal=new T.Vector2(), pixel=new T.Vector2()
  const uniforms={
    clock:{value:0},season:{value:0},pixels:{value:0},strength:{value:0},
    anchor:{value:anchor},slope:{value:slope},viewRect:{value:rect},
    hero:{value:hero},motion:{value:motion},tint:{value:tint},pixel:{value:pixel},focal:{value:focal},
    frame:{value:/** @type {T.FramebufferTexture|null} */(null)},
  }
  const seeds=[], corners=[]
  for(let i=1;i<=480;i++) seeds.push(i*12.306%20,i*i*.754877%20,i*.618034%1)
  const points=new T.BufferGeometry()
  points.setAttribute('position',new T.Float32BufferAttribute(seeds,3))
  const dust=new T.Points(points,new T.ShaderMaterial({uniforms,transparent:true,depthWrite:false,
    vertexShader:dustVertex,fragmentShader:dustFragment}))
  const sheets=new T.BufferGeometry(), vertices=new T.BufferAttribute(new Float32Array(80*18),3)
  for(let i=0;i<80;i++) corners.push(-1,0,1,0,1,1,-1,0,1,1,-1,1)
  sheets.setAttribute('position',vertices)
  sheets.setAttribute('corner',new T.Float32BufferAttribute(corners,2))
  const rays=new T.Mesh(sheets,new T.ShaderMaterial({uniforms,transparent:true,depthWrite:false,
    blending:T.AdditiveBlending,side:T.DoubleSide,forceSinglePass:true,
    vertexShader:beamVertex,fragmentShader:beamFragment}))
  dust.frustumCulled=rays.frustumCulled=false
  air.add(rays,dust)
  const quad=new T.Mesh(new T.PlaneGeometry(2,2),new T.ShaderMaterial({uniforms,depthTest:false,depthWrite:false,
    vertexShader:'varying vec2 screen; void main(){screen=uv;gl_Position=vec4(position.xy,0.,1.);}',
    fragmentShader:finishFragment}))
  quad.frustumCulled=false
  finish.add(quad)
  let cuts=-1, lag=0, lean=false
  const frames=new WeakMap()
  function openings(){
    const sun=day.sunDir.value
    let mask=0
    for(const tree of trees) if(tree.felled) mask|=1<<tree.id
    if(mask===cuts && slope.x===sun.x/sun.y && slope.z===sun.z/sun.y)return
    cuts=mask
    slope.set(sun.x/sun.y,1,sun.z/sun.y)
    const crowns=scene.userData.crowns.filter(c=>Math.hypot(c.x,c.z)<28)
    for(const t of trees) if(!t.felled && Math.hypot(t.x,t.z)<12){
      const w=t.scale
      crowns.push({x:t.x+t.side*.94*w,y:t.y+2.9*w,z:t.z+.1*w,r:1.08*w},
        {x:t.x-t.side*.73*w,y:t.y+1.56*w,z:t.z+.11*w,r:w})
    }
    let n=0
    for(const c of gapSites(crowns,sun).slice(0,80))
      for(let i=0;i<6;i++) vertices.setXYZ(n++,c.x,c.y,c.z)
    vertices.needsUpdate=true
    sheets.setDrawRange(0,n)
  }
  return (camera,p,dt,dew=false)=>{
    if(off.has('all') || renderer.getRenderTarget() || p.swim)return
    renderer.getCurrentViewport(rect)
    // Fractional DPR can round the right viewport a pixel beyond the buffer.
    const w=rect.z=Math.min(rect.z,renderer.domElement.width-rect.x)
    const h=rect.w=Math.min(rect.w,renderer.domElement.height-rect.y)
    if(w<=0 || h<=0)return
    lag+=((dt>.034?1:0)-lag)*.055
    if(lag>.62) lean=true
    if(lag<.21) lean=false
    const low=lean || coarse.matches || renderer.getScissorTest()
    const season=dew?-1:p.ground
    const noon=day.midsummer.value
    const clock=reduced.matches?0:day.time.value
    uniforms.clock.value=clock
    uniforms.season.value=season
    uniforms.pixels.value=h
    if(!dew)anchor.set(p.x,p.y,p.z)
    dust.visible=!dew && !off.has('particles') && !reduced.matches &&
      (season===5 || ((season===0 || season===2) && noon>.5))
    points.setDrawRange(0,(low?1:2)*(season===5?240:season===2?110:72))
    rays.visible=season===0 && noon>.5 && !off.has('rays')
    if(rays.visible)openings()
    motion.set(p.vx,p.vy,p.vz)
    const speed=motion.length()
    uniforms.strength.value=blurStrength(speed,p.glide,dew,reduced.matches || off.has('blur'))
    if(uniforms.strength.value)motion.transformDirection(camera.matrixWorldInverse)
    if(dust.visible || rays.visible || uniforms.strength.value){
      // A steering turn can put the rider far from centre on portrait screens.
      hero.set(p.x,p.y+1.16,p.z).applyMatrix4(camera.matrixWorldInverse)
      const radius=1.58*camera.projectionMatrix.elements[5]/Math.max(.1,-hero.z)
      hero.applyMatrix4(camera.projectionMatrix)
      hero.z=radius
    }
    focal.set(camera.projectionMatrix.elements[0],camera.projectionMatrix.elements[5])
    tint.set(0,0,0)
    if(noon>.5 && !off.has('grade') && !dew){
      if(season===5)tint.set(.007,.013,.023)
      else if(season===2)tint.set(.031,.009,-.009)
      else tint.set(.021,.012,-.004)
    }
    const clear=renderer.autoClear, reset=renderer.info.autoReset
    renderer.autoClear=renderer.info.autoReset=false
    try {
      if(dust.visible || rays.visible)renderer.render(air,camera)
      if(!uniforms.strength.value && !tint.lengthSq())return
      let frame=frames.get(camera)
      if(!frame || frame.image.width!==w || frame.image.height!==h){
        frame?.dispose()
        frame=new T.FramebufferTexture(w,h)
        frame.minFilter=frame.magFilter=T.LinearFilter
        frames.set(camera,frame)
      }
      uniforms.frame.value=frame
      pixel.set(1/w,1/h)
      renderer.copyFramebufferToTexture(frame,origin.set(rect.x,rect.y))
      renderer.render(finish,camera)
    } finally {
      renderer.autoClear=clear
      renderer.info.autoReset=reset
    }
  }
}
