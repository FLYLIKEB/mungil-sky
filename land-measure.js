// Flood-fill a half-metre grid from each original spawn. The old and new
// footprints share the same harbour obstacles, walking clearance and sampling.
import { Scene } from 'three'
import { islands, names, distance } from './flight.js'
import { places } from './journey.js'
import { constrainHall } from './camp.js'
import { gap, height, routes } from './terrain.js'
import { addScenery, resolveScenery, sceneryPlots } from './scenery.js'

addScenery(new Scene(), islands)
function survey(a, i, expanded) {
  const { resident, witness } = places[i]
  const blockers = [resident && [resident,.76], witness && [witness,.83],
    resident && i !== 4 && [{x:resident.x+.83,z:resident.z},.59],
    [{x:a.x-1.93,z:a.z+(i===4?2.4:-.44)},.94]]
  for (const sign of [-1,1]) blockers.push([{
    x:a.x+sign*a.r*(.69+.06*Math.sin(i)),z:a.z+sign*a.r*.32*(i%2?-1:1),
  },.62])
  const seen = new Set(), queue = [a]
  let far = 0, area = 0
  for (let idx=0; idx<queue.length; idx++) {
    const {x,z} = queue[idx], key = 10000*x+z
    if (seen.has(key)) continue
    seen.add(key)
    const q = {x,z,y:height(a,x,z)}
    if ((expanded ? gap(a,x,z) : distance(a,q)-a.r) > -.4) continue
    if (blockers.some(b=>b && distance(q,b[0]) < b[1])) continue
    constrainHall(q,{build:3,style:'quiet',finished:true})
    if (expanded) resolveScenery(q)
    if (Math.hypot(q.x-x,q.z-z)>.001) continue
    area+=.25
    far = Math.max(far,distance(a,q))
    queue.push({x:x+.5,z},{x:x-.5,z},{x,z:z+.5},{x,z:z-.5})
  }
  return {area,far:+far.toFixed(1)}
}
const report = islands.map((a,i) => {
  const old = survey(a,i,false), current = survey(a,i,true)
  const lengths = routes(a).map(ps => ps.slice(1).reduce((sum,v,k) => sum+Math.hypot(
    distance(v,ps[k]),height(a,v.x,v.z)-height(a,ps[k].x,ps[k].z)),0))
  return {name:names[i],old,current,ratio:+(current.area/old.area).toFixed(2),
    loop:+lengths.reduce((s,x)=>s+x).toFixed(1),sites:sceneryPlots.filter(p=>p.island===i).map(p=>p.kind)}
})
console.log(JSON.stringify(report,null,2))
