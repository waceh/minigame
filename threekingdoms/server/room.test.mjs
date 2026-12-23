// 방 규칙 검사: node --test threekingdoms/server/room.test.mjs
import test from 'node:test'
import assert from 'node:assert/strict'
import { Room, GRACE_MS } from './room.mjs'

function peer() {
  const got = []
  const p = { got, closed: false, send: s => got.push(JSON.parse(s)), close: () => { p.closed = true } }
  p.of = t => got.filter(m => m.t === t)
  return p
}
function setup(t) {
  t.mock.timers.enable({ apis: ['setInterval', 'setTimeout'] })
  let ended = 0
  const room = new Room('ABCD', () => ended++)
  const a = peer(), b = peer()
  a.r = room.join('가', a.send, a.close)
  b.r = room.join('나', b.send, b.close)
  room.message(a.r.player, '{"t":"start"}', a.r.conn)
  return { room, a, b, tick: n => t.mock.timers.tick(n * 100), ended: () => ended }
}
const back = (room, who, from, game = 1) => {
  const c = peer()
  c.r = room.join('', c.send, c.close, { token: who.of('joined')[0].token, game, from })
  return c
}
const flat = c => c.of('turns').flatMap(m => m.c)

test('끊긴 사람은 놓친 턴을 빠짐없이 받고 제자리로 돌아온다', t => {
  const { room, a, b, tick } = setup(t)
  tick(10)
  room.leave(b.r.player, b.r.conn)
  room.message(a.r.player, '{"t":"cmd","c":["summon"]}', a.r.conn)
  tick(1000)
  const c = back(room, b, 10)
  assert.equal(c.of('joined')[0].seat, 1)
  assert.equal(c.of('start').length, 0)
  assert.equal(c.of('turns')[0].n, 10)
  assert.equal(flat(c).length, 1000)
  assert.deepEqual(flat(c)[0], [[1, ['lost']], [0, ['summon']]])
  let next = 10
  for (const m of c.of('turns')) { assert.equal(m.n, next); next += m.c.length }
  tick(1)
  assert.equal(c.of('turn')[0].n, 1010)
  assert.deepEqual(c.of('turn')[0].c, [[1, ['back']]])
  assert.deepEqual(a.of('turn').at(-1), c.of('turn')[0])
})

test('모두 끊기면 멈췄다가, 시간 안에 오면 이어지고 지나면 방을 없앤다', t => {
  const { room, a, b, tick, ended } = setup(t)
  tick(5)
  room.leave(a.r.player, a.r.conn)
  room.leave(b.r.player, b.r.conn)
  tick(100)
  assert.equal(room.turn, 5)
  const c = back(room, a, 5)
  tick(3)
  assert.equal(c.of('turn').at(-1).n, 7)
  room.leave(c.r.player, c.r.conn)
  t.mock.timers.tick(GRACE_MS)
  assert.equal(ended(), 1)
  assert.ok(back(room, a, 5).r.error)
})

test('살아 있는 옛 연결은 새 연결로 바뀌고, 옛 연결의 신호는 무시한다', t => {
  const { room, b, tick } = setup(t)
  tick(5)
  const c = back(room, b, 5)
  assert.ok(b.closed)
  assert.equal(b.of('replaced').length, 1)
  assert.equal(c.of('replaced').length, 0)
  room.leave(b.r.player, b.r.conn)
  room.message(b.r.player, '{"t":"cmd","c":["summon"]}', b.r.conn)
  assert.ok(c.r.player.alive)
  tick(1)
  assert.deepEqual(c.of('turn')[0].c, [[1, ['back']]])
})

test('방 나가기를 누르면 돌아올 수 없고, 남은 사람이 방장이 된다', t => {
  const { room, a, b, tick } = setup(t)
  room.message(a.r.player, '{"t":"leave"}', a.r.conn)
  tick(1)
  assert.deepEqual(b.of('turn')[0].c, [[0, ['leave']]])
  assert.equal(b.of('lobby').at(-1).players[0].host, true)
  assert.ok(back(room, a, 0).r.error)
})

test('그 사이 새 판이 시작됐으면 새 판을 처음부터 받는다', t => {
  const { room, a, b, tick } = setup(t)
  tick(50)
  room.message(a.r.player, '{"t":"start"}', a.r.conn)
  tick(8)
  const c = back(room, b, 50)
  assert.equal(c.of('start')[0].game, 2)
  assert.equal(c.of('turns')[0].n, 0)
  assert.equal(flat(c).length, 8)
})

test('틀린 표로는 남의 자리에 들어갈 수 없다', t => {
  const { room } = setup(t)
  assert.ok(room.join('', () => {}, () => {}, { token: 'x', game: 1, from: 0 }).error)
  assert.ok(room.join('다', () => {}, () => {}).error)
})
