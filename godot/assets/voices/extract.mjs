// voices.mjs output → Godot files. Unpacks the original voices.json (text → base64 AAC)
// into assets/voices/<clip hash>.mp3 + index.json, and the looped music into assets/audio/.
// Run again after the original remakes voices.json (node voices.mjs): unchanged clips are
// kept, new ones converted, clips no line uses are deleted.
//   node assets/voices/extract.mjs [original repo]   (default /Users/jwp/Developer/mungil-sky; needs ffmpeg)
// index.json: { "<full line text>": { "file": "<hash>.mp3", "seconds": s, "mouth": base64 bytes } }
// mouth = expression.js articulation(clip, k / 60) * 255 for frame k, so Godot needs no PCM.
import { execFileSync } from 'node:child_process'
import { readFileSync, writeFileSync, existsSync, readdirSync, rmSync, mkdtempSync } from 'node:fs'
import { createHash } from 'node:crypto'
import { tmpdir } from 'node:os'
import { join, dirname } from 'node:path'
import { fileURLToPath } from 'node:url'

const here = dirname(fileURLToPath(import.meta.url))
const web = process.argv[2] || '/Users/jwp/Developer/mungil-sky'
const clips = JSON.parse(readFileSync(join(web, 'voices.json'), 'utf8'))
const indexPath = join(here, 'index.json')
const old = existsSync(indexPath) ? JSON.parse(readFileSync(indexPath, 'utf8')) : {}
const oldByFile = Object.fromEntries(Object.values(old).map((e) => [e.file, e]))
const tmp = mkdtempSync(join(tmpdir(), 'mg-voices-'))
const ff = (...args) => execFileSync('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-y', ...args], { maxBuffer: 1 << 28 })
const FPS = 60

// expression.js articulation(), same window and stride.
function articulation(pcm, rate, seconds) {
  const duration = pcm.length / rate
  if (seconds < 0 || seconds >= duration) return 0
  const start = Math.max(0, Math.floor((seconds - 0.022) * rate))
  const end = Math.min(pcm.length, Math.ceil((seconds + 0.01) * rate))
  let energy = 0
  for (let i = start; i < end; i += 4) energy += pcm[i] * pcm[i]
  const rms = Math.sqrt((energy * 4) / Math.max(1, end - start))
  return Math.min(1, Math.sqrt(Math.max(0, rms - 0.009)) * 2.6)
}

const index = {}
let made = 0
try {
  for (const [text, b64] of Object.entries(clips)) {
    const file = createHash('sha256').update(b64).digest('hex').slice(0, 16) + '.mp3'
    if (existsSync(join(here, file)) && oldByFile[file]) {
      index[text] = oldByFile[file]
      continue
    }
    const src = join(tmp, 'clip.m4a')
    writeFileSync(src, Buffer.from(b64, 'base64'))
    const rate = 24000
    const raw = ff('-i', src, '-ac', '1', '-ar', String(rate), '-f', 'f32le', '-')
    const pcm = new Float32Array(raw.buffer, raw.byteOffset, raw.length / 4)
    const seconds = pcm.length / rate
    const mouth = Buffer.alloc(Math.ceil(seconds * FPS))
    for (let k = 0; k < mouth.length; k++) mouth[k] = Math.round(articulation(pcm, rate, k / FPS) * 255)
    ff('-i', src, '-ac', '1', '-c:a', 'libmp3lame', '-b:a', '40k', join(here, file))
    index[text] = { file, seconds: Math.round(seconds * 1000) / 1000, mouth: mouth.toString('base64') }
    made++
  }
  // Drop clips no current line uses (and their Godot import files).
  const keep = new Set(Object.values(index).map((e) => e.file))
  let dropped = 0
  for (const f of readdirSync(here)) {
    const base = f.replace(/\.import$/, '')
    if (base.endsWith('.mp3') && !keep.has(base)) rmSync(join(here, f)), (dropped += f === base)
  }
  writeFileSync(indexPath, JSON.stringify(index, null, 1) + '\n')
  console.log('voice clips', Object.keys(index).length, 'new', made, 'dropped', dropped)

  // music.js: crossfade the first 0.18 s into the decay at 57.7 s, loop [fade, seam + fade).
  const music = join(here, '..', 'audio', 'morning_tea_and_iron.wav')
  const mp3 = join(web, 'Morning_Tea_and_Iron.mp3')
  const stamp = createHash('sha256').update(readFileSync(mp3)).digest('hex').slice(0, 16)
  const stampPath = music + '.src'
  if (!existsSync(music) || !existsSync(stampPath) || readFileSync(stampPath, 'utf8') !== stamp) {
    const sr = 44100
    const raw = ff('-i', mp3, '-ac', '2', '-ar', String(sr), '-f', 'f32le', '-')
    const pcm = new Float32Array(raw.buffer.slice(raw.byteOffset, raw.byteOffset + raw.length))
    const seam = Math.round(57.7 * sr), fade = Math.round(0.18 * sr)
    for (let c = 0; c < 2; c++)
      for (let i = 0; i < fade; i++) {
        const t = i / (fade - 1)
        pcm[(seam + i) * 2 + c] = pcm[(seam + i) * 2 + c] * (1 - t) + pcm[i * 2 + c] * t
      }
    const cut = Buffer.from(pcm.buffer, 0, (seam + fade) * 2 * 4)
    const f32 = join(tmp, 'music.f32')
    writeFileSync(f32, cut)
    ff('-f', 'f32le', '-ar', String(sr), '-ac', '2', '-i', f32, '-c:a', 'pcm_s16le', music)
    writeFileSync(stampPath, stamp)
    console.log('music', ((seam + fade) / sr).toFixed(3), 's, loop from', fade, 'to', seam + fade, 'frames')
  }
} finally {
  rmSync(tmp, { recursive: true })
}
