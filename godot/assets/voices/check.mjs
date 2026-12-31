// Reference values from the original for check.gd (list comparison, spoken(), cast, ZzFX, cue table).
//   node assets/voices/check.mjs [original repo] > /tmp/mg-sound-ref.json
import { execFileSync } from 'node:child_process'
import { readFileSync } from 'node:fs'
import { join } from 'node:path'
const web = process.argv[2] || '/Users/jwp/Developer/mungil-sky'
const { spoken, settings } = await import(join(web, 'live-voice.js'))
const { zzfxSamples } = await import(join(web, 'zzfx-voice.js'))
const clips = JSON.parse(readFileSync(join(web, 'voices.json'), 'utf8'))
// Every line the game speaks, as voices.mjs collects them (read only).
const list = JSON.parse(execFileSync('node', ['voices.mjs', '--list'], { cwd: web, maxBuffer: 1 << 26 }))
const lines = list.map(({ text, name }) => ({ text, speaker: name }))
// Lines edited after recording must fall back to live reading.
for (const l of list.slice(0, 5)) lines.push({ text: l.text + ' ', speaker: l.name }, { text: l.text.replace(/.$/, ''), speaker: l.name })
for (const t of ['새로 고친 대사… 利休의 「찻잔」', '0/2 묶음, 1/2 묶음 0/2', '차+물 +1', '「…」 (*_#) ~ <b>', '..  　', 'A·B・C “인용” \'따옴\''])
  lines.push({ text: t, speaker: '설원 다실의 손님' })
for (const s of ['요괴 다인', '사발의 굽', '모르는 사람', '']) lines.push({ text: '안녕', speaker: s })
const out = lines.map((l) => ({ ...l, clip: !!clips[l.text], spoken: spoken(l.text), settings: settings(l.speaker) }))
Math.random = () => 0.5
const zz = {
  grass: [1, 0.45, 70, 0.004, 0, 0.075, 4, 1, 0, 0, 0, 0, 0, 2, 0, 0, 0, 1, 0, 0, 1500],
  wood: [1, 0.2, 190, 0.002, 0, 0.05, 1, 1, 0, 0, 0, 0, 0, 0.4],
  pick: [1, 0.04, 1046, 0.005, 0.02, 0.2, 0, 1, 0, 0, 523, 0.06],
  pair: [1, 0, 523, 0.03, 0.1, 0.55, 0, 1, 0, 0, 262, 0.14],
  select: [1, 0.05, 540, 0.002, 0, 0.055],
}
const src = readFileSync(join(web, 'sound.js'), 'utf8')
const zzSrc = src.match(/const zz = [^{]*\{([\s\S]*?)\n  \}/)[1]
const samples = Object.fromEntries(Object.entries(zz).map(([k, a]) => {
  if (!zzSrc.includes(`${k}: [${a.join(', ')}]`)) throw Error('zz patch differs from sound.js: ' + k)
  return [k, Array.from(zzfxSamples(44100, ...a))]
}))
const cues = [...src.matchAll(/case '(\w+)':/g)].map((m) => m[1])
console.log(JSON.stringify({ lines: out, zzfx: samples, cues }))
