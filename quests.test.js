import test from 'node:test'
import assert from 'node:assert/strict'
import { fresh, choose, serve, gather, places } from './journey.js'
import { questTalk, questHint, questPages, questBrew } from './quests.js'

function drink(j, ground, tea) {
  j.phase = 'choose'
  j.water++
  j.leaves++
  assert.equal(choose(j, tea), '')
  j.heat = 78
  serve(j, ground)
  if (tea === 'matcha') {
    for (let i = 0; i < 7; i++) serve(j, ground)
  } else {
    j.clock = 3
    serve(j, ground)
    serve(j, ground)
  }
  assert.equal(j.phase, 'sip')
  assert.ok(serve(j, ground))
  questBrew(j, ground)
}

test('merchant announces the price before exchanging exactly once, including across saves', () => {
  const j = fresh(), p = { ground: 0 }
  assert.deepEqual(questPages(j, p), [])
  assert.deepEqual(questTalk(5, j, p), [])
  assert.equal(questHint(3, j, p), '')
  j.leaves = 1
  questTalk(0, j, p)
  assert.match(questHint(0, j, p), /1\/2/)
  questTalk(0, j, p)
  assert.equal(j.leaves, 1)
  j.leaves++
  const saved = JSON.parse(JSON.stringify(j))
  assert.match(questTalk(0, saved, p)[1][1], /샘물/)
  questTalk(0, saved, p)
  assert.equal(saved.leaves, 0)
  assert.equal(saved.water, 3)
  assert.equal(saved.armor, 1)
  assert.equal(questPages(saved, p).length, 1)
  assert.match(questPages(saved, p)[0][0], /완료/)
})

test('Oribe wants a completed whisked tea after meeting, not a selected tea or a previous cup', () => {
  const j = fresh(), p = { ground: 1 }
  drink(j, 1, 'matcha')
  questTalk(1, j, p)
  assert.match(questHint(1, j, p), /격불/)
  drink(j, 1, 'green')
  assert.match(questHint(1, j, p), /격불/)
  drink(j, 1, 'matcha')
  assert.match(questTalk(1, j, p)[1][1], /녹유/)
  assert.equal(j.questDone[1], true)
})

test('potter requires a spring visit and a mountain oolong, in order', () => {
  const j = fresh(), p = { ground: 2 }
  questTalk(2, j, p)
  drink(j, 2, 'oolong')
  assert.match(questHint(2, j, p), /돌샘/)
  gather({ ground: 5, ...places[5].spring }, j)
  drink(j, 5, 'oolong')
  assert.match(questHint(2, j, p), /솔바람뜰/)
  drink(j, 2, 'oolong')
  assert.match(questTalk(2, j, p)[1][1], /깨지지 않은 실패작/)
})

test('the fox remembers a pair of green teas brewed on different islands', () => {
  const j = fresh(), p = { ground: 4 }
  j.hp = 2
  questTalk(4, j, p)
  drink(j, 0, 'green')
  assert.match(questHint(4, j, p), /약초섬/)
  drink(j, 4, 'green')
  drink(j, 4, 'green')
  assert.match(questHint(4, j, p), /다른 섬/)
  drink(j, 0, 'green')
  assert.match(questHint(4, j, { ground: 0 }), /약초섬/)
  questTalk(4, j, p)
  questTalk(4, j, p)
  assert.equal(j.hp, 6)
  assert.equal(j.leaves, 3)
  assert.match(questPages(j, p)[0][1], /편지/)
})
