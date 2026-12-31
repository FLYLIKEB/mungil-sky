// Island encounters adapted from 무차우: 한 잔의 도. Character and keepsake IDs
// correspond to data/generated/{characters,events,items,teas}.json in samurai-tea-fox.
const encounters = {
  0: {
    name: '떠돌이 차 상인',
    title: '짐꾼의 이름',
    place: '솔재',
    first: [
      '찻짐을 나르던 사람들의 이름이 장부에서 지워졌어. 찻값만 남았지.',
      '첫 짐을 다시 꾸리려네. 찻잎 두 묶음을 주면 샘물 세 병과 여행길을 지킬 차를 건네지.',
    ],
    hint: j => '찻잎 ' + Math.min(j.leaves, 2) + '/2 · 돌샘 채집 또는 짐승 쫓기',
    ready: j => j.leaves >= 2,
    give(j) { j.leaves -= 2; j.water += 3; j.armor++ },
    reward: '찻잎 두 묶음 교환 · 샘물 +3 · 충격 보호 +1',
    end: '여기 첫 줄에 자네 이름을 적었네. 다음 줄은 저 산길을 걸어올 사람 몫이야.',
    memory: '상인은 찻값을 적던 자리에 짐꾼의 이름을 먼저 썼다. 물 한 병을 건네며 내 이름도 물었다.',
  },
  1: {
    name: '후루타 오리베',
    title: '시간이 머무는 흠',
    place: '이슬터',
    first: [
      '백 년 전에도 어제도 얼굴이 같은 이가 이 잔을 맡겼네. 무차우의 아버지였지.',
      '다완에 니시오 말차를 내 보게. 거품이 한쪽으로 몰려도 괜찮아. 자네 손이 지나간 자리니까.',
    ],
    hint: () => '화로에서 말차 선택 · 격불 7회 후 마시기',
    ready: j => !!j.questTea?.[1],
    reward: '오리베 녹유 찻사발 · 차의 지속 효과 10% 연장',
    end: '자네가 차선을 멈춘 곳에 초록빛이 고였군. 이 녹유 사발을 가져가게. 산의 도공에게도 한 잔 내 주면 좋겠어.',
    memory: '오리베는 찻사발이 가장 비뚤어진 쪽을 내게 돌려 주었다. 엄지가 꼭 맞게 들어갔다.',
  },
  2: {
    name: '산악 도공',
    title: '깨지지 않은 실패작',
    place: '솔바람뜰',
    first: [
      '내가 버린 찌그러진 차호를 누군가 매일 썼더군. 푸른 여우불 자국이 손때로 반질반질해졌어.',
      '돌샘 섬에서 물을 길어 와 여기 솔바람뜰에서 무이수선을 우려 보게. 개완으로 마시는 청차야.',
    ],
    hint: j => j.spring ? '솔바람뜰 화로 · 청차를 우려 마시기' : '행선지 돌샘으로 비행 · 샘물 채집',
    ready: j => !!j.questTea?.[2],
    reward: '깨지지 않은 실패작 · 잎차 우림 시간 15% 단축',
    end: '한 손으론 기우뚱해서 두 손으로 받쳤구나. 그게 이 차호의 쓰임이었네. 자네가 써 주겠나?',
    memory: '가마 벽에 이어 붙인 자국이 길처럼 뻗어 있었다. 도공은 실패작이라던 차호를 씻고 다시 선반에 올렸다.',
  },
  4: {
    name: '찻물에 비친 아버지의 잔영',
    title: '서호용정의 두 번째 물',
    place: '약초섬',
    first: [
      '무차우가 집을 나선 아침에도 나는 이 잎을 덖었지. 돌아올 때마다 아이가 짓는 표정은 달랐단다.',
      '약초섬에서 먼저 녹차를 한 잔 마시렴. 다음엔 다른 섬에서 같은 차를 우려 보아라. 어느 쪽 향이 더 오래 남는지 궁금하구나.',
    ],
    hint: j => j.questTea?.firstGreen ? '다른 섬 화로에서 녹차 한 잔 더' : '약초섬 화로에서 녹차 마시기',
    ready: j => !!j.questTea?.[4],
    give(j) { j.hp = 6; j.leaves += 3 },
    reward: '아버지의 편지 · 기력 회복 · 찻잎 +3',
    end: '두 잔이 다를 수밖에. 두 번째 잔에는 자네가 건너온 바람이 들었잖니. 이 편지를 차통에 넣어 두렴.',
    memory: '편지에는 차를 우리는 법 대신 짧은 물음 하나가 남았다. “다음 물이 끓을 때는 누구와 마실 테냐?”',
  },
}

// Record only completed cups. Selecting a tea or abandoning a brew cannot count.
export function questBrew(j, ground) {
  if (ground < 0 || !j.questStarted) return
  const progress = j.questTea ??= {}
  if (j.questStarted[1] && j.tea === 'matcha' && j.strokes >= 7) progress[1] = true
  if (j.questStarted[2] && j.spring && ground === 2 && j.tea === 'oolong') progress[2] = true
  if (j.questStarted[4] && j.tea === 'green') {
    if (ground === 4) progress.firstGreen = true
    else if (progress.firstGreen) progress[4] = true
  }
}

export function questHint(i, j, p) {
  const q = encounters[i]
  if (!q) return ''
  if (j.questDone?.[i]) return q.title + ' · 완료'
  if (!j.questStarted?.[i]) return q.name + ' · 대화'
  if (!q.ready(j)) return q.hint(j)
  const where = p?.ground === Number(i) ? '' : q.place + ' · '
  return where + q.name + (Number(i) === 0 ? '에게 찻잎 2개 건네기' : '에게 돌아가기')
}

export function questTalk(i, j, p) {
  const q = encounters[i]
  if (!q) return []
  if (j.questDone?.[i]) return [[q.name, q.memory]]
  if (!j.questStarted?.[i]) {
    j.questStarted ??= {}
    j.questStarted[i] = true
    return [...q.first.map(line => [q.name, line]), ['찻길 수첩', questHint(i, j, p)]]
  }
  if (!q.ready(j)) return [[q.name, q.first[1]], ['찻길 수첩', questHint(i, j, p)]]
  j.questDone ??= {}
  j.questDone[i] = true
  q.give?.(j)
  return [[q.name, q.end], ['찻길 수첩', q.reward]]
}

export function questPages(j, p) {
  const pages = []
  for (const [id, q] of Object.entries(encounters)) {
    if (!j.questStarted?.[id] && !j.questDone?.[id]) continue
    const done = j.questDone?.[id]
    const note = done ? q.memory : q.first.join('\n') + '\n\n' + questHint(id, j, p)
    pages.push([q.title + (done ? ' · 완료' : ''), q.place + '　' + q.name + '\n\n' + note + '\n\n' + (done ? '받은 것　' : '답례　') + q.reward])
  }
  return pages
}
