import * as T from 'three'

const { sin, cos, PI, sqrt, abs } = Math
const tau = 2 * PI
const sides = [-1, 1]
const black = 0x2e221e, ivory = 0xffe8c3, amber = 0xd99441, ash = 0x74645a
const lerp = (a,b,t) => a+(b-a)*t

// Smoothly interpolate sections without changing the original skeleton's pivots.
function profile(rows) {
  const curve = new T.CatmullRomCurve3(rows.map(([x,y,w])=>new T.Vector3(x,y,w)))
  const depth = new T.CatmullRomCurve3(rows.map(([x,, ,d])=>new T.Vector3(x,d,0)))
  return u => {
    u = T.MathUtils.clamp(u,0,1)
    const p=curve.getPoint(u)
    return [p.x,p.y,p.z,depth.getPoint(u).y]
  }
}

// Broken rosettes are projected onto the actual moving surface, so the hollow
// ochre centres follow the shoulder, flanks and legs even in a deep crouch.
function rosette(surface, skin, u, a, du, da, seed, solid=false) {
  function spot(color,inner,outer,rise) {
    surface(color,15,2,(v,w)=>{
      const b=tau*v+seed
      const radius=lerp(inner,outer,w)*(1+.15*sin(3*b+seed)+.09*cos(5*b-seed))
      const edge = inner && cos(b*2+seed)>.91 ? .84+.16*w : radius
      return skin(u+du*cos(b)*edge,a+da*(sin(b)+.18*cos(b))*edge,rise)
    })
  }
  if(!solid)spot(0xb67135,0,.77,.003)
  spot(0x503527,solid ? 0 : .48,1,.0048)
}

function tuft(surface,c,base,tip,halfWidth,normal) {
  const start=new T.Vector3(...base), end=new T.Vector3(...tip)
  const axis=end.clone().sub(start).normalize()
  const side=new T.Vector3(...normal).cross(axis).normalize()
  const out=axis.clone().cross(side)
  surface(c,5,4,(u,v)=>{
    const a=2*v-1
    return start.clone().lerp(end,u).addScaledVector(side,halfWidth*a*(1-u)**.72)
      .addScaledVector(out,.013*(1-u)*(1-a*a)).toArray()
  })
}

