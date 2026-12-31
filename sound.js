import { articulation } from './expression.js'
import { distance } from './flight.js'
import { places, canParry } from './journey.js'

import { createMusic } from './music.js'
import { createLiveVoice } from './live-voice.js'
import { zzfxSamples } from './zzfx-voice.js'

// The first user gesture creates the audio graph.
export function createSound() {
  const music = createMusic()
  let ctx, mix, volume, analyser, samples, noise, echo
  let enabled = true,
    previous,
    stride = 0,
    nextBird = 0,
    nextSpark = 0,
    nextDrop = 0,
    nextBell = 0
  const lines = JSON.parse(document.getElementById('voices').textContent)
  const live = createLiveVoice()
  let voice, reading, startedAt,
    decoding = false,
    serial = 0,
    audioTime = 0,
    finishBy = 0
  function silence() {
    if (voice && reading) reading.offset += Math.max(0, ctx.currentTime - startedAt)
    reading = null
    music.dialogue(false)
    serial++
    decoding = false
    finishBy = 0
    live.stop()
    if (voice) {
      voice.onended = null
      voice.disconnect()
      voice.stop(0)
      voice = null
    }
  }
  // Each visible subtitle owns its playback position, even across a menu or tab switch.
  async function speak(line) {
    if (reading === line || line.done) return
    const text = line.text
    silence()
    if (!enabled || document.hidden) return
    if (!ctx || !lines[text]) {
      // No recording, or the text changed since it was recorded: read it live.
      const finish = () => {
        if (reading !== line) return
        line.done = line.finished = true
        reading = null
        music.dialogue(false)
      }
      if (ctx && live.speak(text, line.speaker, 0.9, finish)) {
        reading = line
        music.dialogue(true)
        finishBy = performance.now() + live.estimate * 1000 + 5000
        return
      }
      line.done = true
      return
    }
    reading = line
    decoding = true
    // A missing decoder or a suspended device must not block a tour.
    finishBy = performance.now() + 3000
    const token = serial
    try {
      const data = Uint8Array.from(atob(lines[text]), (c) => c.charCodeAt(0))
      const clip = await ctx.decodeAudioData(data.buffer)
      if (token !== serial || !enabled || document.hidden) return
      if (line.offset >= clip.duration) {
        line.done = true
        silence()
        return
      }
      const source = ctx.createBufferSource()
      source.buffer = clip
      source.connect(mix)
      source.onended = () => {
        source.disconnect()
        if (voice === source) {
          line.done = line.finished = true
          voice = reading = null
          music.dialogue(false)
        }
      }
      startedAt = ctx.currentTime + 0.07
      source.start(startedAt, line.offset)
      music.dialogue(true)
      voice = source
      audioTime = ctx.currentTime
      finishBy = performance.now() + 4000
    } catch {
      if (token === serial) {
        line.done = true
        silence()
      }
    } finally {
      if (token === serial) decoding = false
    }
  }
  let breeze, leaf, brook, fire, steam, lift
  const rand = (lo, hi) => lo + Math.random() * (hi - lo)
  const quiet = 0.00001

  function noiseBand(hz, resonance, loop = false) {
    const src = ctx.createBufferSource()
    src.buffer = noise
    src.loop = loop
    const filter = ctx.createBiquadFilter(),
      amp = ctx.createGain()
    filter.type = 'bandpass'
    filter.frequency.value = hz
    filter.Q.value = resonance
    amp.gain.value = 0
    src.connect(filter).connect(amp).connect(mix)
    if (loop) src.start(0, rand(0, 2))
    return { src, filter, amp }
  }

  function unlock() {
    live.unlock()
    if (!ctx) {
      if (!window.AudioContext) return
      ctx = new AudioContext()
      mix = ctx.createGain()
      volume = ctx.createGain()
      volume.gain.value = enabled ? 0.72 : 0
      analyser = ctx.createAnalyser()
      analyser.fftSize = 1024
      samples = new Float32Array(analyser.fftSize)
      mix
        .connect(ctx.createDynamicsCompressor())
        .connect(volume)
        .connect(analyser)
        .connect(ctx.destination)
      music.start(ctx, volume)
      // Short, dark reflections for bronze, wood and ceramic transients.
      echo = ctx.createDelay(0.5)
      const tail = ctx.createGain(),
        shade = ctx.createBiquadFilter()
      echo.delayTime.value = 0.143
      shade.frequency.value = 2300
      tail.gain.value = 0.19
      echo.connect(shade).connect(tail).connect(mix)
      tail.connect(echo)
      noise = ctx.createBuffer(1, ctx.sampleRate * 3, ctx.sampleRate)
      const data = noise.getChannelData(0)
      for (let i = 0; i < data.length; i++) data[i] = rand(-1, 1)
      breeze = noiseBand(265, 0.76, true)
      leaf = noiseBand(1900, 0.94, true)
      brook = noiseBand(3200, 1.7, true)
      fire = noiseBand(425, 1.8, true)
      steam = noiseBand(2500, 2.3, true)
      lift = noiseBand(710, 5, true)
      document.addEventListener('freeze', silence)
      window.addEventListener('pagehide', silence)
      document.addEventListener('visibilitychange', () => {
        if (document.hidden) {
          // A suspended context freezes queued sources. Do not wake an old
          // line (or queued button cues) after the tour has moved on.
          silence()
          ctx.suspend().catch(() => {})
        } else if (enabled) ctx.resume().catch(() => {})
      })
    }
    if (ctx.state === 'suspended') ctx.resume().catch(() => {})
  }

  function envelope(amp, start, duration, gain, attack) {
    amp.gain.setValueAtTime(quiet, start)
    amp.gain.linearRampToValueAtTime(gain, start + attack)
    amp.gain.exponentialRampToValueAtTime(quiet, start + duration)
  }

  // ZzFX patches (MIT, see zzfx-voice.js): each play is rebuilt with a little
  // randomness so repeated steps and pickups never sound stamped. They run
  // through the same mix and volume node, so the sound toggle covers them.
  const zz = new URLSearchParams(location.search).get('zzfx') !== '0' && {
    grass: [1, 0.45, 70, 0.004, 0, 0.075, 4, 1, 0, 0, 0, 0, 0, 2, 0, 0, 0, 1, 0, 0, 1500],
    wood: [1, 0.2, 190, 0.002, 0, 0.05, 1, 1, 0, 0, 0, 0, 0, 0.4],
    pick: [1, 0.04, 1046, 0.005, 0.02, 0.2, 0, 1, 0, 0, 523, 0.06],
    pair: [1, 0, 523, 0.03, 0.1, 0.55, 0, 1, 0, 0, 262, 0.14],
    select: [1, 0.05, 540, 0.002, 0, 0.055],
  }
  function zzfx(name, gain, delay = 0) {
    const data = zzfxSamples(ctx.sampleRate, ...zz[name])
    if (!data.length) return
    const buffer = ctx.createBuffer(1, data.length, ctx.sampleRate)
    buffer.getChannelData(0).set(data)
    const source = ctx.createBufferSource(),
      amp = ctx.createGain()
    source.buffer = buffer
    amp.gain.value = gain
    source.connect(amp).connect(mix)
    source.start(ctx.currentTime + delay)
  }

  function tone(hz, end, duration, gain, delay = 0, type = 'sine', attack = 0.006) {
    const osc = ctx.createOscillator(),
      amp = ctx.createGain(),
      start = ctx.currentTime + delay
    osc.type = type
    osc.frequency.setValueAtTime(hz, start)
    osc.frequency.exponentialRampToValueAtTime(end, start + duration)
    envelope(amp, start, duration, gain, attack)
    osc.connect(amp).connect(mix)
    amp.connect(echo)
    osc.start(start)
    osc.stop(start + duration)
  }

  function brush(hz, end, duration, gain, delay = 0, attack = 0.012) {
    const { src, filter, amp } = noiseBand(hz, 0.9)
    const start = ctx.currentTime + delay
    filter.frequency.setValueAtTime(hz, start)
    filter.frequency.exponentialRampToValueAtTime(end, start + duration)
    envelope(amp, start, duration, gain, attack)
    src.start(start, rand(0, 1))
    src.stop(start + duration)
  }

  function bronze(hz, gain, delay = 0, length = 1.5) {
    tone(hz, hz * 0.998, length, gain, delay)
    tone(hz * 2.68, hz * 2.68, length * 0.42, gain * 0.31, delay)
    tone(hz * 4.12, hz * 4.12, length * 0.16, gain * 0.15, delay)
  }

  function drop(delay = 0, gain = 0.029) {
    const hz = rand(440, 810)
    tone(hz, hz * 1.91, 0.083, gain, delay)
  }

  function cue(name) {
    if (!ctx || !enabled || document.hidden) return
    switch (name) {
      case 'select':
        tone(635, 408, 0.092, 0.053, 0, 'triangle')
        brush(3800, 1100, 0.07, 0.046)
        if (zz) zzfx('select', 0.03)
        break
      case 'seal':
      case 'end':
        bronze(326, 0.084, 0, 3.4)
        bronze(981, 0.035, 0.14, 2.7)
        brush(390, 3600, 1.8, 0.08, 0, 0.36)
        if (name === 'end') bronze(164, 0.068, 0.45, 4.2)
        break
      case 'pair':
        brush(1600, 480, 0.56, 0.06, 0, 0.16)
        bronze(812, 0.037, 0.72, 1.4)
        if (zz) zzfx('pair', 0.035, 0.08)
        break
      case 'splash':
        brush(350, 3900, 0.52, 0.32, 0, 0.028)
        brush(1600, 130, 1.45, 0.25, 0.13, 0.11)
        for (let i = 0; i < 10; i++) drop(0.12 + i * 0.079, 0.038)
        break
      case 'rescue':
        brush(2200, 230, 1.3, 0.19, 0, 0.1)
        bronze(433, 0.055, 0.4)
        break
      case 'chop':
        tone(202, 82, 0.16, 0.14, 0, 'triangle')
        brush(1790, 385, 0.18, 0.15)
        break
      case 'build':
        for (const delay of [0, 0.21, 0.53]) {
          tone(rand(195, 218), 91, 0.21, 0.14, delay, 'triangle')
          brush(1900, 540, 0.16, 0.18, delay)
        }
        bronze(651, 0.04, 0.72)
        break
      case 'book':
        brush(910, 4400, 0.32, 0.085, 0, 0.07)
        brush(2950, 840, 0.24, 0.062, 0.1)
        break
      case 'pick':
        brush(2400, 6800, 0.23, 0.087)
        drop(0.08)
        drop(0.17)
        if (zz) zzfx('pick', 0.03, 0.03)
        break
      case 'parry':
        brush(5900, 950, 0.21, 0.32)
        bronze(1067, 0.11, 0, 1.12)
        bronze(1435, 0.052, 0.014, 0.74)
        break
      case 'hit':
        tone(133, 44, 0.31, 0.26, 0, 'triangle')
        brush(1500, 95, 0.38, 0.36)
        break
      case 'kill':
        brush(180, 2550, 1.2, 0.22, 0, 0.16)
        tone(167, 57, 0.81, 0.105, 0, 'triangle')
        bronze(732, 0.046, 0.34)
        break
      case 'ripple':
        drop(0, 0.024)
        drop(0.11, 0.014)
        brush(2600, 900, 0.24, 0.022, 0.03, 0.05)
        break
      case 'dodge':
        brush(1100, 260, 0.41, 0.23, 0, 0.065)
        break
      case 'drink':
        drop(0, 0.046)
        brush(1600, 510, 0.56, 0.066, 0.04, 0.08)
        bronze(861, 0.044, 0.43, 0.78)
        break
      case 'whisk':
        // Short bristle sweeps come in pairs as the wrist reverses direction.
        brush(1850, 4900, 0.155, 0.104, 0, 0.037)
        brush(4250, 1350, 0.16, 0.085, 0.115, 0.034)
        drop(0.11, 0.011)
        break
      case 'lid':
        bronze(1242, 0.052, 0, 0.36)
        bronze(1370, 0.023, 0.059, 0.28)
        brush(3800, 910, 0.115, 0.038)
        break
      case 'ceramic':
        bronze(764, 0.063, 0, 0.68)
        tone(186, 132, 0.09, 0.067, 0, 'triangle')
        break
      case 'pour':
        brush(830, 3700, 1.15, 0.135, 0, 0.24)
        for (let i = 0; i < 12; i++) drop(i * 0.078, rand(0.012, 0.026))
        break
    }
  }

  function bed(layer, gain, hz) {
    layer.amp.gain.setTargetAtTime(gain, ctx.currentTime, 0.13)
    if (hz) layer.filter.frequency.setTargetAtTime(hz, ctx.currentTime, 0.19)
  }

  function update(t, dt, p, j, mode) {
    if (reading && (document.hidden || !['play', 'talk'].includes(mode))) silence()
    if (!ctx || !enabled || ctx.state !== 'running') return
    const play = mode === 'play',
      onLand = p.ground >= 0
    const camp = onLand ? places[p.ground] : null
    const close = (point) => Math.max(0, 1 - distance(p, point) / 7)
    const speed = Math.hypot(p.vx, p.vz),
      air = play && !onLand && !p.swim && !p.climb
    const wind = air ? Math.min(1, (speed + Math.abs(p.vy)) / 24) : 0
    const gust = 0.8 + 0.13 * Math.sin(t * 0.63) + 0.07 * Math.sin(t * 1.74)
    const focus = j.phase ? 0.32 : 1
    const flame = j.phase ? 1 : camp ? close(camp.fire) : 0
    const spring = camp ? close(camp.spring) : 0
    const pouring = j.phase === 'pour',
      whisking = j.phase === 'whisk',
      boiling = j.phase === 'heat'
    const up = air && p.glide && p.vy > 1
    bed(breeze, (0.064 + wind * 0.19) * gust * focus, 220 + wind * 380)
    bed(leaf, (0.018 + wind * 0.044) * gust * focus, 1600 + 620 * gust)
    bed(lift, up ? 0.077 : 0, 550 + Math.max(0, p.vy) * 25)
    bed(brook, p.swim ? 0.07 + speed * 0.014 : spring * 0.036 * focus)
    bed(fire, flame * 0.056)
    bed(
      steam,
      whisking ? 0.016 : pouring ? 0.042 : boiling ? j.heat * 0.00067 : 0,
      1300 + (j.heat || 0) * 24,
    )
    const foe = j.foes[p.ground]
    const ready = canParry(p, j, foe)
    if (play && previous?.play && !j.phase) {
      if (air && previous.onLand) {
        brush(460, 1670, 0.32, 0.12)
        if (p.vy > 0) tone(146, 281, 0.18, 0.045, 0, 'triangle')
      }
      if (onLand && !previous.onLand) {
        tone(153, 61, 0.26, 0.14, 0, 'triangle')
        brush(890, 340, 0.31, 0.19)
      }
      if (air && p.glide !== previous.glide) {
        brush(p.glide ? 370 : 2900, p.glide ? 3300 : 390, 0.54, 0.21, 0, 0.05)
        if (p.glide) bronze(872, 0.036, 0.08)
      }
      if (up && !previous.up) tone(312, 715, 1.1, 0.026, 0, 'sine', 0.21)
      if (j.slash > previous.slash) {
        brush(4600, 320, 0.32, 0.29, 0, 0.05)
        tone(1230, 732, 0.19, 0.042)
      }
      if (foe?.wind && !previous.warning) tone(167, 82, 0.55, 0.11, 0, 'triangle')
      if (ready && !previous.ready) bronze(1190, 0.079, 0, 0.85)
      if (foe?.swing && !previous.swing) brush(1900, 128, 0.42, 0.19, 0, 0.09)
      if (onLand && speed > 0.8) {
        stride += speed * dt
        if (stride > 2.15) {
          stride %= 2.15
          const wood = p.ground === 3 && j.build && flame > 0.2
          if (zz) zzfx(wood ? 'wood' : 'grass', wood ? 0.08 : 0.06)
          else {
            brush(wood ? 970 : 1800, 330, 0.18, 0.12)
            tone(wood ? 248 : 112, 78, 0.115, 0.075, 0, 'triangle')
          }
        }
      }
    }
    if (t > nextSpark && flame > 0.11) {
      brush(rand(2100, 5200), 980, rand(0.048, 0.11), flame * 0.093)
      nextSpark = t + rand(0.15, 0.82)
    }
    if (t > nextDrop && (pouring || boiling || spring > 0.35)) {
      drop(0, pouring || boiling ? 0.023 : 0.012 * spring)
      nextDrop = t + (pouring || boiling ? rand(0.09, 0.34) : rand(0.7, 2.2))
    }
    if (t > nextBird && onLand && !j.phase && !foe?.active) {
      const hz = rand(1510, 2220)
      tone(hz, hz * 1.33, 0.155, 0.014, 0, 'sine', 0.04)
      tone(hz * 1.2, hz * 0.92, 0.18, 0.012, 0.18, 'sine', 0.046)
      nextBird = t + rand(5, 12)
    }
    if (t > nextBell && p.ground === 3 && j.build >= 2) {
      bronze(j.style === 'quiet' ? 596 : 724, 0.026, 0, 2.6)
      nextBell = t + rand(7, 14)
    }
    previous = {
      onLand,
      glide: p.glide,
      up,
      slash: j.slash,
      warning: foe?.wind,
      swing: foe?.swing,
      ready,
      play,
    }
  }

  return {
    music,
    unlock,
    cue,
    update,
    speak,
    silence,
    pause(line) {
      if (reading === line) silence()
    },
    get dialogueBusy() {
      // Wall time can race ahead of the audio device on a busy tab.
      // Only expire a stalled clock or a missing ended event.
      if (voice && ctx.currentTime > audioTime && audioTime < startedAt + voice.buffer.duration - reading.offset) {
        audioTime = ctx.currentTime
        finishBy = performance.now() + 4000
      }
      if (reading && performance.now() > finishBy) {
        reading.done = true
        silence()
      }
      return decoding || !!voice || live.speaking
    },
    playback(line) {
      if (!line || reading !== line) return null
      if (live.speaking) return { progress: live.progress, mouth: Math.max(0, Math.sin(performance.now() / 65)) * 0.6 }
      if (!voice || ctx.state !== 'running') return { progress: line.progress || 0, mouth: 0 }
      const time = ctx.currentTime - startedAt
      const seconds = line.offset + Math.max(0, time)
      return { progress: seconds / voice.buffer.duration,
        mouth: time < 0 ? 0 : articulation(voice.buffer, seconds) }
    },
    get speaking() {
      return !!voice || live.speaking
    },
    toggle() {
      unlock()
      enabled = !enabled
      if (!enabled) silence()
      if (ctx) volume.gain.setTargetAtTime(enabled ? 0.72 : 0, ctx.currentTime, 0.018)
      if (enabled) cue('select')
      return enabled
    },
    get enabled() {
      return enabled
    },
    get level() {
      if (!analyser || ctx.state !== 'running') return 0
      analyser.getFloatTimeDomainData(samples)
      let sum = 0
      for (const v of samples) sum += v * v
      return Math.sqrt(sum / samples.length)
    },
  }
}
