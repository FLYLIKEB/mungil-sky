// node live-preview.cjs [port] — open the printed URL once. No files are written.
const fs = require('node:fs')
const http = require('node:http')
const { createHash } = require('node:crypto')
const esbuild = require('esbuild')
const port = Number(process.argv[2] || 4173)
const music = 'Morning_Tea_and_Iron.mp3'
const host = '127.0.0.1:' + port
const hash = value => createHash('sha256').update(value).digest('hex')
const read = name => fs.readFileSync(__dirname + '/' + name, 'utf8')
const license = fs.readFileSync(require.resolve('three').replace(/build\/three.cjs$/, 'LICENSE'), 'utf8')

// Bundled in main's scope only in this preview. Never evaluate an incoming script.
function connect(initial, root, scene, sun) {
  const { base } = initial
  let revision = initial.revision
  function render(patch) {
    root.scale.setScalar(patch.scale)
    if (scene.environment) scene.environmentIntensity = patch.light
    sun.shadow.normalBias = patch.bias
  }
  render(initial)
  const style = document.querySelector('style')
  const badge = document.createElement('div')
  badge.id = 'livePreview'
  badge.style.cssText = 'position:fixed;top:2px;left:50%;transform:translateX(-50%);z-index:99999;pointer-events:none;background:#112a32dc;color:white;font:12px system-ui;padding:3px 8px;border-radius:4px'
  document.body.append(badge)
  const show = text => {
    if (badge.textContent !== text) badge.textContent = text
  }
  async function check() {
    try {
      const response = await fetch('/live/' + revision, { cache: 'no-store', signal: AbortSignal.timeout(5000) })
      if (!response.ok) throw Error()
      const patch = await response.json()
      if (patch.error) show('빌드 오류 · ' + revision.slice(0, 6) + ' 유지 · 터미널 확인')
      else if (patch.base !== base) show('구조 변경 보류 · ' + revision.slice(0, 6) + ' 유지 · 새 탭 ' + patch.revision.slice(0, 6))
      else {
        if (revision !== patch.revision) {
          // One synchronous task between frames. Only plain values change.
          if (style.textContent !== patch.css) style.textContent = patch.css
          render(patch)
          revision = patch.revision
        }
        show('실시간 · ' + revision.slice(0, 6))
      }
    } catch {
      show('연결 대기 · 기존 화면 유지')
    } finally {
      setTimeout(check, 240)
    }
  }
  check()
}

// Poll metadata so atomic saves and editor renames are picked up too. Read source
// only after two equal samples and check it again after bundling.
function inputs() {
  const files = {}
  for (const entry of fs.readdirSync(__dirname, { withFileTypes: true })) {
    const name = entry.name
    if (!entry.isFile() || name.endsWith('.test.js')) continue
    if (!name.endsWith('.js') && name !== 'voices.json' && name !== 'shell.html' && name !== music) continue
    const stat = fs.statSync(__dirname + '/' + name, { bigint: true })
    files[name] = [String(stat.ctimeNs), String(stat.ino), String(stat.size)]
  }
  return files
}

function snapshot(names) {
  const files = Object.fromEntries(Object.keys(names).map(name => [name, name === music ? fs.readFileSync(__dirname + '/' + music, 'base64') : read(name)]))
  return { files, revision: hash(JSON.stringify(files)) }
}

