// Live ko-KR reading with the device voice for lines that have no recorded clip.
// One row per speaker: pitch and rate are SpeechSynthesis values (1 = default),
// voice lists preferred macOS/iOS Korean voice names, first one installed wins.
const MALE = ['Grandpa', 'Reed', 'Eddy', 'Rocko'],
  FEMALE = ['Yuna', 'Sandy', 'Shelley', 'Flo']
export const cast = {
  문길: { pitch: 0.85, rate: 0.95, voice: ['Reed', 'Eddy', ...MALE] },
  연이: { pitch: 1.05, rate: 1.0, voice: FEMALE },
  센리큐: { pitch: 0.7, rate: 0.82, voice: MALE },
  무차우: { pitch: 0.9, rate: 0.88, voice: ['Grandma', ...FEMALE] },
  '평상의 노인': { pitch: 0.75, rate: 0.85, voice: MALE },
  '요괴 다인': { pitch: 0.6, rate: 0.9, voice: ['Rocko', ...MALE] },
  다이묘: { pitch: 0.7, rate: 0.92, voice: ['Eddy', ...MALE] },
  승려: { pitch: 0.8, rate: 0.84, voice: MALE },
  '떠돌이 차 상인': { pitch: 1.0, rate: 1.05, voice: ['Eddy', ...MALE] },
}
const female = /^(연이|사발의 굽|무차우|설원 다실|찻길 수첩)/
export function settings(speaker = '') {
  return cast[speaker] || (female.test(speaker) ? { pitch: 1, rate: 1, voice: FEMALE } : { pitch: 0.85, rate: 0.95, voice: MALE })
}

// Same readings voices.mjs used for the recordings, plus symbols a voice would spell out.
export function spoken(text) {
  return text
    .replaceAll('利休', '리큐')
    .replace('0/2', '두 묶음 중 영 개')
    .replace('1/2', '두 묶음 중 한 개')
    .replaceAll('+', '플러스 ')
    .replace(/[…]+|\.{2,}/g, ', ')
    .replace(/[·・「」『』“”"'()[\]{}<>~*_#]/g, ' ')
    .replace(/[㐀-鿿]/g, '')
    .replace(/\s+/g, ' ')
    .trim()
}

export function createLiveVoice(synth = globalThis.speechSynthesis, Utterance = globalThis.SpeechSynthesisUtterance) {
  let current = null,
    startedAt = 0,
    estimate = 1,
    korean = [],
    unlocked = false
  const load = () => (korean = synth.getVoices().filter((v) => /^ko/i.test(v.lang)))
  if (synth) {
    load()
    synth.addEventListener?.('voiceschanged', load)
  }
  function stop() {
    if (!current) return
    current.onend = current.onerror = null
    current = null
    synth.cancel()
  }
  return {
    get available() {
      // An empty list means the browser has not reported voices yet; try anyway.
      return !!synth && !!Utterance && (korean.length > 0 || !synth.getVoices().length)
    },
    // iOS only speaks after an utterance started inside a user gesture, so
    // every gesture tries a silent one until the device confirms it ran.
    unlock() {
      if (!synth || !Utterance || unlocked || current) return
      const u = new Utterance('.')
      u.volume = 0
      u.onstart = u.onend = () => (unlocked = true)
      synth.speak(u)
    },
    speak(text, speaker, volume, done) {
      stop()
      const words = spoken(text)
      if (!words || !this.available) return false
      const { pitch, rate, voice } = settings(speaker)
      const u = new Utterance(words)
      u.lang = 'ko-KR'
      u.voice = voice.map((name) => korean.find((v) => v.name.startsWith(name))).find(Boolean) || korean[0] || null
      u.pitch = pitch
      u.rate = rate
      u.volume = volume
      u.onend = u.onerror = () => {
        if (current !== u) return
        current = null
        done()
      }
      current = u
      startedAt = performance.now()
      estimate = Math.max(1, words.length * 0.17) / rate
      synth.speak(u)
      return true
    },
    stop,
    // Seconds the line should take; the device gives no position, only end.
    get estimate() {
      return estimate
    },
    get progress() {
      return current ? Math.min(0.98, (performance.now() - startedAt) / 1000 / estimate) : 0
    },
    get speaking() {
      return !!current
    },
  }
}
