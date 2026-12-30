import { teas } from './journey.js'

const $ = (id) => document.getElementById(id)
const actions = {
  heat: ['물 붓기', 'M3 10h13c0 6-2 8-6 8s-7-2-7-8Zm2 0C5 3 14 3 14 10m2 3 4-5 2 1m-14-6v2m-3 15h10'],
  steep: ['개완 기울이기', 'M3 9 16 5M5 10c3 9 12 6 12-4M7 6l3-1m8 4q4 3 2 7m-6 2h8q-1 4-4 4t-4-4Z'],
  whisk: [
    '격불하기',
    'M5 4 2 7l3 3M2 7h7m9-3 3 3-3 3m3-3h-7M11 3l-1 9-3 7q5 3 10 0l-3-7-1-9Zm-1 9h4m-2 0v8',
  ],
  pour: ['잔 들기', 'M3 12h18q-1 8-9 8t-9-8Zm5 10h8M12 2v7M8 6l4-4 4 4'],
  sip: [
    '차 마시기',
    'M3 11h18q-1 8-9 8t-9-8Zm5 10h8M8 8c-3-3 2-3 0-6m5 6c-3-3 2-3 0-6m5 6c-3-3 2-3 0-6',
  ],
}
let initialized = false
// Infusion colour, rim reflection and a silhouette for the tea's effect.
const cups = {
  green: ['#879d36', '#e1e983', 'M2 9h13a3 3 0 1 0-3-3M2 13h17a3 3 0 1 1-3 3M5 17h5a2 2 0 1 1-2 2'],
  white: ['#dcc18a', '#fff7d8', 'M12 21 4 13C-2 6 7 1 12 7c5-6 14-1 8 6ZM12 10v6m-3-3h6'],
  yellow: ['#dc9221', '#ffdf74', 'M12 2 3 6q0 12 9 16 9-4 9-16ZM8 12l3 3 5-6'],
  oolong: ['#af5516', '#ffc268', 'm4 4 16 16M4 20 20 4M3 9V3h6m6 0h6v6M3 15l6 6m6 0 6-6'],
  red: ['#902813', '#ef7134', 'M7 14 17 4l5-2-2 6L10 17ZM4 12l8 8m-5-3-5 5M5 2v6M2 5h6'],
  dark: ['#391a15', '#954732', 'M2 7h8M1 12h6m-5 5h8m2-13 8 8-8 8m-4-4 4-4-4-4'],
  matcha: ['#397334', '#a7c556', 'M12 2 3 6q0 12 9 16 9-4 9-16ZM12 16l-4-4c-3-4 2-6 4-3 2-3 7-1 4 3Z'],
}
function cupArt(key) {
  const [shade, light, icon] = cups[key]
  const clay = key === 'matcha'
  return `<svg class="infusion" aria-hidden="true" viewBox="0 0 56 42" stroke="none">
    <defs>
      <linearGradient id="ware-${key}"><stop stop-color="${clay ? '#8b5c3d' : '#acc1bb'}"/>
      <stop offset=".32" stop-color="${clay ? '#e5bf8e' : '#fff9e8'}"/>
      <stop offset="1" stop-color="${clay ? '#96633e' : '#8faaa9'}"/></linearGradient>
      <radialGradient id="brew-${key}" cx=".36" cy=".65" r=".64"><stop stop-color="${light}"/><stop offset="1" stop-color="${shade}"/></radialGradient>
    </defs>
    <g stroke="none">
      <ellipse cx="28" cy="36" rx="18" ry="3" fill="#071518" opacity=".56"/>
      <path d="M18 30v5q10 4 20 0v-5M3 13Q8 35 28 34T53 13" fill="url(#ware-${key})"/>
      <ellipse cx="28" cy="13" rx="25" ry="10" fill="${clay ? '#e3b884' : '#fff6d9'}"/>
      <ellipse cx="28" cy="13" rx="22" ry="8" fill="url(#brew-${key})"/>
      <path d="M10 13q1-4 13-5m17 9 4-2" fill="none" stroke="#fffbd9" opacity=".72" stroke-width="1.6"/>
      ${clay ? '<path d="M7 21q20 10 42 0M12 27q13 6 30 2" stroke="#8e5d39" opacity=".55" fill="none"/><g fill="#d2e095"><circle cx="33" cy="10" r="1.5"/><circle cx="30" cy="8" r=".8"/><circle cx="37" cy="11" r="1"/></g>' : ''}
    </g></svg><svg class="tea-effect" aria-hidden="true" viewBox="0 0 24 24"><path d="${icon}"/></svg>`
}
function addEffects() {
  for (const [key, [name, temp, seconds, scent, effect]] of Object.entries(teas)) {
    const button = $(key)
    button.insertAdjacentHTML('beforeend', cupArt(key))
    button.setAttribute('aria-keyshortcuts', button.querySelector('span').textContent)
    const prep = key === 'matcha' ? '다완 · 격불 7회' : '개완 · ' + seconds + '초'
    button.title = name + ' · ' + scent + ' · ' + temp + '℃ · ' + prep + ' · ' + effect
    button.setAttribute('aria-label', button.title)
  }
  initialized = true
}
function text(id, value) {
  const el = $(id)
  if (el.textContent !== value) el.textContent = value
}