function compile({ files, revision }) {
  const shell = files['shell.html']
  if (files['music.js'] && !files[music]) throw Error('Missing local soundtrack')
  const audio = files[music] ? `<script id="musicData" type="application/octet-stream">${files[music]}</script>` : ''
  const css = shell.match(/<style>([\s\S]*?)<\/style>/)[1]
  const checked = esbuild.transformSync(css, { loader: 'css', logLevel: 'silent' })
  if (checked.warnings.length) throw Error(checked.warnings[0].text)
  if (!shell.includes('<!--game-->')) throw Error('Missing game marker')
  const voices = files['voices.json']
  JSON.parse(voices)
  const patch = { revision, css, scale: 1 }
  // Match whole statements only. Anything outside these slots changes the base.
  const normalized = { ...files, 'shell.html': shell.replace(/<style>[\s\S]*?<\/style>/, '<style></style>') }
  function value(name, raw, min, max) {
    const n = Number(raw)
    if (/^0\d/.test(raw) || n < min || n > max || !Number.isFinite(n)) throw Error(name + ' out of range')
    patch[name] = n
  }
  normalized['main.js'] = files['main.js']
    .replace(/^scene\.add\(hero\.root\)(?:\nhero\.root\.scale\.setScalar\((\d+(?:\.\d+)?)\))?$/m, (_, scale) => {
      if (scale) value('scale', scale, 0.5, 2)
      return 'scene.add(hero.root)'
    })
    .replace(/^  scene\.environmentIntensity = (\d+(?:\.\d+)?)$/m, (_, light) => {
      value('light', light, 0, 3)
      return '  scene.environmentIntensity = 0.24'
    })
    .replace(/^sun\.shadow\.normalBias = (\d+(?:\.\d+)?)$/m, (_, bias) => {
      value('bias', bias, 0, 0.1)
      return 'sun.shadow.normalBias = 0.018'
    })
  if (patch.light == null || patch.bias == null) throw Error('Preview render slots changed')
  patch.base = hash(JSON.stringify(normalized))
  // Equal bases have exactly the same program. Reuse its verified bundle.
  const code = current?.patch.base === patch.base ? current.code : bundle(normalized['main.js'])
  const initial = JSON.stringify({ base: patch.base, revision, scale: patch.scale, light: patch.light, bias: patch.bias })
  const html = shell.replace('<!--game-->', () =>
    `<!--${license}-->${audio}<script type="application/json" id="voices">${voices.replaceAll('<', '\\u003c')}</script><script type="application/json" id="liveInitial">${initial}</script><script>${code}</script>`)
  return { html, patch, code }
}

function bundle(main) {
  const result = esbuild.buildSync({
    stdin: { contents: main + '\n;(' + connect + ')(JSON.parse(document.getElementById("liveInitial").textContent),hero.root,scene,sun)',
      resolveDir: __dirname, sourcefile: 'main.js' },
    bundle: true, write: false, minify: true, legalComments: 'inline', logLevel: 'silent',
  })
  if (result.warnings.length) throw Error(result.warnings[0].text)
  return result.outputFiles[0].text.replaceAll('</script', '<\\/script')
}

let current, pending, attempted, error = false
function scan() {
  try {
    const files = inputs()
    const stamp = JSON.stringify(files)
    if (pending !== stamp) {
      pending = stamp
      return
    }
    if (attempted === stamp) return
    const next = snapshot(files)
    attempted = stamp
    const candidate = compile(next)
    if (JSON.stringify(inputs()) !== stamp || snapshot(files).revision !== next.revision) {
      attempted = null
      return
    }
    current = candidate
    console.log('Ready', next.revision)
    error = false
  } catch (e) {
    if (!error) console.error(e.message)
    if (e.code) attempted = null
    error = true
  }
}
scan()
setInterval(scan, 160)
const transfer = read('live-transfer.html')
const server = http.createServer((req, res) => {
  res.setHeader('Cache-Control', 'no-store')
  res.setHeader('Cross-Origin-Resource-Policy', 'same-origin')
  res.setHeader('Content-Security-Policy', "default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; img-src data: blob:; media-src data: blob:; connect-src 'self'; frame-ancestors 'none'; base-uri 'none'; form-action 'none'")
  if (req.method !== 'GET' || req.headers.host !== host ||
      (req.headers.origin && req.headers.origin !== 'http://' + host) ||
      !['none', 'same-origin', undefined].includes(req.headers['sec-fetch-site'])) return res.writeHead(403).end()
  if (req.url === '/transfer') {
    res.setHeader('Content-Security-Policy', "default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; img-src data:; frame-ancestors 'none'; base-uri 'none'; form-action 'none'")
    return res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' }).end(transfer)
  }
  if (req.url === '/' && current) return res.writeHead(200, { 'Content-Type': 'text/html; charset=utf-8' }).end(current.html)
  if (/^\/live\/[a-f0-9]{64}$/.test(req.url) && current) {
    const { base, revision } = current.patch
    const data = error ? { error } : req.url.endsWith(revision) ? { base, revision } : current.patch
    return res.writeHead(200, { 'Content-Type': 'application/json' }).end(JSON.stringify(data))
  }
  res.writeHead(current ? 404 : 503).end('Preview unavailable')
})
setTimeout(() => {
  scan()
  server.listen(port, '127.0.0.1', () => console.log('http://' + host + '/'))
}, 180)
