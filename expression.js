import { Matrix4, Vector3 } from 'three'
import { score } from './expression-score.js'

// Brow height, inner brow slope, lid aperture, corner lift, gaze, jaw.
const moods = {
  rest: [0, 0, 0, 0, 0, 0],
  calm: [0.002, 0, -0.09, 0.004, 0.001, 0],
  joy: [0.007, -0.003, -0.43, 0.0115, 0.003, 0],
  surprise: [0.017, 0.002, 0.31, -0.004, 0.004, 0.005],
  worry: [0.006, 0.014, 0.08, -0.009, -0.002, 0],
  sad: [-0.003, 0.012, -0.46, -0.013, -0.006, 0],
  resolve: [-0.008, -0.013, -0.25, -0.003, 0.001, 0],
  pain: [-0.006, 0.013, -0.83, -0.016, -0.004, 0.004],
}

// A clip-local 32 ms window. Neither music nor environmental sound reaches it.
export function articulation(buffer, seconds) {
  if (seconds < 0 || seconds >= buffer.duration) return 0
  const pcm = buffer.getChannelData(0),
    rate = buffer.sampleRate
  const start = Math.max(0, Math.floor((seconds - 0.022) * rate))
  const end = Math.min(pcm.length, Math.ceil((seconds + 0.01) * rate))
  let energy = 0
  for (let i = start; i < end; i += 4) energy += pcm[i] * pcm[i]
  const rms = Math.sqrt((energy * 4) / Math.max(1, end - start))
  return Math.min(1, Math.sqrt(Math.max(0, rms - 0.009)) * 2.6)
}

export function direction(line, playback, dt) {
  const cue = line && score[line.text]
  if (!cue) return null
  const voice = cue[0]
  const fraction = playback ? playback.progress : line.finished ? 1 : (line.progress || 0) + dt / line.seconds
  line.progress = Math.min(1, fraction)
  let beat = cue[1]
  for (let i = 2; i < cue.length; i++) if (cue[i][0] <= fraction) beat = cue[i]
  return { voice, lead: beat[1], listen: beat[2], mouth: playback?.mouth || 0 }
}

// Eye plane, mouth centre, half width and range of movement, in the sculptor's frame.
const profiles = {
  문길: [0, -0.132, 0.049, 1],
  지우: [0, -0.132, 0.049, 0.89],
  연이: [0, -0.113, 0.033, 1.06],
  센리큐: [0.004, -0.1005, 0.036, 0.83],
  '떠돌이 차 상인': [0, -0.082, 0.045, 1.12],
  '후루타 오리베': [0.006, -0.094, 0.04, 0.95],
  '산악 도공': [0, -0.079, 0.035, 0.98],
  '찻물에 비친 아버지의 잔영': [0.01, -0.093, 0.089, 0.94],
  '황무지 다이묘': [0, -0.084, 0.034, 0.9],
  '설원 승려': [0, -0.086, 0.032, 0.85],
  '요괴 다인': [0, -0.091, 0.038, 1.09],
}
const falloff = (x) => Math.max(0, 1 - x * x) ** 2

// Cache weights once. Skin, brush strokes and eyelids share the same field,
// so a moving painted feature stays on the curved face underneath it.
export function bindFace(name, parts, frame = new Matrix4(), eyes = [], rest = null) {
  const [eye, lip, width, strength] = profiles[name]
  const inverse = frame.clone().invert(),
    point = new Vector3()
  const up = new Vector3(0, 1, 0).applyMatrix4(frame).sub(new Vector3().setFromMatrixPosition(frame))
  const patches = parts.map((part) => {
    const position = part.geometry.attributes.position,
      vertices = []
    for (let i = 0; i < position.count; i++) {
      const { x, y, z } = point.fromBufferAttribute(position, i).applyMatrix4(inverse)
      const a = Math.abs(x),
        dy = y - eye
      if (z < 0.055 || z > 0.245 || a > 0.15 || dy > 0.102 || y < lip - 0.091) continue
      const mask = Math.min(1, (z - 0.055) * 26, (0.15 - a) * 30, (0.245 - z) * 35)
      const brow = mask * falloff((dy - 0.043) / 0.046) * Math.min(1, a * 80)
      const lid = mask * falloff(dy / 0.034) * Math.min(1, a * 53)
      const u = a / width,
        v = y - lip
      const corner = mask * falloff(v / 0.045) * (u < 1 ? u * u * (3 - 2 * u) : falloff((u - 1) / 1.1))
      const jaw = mask * falloff(u / 1.85) * falloff((v + 0.024) / 0.066)
      const seam = mask * falloff(u / 1.1) * falloff(v / 0.03) * Math.tanh(v / 0.004)
      if (!(brow || lid || corner || jaw || seam)) continue
      vertices.push([
        i,
        position.getX(i),
        position.getY(i),
        position.getZ(i),
        brow,
        brow * (1.6 - 26 * a),
        lid * dy,
        corner,
        lid,
        jaw,
        seam,
      ])
    }
    return { position, vertices }
  })
  const pose = [...moods.rest]
  let active = false
  return (mood, mouth, dt) => {
    if (!mood && !active) return
    active = !!mood
    const target = moods[mood || 'rest']
    const blend = mood ? 1 - Math.exp(-dt * 13) : 1
    for (let i = 0; i < pose.length; i++) pose[i] += (target[i] * strength - pose[i]) * blend
    const [lift, slope, aperture, smile, gaze, drop] = pose
    for (const group of eyes) {
      group.scale.y *= 1 + aperture
      group.position.y = gaze
    }
    for (const { position, vertices } of patches) {
      // [i, x, y, z, brow, slope, lid aperture, corner, gaze, jaw, seam]. Indexed
      // reads: destructuring each row allocated an iterator per vertex per frame.
      for (const v of vertices) {
        const i = v[0]
        const shift =
          v[4] * lift +
          v[5] * slope +
          v[6] * aperture +
          v[7] * smile +
          v[8] * gaze -
          v[9] * (drop + 0.009 * mouth) +
          v[10] * 0.006 * mouth
        position.setXYZ(i, v[1] + shift * up.x, v[2] + shift * up.y, v[3] + shift * up.z)
        if (rest) rest[3 * i + 1] = position.getY(i)
      }
      position.needsUpdate = true
    }
  }
}

// Update once before both cameras. The two travellers are listeners during
// Muchau's recollections. A notebook entry never borrows a resident's mouth.
export function perform(cast, cue, focus, dt) {
  for (const [name, animate] of cast) {
    const speaking = cue?.voice === name && (!focus || focus === name)
    const lead = speaking || (!cue?.voice && name === '문길')
    const listens = name === focus || name === '문길' || name === '지우'
    animate(lead ? cue?.lead : listens ? cue?.listen : null, speaking ? cue.mouth : 0, dt)
  }
}
