import test from 'node:test'
import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
import { Scene } from 'three'
import { scenes } from './narrative.js'
import { witnessSpot } from './witnesses.js'
import { createVillagers, villagerSpot } from './villagers.js'
import { conversation } from './story.js'
import { questTalk } from './quests.js'
import { createHero } from './character.js'
import { createCompanion } from './companion.js'
import { score } from './expression-score.js'
import { articulation, direction, perform } from './expression.js'

test('every audio cue and silent chapter has ordered directions', () => {
  const clips = JSON.parse(readFileSync('voices.json', 'utf8'))
  const texts = new Set([...Object.keys(clips), ...Object.values(scenes).map((s) => s[2])])
  for (const text of texts) {
    const [, ...beats] = score[text]
    assert.equal(beats[0][0], 0, text)
    for (let i = 1; i < beats.length; i++) assert(beats[i][0] > beats[i - 1][0] && beats[i][0] < 1, text)
  }
  assert.equal(texts.size, Object.keys(score).length)
  assert.equal(direction({ text: '아버지?' }, null, 0.1), null)
})

test('only the visible speaker articulates, including the reveal and snowfield', () => {
  const output = new Map(),
    cast = new Map()
  const names = [
    '문길',
    '지우',
    '연이',
    '센리큐',
    ...[1, 4, 5].map((i) => witnessSpot(i).name),
    ...[0, 1, 2, 4].map((i) => villagerSpot(i).name),
  ]
  for (const name of names) cast.set(name, (mood, mouth) => output.set(name, { mood, mouth }))
  const check = (entry, focus, expected) => {
    const cue = direction({ text: entry[1] }, { progress: 0.1, mouth: 0.7 }, 0.016)
    assert.ok(cue)
    perform(cast, cue, focus, 0.016)
    assert.deepEqual(
      names.filter((n) => output.get(n).mouth),
      expected ? [expected] : [],
    )
    assert(output.get(focus).mood)
  }
  for (const i of [1, 4, 5]) {
    const spot = witnessSpot(i)
    for (const entry of spot.lines)
      check(entry, spot.name, ['승려', '요괴 다인', '다이묘'].includes(entry[0]) ? spot.name : null)
  }
  for (const entry of conversation({ style: 'open', promise: 1, sharedTea: true }))
    check(entry, '센리큐', entry[0] === '사발의 굽' ? null : '센리큐')
  for (const i of [0, 1, 2, 4]) {
    const name = villagerSpot(i).name
    check(questTalk(i, { questDone: { [i]: true } }, { ground: i })[0], name, null)
  }
  perform(cast, null, null, 1)
  for (const value of output.values()) assert(!value.mouth && !value.mood)
})

test('PCM gaps, pre-roll, mute, missing clips and end hold a closed mouth', () => {
  const data = new Float32Array(1000)
  data.fill(0.18, 100, 240)
  const clip = { duration: 1, sampleRate: 1000, getChannelData: () => data }
  assert(articulation(clip, 0.2) > 0.8)
  for (const s of [-1, 0, 0.4, 1]) assert.equal(articulation(clip, s), 0)
  const line = { text: scenes.lily[2], seconds: 4 }
  assert.equal(direction(line, null, 0.2).lead, 'surprise')
  assert.equal(direction(line, null, 2).lead, 'sad')
  assert.equal(direction(line, null, 1.6).lead, 'resolve')
  assert.equal(direction(line, null, 0.1).mouth, 0)
})

test('both travellers and bowing merchant return to the exact rest geometry', () => {
  for (const actor of [createHero(), createCompanion()]) {
    const mesh = actor.teaRig.head.children[0],
      p = mesh.geometry.attributes.position
    const rest = p.array.slice()
    actor.express('sad', 0, 0.5)
    assert.notDeepEqual(p.array, rest)
    actor.root.visible = false
    actor.express('surprise', 1, 0.1)
    assert.deepEqual(p.array, rest)
    actor.root.visible = true
    actor.update(1, 0.1, 'idle')
    actor.express(null, 0, 0.1)
    assert.deepEqual(p.array, rest)
  }
  const scene = new Scene(),
    cast = new Map(),
    update = createVillagers(scene, cast)
  const spot = villagerSpot(0),
    p = scene.getObjectByName(spot.name).geometry.attributes.position
  const rest = p.array.slice()
  cast.get(spot.name)('joy', 0.75, 0.3)
  const happy = p.array.slice()
  update(1, { ...spot, ground: 0 }, {}, null)
  update(1.4, { ...spot, ground: 0 }, {}, null)
  assert.notDeepEqual(p.array, happy)
  update(10, { ...spot, ground: 1 }, {}, null)
  assert.deepEqual(p.array, happy)
  cast.get(spot.name)(null, 0, 1)
  assert.deepEqual(p.array, rest)
})
