// Cloudflare Workers + Durable Objects 중계 (무료 요금제에서 동작)
// 방 하나가 Durable Object 하나다. 배포: server/cloudflare 에서 npx wrangler deploy
import { Room, makeCode, backInfo } from '../room.mjs'

export default {
  async fetch(req, env) {
    const url = new URL(req.url)
    if (req.headers.get('Upgrade') !== 'websocket') {
      return new Response('threekingdoms relay\n', { headers: { 'access-control-allow-origin': '*' } })
    }
    let code = String(url.searchParams.get('join') || '').toUpperCase()
    if (url.searchParams.get('create')) code = makeCode(() => false)
    if (!/^[A-Z0-9]{4}$/.test(code)) return new Response('bad room', { status: 400 })
    const stub = env.ROOMS.get(env.ROOMS.idFromName(code))
    const u = new URL(req.url)
    u.searchParams.set('code', code)
    return stub.fetch(new Request(u, req))
  },
}

export class RoomObject {
  constructor(state) {
    this.state = state
    this.room = null
  }

  async fetch(req) {
    const url = new URL(req.url)
    const code = url.searchParams.get('code')
    const create = !!url.searchParams.get('create')
    const pair = new WebSocketPair()
    const [client, ws] = Object.values(pair)
    ws.accept()
    const send = (s) => { try { ws.send(s) } catch {} }
    if (!this.room) {
      if (!create) {
        send(JSON.stringify({ t: 'error', msg: '방을 찾을 수 없습니다' }))
        setTimeout(() => ws.close(), 200)
        return new Response(null, { status: 101, webSocket: client })
      }
      this.room = new Room(code, () => { this.room = null })
    } else if (create) {
      send(JSON.stringify({ t: 'error', msg: '방 코드가 겹쳤습니다. 다시 만들어 주세요' }))
      setTimeout(() => ws.close(), 200)
      return new Response(null, { status: 101, webSocket: client })
    }
    const room = this.room
    const r = room.join(url.searchParams.get('name'), send, () => { try { ws.close() } catch {} }, backInfo(url.searchParams))
    if (r.error) {
      send(JSON.stringify({ t: 'error', msg: r.error }))
      setTimeout(() => ws.close(), 200)
      return new Response(null, { status: 101, webSocket: client })
    }
    ws.addEventListener('message', (e) => room.message(r.player, typeof e.data === 'string' ? e.data : '', r.conn))
    const gone = () => room.leave(r.player, r.conn)
    ws.addEventListener('close', gone)
    ws.addEventListener('error', gone)
    return new Response(null, { status: 101, webSocket: client })
  }
}
