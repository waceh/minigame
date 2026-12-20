// 삼국지 랜덤 디펜스 멀티 중계: 방 하나의 규칙 (Node와 Cloudflare가 함께 쓴다)
// 게임 진행은 모든 브라우저가 같은 시뮬레이션을 돌리는 락스텝 방식이다.
// 서버는 0.1초마다 그동안 받은 명령을 "턴"으로 묶어 모두에게 똑같이 보낸다.
export const MAX_PLAYERS = 2
export const TURN_MS = 100

export class Room {
  constructor(code, onEmpty) {
    this.code = code
    this.onEmpty = onEmpty
    this.players = []        // {seat, name, send, alive}
    this.started = false
    this.turn = 0
    this.pending = []        // [seat, cmd]
    this.timer = null
    this.hashes = new Map()  // turn -> {seat: hash}
    this.diff = 1
  }

  info() {
    return this.players.filter(p => p.alive).map(p => ({ seat: p.seat, name: p.name, host: p.seat === this.host() }))
  }

  host() {
    const alive = this.players.filter(p => p.alive)
    return alive.length ? Math.min(...alive.map(p => p.seat)) : -1
  }

  broadcast(msg) {
    const s = JSON.stringify(msg)
    for (const p of this.players) if (p.alive) p.send(s)
  }

  join(name, send) {
    if (this.started) return { error: '이미 시작한 방입니다' }
    const used = new Set(this.players.filter(p => p.alive).map(p => p.seat))
    if (used.size >= MAX_PLAYERS) return { error: '방이 가득 찼습니다 (2명)' }
    let seat = 0
    while (used.has(seat)) seat++
    this.players = this.players.filter(p => p.alive)
    const p = { seat, name: String(name || `장수${seat + 1}`).slice(0, 8), send, alive: true }
    this.players.push(p)
    send(JSON.stringify({ t: 'joined', room: this.code, seat }))
    this.broadcast({ t: 'lobby', players: this.info(), diff: this.diff })
    return { player: p }
  }

  leave(p) {
    if (!p.alive) return
    p.alive = false
    if (this.started) {
      this.pending.push([p.seat, ['leave']])
      this.broadcast({ t: 'left', seat: p.seat, name: p.name })
    } else {
      this.broadcast({ t: 'lobby', players: this.info(), diff: this.diff })
    }
    if (!this.players.some(q => q.alive)) {
      this.stop()
      this.onEmpty?.()
    }
  }

  message(p, raw) {
    let m
    try { m = JSON.parse(raw) } catch { return }
    if (!m || typeof m !== 'object') return
    switch (m.t) {
      case 'diff':
        if (!this.started && p.seat === this.host()) {
          this.diff = Math.max(0, Math.min(2, m.diff | 0))
          this.broadcast({ t: 'lobby', players: this.info(), diff: this.diff })
        }
        break
      case 'start':
        if (p.seat === this.host()) this.start()
        break
      case 'cmd':
        if (this.started && Array.isArray(m.c) && JSON.stringify(m.c).length < 2000) this.pending.push([p.seat, m.c])
        break
      case 'hash':
        this.checkHash(p.seat, m.n | 0, String(m.h))
        break
      case 'ping':
        p.send(JSON.stringify({ t: 'pong', at: m.at }))
        break
    }
  }

  start() {
    // 방장이 결과 화면에서 다시 시작할 수도 있다
    this.stop()
    this.pending = []
    this.hashes.clear()
    this.started = true
    const seed = Math.floor(Math.random() * 2147483647)
    const seats = this.players.filter(p => p.alive).map(p => ({ seat: p.seat, name: p.name }))
    this.broadcast({ t: 'start', seed, diff: this.diff, seats })
    this.turn = 0
    this.timer = setInterval(() => this.tick(), TURN_MS)
  }

  tick() {
    const cmds = this.pending
    this.pending = []
    this.broadcast({ t: 'turn', n: this.turn, c: cmds })
    this.turn++
  }

  stop() {
    if (this.timer) clearInterval(this.timer)
    this.timer = null
  }

  checkHash(seat, n, h) {
    let m = this.hashes.get(n)
    if (!m) { m = {}; this.hashes.set(n, m) }
    m[seat] = h
    const vals = Object.values(m)
    if (vals.length >= 2 && new Set(vals).size > 1 && !m.reported) {
      m.reported = true
      this.broadcast({ t: 'desync', n })
    }
    if (this.hashes.size > 50) {
      const oldest = Math.min(...this.hashes.keys())
      this.hashes.delete(oldest)
    }
  }
}

const LETTERS = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'
export function makeCode(taken) {
  for (;;) {
    let c = ''
    for (let i = 0; i < 4; i++) c += LETTERS[Math.floor(Math.random() * LETTERS.length)]
    if (!taken(c)) return c
  }
}
