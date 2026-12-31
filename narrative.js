import { questHint } from './quests.js'
import { setHidden } from './action-label.js'

// Each quote below is a line from 무차우, data/generated/events.json. The
// island actions unlock passages, not fictitious victories over the originals.
export const scenes = {
  lily: ['솔재　두 번째 물자국', '문길', '백합을 펴니 아버지의 글씨가 번져 나온다. 「첫 잔이 돌아오거든, 장부에서 지워진 이름을 찾아라.」'],
  kettle: ['서장　식지 않은 주전자', '무차우 · 백국의 빈집', '아버지?　물은 아직 뜨거운데.'],
  map: [
    '서장　홍국으로',
    '무차우',
    '지도는 오래됐는데 잉크는 오늘 묻었어. 아버지는 과거를 따라간 건가?',
  ],
  border: [
    '첫째 장　국경의 첫 잔',
    '이름 없는 노다인',
    '그 여우를 찾으려면 그가 만난 시대의 사람들을 만나 보아라.',
  ],
  road: ['첫째 장　지워진 이름', '무차우', '차를 들여온 사람의 등은 닳았는데 이름은 없네.'],
  crossing: ['첫째 장　찻길 수첩', '무차우', '차를 마시는 것이 어떻게 하나의 도가 될 수 있을까?'],
  oribe: [
    '둘째 장　백 년 전의 잔',
    '후루타 오리베',
    '네 아버지는 백 년 전에도 어제도 같은 얼굴로 이 잔을 두고 갔다.',
  ],
  green: ['둘째 장　녹유 찻사발', '후루타 오리베', '네 아버지는 흠이 있어야 시간이 머문다 했지.'],
  war: [
    '둘째 장　기록되지 않은 날',
    '무차우',
    '전쟁 기록에는 성을 지킨 날이 적혀 있는데, 이 사람들이 굶은 날은 없네.',
  ],
  potter: [
    '셋째 장　가마의 두 가르침',
    '산악 도공',
    '네 아버지는 흠을 남기라 했다. 선생은 덜어내라 했다. 어느 쪽이 길이지?',
  ],
  clay: ['셋째 장　수선선', '무차우', '완벽하지 않아서 두 손이 필요해졌어요.'],
  hands: [
    '셋째 장　명물의 이름',
    '무차우',
    '명물이라면 가장 높은 자리가 아니라 가장 많은 손을 기억해야 해요.',
  ],
  forest: ['샛길　향이 나는 숲', '승려의 증언', '그 여우는 시간을 거슬러 향이 나는 숲으로 갔다.'],
  dream: [
    '샛길　찻물에 비친 기억',
    '아버지의 목소리',
    '물이 끓기 전에 서두르지 마라. 길도 차도, 네가 닿을 때 비로소 한 번의 자리가 된단다.',
  ],
  echo: [
    '샛길　낡은 차통의 꿈',
    '무차우의 찻길 수첩',
    '같은 물이 다시 끓지만, 잔에 남는 흔적은 매번 조금씩 다르다.',
  ],
  sword: ['검에 남은 기억', '요괴 다인의 증언', '힘으로 얻은 기억도 네가 책임져야 할 기억이다.'],
  ruins: [
    '넷째 장　다섯 흔적',
    '무차우',
    '기억만으로는 문이 열리지 않아. 이번 길에서 만난 흔적을 함께 가져가야 해.',
  ],
  floor: ['넷째 장　설원의 기록', '무차우', '전쟁은 끝났는데 문은 더 많아졌네.'],
  roof: [
    '넷째 장　아버지의 마지막 향',
    '무차우',
    '아버지는 나를 기다리는 게 아니라 시간이 무너지지 않게 버티고 있어.',
  ],
  seat: [
    '넷째 장　빈 여섯 번째 자리',
    '무차우',
    '빈자리는 없앤 사람의 자리가 아니라, 돌아올 사람의 자리예요.',
  ],
  host: ['종장　마지막 다실', '무차우', '아버지는 어디 있죠?'],
  challenge: [
    '종장　검을 든 길',
    '이름 없는 노다인',
    '모든 문을 스스로 부수고 들어왔구나. 그렇다면 마지막 문도 같은 방식으로 열 수 있다고 믿겠지.',
  ],
  shared: [
    '종장　차를 나눈 길',
    '이름 없는 노다인',
    '여러 사람을 데리고 여기까지 왔구나. 보이지 않는 자리를 남기는 일은 내 계획에 없었는데.',
  ],
  name: [
    '종장　千利休',
    '센리큐',
    '그 여우는 시간을 놓지 않았고, 너는 흔적을 놓지 않았지. 둘 다 내 다회를 오래 흔들었다.',
  ],
  truth: [
    '종장　완벽한 다회',
    '찻길 수첩',
    '센리큐는 한 차례의 다회를 영원히 보존하려고 홍국의 시간을 묶었다.',
  ],
  offer: [
    '종장　통제의 제안',
    '센리큐',
    '찾지 못한 사람을 그리워하는 고통도, 원한다면 이 방에서 지워 주마.',
  ],
  refusal: ['종장　무차우의 대답', '무차우', '아버지를 잊어서 편해지는 답은 필요 없어.'],
  together: [
    '종장　함께 마시는 한 차례',
    '무차우',
    '역사는 당신이 고른 명물이 아니에요. 이 잔을 만든 사람, 빼앗긴 사람, 다시 나눈 사람이 모두 함께 있어야 해요.',
  ],
  repeat: [
    '다시　국경의 첫 잔',
    '이름 없는 노다인',
    '이번에는 잔을 놓치지 않았으면 좋겠구나. 지난번에는 너무 빨리 식었으니.',
  ],
}

