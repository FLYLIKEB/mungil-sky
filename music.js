// Morning Tea and Iron. Keep the embedded MP3 intact and blend only decoded PCM.
export function createMusic() {
  let enabled = true, talking = false, gain
  function adjust() {
    if (gain) gain.gain.setTargetAtTime(
      enabled ? (talking ? 0.023 : 0.115) : 0, gain.context.currentTime, talking || !enabled ? 0.025 : 0.25,
    )
  }
  return {
    async start(ctx, master) {
      try {
        const encoded = document.getElementById('musicData').textContent
        const raw = atob(encoded)
        const bytes = new Uint8Array(raw.length)
        for (let i = 0; i < raw.length; i++) bytes[i] = raw.charCodeAt(i)
        const audio = await ctx.decodeAudioData(bytes.buffer)
        // The final note decays around 57.7 s, followed by a long silent tail.
        const seam = Math.round(57.7 * audio.sampleRate)
        const fade = Math.round(0.18 * audio.sampleRate)
        for (let channel = 0; channel < audio.numberOfChannels; channel++) {
          const pcm = audio.getChannelData(channel)
          for (let i = 0; i < fade; i++) {
            const t = i / (fade - 1)
            pcm[seam + i] = pcm[seam + i] * (1 - t) + pcm[i] * t
          }
        }
        const source = ctx.createBufferSource()
        source.buffer = audio
        source.loop = true
        source.loopStart = fade / audio.sampleRate
        source.loopEnd = (seam + fade) / audio.sampleRate
        gain = ctx.createGain()
        gain.gain.value = 0
        source.connect(gain).connect(master)
        adjust()
        source.start()
      } catch (error) {
        console.warn('배경음악을 재생할 수 없습니다.', error)
      }
    },
    dialogue(active) {
      if (talking === active) return
      talking = active
      adjust()
    },
    toggle() {
      enabled = !enabled
      adjust()
      return enabled
    },
  }
}
