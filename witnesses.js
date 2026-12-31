// Dialogue from the original Muchau chronicle. The three meetings are
// recollections along the route, not extra supernatural encounters.
import { homes, islands } from './flight.js'
const memories = {
  1: [
    '황무지 다이묘',
    '산길 신사',
    [
      ['다이묘', '그 여우는 차가 사람보다 오래 남아서는 안 된다고 했지. 그래서 그의 지도를 빼앗았다.'],
      ['무차우', '명물이라면 가장 높은 자리가 아니라 가장 많은 손을 기억해야 해요.'],
    ],
  ],
  5: [
    '설원 승려',
    '설원에 남긴 자리',
    [
      [
        '설원 다실의 빈자리',
        '설원 다실 한쪽에는 비워 둔 자리가 있다. 없애기 위한 빈자리가 아니라, 돌아올 수 있게 남겨 둔 자리처럼 보인다.',
      ],
      ['무차우', '빈자리는 없앤 사람의 자리가 아니라, 돌아올 사람의 자리예요.'],
      ['승려', '그 여우는 시간을 거슬러 향이 나는 숲으로 갔다.'],
    ],
  ],
  4: [
    '요괴 다인',
    '향이 나는 숲',
    [
      ['요괴 다인', '네 아버지는 숲을 구하러 온 게 아니다. 숲과 사람을 따로 셀 수 없다고 말하러 왔다.'],
      ['요괴 다인', '힘으로 얻은 기억도 네가 책임져야 할 기억이다.'],
      ['무차우', '아버지는 나를 기다리는 게 아니라 시간이 무너지지 않게 버티고 있어.'],
    ],
  ],
}
export const witnesses = Object.keys(memories).map(Number)
// Eye level above the island, excluding the banner, hat and staff.
const eyeHeight = { 1: 1.73, 4: 1.57, 5: 1.58 }
export function witnessSpot(i) {
  if (!memories[i]) return null
  const a = islands[i]
  return {
    name: memories[i][0],
    chapter: memories[i][1],
    lines: memories[i][2],
    x: a.x,
    y: a.y,
    z: a.z + 5.55,
    ...(homes[i]?.role==='witness'?homes[i].spot:{}),
    faceY: (homes[i]?.role==='witness'?homes[i].spot.y:a.y) + eyeHeight[i],
  }
}
