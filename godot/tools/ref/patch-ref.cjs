// node patch-ref.cjs <in.html> <out.html>
// Copy of the baseline with a read/write hook (window.__mg) for capture tools.
// The original file is never modified. Names are found per build by regex.
const fs = require('fs')
const [src, dst] = process.argv.slice(2)
let h = fs.readFileSync(src, 'utf8')
const need = (re, what) => { const m = h.match(re); if (!m) throw new Error('anchor not found: ' + what); return m }
const r = need(/,([\w$]+)=new [\w$]+\(\{canvas:[\w$]+,antialias:!0\}\),([\w$]+)=new [\w$]+,([\w$]+)=new [\w$]+\(48,1,\.035,950\);\2\.fog=new [\w$]+\(13166831,35,220\);/, 'renderer/scene/camera')
const [renderer, scene, camera] = [r[1], r[2], r[3]]
const hr = need(/([\w$]+)=12,[\w$]+=\[6\.7,12,18\.28,20\.1\];function ([\w$]+)\(/, 'hour')
const pl = need(/var ([\w$]+)=\{cinematic:!0\}/, 'player')
const vw = need(/[\w$]+=5\.3,[\w$]+=0,[\w$]+=Math\.PI,([\w$]+)="intro",([\w$]+)=0,([\w$]+)=\.28/, 'view')
const zm = need(/([\w$]+)=1[;,](?:(?:let|var) )?[\w$]+=0,[\w$]+=0,[\w$]+=5\.3/, 'zoom')
const hook = `window.__mg={scene:${scene},camera:${camera},renderer:${renderer},` +
  `get p(){return ${pl[1]}},get mode(){return ${vw[1]}},get hour(){return ${hr[1]}},setHour(h){${hr[2]}(h)},` +
  `get view(){return{yaw:${vw[2]},pitch:${vw[3]},zoom:${zm[1]}}},setView(a,b,c){${vw[2]}=a;${vw[3]}=b;${zm[1]}=c},screen:null};` +
  // Remember this frame's on-screen renders: [0] is the world (the prologue uses
  // its own scene and camera), then atmosphere.js 'air' and 'finish' passes.
  `{const r0=${renderer}.render.bind(${renderer});let t0=-1,ps=[];${renderer}.render=(s,c)=>{if(!${renderer}.getRenderTarget()){const t=performance.now();if(t!==t0){t0=t;ps=[];window.__mg.passes=ps}ps.push({scene:s,camera:c});window.__mg.screen=ps[0]}return r0(s,c)}}`
h = h.replace(r[0], r[0] + hook)
// character.js createHero(): keep every hero (문길 and companions) so tools can
// sample its own update() for pose clips.
const hero = need(/return(\{root:[\w$]+,update:[\w$]+,express:[\w$]+,setOutfit:[\w$]+,affection:[\w$]+,teaRig:\{[^}]*\}\})/, 'createHero return')
h = h.replace(hero[0], `return((o)=>((window.__mgHeroes=window.__mgHeroes||[]).push(o),o))(${hero[1]})`)
// scenery.js resolveScenery(): its oriented boxes (window.__mgSolids).
const solids = need(/function ([\w$]+)\(([\w$]+)\)\{for\((let|const) ([\w$]+) of ([\w$]+)\)\{if\(\4\.raised&&\2\.y==null/, 'resolveScenery')
h = h.replace(solids[0], solids[0].replace(`of ${solids[5]})`, `of (window.__mgSolids=${solids[5]}))`))
// enemy-skins.js createAnimal(parent) (window.__mgAnimal): bake.cjs dresses one
// hidden template per species, since a camp only builds the animal it has met.
const animal = need(/function ([\w$]+)\(([\w$]+)\)\{let [^;]*;[\w$]+\.transparent=!0;let [\w$]+=!1;function [\w$]+\([\w$]+\)\{[\w$]+=!1,[\w$]+&&\2\.remove\(/, 'createAnimal')
h = h.replace(animal[0], `window.__mgAnimal=${animal[1]};` + animal[0])
fs.writeFileSync(dst, h)
console.log(JSON.stringify({ renderer, scene, camera, hour: hr[1], setHour: hr[2], player: pl[1], mode: vw[1], yaw: vw[2], pitch: vw[3], zoom: zm[1] }))