// Derive the golden zone from the same tolerances as the recipe score.
function gauge(value, min, max, goal, tolerance) {
  const percent = (n) => Math.max(0, Math.min(100, ((n - min) / (max - min)) * 100))
  const start = percent(goal - tolerance)
  const region = $('teaTarget')
  region.hidden = tolerance === 0
  region.style.left = start + '%'
  region.style.width = percent(goal + tolerance) - start + '%'
  $('bar').style.width = percent(value) + '%'
  const state = value < goal - tolerance ? 'early' : value > goal + tolerance ? 'late' : 'ready'
  const meter = $('meter')
  meter.setAttribute('role', 'meter')
  meter.setAttribute('aria-valuemin', String(min))
  meter.setAttribute('aria-valuemax', String(max))
  meter.setAttribute('aria-valuenow', Math.min(max, Math.max(min, value)).toFixed(1))
  return state
}
export function renderTeaUI(j, warning = '') {
  if (!initialized) addEffects()
  const panel = $('ritual'),
    { phase, tea } = j
  const [name, temp, seconds, scent, effect] = teas[tea]
  const menu = phase === 'choose',
    matcha = tea === 'matcha'
  const meter = $('meter'),
    serve = $('serve')
  panel.dataset.phase = phase
  panel.dataset.tea = tea
  $('choices').hidden = !menu
  $('repairs').hidden = true
  $('recipe').hidden = false
  const recipe = $('recipe')
  const showWarning = menu && !!warning
  if (recipe.dataset.warning !== String(showWarning)) {
    recipe.dataset.warning = String(showWarning)
    recipe.setAttribute('role', showWarning ? 'alert' : 'status')
    recipe.setAttribute('aria-live', showWarning ? 'assertive' : 'polite')
  }
  $('teaValue').hidden = menu
  serve.hidden = menu
  meter.hidden = menu || phase === 'pour' || phase === 'sip'
  if (menu) {
    panel.dataset.timing = 'none'
    text('ritualName', '차 고르기')
    text('leafCount', String(j.leaves))
    text('waterCount', String(j.water))
    text('recipe', warning || '찻잎 ' + j.leaves + '　·　샘물 ' + j.water)
    return
  }
  if (!actions[phase]) return
  const [label, path] = actions[phase]
  if (serve.dataset.action !== phase) {
    serve.dataset.action = phase
    serve.innerHTML =
      '<svg aria-hidden="true" width="21" height="21" viewBox="0 0 24 24" stroke-width="1.5"><path d="' +
      path +
      '"/></svg><span>' +
      label +
      '</span><kbd>E</kbd>'
    serve.setAttribute('aria-label', label + ' (E)')
    serve.setAttribute('aria-keyshortcuts', 'E Space')
  }
  text('ritualName', name.split(' · ')[0])
  let value = '',
    hint = '',
    state = 'none'
  if (phase === 'heat' || phase === 'steep') {
    const heat = phase === 'heat',
      n = heat ? j.heat : j.clock,
      target = heat ? temp : seconds * (j.questDone?.[2] ? 0.85 : 1)
    const unit = heat ? ' ℃' : ' 초'
    state = heat ? gauge(n, 48, 100, target, 6) : gauge(n, 0, Math.max(6, target + 3), target, 1.5)
    value = (heat ? Math.round(n) : n.toFixed(1)) + unit
    meter.setAttribute('aria-valuetext', value + ' / ' + target + unit)
    hint =
      state === 'ready'
        ? heat
          ? '지금 물을 부으세요'
          : '지금 잔에 따르세요'
        : state === 'late'
          ? heat
            ? '물이 뜨거워요 · 진한 맛'
            : '오래 우러났어요 · 떫은맛'
          : heat
            ? '금빛 구간에서 물을 부으세요'
            : '금빛 구간에서 잔에 따르세요'
    meter.setAttribute('aria-label', heat ? (matcha ? '다완 물 온도' : '개완 물 온도') : '우림 시간')
  } else if (phase === 'whisk') {
    gauge(j.strokes, 0, 7, 7, 0)
    meter.setAttribute('aria-label', '격불 횟수')
    meter.setAttribute('aria-valuetext', j.strokes + ' / 7')
    value = j.strokes + '　/　7'
    hint = '다완 위를 좌우로 쓸거나 격불을 누르세요'
  } else if (phase === 'pour') {
    value = ''
    hint = '마지막 한 방울까지 기다리세요'
  } else if (phase === 'sip') {
    value = ''
    hint = effect + '　·　' + (matcha ? '두 손으로 다완을 드세요' : '먼저 향을 맡아 보세요')
  }
  panel.dataset.timing = state
  text('teaValue', value)
  text('recipe', warning || (phase === 'sip' ? scent + ' · ' + hint : hint))
}
