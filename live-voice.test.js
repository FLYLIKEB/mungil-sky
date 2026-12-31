import test from 'node:test'
import assert from 'node:assert/strict'
import { createLiveVoice, spoken } from './live-voice.js'

function fakeSynth() {
  const said = []
  return {
    said, cancels: 0,
    getVoices: () => [{ name: 'Yuna', lang: 'ko-KR' }, { name: 'Reed (한국어(한국))', lang: 'ko-KR' }],
    speak(u) { said.push(u) },
    cancel() { this.cancels++ },
  }
}
class Utterance { constructor(text) { this.text = text } }

test('live voice reads the current text, picks the speaker voice and stops on skip', () => {
  const synth = fakeSynth(), live = createLiveVoice(synth, Utterance)
  let ended = 0
  assert.ok(live.speak('새로 고친 대사… 利休의 「찻잔」', '문길', 0.9, () => ended++))
  const u = synth.said.at(-1)
  assert.equal(u.text, '새로 고친 대사, 리큐의 찻잔')
  assert.equal(u.voice.name, 'Reed (한국어(한국))')
  assert.equal(u.lang, 'ko-KR')
  assert.ok(live.speaking)
  live.stop()
  assert.equal(synth.cancels, 1)
  assert.ok(!live.speaking)
  u.onend?.()
  assert.equal(ended, 0, 'a skipped line must not report finishing')
  live.speak('다음 줄', '연이', 0.9, () => ended++)
  synth.said.at(-1).onend()
  assert.equal(ended, 1)
  assert.equal(synth.said.at(-1).voice.name, 'Yuna')
})

test('no Korean voice skips quietly', () => {
  const synth = { ...fakeSynth(), getVoices: () => [{ name: 'Samantha', lang: 'en-US' }] }
  assert.equal(createLiveVoice(synth, Utterance).speak('안녕', '문길', 1, () => {}), false)
  assert.equal(createLiveVoice(undefined, undefined).speak('안녕', '문길', 1, () => {}), false)
})

test('symbols are cleaned before reading', () => {
  assert.equal(spoken('찻잎 1/2 · 물+1...'), '찻잎 두 묶음 중 한 개 물플러스 1,')
})