function objective(p, j) {
  if (p.ground < 0) return p.glide ? '바람을 타고 섬 위의 금빛 표식으로' : '백합을 펴고 섬으로 활공하기'
  if (j.truce === 'drawn') return '손님과 대화해 칼 거두기'
  if (j.truce === 'waiting') return '빈 다실 화로에서 차 다시 우리기'
  if (j.finished && j.style === 'open' && !j.introduced)
    return j.promise === undefined
      ? '긴 평상의 노인에게 이름 묻기'
      : j.sharedTea
        ? '빈 사발을 들고 노인에게 돌아가기'
        : '빈 다실 화로에서 노인에게 한 잔 더 내기'
  if (j.questStarted?.[p.ground] && !j.questDone?.[p.ground]) return questHint(p.ground, j, p)
  if (j.finished) {
    const next = [0, 1, 2, 4].find((i) => !j.questDone?.[i])
    return next === undefined
      ? '기록에서 무차우의 마지막 한 잔 읽기'
      : [
          '솔재 · 차 상인의 장부 살피기',
          '이슬터 · 오리베의 잔 찾기',
          '솔바람뜰 · 도공의 사연 듣기',
          '',
          '약초섬 · 찻물에 비친 잔영 찾기',
        ][next]
  }
  if (p.stage >= 3)
    return j.build === 3
      ? '다실 화로에서 첫 손님에게 차 내기'
      : [
          '빈 다실 화로에서 마루 잇기',
          '빈 다실 화로에서 지붕 올리기',
          '화로에서 손님을 맞을 자리 고르기',
        ][j.build]
  if (p.ground === 4 || p.ground === 5)
    return p.ground === 4
      ? '샘에서 찻잎을 따고 잔영과 대화하기'
      : '돌샘에서 물을 떠서 솔바람뜰로 돌아가기'
  if (p.ground === p.stage + 1)
    return ['이슬터의 나룻배 널빤지 찾기', '솔바람뜰의 그을린 문짝 찾기', '빈 다실의 마지막 들보 찾기'][
      p.stage
    ]
  if (!p.stage && p.ground === 0 && !j.cups && !j.questDone?.[0])
    return j.leaves && j.water ? '솔재 · 화로에서 첫 차 우리기' : '솔재 · 샘에서 찻잎과 물 얻기'
  return ['백합을 펴고 이슬터로', '솔바람뜰에서 도공의 흔적 찾기', '빈 다실에서 마지막 들보 찾기'][
    p.stage
  ]
}

function captions() {
  const style = document.createElement('style')
  style.textContent = `
  #teaStory{position:fixed;z-index:4;pointer-events:none;bottom:5.4%;left:50%;transform:translateX(-50%);width:min(49vw,690px);padding:13px 24px;text-align:center;color:#fffaea;background:linear-gradient(90deg,transparent,#081b24cc 14%,#0b1d24da 50%,#081b24cc 86%,transparent);text-shadow:0 1px 3px #041219;word-break:keep-all;line-break:strict;box-sizing:border-box}
  #teaStory[hidden]{display:none}
  #teaStory header{font:600 13px/1.6 var(--serif);letter-spacing:.09em;color:#ffdf99}
  #teaStory div{font:600 clamp(16px,1.36vw,21px)/1.55 var(--serif);margin:3px auto 5px;max-width:30em}
  #teaStory footer{font:500 13px/1.45 sans-serif;color:#d8ede4}
  #teaStory footer:before{content:"◇ ";color:#ffde8f}
  @media(max-width:940px) and (min-height:561px){#hud #tour{top:max(44%,338px);max-width:36vw}#teaStory{bottom:auto;top:clamp(175px,24%,255px);width:95vw;padding:8px 15px}#teaStory div{font-size:15px}#teaStory header,#teaStory footer{font-size:12px}}
  @media(max-height:560px){#teaStory{bottom:3%;width:46vw;padding:6px 10px}#teaStory div{font-size:13px;line-height:1.38;margin:2px 0}#teaStory header,#teaStory footer{font-size:11px;letter-spacing:0}}
  @media(max-width:540px) and (max-height:560px){#teaStory{width:94vw;bottom:39%}}
  `
  const box = document.createElement('aside')
  box.id = 'teaStory'
  box.hidden = true
  const title = document.createElement('header'),
    line = document.createElement('div'),
    goal = document.createElement('footer')
  box.append(title, line, goal)
  document.head.append(style)
  document.body.append(box)
  return { box, title, line, goal }
}

