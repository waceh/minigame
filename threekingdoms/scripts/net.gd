extends Node
# 멀티 접속: 중계 서버(server/)와 웹소켓으로 이야기한다.
# 서버는 0.1초마다 모두의 명령을 한 "턴"으로 묶어 보내고, 모든 브라우저가 같은 순서로 실행한다(락스텝).

# 배포한 중계 서버 주소. 웹에서는 web/index.html의 window.TK_SERVER나 주소창 ?server= 로 바꿀 수 있다.
const DEFAULT_SERVER := "ws://127.0.0.1:8787"
const NAMES := ["청룡", "백호", "주작", "현무", "기린", "봉황", "해태", "비휴", "적토", "절영"]

var game
var ws: WebSocketPeer
var state := "idle"      # idle / connecting / lobby / game / closed
var room := ""
var seat := -1
var players: Array = []
var diff := 1
var error := ""
var my_name := ""
var ping_ms := 0
var _ping_t := 0.0
var _was_open := false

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
	var base := server_url()
	error = ""
	if base == "":
		state = "closed"
		error = "멀티 서버 주소가 아직 설정되지 않았습니다"
		return
	ws = WebSocketPeer.new()
	var err := ws.connect_to_url("%s/?%s&name=%s" % [base.trim_suffix("/"), params, my_name.uri_encode()])
	if err != OK:
		state = "closed"
		error = "서버에 연결할 수 없습니다"
		return
	state = "connecting"
	_was_open = false
	room = ""
	seat = -1
	players = []

func leave() -> void:
	if ws:
		ws.close()
	ws = null
	state = "idle"
	room = ""
	seat = -1
	players = []

func send(d: Dictionary) -> void:
	if ws and ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		ws.send_text(JSON.stringify(d))

func is_host() -> bool:
	for p in players:
		if int(p.seat) == seat:
			return bool(p.get("host", false))
	return false

func set_diff(d: int) -> void:
	send({"t": "diff", "diff": d})

func start() -> void:
	send({"t": "start"})

func _process(dt: float) -> void:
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
	while ws and ws.get_available_packet_count() > 0:
		var m = JSON.parse_string(ws.get_packet().get_string_from_utf8())
		if m is Dictionary:
			handle(m)
	if ws and st == WebSocketPeer.STATE_CLOSED:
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
			state = "lobby"
		"lobby":
			players = m.players
			diff = int(m.get("diff", 1))
		"start":
			state = "game"
			var list: Array = []
			for d in m.seats:
				list.append({"seat": int(d.seat), "name": String(d.name)})
			game.start_multi(int(m.seed), int(m.diff), list, seat)
		"turn":
			game.on_turn(int(m.n), m.c)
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
