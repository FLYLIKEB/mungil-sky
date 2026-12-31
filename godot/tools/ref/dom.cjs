// node tools/ref/dom.cjs <outdir>: the original's live DOM at title, prologue and
// play (390x844 touch), for ui/web_layer.gd. Writes styles.css (every <style> in
// document order), <state>.html (body without canvas/script) and <state>.class
// (the <html> classes), plus the save at each point.
const fs = require('fs')
const { open, reach } = require('./lib.cjs')
const out = process.argv[2] || '/tmp/mungil-dom'
fs.mkdirSync(out, { recursive: true })
const grab = (page) => page.evaluate(() => {
  const body = document.body.cloneNode(true)
  for (const el of body.querySelectorAll('canvas,script')) el.remove()
  return {
    styles: [...document.querySelectorAll('style')].map((s) => s.textContent).join('\n'),
    body: body.innerHTML,
    cls: document.documentElement.className,
    save: localStorage.getItem('mungil.tea.v2'),
  }
})
;(async () => {
  const s = await open({ width: 390, height: 844, touch: true })
  const put = (name, d) => {
    fs.writeFileSync(`${out}/${name}.html`, d.body)
    fs.writeFileSync(`${out}/${name}.class`, d.cls)
    fs.writeFileSync(`${out}/${name}.save.json`, String(d.save))
  }
  await s.step(1500)
  put('title', await grab(s.page))
  await reach(s, 'prologue')
  put('prologue', await grab(s.page))
  await s.page.locator('#ruins header button').nth(1).click()
  for (let i = 0; i < 600 && (await s.page.evaluate(() => __mg.mode)) !== 'play'; i++) await s.step(50)
  await s.step(2500)
  const d = await grab(s.page)
  put('play', d)
  fs.writeFileSync(`${out}/styles.css`, d.styles)
  console.log('ok', out)
  process.exit(0)
})()
