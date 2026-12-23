# 삼국지 멀티 중계 서버

게임 규칙은 모두 브라우저에 있습니다. 이 서버는 방을 만들고, 0.1초마다 그동안 받은 명령을 한 "턴"으로 묶어 방 안의 모두에게 똑같이 보낼 뿐입니다(락스텝 중계). 방은 메모리에만 있고 저장하지 않습니다. 다만 Cloudflare 판은 시작 전 대기실에 아무도 이어져 있지 않으면 자리 정보(이름, 표)를 최대 5분 동안 저장소에 적어 둡니다. 끊긴 사람이 돌아와 따라잡을 수 있게 그 판의 모든 턴을 방이 살아 있는 동안 기억합니다. 서버를 다시 배포하면 진행 중인 방은 사라집니다.

| 파일 | 내용 |
| --- | --- |
| `room.mjs` | 방 규칙 (참가, 시작, 턴 묶기, 재접속, 동기화 검사). 아래 두 서버가 함께 씁니다 |
| `room.test.mjs` | 방 규칙 검사 (`node --test`) |
| `relay.mjs` | Node 서버. 의존성 없음 (Node 18 이상) |
| `cloudflare/` | Cloudflare Workers + Durable Objects 판. 무료 요금제로 상시 운영 |

## 로컬에서 해 보기

```sh
node threekingdoms/server/relay.mjs          # ws://127.0.0.1:8787
python3 -m http.server 8000                  # 저장소 루트에서
```

http://127.0.0.1:8000/threekingdoms.html 을 브라우저 탭 두 개로 열고, 한쪽에서 방을 만들고 다른 쪽에서 코드로 들어갑니다. 게임은 localhost에서 열리면 자동으로 `ws://(같은 주소):8787`에 붙습니다. 같은 와이파이의 다른 기기는 `http://(이 컴퓨터 IP):8000/threekingdoms.html` 로 들어오면 됩니다.

## 배포 (Cloudflare, 무료)

1. Cloudflare 계정을 만듭니다.
2. `cd threekingdoms/server/cloudflare && npx wrangler login && npx wrangler deploy`
3. 배포가 끝나면 `https://threekingdoms-relay.<계정>.workers.dev` 같은 주소가 나옵니다.
4. `threekingdoms/web/index.html`의 `window.TK_SERVER = ''`에 `wss://threekingdoms-relay.<계정>.workers.dev` 를 넣고 커밋합니다. (게임을 다시 내보낼 필요는 없습니다)

다른 곳(Render, Fly.io, 개인 서버)에 올릴 때는 `node relay.mjs`를 실행하고 `PORT` 환경변수로 포트를 정합니다. https 페이지에서는 `wss://` 주소여야 합니다.

시험 삼아 다른 서버를 쓰려면 주소창에 `?server=wss://...` 를 붙입니다.

## 메시지

| 방향 | 내용 |
| --- | --- |
| 접속 | `/?create=1&name=이름` 또는 `/?join=ABCD&name=이름` |
| 재접속 | `/?join=ABCD&token=표&game=판 번호&from=받을 차례인 턴` |
| 서버→ | `joined {room, seat, token, back, lobby}`, `lobby {players, diff}`, `start {seed, diff, seats, game}`, `turn {n, c: [[seat, 명령], ...]}`, `turns {n, to, c: [턴, ...]}` (놓친 턴 묶음), `left`, `replaced` (다른 창이 이 자리를 이어받음), `desync {n}`, `error {msg}` |
| →서버 | `diff {diff}`, `start` (방장), `cmd {c: 명령}`, `hash {n, h}` (50턴마다 상태 요약, 다르면 `desync`), `leave` (방 나가기), `ping` |
