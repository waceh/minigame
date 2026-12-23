extends Node
# 멀티 접속: 중계 서버(server/)와 웹소켓으로 이야기한다.
# 서버는 0.1초마다 모두의 명령을 한 "턴"으로 묶어 보내고, 모든 브라우저가 같은 순서로 실행한다(락스텝).

# 배포한 중계 서버 주소. 웹에서는 web/index.html의 window.TK_SERVER나 주소창 ?server= 로 바꿀 수 있다.
const DEFAULT_SERVER := "ws://127.0.0.1:8787"
const NAMES := ["청룡", "백호", "주작", "현무", "기린", "봉황", "해태", "비휴", "적토", "절영"]

var game
var ws: WebSocketPeer
var state := "idle"      # idle / connecting / lobby / game / back(끊겨서 돌아가는 중) / closed
var room := ""
var seat := -1
var players: Array = []
var diff := 1
var error := ""
var my_name := ""
var ping_ms := 0
var _ping_t := 0.0
var _was_open := false

# 재접속: 서버가 준 표(token)로 하던 판의 제자리에 돌아간다. 표를 안 주는 옛 서버면 예전처럼 끊기면 끝난다
const SILENT_LIMIT := 6.0     # 게임 중에는 턴이 0.1초마다 온다. 이만큼 조용하면 끊긴 것으로 본다
const BACK_LIMIT := 120.0     # 이만큼 해 보고 안 되면 그만둔다
const CONNECT_LIMIT := 8.0
var token := ""
var game_no := 0
var saved := {}               # 새로고침 뒤 돌아갈 때: 저장해 둔 판 (game.multi_info())
var _silent := 0.0
var _back_t := 0.0
var _retry_t := 0.0
var _tries := 0
var _refused := false

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	my_name = "%s%d" % [NAMES[rng.randi_range(0, NAMES.size() - 1)], rng.randi_range(10, 99)]

func server_url() -> String:
	if OS.has_feature("web"):
		var js := "(function(){try{var q=new URLSearchParams(location.search).get('server')||new URLSearchParams(parent.location.search).get('server');if(q)return q;}catch(e){}" + \
			"if(window.TK_SERVER)return window.TK_SERVER;try{if(parent.TK_SERVER)return parent.TK_SERVER;}catch(e){}" + \
			"var h=location.hostname;if(h==='localhost'||h==='127.0.0.1'||/^192\\.168\\./.test(h)||/^10\\./.test(h))return 'ws://'+h+':8787';return '';})()"
		var v = JavaScriptBridge.eval(js, true)
		return String(v) if v != null else ""
	return OS.get_environment("TK_SERVER") if OS.get_environment("TK_SERVER") != "" else DEFAULT_SERVER

func url_room() -> String:
	"""공유 링크(?room=ABCD)로 들어왔으면 그 방 코드"""
	if not OS.has_feature("web"):
		return ""
	var v = JavaScriptBridge.eval("(function(){try{return new URLSearchParams(parent.location.search).get('room')||new URLSearchParams(location.search).get('room')||'';}catch(e){return new URLSearchParams(location.search).get('room')||'';}})()", true)
	return String(v).to_upper() if v != null else ""

func share_link() -> String:
	if not OS.has_feature("web"):
		return room
	var v = JavaScriptBridge.eval("(function(){try{var u=new URL(parent.location.href);u.searchParams.set('room','%s');return u.toString();}catch(e){return '';}})()" % room, true)
	return String(v) if v != null else room

func copy_link() -> bool:
	var link := share_link()
	if OS.has_feature("web"):
		JavaScriptBridge.eval("try{navigator.clipboard.writeText(%s)}catch(e){}" % JSON.stringify(link))
	else:
		DisplayServer.clipboard_set(link)
	return link != ""

func create_room() -> void:
	_open("create=1")

func join_room(code: String) -> void:
	_open("join=%s" % code.strip_edges().to_upper())

func _open(params: String) -> void:
	leave()
	error = ""
	if server_url() == "":
		state = "closed"
		error = "멀티 서버 주소가 아직 설정되지 않았습니다"
		return
	if not _connect(params):
		state = "closed"
		error = "서버에 연결할 수 없습니다"
		return
	state = "connecting"

func _connect(params: String) -> bool:
	ws = WebSocketPeer.new()
	# 화면을 안 보는 동안 쌓이는 턴과, 돌아왔을 때 한꺼번에 받는 턴이 넘치지 않게 (기본 64KB)
	ws.inbound_buffer_size = 1 << 20
	ws.max_queued_packets = 16384
	_was_open = false
	if ws.connect_to_url("%s/?%s&name=%s" % [server_url().trim_suffix("/"), params, my_name.uri_encode()]) != OK:
		ws = null
		return false
	return true

func _drop() -> void:
	if ws:
		ws.close()
		ws.poll()
	ws = null

func leave() -> void:
	"""방에서 나온다. 이어져 있을 때 나오면 자리를 비우고, 끊긴 상태였다면 나중에 돌아갈 수 있게 둔다"""
	if state in ["game", "lobby"] and ws and ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		send({"t": "leave"})
		if state == "game":
			game.clear_multi()
	lobby_ticket("")
	_drop()
	state = "idle"
	room = ""
	seat = -1
	players = []
	token = ""
	saved = {}

# ───────────── 재접속 ─────────────
func go_back() -> void:
	"""연결이 끊겼거나 턴을 놓쳤다: 받을 차례인 턴부터 다시 받는다"""
	_drop()
	state = "back"
	_back_t = 0.0
	_retry_t = 0.0
	_tries = 0
	_refused = false

