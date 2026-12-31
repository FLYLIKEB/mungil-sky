import { height, routes } from './terrain.js'

// Reserve the existing plots by trail sample and side. The same frame drives
// the room mesh, residents, threshold, guide and both players' cameras.
export function homeSites(islands) {
  const sites = {}
  /** @type {[number,string,string,number,number,number][]} */
  const plots=[
    [0,'merchant','솔재 찻집',0,42,1],
    [1,'oribe','오리베의 정자',1,46,-1],
    [2,'potter','도공의 공방',0,50,-1],
    [4,'master','숲의 다실',0,46,1],
    [5,'monk','설원 산사',0,40,-1],
  ]
  for(const [i,kind,title,line,k,side] of plots) {
    const island = islands[i], road = routes(island)[line].slice(0,k+2)
    const angle = Math.atan2(road[k+1].x-road[k-1].x,road[k+1].z-road[k-1].z)-side*Math.PI/2
    const c = Math.cos(angle), s = Math.sin(angle), gate = road[k]
    const x = gate.x-4.12*s, z = gate.z-4.12*c
    const at = (u,v) => ({x:x+c*u+s*v,z:z+c*v-s*u})
    const local = p => ({u:(p.x-x)*c-(p.z-z)*s,v:(p.x-x)*s+(p.z-z)*c})
    const room = i !== 1
    const y = height(island,x,z)+1.04
    const resident = at((i===0||i===2) ? .25 : 0,room?-.78:1.88)
    const spot = {...resident,y:room?y:height(island,resident.x,resident.z),angle}
    const table = i<3 ? {x:spot.x-.83*c,z:spot.z+.83*s} : null
    const role = i>=4?'witness':'villager'
    sites[i] = {i,kind,title,role,x,y,z,angle,at,local,spot,table,room,gate,road:road.slice(0,-1)}
  }
  return sites
}

export function inside(site,p) {
  if (!site?.room || p.ground!==site.i) return false
  const {u,v}=site.local(p)
  return Math.abs(u)<2.4 && Math.abs(v)<2.1 && Math.abs(p.y-site.y)<.4
}
export function porch(site,p) {
  if (!site?.room || p.ground!==site.i || Math.abs(p.x-site.x)>5 || Math.abs(p.z-site.z)>5) return false
  const {u,v}=site.local(p)
  return (Math.abs(u)<2.4 && Math.abs(v)<2.1) || (Math.abs(u)<1.1 && v>=2.1 && v<4)
}
export function walkHeight(site,p,ground) {
  if (!porch(site,p)) return ground
  const {v}=site.local(p)
  return ground+(site.y-ground)*Math.min(1,(4-v)/1.8)
}

const dist=(p,q)=>Math.hypot(p.x-q.x,p.z-q.z)
// Approach from the road, square up to the opening, and retrace the trail
// before resuming other errands. No saved waypoint indices or room flags.
export function visitAim(site,p,enter) {
  const {u,v}=site.local(p)
  if (site.room && (inside(site,p) || (Math.abs(u)<.76 && v>1.6 && v<4.4))) {
    // The merchants' tea table and its owner share the back aisle. Go
    // around the free end before turning towards the door.
    if (site.table && v < -1.2 && u < .98) return site.at(1.16,-1.72)
    if (site.table && v < -.12 && u > .75) return site.at(1.13,.45)
    if (enter) return site.at(0,.45)
    if (v<2.1 && Math.abs(u)>.55) return site.at(0,1.15)
    if (v<3.78) return site.gate
  }
  const road=site.road
  let k=0
  for(let n=1;n<road.length;n++) if(dist(p,road[n])<dist(p,road[k])) k=n
  if (!enter) return road[Math.max(0,k-6)]
  if (dist(p,site.gate)<.44 || (!site.room && dist(p,site.spot)<2.35)) return site.at(0,site.room ? .45 : 2.7)
  return road[Math.min(k+6,road.length-1)]
}
