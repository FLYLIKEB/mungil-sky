// AI dialogue voices. Collects every spoken line, makes clips only for lines whose
// text or voice changed (voice-cache/, keyed by content) and writes voices.json.
//   node voices.mjs           make missing clips with voice-tts.py, then write voices.json
//   node voices.mjs --check   fail if a spoken line has no clip
//   node voices.mjs --list    print every spoken line with its speaker and voice
// Voices per speaker: voice-cast.json. Needs the Python env with mlx-audio (MUNGIL_TTS_PYTHON).
import { execFileSync } from 'node:child_process'
import { readFileSync, writeFileSync, existsSync, mkdtempSync, rmSync, readdirSync } from 'node:fs'
import { createHash } from 'node:crypto'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { conversation } from './story.js'
import { scenes } from './narrative.js'
import { questTalk } from './quests.js'
import { witnessSpot } from './witnesses.js'
import { prologueLines } from './prologue.js'
import { spoken } from './live-voice.js'

const lines = new Map()
function add(entries) {
  for (const [name, text] of entries) lines.set(text, name)
}
for (const [, name, text] of Object.values(scenes)) add([[name, text]])
for (const i of [1, 4, 5]) add(witnessSpot(i).lines)
for (const i of [0, 1, 2, 4]) {
  const j = { leaves: 0, water: 0, armor: 0, questTea: {} }
  const visit = () => add(questTalk(i, j, { ground: i }))
  visit()
  j.leaves = 1
  j.spring = j.questTea.firstGreen = true
  visit()
  if (!i) add(questTalk(i, { leaves: 2 }, { ground: i }))
  j.leaves = 2
  j.questTea[i] = true
  visit()
  visit()
}
add(prologueLines)
for (const state of [
  { style:'open',truce:'drawn' },
  { style:'open',truce:'waiting' },
  { style:'open',truce:'peace',introduced:true },
  { style: 'quiet' },
  { style: 'open', cups: 1 },
  { style: 'open', promise: 1 },
  { style: 'open', promise: 1, sharedTea: true },
  { style: 'open', introduced: true },
]) {
  add(conversation(state))
}
const check = process.argv.includes('--check')
if (check) {
  const clips = JSON.parse(readFileSync('voices.json', 'utf8'))
  for (const [text, name] of lines) if (!clips[text]) throw Error(name + ' 음성 누락 ' + text)
  console.log('dialogue clips', lines.size)
  process.exit(0)
}
const cast = JSON.parse(readFileSync('voice-cast.json', 'utf8'))
const python = process.env.MUNGIL_TTS_PYTHON || '/Users/jwp/orca/workspaces/mungil-sky/voice-samples/.venv-tts/bin/python'
const env = { ...process.env, HF_HUB_DISABLE_TELEMETRY: '1', HF_HOME: process.env.MUNGIL_TTS_HOME || '/Users/jwp/orca/workspaces/mungil-sky/voice-samples/.hf' }
const voiceOf = (name) => cast.speakers[name] || (() => { throw Error('voice-cast.json speakers에 없는 화자: ' + name) })()
if (process.argv.includes('--list')) {
  console.log(JSON.stringify([...lines].map(([text, name]) => ({ text, name, voice: voiceOf(name), spoken: spoken(text) })), null, 1))
  process.exit(0)
}
const used = [...new Set([...lines.values()].map(voiceOf))]
execFileSync(python, ['voice-tts.py', '--refs', used.join(',')], { stdio: 'inherit', env })
const refHash = Object.fromEntries(used.map((v) => [v, createHash('sha256').update(readFileSync(join('voice-refs', v + '.wav'))).digest('hex')]))
const jobs = [...lines].map(([text, name]) => {
  const voice = voiceOf(name), words = spoken(text)
  const key = createHash('sha256').update(JSON.stringify([cast.models.clone, cast.bitrate, voice, refHash[voice], cast.voices[voice].ref_text, words])).digest('hex').slice(0, 20)
  return { text, key, voice, spoken: words }
})
const todo = jobs.filter((j) => !existsSync(join('voice-cache', j.key + '.m4a')))
if (todo.length) {
  const dir = mkdtempSync(join(tmpdir(), 'mungil-voices-'))
  try {
    writeFileSync(join(dir, 'jobs.json'), JSON.stringify(todo))
    execFileSync(python, ['voice-tts.py', join(dir, 'jobs.json')], { stdio: 'inherit', env })
    const report = JSON.parse(readFileSync(join(dir, 'jobs.json.report.json'), 'utf8'))
    for (const r of report) if (r.problems.length) console.log('확인 필요', r.voice, r.problems.join(','), r.spoken, '→', r.heard)
  } finally {
    rmSync(dir, { recursive: true })
  }
}
// Drop clips no current line uses, so voice-cache/ holds only what the game ships.
const keep = new Set(jobs.map((j) => j.key + '.m4a'))
for (const f of readdirSync('voice-cache')) if (f.endsWith('.m4a') && !keep.has(f)) rmSync(join('voice-cache', f))
const clips = Object.fromEntries(jobs.map((j) => [j.text, readFileSync(join('voice-cache', j.key + '.m4a')).toString('base64')]))
writeFileSync('voices.json', JSON.stringify(clips, null, 2) + '\n')
console.log('dialogue clips', jobs.length, 'new', todo.length)