export function predatorModel(type,group,sculpt) {
  const wolf=type==='늑대', fur=wolf ? 0xa4907c : 0xe8a44e
  const pale=wolf ? 0xf5dbb6 : ivory, saddle=wolf ? 0x665952 : 0x68412b
  const h=wolf ? 1 : .94, length=wolf ? .89 : .92
  const width=.32*(wolf ? .78 : .87), root=new T.Group()
  const trunk=group(root,'trunk')
  const head=group(trunk,'head',0,.244,.878*length)
  const jaw=group(head,'jaw',0,-.111,.12), eyes=group(head,'eyes',0,.037,0)
  const body=profile([[-.86,.035,.06,.04],[-.77,.04,.72,.23],[-.6,.044,1,.328],
    [-.42,.028,.98,.302],[-.17,.04,.88,.279],[.08,.012,.98,.344],
    [.32,.02,1.07,.386],[.52,.052,1.04,.394],[.68,.09,.85,.324],[.82,.138,.12,.068]])
  const neck=profile([[-.265,.465,.08,.103],[-.16,.49,.203,.241],[.015,.522,.259,.309],
    [.176,.58,.253,.317],[.31,.644,.215,.265],[.424,.699,.166,.188],[.465,.735,.063,.077]])
  function flank(u,a,r=0) {
    const [z,y,w,d]=body(u)
    return [(width*w+r)*sin(a),y+(d*h+r)*cos(a),z*length]
  }
  function ruff(u,a,r=0) {
    const [y,z,w,d]=neck(u)
    return [(w+r)*sin(a),y*h,z*length+(d+r)*cos(a)]
  }
  sculpt(trunk,(oval,taper,surface)=>{
    surface(fur,48,34,(u,v)=>flank(u,tau*v))
    surface(pale,34,12,(u,v)=>flank(.14+.69*u,PI+(v-.5)*(1.64+.12*sin(41*u)),.004))
    surface(fur,30,36,(u,v)=>ruff(u,tau*v))
    surface(pale,28,14,(u,v)=>ruff(.02+.86*u,(v-.5)*(1.82+.14*sin(27*u))*(wolf ? 1 : .81),.006))
    if(wolf) {
      for(const [tone,span,rise] of [[ash,1.57,.006],[saddle,.85,.01]]) {
        surface(tone,52,18,(u,v)=>flank(.025+.79*u,(v-.5)*2*(span+.105*sin(15*u)+.07*sin(61*u)),rise))
        surface(tone,32,14,(u,v)=>ruff(.33+.59*u,PI+(v-.5)*2*span,.004+rise))
      }
      for(const s of sides) {
        for(let n=0;n<6;n++) {
          const u=.76-.082*n
          const a=s*(1.08+.13*sin(n*4))
          const [x,y,z]=ruff(u,a)
          tuft(surface,n<3 ? fur : ash,[x*.84,y+.035,z],[x*1.21,y-.074,z-.091],.07,[s,.24,.35])
          const [bx,by,bz]=ruff(u,s*.6)
          tuft(surface,pale,[bx*.86,by+.038,bz-.012],[bx*1.2,by-.115,bz+.022],.059,[s*.5,0,1])
          const [dx,dy,dz]=ruff(u,s*2.48)
          tuft(surface,n<2 ? ash : saddle,[dx,dy-.016,dz+.029],[dx*1.17,dy-.035,dz-.106],.066,[s,.75,-.4])
        }
      }
      tuft(surface,pale,[0,.015,.746],[0,-.219,.701],.09,[0,0,1])
    } else {
      for(const s of sides) {
        for(let row=0;row<5;row++) for(let n=0;n<8;n++) {
          const u=.115+.087*n+.036*(row%2)+.008*sin(3*n+row)
          const seed=17*n+row*7+s
          rosette(surface,flank,u,s*(.203+row*.427+.055*sin(seed)),.032+.006*sin(seed),.18+.028*cos(seed),seed,row===4 && n%3===0)
        }
        for(let row=0;row<4;row++) for(let n=0;n<5;n++) {
          const seed=3*n+23*row+s
          rosette(surface,ruff,.24+.135*n+.04*(row%2),s*(.97+.53*row+.09*sin(seed)),.052,.18,seed,n===4)
        }
      }
    }
  })

  // A broad canine bridge and shorter feline whisker pads share the same
  // continuous skull. Markings and eyes sample its depth at every vertex.
  const skull=profile([[-.155,.06,.016,.029],[-.13,.067,.144,.168],
    [-.084,.054,.216,.196],[-.022,.022,.248,.225],[.042,.012,.236,.232],
    [.119,.002,.215,.22],[.194,-.009,.175,.181],[.248,-.019,.105,.116],[.27,-.02,.003,.004]])
  const sections=Array.from({length:161},(_,i)=>skull(i/160))
  const nose=wolf ? .384 : .323
  function faceZ(x,y) {
    let l=0,r=sections.length-1
    while(r-l>1) { const mid=(l+r)>>1; if(sections[mid][0]<y)l=mid;else r=mid }
    const [,z,w,d]=sections[r]
    const f=sqrt(Math.max(0,1-(x/w)**2))
    const bridge=Math.exp(-((x/(wolf ? .093 : .097))**2)-(((y+.059)/(wolf ? .079 : .089))**2))
    return z+f*(d+(wolf ? .126 : .073)*bridge)
  }
  sculpt(head,(oval,taper,surface)=>{
    surface(fur,52,64,(u,v)=>{
      const [y,z,w,d]=skull(u), a=tau*v, x=w*sin(a)
      return [x,y,cos(a)>0 ? faceZ(x,y) : z+d*cos(a)]
    })
    surface(pale,20,42,(u,v)=>{
      const a=(v-.5)*3.08
      const y=-.146+u*(.126+.037*abs(sin(a))+.009*sin(17*a))
      const [, ,w]=sections.find(row=>row[0]>=y)
      const x=(w-.002)*sin(a)
      return [x,y,faceZ(x,y)+.005]
    })
    function stroke(color,x0,y0,x1,y1,w) {
      surface(color,14,4,(u,v)=>{
        const x=lerp(x0,x1,u)+w*(v-.5)*sin(PI*u)**.67
        const y=lerp(y0,y1,u)
        return [x,y,faceZ(x,y)+.009]
      })
    }
    for(const s of sides) {
      if(wolf) {
        for(const [y,w,z,c] of [[.16,.261,.014,fur],[.102,.289,.005,ash],[.061,.307,.027,fur],
          [.022,.306,.066,pale],[-.026,.282,.071,pale],[-.077,.239,.07,pale]]) {
          tuft(surface,c,[s*.157,y,z+.066],[s*w,y-.092,z-.034],.063,[s*.45,.13,1])
          tuft(surface,c,[s*.16,y,-.021],[s*w*.92,y-.083,-.102],.062,[s,0,-.4])
        }
        for(const inner of [false,true]) {
          surface(inner ? pale : saddle,18,20,(u,v)=>{
            const r=(inner ? .073 : .104)*(1-u**1.42)**.73
            return [s*(.126+.073*u)+r*sin(tau*v),.133+(inner ? .245 : .279)*u,
              -.023-.047*u+(inner ? .031 : 0)+r*.6*cos(tau*v)]
          })
        }
        tuft(surface,fur,[s*.116,.164,.047],[s*.161,.302,.013],.036,[0,0,1])
        stroke(ash,.024*s,.019,.054*s,.228,.078)
        stroke(0xf4d5a5,.059*s,.077,.102*s,.153,.046)
        stroke(ash,.125*s,.065,.195*s,.113,.066)
      } else {
        oval(black,.178*s,.182,-.043,.089,.112,.056,-s*.36)
        oval(fur,.174*s,.189,-.018,.082,.106,.048,-s*.36)
        oval(0xffdc9f,.174*s,.187,.005,.061,.085,.031,-s*.36)
        oval(0x997047,.169*s,.178,.02,.041,.063,.021,-s*.36)
        tuft(surface,ivory,[s*.151,.144,.057],[s*.195,.222,.043],.029,[0,0,1])
        stroke(black,.061*s,.059,.079*s,-.033,.023)
        stroke(ivory,.071*s,.011,.17*s,.044,.041)
        for(let n=0;n<26;n++) {
          const row=Math.floor(n/6), col=n%6
          const y=.018+.042*row+.015*sin(n*7)
          const x=(.033+.027*col+.013*(row%2))*s
          if((abs(x)<.16 && y<.095) || abs(x)>(.218-.26*y))continue
          const radius=.009+.007*(.5+.5*cos(n*13))
          surface(0x503524,10,2,(u,v)=>{
            const px=x+radius*v*sin(tau*u),py=y+radius*v*cos(tau*u)*1.35
            return [px,py,faceZ(px,py)+.006]
          })
        }
        for(let n=0;n<9;n++) {
          const x=s*(.118+.033*(n%3)),y=-.018-.029*Math.floor(n/3)
          oval(0x5b3826,x,y,faceZ(x,y)+.007,.012,.009,.008)
        }
        oval(pale,s*.064,-.085,.258,.075,.057,.062)
        for(let row=0;row<2;row++) for(let n=0;n<4;n++){
          const x=.041+.018*n,y=-.08-row*.015+n*.004
          const z=.258+.062*sqrt(1-((x-.064)/.075)**2-((y+.085)/.057)**2)
          oval(0x503127,s*x,y,z,.005,.004,.004)
        }
        for(let i=0;i<5;i++) surface(0xffedcb,12,1,(u,v)=>{
          return [s*(.087+.19*u),-.081+.013*i-.071*u*u+i*.019*u+(v-.5)*.0024*(1-u),.296-.088*u]
        })
      }
    }
    // Rounded triangular nose, nostrils, lip line and canines.
    surface(black,12,18,(u,v)=>{
      const w=.052*(.51+u*.65)*sin(PI*u)**.46
      return [w*sin(tau*v),-.08+.068*u,nose-.012+w*.6*cos(tau*v)]
    })
    for(const s of sides) {
      oval(0x171416,s*.024,-.041,nose+.014,.011,.006,.005,s*.29)
      surface(black,16,2,(u,v)=>{
        const x=s*.105*u,y=-.118-.008*sin(PI*u)+.014*u+(v-.5)*.006
        const z=wolf ? faceZ(x,y)+.011 : .293-.032*u*u
        return [x,y,z]
      })
      taper(ivory,[s*.064,-.12,.253],[s*.056,-.168,.266],.012)
    }
  })
  sculpt(eyes,(oval,taper,surface)=>{
    for(const s of sides) {
      surface(black,14,7,(u,v)=>{
        const x=s*(.049+.107*u),y=.018+.046*u+sin(PI*u)**.73*lerp(-.027,.032,v)
        return [x,y-.037,faceZ(x,y)+.011]
      })
      for(const [x,y,w,d,offset,c] of [[.098,.042,.026,.026,.013,amber],
        [.097,.044,.015,.022,.016,black],[.088,.054,.0065,.0065,.019,0xfffbe9],[.109,.031,.003,.003,.019,ivory]]) {
        surface(c,18,4,(u,v)=>{
          const px=s*(x+w*cos(tau*u)*v),py=y+d*sin(tau*u)*v
          return [px,py-.037,faceZ(px,py)+offset]
        })
      }
    }
  })
  sculpt(jaw,oval=>{
    const d=wolf ? .133 : .111
    oval(0x6a3531,0,-.013,.086,.106,.022,d)
    oval(pale,0,-.045,.076,.11,.044,d)
    oval(0xc57269,0,-.002,.123,.066,.012,.066)
  })

  for(const s of sides) for(const front of [true,false]) {
    const hip=group(root,(front?'fore':'hind')+s,s*width*.691,.811*h,(front?.494:-.536)*length)
    const knee=group(hip,'knee',0,-.413*h,0), paw=group(knee,'paw',0,-.445*h,0)
    const r=(front ? .132 : .157)*(wolf ? .88 : 1)
    for(const upper of [true,false]) sculpt(upper ? hip : knee,(oval,taper,surface)=>{
      const limb=profile(upper ? [[.236,0,.09,.1],[.158,0,.75,.92],[.047,0,1.02,1.22],
        [-.109,front ? .001 : .036,1.04,1.19],[-.247,.012,.81,.94],[-.384,0,.62,.66],[-.45,0,.47,.54]] :
        [[.066,0,.44,.47],[0,0,.637,.68],[-.149,front ? 0 : -.038,.51,.56],
          [-.29,front ? 0 : -.024,.42,.46],[-.392,.004,.44,.49],[-.448,.021,.45,.46]])
      function skin(u,a,bump=0) {
        const [y,z,w,d]=limb(u)
        return [(r*w+bump)*sin(a),y*h,z+(r*d+bump)*cos(a)]
      }
      surface(wolf && !upper ? pale : fur,24,22,(u,v)=>skin(u,tau*v))
      if(wolf && upper) {
        surface(pale,13,24,(u,v)=>skin(.5+.49*u+.045*sin(31*v)*(1-u),tau*v,.003))
        surface(ash,14,12,(u,v)=>skin(.06+.52*u+.041*cos(23*v),s*(1.74+(v-.5)*1.62),.004))
      } else if(!wolf) {
        for(let row=0;row<4;row++) for(let n=0;n<4;n++) {
          const u=.17+.196*n+.074*(row%2), a=s*(row*1.01+.035*sin(n*18))
          rosette(surface,skin,u,a,upper ? .069 : .045,.31,11*n+row*2+s,!upper || n===3)
        }
      }
    })
    sculpt(paw,oval=>{
      oval(pale,0,.064,.046,r*.77,.073,.12)
      for(const n of [-1.5,-.5,.5,1.5]) {
        oval(pale,n*r*.343,.05,.121-abs(n)*.019,r*.265,.051,.069)
        oval(0x9b7756,n*r*.343,.024,.182-abs(n)*.019,.008,.015,.011)
      }
    })
  }
  let tail=trunk
  const radii=wolf ? [.094,.12,.145,.166,.173,.173,.16,.126,.078,.004] :
    [.074,.071,.068,.065,.062,.061,.063,.066,.072,.065]
  for(let n=0;n<9;n++) {
    const dy=wolf ? -.036 : n<6 ? -.046 : n===8 ? .064 : -.012
    const dz=wolf ? -.104 : -.131
    tail=group(tail,'tail'+n,0,n ? dy : .091,n ? dz : -.731*length)
    sculpt(tail,(oval,taper,surface)=>{
      const color=wolf ? n>5 ? pale : fur : n===8 ? pale : n%2 ? black : fur
      function skin(u,a,r=0) {
        const radius=lerp(radii[n],radii[n+1],u)+r
        return [radius*sin(a),dy*u+radius*cos(a),dz*u]
      }
      surface(color,6,22,(u,v)=>skin(u,tau*v))
      if(n<8)oval(color,0,dy,dz,radii[n+1],radii[n+1],radii[n+1]*.52)
      if(wolf && n<7) {
        surface(n<3 ? saddle : ash,6,12,(u,v)=>skin(u,(v-.5)*(3.48-.32*n+.29*sin(8*u)),.004))
        for(const s of sides)tuft(surface,n<4 ? ash : fur,skin(.16,s*1.14),skin(1.39,s*1.22,.018),.049,[s,.35,0])
      }
      if(!wolf && n===8)oval(pale,0,dy,dz,.066,.066,.069)
    })
  }
  return root
}
