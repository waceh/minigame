extends SceneTree
# 실제 중계 서버로 두 게임을 붙여 보는 검사 (사람 대신 봇이 조작)
# godot --headless --script tests/net_client.gd -- create|join 코드파일 결과파일
var game
var role := ""
var code_file := ""
var out_file := ""
var t := 0.0
var started := false
var hashes := {}
var bot_t := 0.0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	role = args[0]
	code_file = args[1]
	out_file = args[2]
	call_deferred("prep")

func prep() -> void:
	game = load("res://main.tscn").instantiate()
	game.persist = false
	root.add_child(game)
	if role == "create":
		game.net.create_room()

func _process(dt: float) -> bool:
	t += dt
	var net = game.net
	if role == "create" and net.state == "lobby" and not FileAccess.file_exists(code_file):
		var f := FileAccess.open(code_file, FileAccess.WRITE)
		f.store_string(net.room)
		f.close()
	if role == "join" and net.state == "idle" and FileAccess.file_exists(code_file):
		net.join_room(FileAccess.get_file_as_string(code_file))
	if role == "create" and net.state == "lobby" and net.players.size() >= 2 and not started:
		started = true
		net.start()
	if game.state == "play" and game.multi:
		bot_t -= dt
		if bot_t <= 0:
			bot_t = 0.3
			if game.gold >= 20 and game.units.size() < game.MAX_UNITS:
				game.issue(["summon"])
		# 턴 경계(그 턴의 걸음을 다 마친 뒤)에서만 잰다: 프레임 중간 값은 두 쪽이 다를 수 있다
		if game.last_turn > 0 and game.last_turn % 50 == 0 and game.turn_steps == 0:
			hashes[game.last_turn] = game.state_hash()
	if t > 40.0 or net.state == "closed":
		var f2 := FileAccess.open(out_file, FileAccess.WRITE)
		f2.store_string(JSON.stringify({"hashes": hashes, "turn": game.last_turn, "wave": game.wave, "units": game.units.size(),
			"others": game.seat_units(1 - game.local_seat).size(), "desync": game.desynced, "net": net.state, "err": net.error, "seat": game.local_seat}))
		f2.close()
		quit()
	return false
