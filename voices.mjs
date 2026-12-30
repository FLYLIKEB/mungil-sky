// Regenerate only on a Mac with the Korean system voices already installed.
import { execFileSync } from 'node:child_process'
import { readFileSync, writeFileSync, mkdtempSync, rmSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { conversation } from './story.js'
import { scenes } from './narrative.js'
import { questTalk } from './quests.js'
import { witnessSpot } from './witnesses.js'

const dir = mkdtempSync(join(tmpdir(), 'mungil-voices-'))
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
const check = process.argv.includes('--check')
const clips = check || process.argv.includes('--missing') ? JSON.parse(readFileSync('voices.json', 'utf8')) : {}
try {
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
  for (const [text, name] of lines) {
    if (clips[text]) continue
    if (check) throw Error(name + " 음성 누락 " + text)
    const female = /^(연이|사발의 굽|무차우|설원 다실|찻길 수첩)/.test(name)
    const spoken = text.replace('利休', '리큐')
      .replace('0/2', '두 묶음 중 영 개').replace('1/2', '두 묶음 중 한 개')
      .replaceAll(' · ', ', ').replaceAll('+', '플러스 ')
    const aiff = join(dir, 'voice.aiff'),
      aac = join(dir, 'voice.m4a')
    execFileSync('say', [
      '-v',
      female ? 'Yuna' : 'Grandpa (한국어(한국))',
      '-r',
      female ? '178' : '167',
      '-o',
      aiff,
      spoken,
    ])
    execFileSync('afconvert', ['-f', 'm4af', '-d', 'aac', '-b', '48000', aiff, aac])
    clips[text] = readFileSync(aac).toString('base64')
    rmSync(aac)
    console.log(name, text)
  }
  if (!check) writeFileSync('voices.json', JSON.stringify(clips, null, 2) + '\n')
  console.log('dialogue clips', Object.keys(clips).length)
} finally {
  rmSync(dir, { recursive: true })
}
