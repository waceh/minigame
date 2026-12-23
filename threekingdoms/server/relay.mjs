// 로컬/일반 서버용 중계 (의존성 없음, Node 18+)
// 실행: node server/relay.mjs  (PORT 환경변수, 기본 8787)
// 접속: ws://주소:8787/?create=1&name=이름  또는  ?join=ABCD&name=이름
import http from 'node:http'
import crypto from 'node:crypto'
import { Room, makeCode, backInfo } from './room.mjs'

const PORT = Number(process.env.PORT || 8787)
const rooms = new Map()

const server = http.createServer((req, res) => {
  res.writeHead(200, { 'content-type': 'text/plain; charset=utf-8', 'access-control-allow-origin': '*' })
  res.end(`threekingdoms relay · rooms ${rooms.size}\n`)
})

server.on('upgrade', (req, socket) => {
  const key = req.headers['sec-websocket-key']
  if (!key) return socket.destroy()
  const accept = crypto.createHash('sha1').update(key + '258EAFA5-E914-47DA-95CA-C5AB0DC85B11').digest('base64')
  socket.write('HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\n' + `Sec-WebSocket-Accept: ${accept}\r\n\r\n`)
  socket.setNoDelay(true)
  const url = new URL(req.url, 'http://x')
  const send = (text) => { if (!socket.destroyed) socket.write(frame(Buffer.from(text))) }
  let room
  if (url.searchParams.get('create')) {
    const code = makeCode(c => rooms.has(c))
    room = new Room(code, () => rooms.delete(code))
    rooms.set(code, room)
  } else {
    room = rooms.get(String(url.searchParams.get('join') || '').toUpperCase())
    if (!room) { send(JSON.stringify({ t: 'error', msg: '방을 찾을 수 없습니다' })); return closeSoon(socket) }
  }
  const r = room.join(url.searchParams.get('name'), send, () => socket.end(), backInfo(url.searchParams))
  if (r.error) { send(JSON.stringify({ t: 'error', msg: r.error })); return closeSoon(socket) }
  const player = r.player
  let buf = Buffer.alloc(0)
  socket.on('data', (chunk) => {
    buf = Buffer.concat([buf, chunk])
    for (;;) {
      const f = parse(buf)
      if (!f) break
      buf = buf.subarray(f.len)
      if (f.op === 8) { socket.end(); return }
      if (f.op === 9) { socket.write(frame(f.data, 10)); continue }
      if (f.op === 1) room.message(player, f.data.toString('utf8'), r.conn)
    }
  })
  const gone = () => room.leave(player, r.conn)
  socket.on('close', gone)
  socket.on('error', gone)
})

function closeSoon(socket) { setTimeout(() => socket.end(), 200) }

function frame(data, op = 1) {
  const n = data.length
  let head
  if (n < 126) head = Buffer.from([0x80 | op, n])
  else if (n < 65536) { head = Buffer.alloc(4); head[0] = 0x80 | op; head[1] = 126; head.writeUInt16BE(n, 2) }
  else { head = Buffer.alloc(10); head[0] = 0x80 | op; head[1] = 127; head.writeBigUInt64BE(BigInt(n), 2) }
  return Buffer.concat([head, data])
}

function parse(b) {
  if (b.length < 2) return null
  const op = b[0] & 15
  const masked = b[1] & 128
  let n = b[1] & 127
  let o = 2
  if (n === 126) { if (b.length < 4) return null; n = b.readUInt16BE(2); o = 4 }
  else if (n === 127) { if (b.length < 10) return null; n = Number(b.readBigUInt64BE(2)); o = 10 }
  const mask = masked ? b.subarray(o, o + 4) : null
  if (masked) o += 4
  if (b.length < o + n) return null
  const data = Buffer.from(b.subarray(o, o + n))
  if (mask) for (let i = 0; i < n; i++) data[i] ^= mask[i & 3]
  return { op, data, len: o + n }
}

server.listen(PORT, () => console.log(`relay listening on ${PORT}`))