func resume(info: Dictionary) -> void:
	"""새로고침한 뒤 저장해 둔 판으로 돌아간다"""
	leave()
	error = ""
	saved = info
	room = String(info.room)
	seat = int(info.seat)
	token = String(info.token)
	game_no = int(info.game)
	go_back()

func in_lobby() -> bool:
	"""아직 시작하지 않은 방인지 (끊겨서 돌아가는 중에도)"""
	return game_no == 0 and saved.is_empty()

func lobby_ticket(v = null) -> String:
	"""대기실 표 '코드|자리|token': 초대 링크를 보내러 간 사이 폰이 탭을 새로 불러와도 돌아온다 (탭마다 따로)"""
	if not OS.has_feature("web") or not game.persist:
		return ""
	if v != null:
		JavaScriptBridge.eval("try{sessionStorage.setItem('tk.lobby',%s)}catch(e){}" % JSON.stringify(v), true)
		return v
	var got = JavaScriptBridge.eval("(function(){try{return sessionStorage.getItem('tk.lobby')||''}catch(e){return ''}})()", true)
	return String(got) if got != null else ""

func resume_lobby(ticket: String) -> bool:
	var p := ticket.split("|")
	if p.size() != 3 or server_url() == "":
		return false
	leave()
	error = ""
	room = p[0]
	seat = int(p[1])
	token = p[2]
	game_no = 0
	go_back()
	return true

func _back_process(dt: float) -> void:
	_back_t += minf(dt, 0.5)   # 화면을 안 보는 동안은 세지 않는다
	_retry_t -= minf(dt, 0.5)
	if ws and ws.get_ready_state() == WebSocketPeer.STATE_CLOSED:
		ws = null
	if _refused and in_lobby():
		# 남겨 둔 자리가 없어졌다: 방이 아직 있으면 새로 들어간다
		join_room(room)
	elif _refused:
		_give_up(error)
		game.clear_multi()
	elif _back_t > BACK_LIMIT:
		_give_up("다시 연결하지 못했습니다. 타이틀의 멀티에서 돌아갈 수 있습니다")
	elif _retry_t <= 0.0:
		_drop()
		_tries += 1
		_retry_t = CONNECT_LIMIT
		_connect("join=%s&token=%s&game=%d&from=%d" % [room, token, game_no, int(saved.turn) if not saved.is_empty() else (0 if in_lobby() else game.next_turn)])
	elif ws == null:
		_retry_t = minf(_retry_t, minf(_tries, 3.0))

func _give_up(msg: String) -> void:
	_drop()
	lobby_ticket("")
	state = "closed"
	error = msg
	saved = {}
	game.on_net_closed(msg)

func send(d: Dictionary) -> void:
	if ws and ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		ws.send_text(JSON.stringify(d))

func is_host() -> bool:
	for p in players:
		if int(p.seat) == seat:
			return bool(p.get("host", false))
	return false

func anyone_away() -> bool:
	return players.any(func(p): return bool(p.get("away", false)))

func set_diff(d: int) -> void:
	send({"t": "diff", "diff": d})

func start() -> void:
	send({"t": "start"})

func _process(dt: float) -> void:
	if state == "back":
		_back_process(dt)
	if ws == null:
		return
	ws.poll()
	var st := ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		_was_open = true
		_ping_t -= dt
		if _ping_t <= 0:
			_ping_t = 2.0
			send({"t": "ping", "at": Time.get_ticks_msec()})
	_silent += minf(dt, 0.5)
	while ws and ws.get_available_packet_count() > 0:
		_silent = 0.0
		var m = JSON.parse_string(ws.get_packet().get_string_from_utf8())
		if m is Dictionary:
			handle(m)
	if state in ["game", "lobby"] and token != "":
		if ws and (st == WebSocketPeer.STATE_CLOSED or _silent > SILENT_LIMIT):
			go_back()
		return
	if state != "back" and ws and st == WebSocketPeer.STATE_CLOSED:
		var was := state
		ws = null
		if was == "game":
			game.on_net_closed("서버와 연결이 끊겼습니다")
		if error == "":
			error = "서버와 연결이 끊겼습니다" if _was_open else "서버에 연결할 수 없습니다"
		state = "closed"

func handle(m: Dictionary) -> void:
	match String(m.get("t", "")):
		"joined":
			room = String(m.room)
			seat = int(m.seat)
			token = String(m.get("token", ""))
			_silent = 0.0
			if m.get("back", false) and m.get("lobby", false):
				state = "lobby"
				error = ""
			elif m.get("back", false):
				state = "game"
				error = ""
				if not saved.is_empty():
					game.restore_multi(saved)
					saved = {}
			else:
				state = "lobby"
				game_no = 0
				if token != "":
					lobby_ticket("%s|%d|%s" % [room, seat, token])
		"lobby":
			players = m.players
			diff = int(m.get("diff", 1))
		"start":
			state = "game"
			game_no = int(m.get("game", 0))
			lobby_ticket("")
			var list: Array = []
			for d in m.seats:
				list.append({"seat": int(d.seat), "name": String(d.name)})
			game.start_multi(int(m.seed), int(m.diff), list, seat)
		"turn":
			game.on_turn(int(m.n), m.c)
		"turns":
			# 놓친 턴 묶음
			for i in range(m.c.size()):
				game.on_turn(int(m.n) + i, m.c[i])
		"replaced":
			_give_up("다른 창에서 이 판을 이어받았습니다")
		"left":
			pass
		"desync":
			if game.hud and not game.desynced:
				game.desynced = true
				game.hud.toast("경고: 화면이 서로 어긋났습니다 (턴 %d)" % int(m.n), Color("ff9a8a"))
		"pong":
			ping_ms = Time.get_ticks_msec() - int(m.at)
		"error":
			error = String(m.msg)
			_refused = state == "back"
