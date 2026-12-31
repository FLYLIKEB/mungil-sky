const {chromium} = require('playwright')
const {buildSync} = require('esbuild')
const {mkdirSync} = require('node:fs')
const assert = require('node:assert/strict')

async function verify() {
  mkdirSync('v2-captures',{recursive:true})
  const js = buildSync({stdin:{
    contents:`
      import * as T from 'three'
      import {createDomestic} from './domestic.js'
      const renderer = new T.WebGLRenderer({antialias:true,preserveDrawingBuffer:true})
      document.body.style.margin='0'
      document.body.appendChild(renderer.domElement)
      renderer.setSize(1440,850)
      renderer.setScissorTest(true)
      const camera = new T.OrthographicCamera(-.58,.58,.514,-.514,.01,20)
      camera.position.set(0,.62,3.7)
      camera.lookAt(0,.38,0)
      const animals = [false,true].map(dog=>{
        const scene = new T.Scene()
        scene.background=new T.Color(0xc5e5e6)
        const sun=new T.DirectionalLight(0xfff4df,2.2)
        sun.position.set(-4,6,4)
        scene.add(sun,new T.HemisphereLight(0xfff8ec,0xe1d4c5,1.72))
        const ground=new T.Mesh(new T.PlaneGeometry(12,10),new T.MeshLambertMaterial({color:0x9bb46b}))
        ground.rotation.x=-Math.PI/2
        scene.add(ground)
        const animal=createDomestic(dog)
        scene.add(animal.root)
        return {scene,animal}
      })
      window.paint = (kind,t) => {
        const checks=[]
        for(const [i,{scene,animal}] of animals.entries()) {
          animal.animate(t,kind==='walk'?1:0,kind,kind?1:0)
          for (const [k,angle] of [-.28,-Math.PI/2,Math.PI].entries()){
            animal.root.rotation.y=angle
            animal.root.position.x=k===1?(i?.07:-.1):0
            renderer.setViewport(k*480,(1-i)*425,480,425)
            renderer.setScissor(k*480,(1-i)*425,480,425)
            renderer.render(scene,camera)
            const box = new T.Box3().setFromObject(animal.root,true)
            checks.push([box.min.y,box.max.y,box.min.x,box.max.x])
          }
        }
        return checks
      }
    `,resolveDir:process.cwd()},write:false,bundle:true,minify:true}).outputFiles[0].text
  const browser=await chromium.launch({channel:'chrome',headless:true,args:['--enable-unsafe-swiftshader','--disable-background-networking']})
  try {
    const page=await browser.newPage({offline:true,viewport:{width:1440,height:850}})
    const errors=[]
    page.on('pageerror',e=>errors.push(e.message))
    page.on('request',r=>errors.push(r.url()))
    await page.addScriptTag({content:js})
    for(const [kind,time] of [['',0],['walk',.1],['greet',.2],['stroke',.3],['play',.33]]) {
      const bounds=await page.evaluate(([k,t])=>window.paint(k,t),[kind,time])
      console.log(kind||'stand',bounds.map(arr=>arr.map(n=>n.toFixed(3)).join(' ')))
      assert.ok(bounds.flat().every(Number.isFinite))
      if(!kind) assert.ok(bounds.every(([y,h])=>Math.abs(y)<.005 && h>.59 && h<.85))
      await page.screenshot({path:'v2-captures/domestic-'+(kind||'views')+'.png'})
    }
    assert.deepEqual(errors,[])
  } finally {await browser.close()}
}
verify().catch(e=>{console.error(e);process.exitCode=1})
