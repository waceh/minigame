extends SceneTree
# 실제 중계 서버로 두 게임을 붙여 보는 검사 (사람 대신 봇이 조작)
# godot --headless --script tests/net_client.gd -- create|join 코드파일 결과파일 [drop|reload|lobby]
# lobby: 대기실에서 친구를 기다리다 끊긴다 (방장 쪽에서 쓴다)
# drop: 12초에 연결을 끊는다 / reload: 24초에 게임을 통째로 버리고 3초 뒤 새로 켜서 돌아간다
const RUN_TIME := 40.0
var game
var role := ""
var code_file := ""
var out_file := ""
var event := ""
var event_done := false
var reload_t := -1.0
var backs := 0
var was_back := false
var t := 0.0
var started := false
var hashes := {}
var bot_t := 0.0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	role = args[0]
	code_file = args[1]
	out_file = args[2]
	event = args[3] if args.size() > 3 else ""
	call_deferred("prep")

func boot() -> void:
	game = load("res://main.tscn").instantiate()
	game.persist = false
	game.multi_path = "user://tk_net_client_" + role + "_%d.dat"
	root.add_child(game)

func prep() -> void:
	boot()
	if role == "create":
		game.net.create_room()

func _process(dt: float) -> bool:
	t += dt
	if game == null:
		reload_t -= dt
		if reload_t <= 0:
			boot()
			game.net.resume(game.multi_info())
			was_back = true
		return false
	var net = game.net
	if role == "create" and net.state == "lobby" and event == "lobby" and not event_done:
		event_done = true
		net.ws.close()
	if role == "create" and net.state == "lobby" and (event != "lobby" or backs > 0) and not FileAccess.file_exists(code_file):
		var f := FileAccess.open(code_file, FileAccess.WRITE)
		f.store_string(net.room)
		f.close()
	if role == "join" and net.state == "idle" and FileAccess.file_exists(code_file):
		var code := FileAccess.get_file_as_string(code_file)
		if code.length() == 4:   # 다 써진 뒤에
			net.join_room(code)
	if role == "create" and net.state == "lobby" and net.players.size() >= 2 and not started:
		started = true
		net.start()
	if net.state == "back":
		was_back = true
	elif net.state in ["game", "lobby"] and was_back:
		was_back = false
		backs += 1
	if event == "drop" and t > 12.0 and not event_done:
		event_done = true
		net.ws.close()
	if event == "reload" and t > 24.0 and not event_done:
		event_done = true
		game.free()
		game = null
		reload_t = 3.0
		return false
	if game.state == "play" and game.multi:
		bot_t -= dt
		if bot_t <= 0:
			bot_t = 0.3
			if game.gold >= 20 and game.units.size() < game.MAX_UNITS:
				game.issue(["summon"])
		# 게임이 턴 경계에서 재어 서버로 보내는 값을 그대로 모은다 (50턴마다)
		if game.last_hash != "":
			hashes[game.last_turn / 50 * 50] = game.last_hash
	if t > RUN_TIME or net.state == "closed":
		var f2 := FileAccess.open(out_file, FileAccess.WRITE)
		f2.store_string(JSON.stringify({"hashes": hashes, "turn": game.last_turn, "wave": game.wave, "units": game.units.size(),
			"others": game.seat_units(1 - game.local_seat).size(), "desync": game.desynced, "net": net.state, "err": net.error, "seat": game.local_seat,
			"backs": backs, "names": game.seat_names}))
		f2.close()
		game.clear_multi()
		quit()
	return false
