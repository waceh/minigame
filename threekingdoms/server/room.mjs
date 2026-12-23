// 삼국지 랜덤 디펜스 멀티 중계: 방 하나의 규칙 (Node와 Cloudflare가 함께 쓴다)
// 게임 진행은 모든 브라우저가 같은 시뮬레이션을 돌리는 락스텝 방식이다.
// 서버는 0.1초마다 그동안 받은 명령을 "턴"으로 묶어 모두에게 똑같이 보낸다.
export const MAX_PLAYERS = 2
export const TURN_MS = 100
export const GRACE_MS = 60000   // 모두 끊겼을 때 방을 남겨 두는 시간
const BATCH_TURNS = 300         // 놓친 턴을 한 번에 보내는 양 (브라우저 수신 버퍼보다 작게)
const BATCH_CHARS = 16000
const NO_CMDS = []

export class Room {
  constructor(code, onEmpty) {
    this.code = code
    this.onEmpty = onEmpty
    this.players = []        // {seat, name, token, send, close, conn, alive}
    this.started = false
    this.game = 0            // 이 방에서 몇 번째 판인지
    this.turn = 0
    this.log = []            // 이 판의 모든 턴 (돌아온 사람이 따라잡는 데 쓴다)
    this.startMsg = null
    this.pending = []        // [seat, cmd]
    this.timer = null
    this.grace = null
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

  lobby() {
    this.broadcast({ t: 'lobby', players: this.info(), diff: this.diff })
  }

  // back: {token, game, from} 이 있으면 하던 판의 제자리로 돌아온다
  join(name, send, close, back) {
    if (back?.token) return this.rejoin(send, close, back)
    if (this.started) return { error: '이미 시작한 방입니다' }
    const used = new Set(this.players.filter(p => p.alive).map(p => p.seat))
    if (used.size >= MAX_PLAYERS) return { error: '방이 가득 찼습니다 (2명)' }
    let seat = 0
    while (used.has(seat)) seat++
    this.players = this.players.filter(p => p.alive)
    const p = { seat, name: String(name || `장수${seat + 1}`).slice(0, 8), token: makeToken(), send, close, conn: 1, alive: true }
    this.players.push(p)
    send(JSON.stringify({ t: 'joined', room: this.code, seat, token: p.token }))
    this.lobby()
    return { player: p, conn: p.conn }
  }

  rejoin(send, close, { token, game, from }) {
    const p = this.players.find(q => q.token === token)
    if (!this.started || !p) return { error: '돌아갈 자리가 없습니다. 판이 끝났거나 새로 시작했습니다' }
    // 끊긴 줄 모르던 옛 연결이 남아 있으면 새 연결로 바꾼다
    const old = p.alive ? { send: p.send, close: p.close } : null
    p.send = send
    p.close = close
    p.conn++
    p.alive = true
    // 다른 창이 이어받은 것이면 옛 창은 다시 붙으려 하지 않아야 한다 (서로 밀어내기 방지)
    if (old) {
      old.send(JSON.stringify({ t: 'replaced' }))
      old.close?.()
    }
    clearTimeout(this.grace)
    this.grace = null
    send(JSON.stringify({ t: 'joined', room: this.code, seat: p.seat, token, back: true }))
    from = Number(from)
    if (Number(game) !== this.game || !Number.isInteger(from) || from < 0 || from > this.turn) {
      // 그 사이 새 판이 시작됐다: 처음부터 받는다
      send(this.startMsg)
      from = 0
    }
    this.sendTurns(send, from)
    this.pending.push([p.seat, ['back']])
    this.lobby()
    this.run()
    return { player: p, conn: p.conn }
  }

  sendTurns(send, from) {
    let batch = []
    let size = 0
    let first = from
    const flush = () => {
      if (batch.length) send(`{"t":"turns","n":${first},"to":${this.turn},"c":[${batch.join(',')}]}`)
      first += batch.length
      batch = []
      size = 0
    }
    for (let n = from; n < this.turn; n++) {
      const s = JSON.stringify(this.log[n])
      if (batch.length >= BATCH_TURNS || size + s.length > BATCH_CHARS) flush()
      batch.push(s)
      size += s.length + 1
    }
    flush()
  }

  // 연결이 끊겼다. 판이 진행 중이면 자리를 남겨 둔다
  leave(p, conn = p.conn) {
    if (!p.alive || conn !== p.conn) return
    p.alive = false
    if (this.started) {
      this.pending.push([p.seat, ['lost']])
      this.lobby()
      if (!this.players.some(q => q.alive)) {
        this.stop()
        this.grace = setTimeout(() => this.end(), GRACE_MS)
      }
    } else {
      this.lobby()
      if (!this.players.some(q => q.alive)) this.end()
    }
  }

  // '방 나가기'를 눌렀다. 자리를 비우고, 돌아올 수 없다
  quit(p) {
    p.alive = false
    this.players = this.players.filter(q => q !== p)
    if (this.started) {
      this.pending.push([p.seat, ['leave']])
      this.broadcast({ t: 'left', seat: p.seat, name: p.name })
    }
    this.lobby()
    if (this.players.some(q => q.alive)) return
    this.stop()
    clearTimeout(this.grace)
    if (this.players.length) this.grace = setTimeout(() => this.end(), GRACE_MS)
    else this.end()
  }

  end() {
    this.stop()
    clearTimeout(this.grace)
    this.players = []
    this.onEmpty?.()
  }

  message(p, raw, conn = p.conn) {
    if (!p.alive || conn !== p.conn) return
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
      case 'leave':
        this.quit(p)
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
    this.game++
    this.log = []
    // 끊긴 채 새 판이 시작되면 그 자리는 비운다
    this.players = this.players.filter(p => p.alive)
    const seed = Math.floor(Math.random() * 2147483647)
    const seats = this.players.map(p => ({ seat: p.seat, name: p.name }))
    this.startMsg = JSON.stringify({ t: 'start', seed, diff: this.diff, seats, game: this.game })
    for (const p of this.players) p.send(this.startMsg)
    this.turn = 0
    this.run()
  }

  run() {
    if (!this.timer) this.timer = setInterval(() => this.tick(), TURN_MS)
  }

  tick() {
    const cmds = this.pending.length ? this.pending : NO_CMDS
    this.pending = []
    this.log.push(cmds)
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

function makeToken() {
  if (globalThis.crypto?.randomUUID) return globalThis.crypto.randomUUID()
  return Math.random().toString(36).slice(2) + Math.random().toString(36).slice(2)
}

const LETTERS = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'
export function makeCode(taken) {
  for (;;) {
    let c = ''
    for (let i = 0; i < 4; i++) c += LETTERS[Math.floor(Math.random() * LETTERS.length)]
    if (!taken(c)) return c
  }
}

// 접속 주소에서 하던 판으로 돌아오는 정보를 읽는다 (?join=ABCD&token=...&game=1&from=1234)
export function backInfo(params) {
  const token = params.get('token')
  return token ? { token, game: params.get('game'), from: params.get('from') } : null
}