export function createNarrative(sound) {
  const ui = captions()
  let journey,
    seen = {},
    queue = [],
    current = '',
    reading,
    left = 0,
    target = '',
    chapter = '',
    built = 0
  function add(id) {
    if (!seen[id] && id !== current && !queue.includes(id)) queue.push(id)
  }
  function update(dt, p, j, mode, automatic) {
    if (mode === 'intro' || mode === 'closet') {
      if (reading) sound.pause(reading)
      ui.box.hidden = true
      return
    }
    if (journey !== j) {
      const replay = journey?.finished && !j.storySeen && !p.stage
      if (reading) sound.pause(reading)
      reading = null
      journey = j
      const resumed = !!j.storySeen || p.stage > 0 || j.cups > 0 || j.finished
      seen = j.storySeen ??= {}
      queue = []
      current = ''
      chapter = ''
      built = j.build
      if (!resumed) add(replay ? 'repeat' : 'kettle')
    }
    const i = p.ground,
      done = j.questDone || {}
    if (i !== 0 && queue.includes('map')) queue = queue.filter((id) => id !== 'map')
    if (i === 0 && !p.stage && j.harvest && j.leaves && !j.cups) add('map')
    if (j.bridgeLily && j.cups && i === 0) add('lily')
    if (j.cups && !p.stage && i === 0) add('border')
    if (j.questStarted?.[0] && i === 0) add('road')
    if (p.glide && !p.stage && p.dest === 1 && !j.cups) add('crossing')
    if (i === 1 && !done[1]) add('oribe')
    if (i === 1 && done[1]) add('green')
    if (i === 1 && p.stage === 1) add('war')
    if (i === 2 && !done[2]) add('potter')
    if (i === 2 && done[2]) add('clay')
    if (i === 2 && p.stage === 2) add('hands')
    if (i === 5 && j.spring) add('forest')
    if (i === 4) add(done[4] ? 'echo' : 'dream')
    if (j.kills && !j.finished && j.kills === 1) add('sword')
    if (i === 3 && !j.build) add('ruins')
    if (built !== j.build) {
      built = j.build
      queue = queue.filter((k) => !['floor', 'roof', 'ruins'].includes(k))
      add(['ruins', 'floor', 'roof', 'seat'][built])
    }
    if (j.finished && j.promise !== undefined && queue.includes('host'))
      queue = queue.filter((id) => id !== 'host')
    if (j.finished && !j.introduced && j.style === 'open' && j.promise === undefined) add('host')
    if (j.truce === 'drawn' || j.truce === 'waiting') add('challenge')
    if (j.introduced && j.sharedTea && !seen.challenge && Object.values(done).some(Boolean)) add('shared')
    if (j.introduced || (j.finished && j.style === 'quiet')) {
      add('name')
      add('truth')
      add('offer')
      add('refusal')
      if ([0, 1, 2, 4].every((n) => done[n])) add('together')
    }
    target = objective(p, j)
    // The chronicle never owns input or the simulation clock. Menus, dialogue,
    // active combat and difficult movement have precedence over subtitles.
    if (mode !== 'play' || j.phase || j.foes?.[i]?.active || p.climb || p.swim || (i < 0 && !p.glide)) {
      if (reading) sound.pause(reading)
      setHidden(ui.box, true)
      return
    }
    if (!current || (reading.finished || (left <= 0 && !sound.dialogueBusy))) {
      current = queue.shift() || ''
      if (!current) {
        ui.box.hidden = true
        return
      }
      seen[current] = true
      const [heading, speaker, line] = scenes[current]
      chapter = heading
      left = Math.min(8, Math.max(3.8, 2.2 + line.length * 0.095)) * (automatic ? 0.88 : 1)
      reading = { text: line, speaker, offset: 0, done: false, seconds: left }
      ui.title.textContent = heading + '　·　' + speaker
      ui.line.textContent = line
      ui.box.animate?.([{ opacity: 0 }, { opacity: 1 }], { duration: 340 })
    }
    if (ui.goal.textContent !== target) ui.goal.textContent = target
    ui.box.hidden = false
    if (sound.enabled && !document.hidden && !reading.done && !sound.dialogueBusy)
      sound.speak(reading)
    left -= dt
  }
  return {
    update,
    // Keep automatic departures and interactions between scenes from cutting off a chapter.
    get visibleLine() { return ui.box.hidden ? null : reading },
    get pendingSpeech() {
      return !ui.box.hidden && !document.hidden && sound.enabled && queue.length > 0
    },
    state: () => ({ chapter, objective: target, current, seen: Object.keys(seen), pending: [...queue] }),
  }
}
