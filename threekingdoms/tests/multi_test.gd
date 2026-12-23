extends SceneTree
# 멀티 락스텝 검사: 같은 시드·같은 명령이면 두 게임이 끝까지 똑같아야 한다
const R = preload("res://scripts/roster.gd")
const D = preload("res://scripts/data.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func ok(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		print("FAIL: ", msg)

func make(seat_list: Array, me_seat: int):
	var g = load("res://main.tscn").instantiate()
	g.persist = false
	root.add_child(g)
	g.set_process(false)
	g.start_multi(12345, 1, seat_list, me_seat)
	return g

func bot_cmds(g, t: int) -> Array:
	"""모든 자리의 봇 명령 (g의 상태로 정한다)"""
	var out: Array = []
	for s in g.active:
		var gold: int = g.seat_val(s, "gold")
		var us: Array = g.seat_units(s)
		if gold >= 20 and us.size() < g.MAX_UNITS:
			out.append([s, ["summon"]])
		if t % 7 == s:
			for i in range(R.RECIPES.size()):
				g.switch_seat(s)
				var can: bool = g.can_craft(R.RECIPES[i])
				g.switch_seat(g.local_seat)
				if can:
					out.append([s, ["craft", i, -1]])
					break
		if t % 40 == 10 + s and us.size() > 3:
			out.append([s, ["move", [us[0].uid, us[1].uid], 400.0 + s * 10, 300.0, false]])
		if t % 90 == 30 and gold > 200:
			out.append([s, ["train", s % 3]])
		if not g.seat_val(s, "offers").is_empty() and t % 13 == s:
			out.append([s, ["boon", t % 3]])
		if t % 200 == 100 + s and gold > 120:
			out.append([s, ["give", 50]])
		if t % 333 == 50 + s and us.size() > 10:
			out.append([s, ["gift", us[-1].uid]])
		if t % 97 == s:
			out.append([s, ["ping", t % 4]])
		if t % 120 == 5 + s:
			out.append([s, ["auto_store", (t / 120) % 2 == 0]])
		var bl: Array = g.seat_bench(s)
		if t % 55 == 20 + s and bl.size() >= 2:
			out.append([s, ["deploy", [bl[0].uid, bl[1].uid], 300.0 + s * 40, 380.0]])
		if t % 61 == 9 + s and us.size() > 4:
			out.append([s, ["store", [us[2].uid, us[3].uid]]])
		if t % 150 == 60 + s:
			out.append([s, ["store_rank", 0]])
			out.append([s, ["altar_auto"]])
			out.append([s, ["spin"]])
			out.append([s, ["deploy_all"]])
	return out

func run() -> void:
	var seats := [{"seat": 0, "name": "가"}, {"seat": 1, "name": "나"}]
	var a = make(seats, 0)
	var b = make(seats, 1)
	ok(a.active == [0, 1] and a.multi, "두 자리")
	ok(a.enemy_cap() == b.enemy_cap() and a.enemy_cap() > 100, "적 한도가 인원만큼 늘어난다 (%d)" % a.enemy_cap())
	ok(a.next_seat(0) == 1 and a.next_seat(1) == 0, "서로의 칸으로 넘어간다")
	var transferred := false
	var mismatch := -1
	var t := 0
	a.multi_path = "user://tk_multi_test_%d.dat"
	a.net.token = "t"
	a.net.seat = 0
	var log: Array = []
	var snap := {}
	while t < 2400 and a.state == "play":
		var cmds := bot_cmds(a, t)
		log.append(cmds)
		if t == 1300:
			snap = a.multi_info()
		a.on_turn(t, cmds)
		b.on_turn(t, JSON.parse_string(JSON.stringify(cmds)))
		a.run_turns(0.1)
		b.run_turns(0.1)
		for e in a.enemies:
			if e.q != 0 and e.kind == "grunt" and e.uid % 4 == 1:
				pass
		if not transferred:
			for e in a.enemies:
				# 0번 칸에서 나온 적(같은 시각에 나온 넷 중 첫째)이 다른 칸에 있으면 넘어간 것
				if e.kind == "grunt" and e.q == 1 and int(e.uid) % 4 != 0 and e.d < 200:
					transferred = true
		if t % 50 == 0 and a.state_hash() != b.state_hash():
			mismatch = t
			break
		t += 1
	print("turns=%d wave=%d state=%s A=%s B=%s" % [t, a.wave, a.state, a.state_hash(), b.state_hash()])
	ok(mismatch < 0, "두 게임이 같은 상태를 유지한다 (어긋난 턴 %d)" % mismatch)
	ok(a.state_hash() == b.state_hash(), "마지막까지 같다")
	ok(a.wave >= 6, "게임이 진행된다 (%d진)" % a.wave)
	var per := []
	for s in a.active:
		per.append(a.seat_units(s).size())
	ok(per.min() > 5, "모든 자리에 장수가 있다 %s" % str(per))
	ok(a.seat_units(1).size() == b.units.size(), "B는 2P 자리를 불러 두고 있다")
	# 새로고침: 저장한 판에 놓친 턴만 돌리면 계속하던 쪽과 똑같아진다
	ok(int(snap.get("turn", -1)) == 1200, "20초마다 턴 경계에서 저장한다 (%s)" % str(snap.get("turn")))
	var r = load("res://main.tscn").instantiate()
	r.persist = false
	root.add_child(r)
	r.set_process(false)
	r.restore_multi(snap)
	ok(r.multi and r.state == "play" and r.local_seat == 0 and r.next_turn == 1200, "저장한 자리와 턴으로 돌아온다")
	for n in range(1200, log.size()):
		r.on_turn(n, JSON.parse_string(JSON.stringify(log[n])))
	r.run_turns(0.016)
	ok(r.catching and r.field == null, "밀린 턴이 많으면 효과를 끄고 따라잡는다")
	r.net.state = "game"
	ok(not r.issue(["summon"]), "따라잡는 동안은 명령을 받지 않는다")
	for g0 in [a, r]:
		while not g0.turn_queue.is_empty() or g0.turn_steps > 0:
			g0.run_turns(0.1)
	ok(a.last_turn == r.last_turn and a.state_hash() == r.state_hash(), "따라잡으면 같은 판 (%s %s)" % [a.state_hash(), r.state_hash()])
	var sa: Dictionary = a.multi_state(0)
	var sr: Dictionary = r.multi_state(0)
	for k in ["seats", "r_enemies", "rng_state", "r_next_uid", "r_wave_time", "r_spawn_left"]:
		ok(var_to_bytes(sa[k]) == var_to_bytes(sr[k]), "속까지 똑같다: " + k)
	r.run_turns(0.016)
	ok(not r.catching and r.field != null and not r.sfx.quiet, "다 따라잡으면 평소대로")
	r.exec(1, ["lost"])
	r.exec(1, ["lost"])
	ok(r.seat_names[1] == "나 (끊김)", "상대가 끊기면 표시한다")
	r.exec(1, ["back"])
	ok(r.seat_names[1] == "나", "돌아오면 지운다")
	r.free()
	a.clear_multi()
	ok(a.multi_info().is_empty(), "판을 떠나면 저장을 지운다")
	a.multi_path = a.MULTI_PATH
	a.net.token = ""
	# 한 바퀴 돈 적은 옆 칸으로
	var g = make([{"seat": 0, "name": "가"}, {"seat": 1, "name": "나"}], 0)
	var e: Dictionary = g.spawn_enemy("grunt", 0, 0)
	e.d = g.ENTRY + g.LOOP - 1.0
	g.update_enemies(0.1)
	ok(e.q == 1 and e.d < 20, "한 바퀴를 돌면 다음 사람 칸으로 넘어간다")
	var side: Dictionary = g.spawn_enemy("side", 0, 0)
	side.d = g.ENTRY + g.LOOP - 1.0
	g.update_enemies(0.1)
	ok(side.q == 0, "도전 보스는 넘어가지 않는다")
	# 적장 보상은 모두에게
	g.wave = 5
	var gold0: int = g.seat_val(1, "gold")
	var boss: Dictionary = g.spawn_enemy("boss", 0, 0)
	g.boss_uids = [boss.uid]
	g.hurt(boss, boss.hp + 1, null, false, false)
	ok(int(g.seat_val(1, "gold")) > gold0, "적장 보상을 옆 사람도 받는다")
	# 다른 사람 장수에게는 명령할 수 없다
	g.switch_seat(1)
	var p: Vector2 = g.free_spot()
	var theirs: Dictionary = g.add_unit(24, p, p)
	g.switch_seat(0)
	var before: int = g.seat_units(1).size()
	g.exec(0, ["sell", [theirs.uid]])
	ok(g.seat_units(1).size() == before, "남의 장수는 팔 수 없다")
	g.exec(1, ["sell", [theirs.uid]])
	ok(g.seat_units(1).size() == before - 1, "제 장수는 판다")
	ok(not g.exec(0, ["craft"]) and not g.exec(0, ["move", [1]]) and not g.exec(0, ["train", 99]) and not g.exec(0, ["zzz"]), "잘못된 명령은 무시한다")
	# 함께하기: 금화 · 장수 보내기 · 신호
	g.gold = 200
	var gs0: int = g.seat_val(1, "gold")
	ok(g.exec(0, ["give", 50]) and int(g.seat_val(1, "gold")) == gs0 + 50 and g.gold == 150, "금화 보내기")
	ok(not g.exec(0, ["give", 70]), "정해진 액수만 보낸다")
	var mine: Dictionary = g.add_unit(30, p, p)
	var nb: int = g.seat_val(1, "bench").size()
	ok(g.exec(0, ["gift", mine.uid]) and g.seat_val(1, "bench").size() == nb + 1 and g.unit_by_uid(mine.uid).is_empty(), "장수를 상대 보관소로")
	ok(not g.exec(0, ["gift", theirs.uid]), "남의 장수는 못 보낸다")
	ok(g.exec(0, ["ping", 0]) and not g.exec(0, ["ping", 9]), "신호")
	# 연합 보스: 하나만, 칸을 넘나들고, 보상은 모두에게
	g.wave = 9
	var ci := 3
	ok(D.CHALLENGES[ci].get("coop", false) and g.challenge_ready(ci), "연합 보스를 부를 수 있다")
	ok(g.exec(1, ["challenge", ci]), "2P가 부른다")
	ok(not g.challenge_ready(ci), "연합 보스는 한 번에 하나")
	var cb: Dictionary = {}
	for en in g.enemies:
		if en.kind == "side" and en.side == ci:
			cb = en
	ok(not cb.is_empty() and cb.q == 1, "부른 사람 칸에 나온다")
	cb.d = g.ENTRY + g.LOOP - 1.0
	g.update_enemies(0.1)
	ok(cb.q == 0, "연합 보스는 옆 칸으로 넘어간다")
	var j0: int = g.seat_val(0, "jade")
	var j1: int = g.seat_val(1, "jade")
	g.hurt(cb, cb.hp + 1, null, false, false)
	ok(int(g.seat_val(0, "jade")) == j0 + 5 and int(g.seat_val(1, "jade")) == j1 + 5, "연합 보스 보상은 모두에게")
	# 도전 보스는 자리마다 따로 부른다
	ok(g.exec(1, ["challenge", 0]) and g.challenge_ready(0), "남이 산적 두목을 불러도 나는 따로 부른다")
	var solo = load("res://main.tscn").instantiate()
	solo.persist = false
	root.add_child(solo)
	solo.set_process(false)
	solo.new_game(1)
	solo.wave = 20
	ok(not solo.challenge_ready(3), "혼자서는 연합 보스가 없다")
	solo.free()
	# 그리기
	ok(a.zoom and a.view_q == 0 and not a.spectating(), "기본은 내 진영만 크게")
	a.view_seat(1)
	ok(a.spectating() and not a.in_field(Vector2(640, 300)), "남의 진영은 구경만 한다")
	a.hud.queue_redraw()
	await process_frame
	await process_frame
	a.view_seat(0)
	ok(not a.spectating() and a.in_field(Vector2(640, 300)), "내 진영으로 돌아온다")
	a.toggle_zoom()
	ok(not a.zoom and a.field_scale() == 0.5, "Z: 네 칸 보기")
	a.hud.queue_redraw()
	await process_frame
	await process_frame
	# 턴이 빠지면 어긋난 채로 이어 가지 않고 판을 멈춘다
	var two := [{"seat": 0, "name": "가"}, {"seat": 1, "name": "나"}]
	var c = make(two, 0)
	c.on_turn(0, [])
	c.on_turn(1, [])
	ok(c.state == "play" and c.turn_queue.size() == 2, "차례대로 온 턴은 받는다")
	c.net.state = "game"
	c.on_turn(5, [])
	ok(c.state == "result" and c.result.get("net", false) and c.turn_queue.size() == 2, "빠진 턴이 있으면 멈추고 알린다")
	ok(c.net.state == "idle", "방에서도 나온다")
	# 표가 있으면 멈추지 않고 빠진 턴부터 다시 받는다
	c.start_multi(7, 1, two, 0)
	c.net.state = "game"
	c.net.token = "t"
	c.on_turn(0, [])
	c.on_turn(3, [])
	ok(c.state == "play" and c.net.state == "back" and c.next_turn == 1, "빠진 턴이 있으면 다시 연결한다")
	ok(not c.issue(["summon"]), "끊긴 동안은 명령을 받지 않는다")
	c.on_turn(0, [])
	c.on_turn(1, [])
	ok(c.next_turn == 2 and c.turn_queue.size() == 2, "이미 받은 턴은 버리고 이어 받는다")
	c.net.game_no = 1
	c.net._refused = true
	c.net.error = "x"
	c.net._back_process(0.1)
	ok(c.state == "result" and c.net.state == "closed", "돌아갈 자리가 없으면 끝낸다")
	c.net.token = ""
	c.start_multi(7, 1, two, 0)
	c.net.state = "game"
	c.net.token = "t"
	c.net.handle({"t": "replaced"})
	ok(c.state == "result" and c.net.state == "closed", "다른 창이 이어받으면 다시 붙지 않는다")
	c.net.token = ""
	# 대기실에서 끊기면 자리로 돌아가고, 끊긴 친구가 있으면 알 수 있다
	c.net.handle({"t": "joined", "room": "ABCD", "seat": 0, "token": "t"})
	c.net.handle({"t": "lobby", "diff": 1, "players": [{"seat": 0, "name": "가", "host": true, "away": false}, {"seat": 1, "name": "나", "host": false, "away": true}]})
	ok(c.net.state == "lobby" and c.net.in_lobby() and c.net.is_host() and c.net.anyone_away(), "자리를 비운 친구를 표시한다")
	c.net.go_back()
	ok(c.net.state == "back" and c.net.in_lobby(), "대기실에서 끊기면 다시 붙는다")
	c.net.handle({"t": "joined", "room": "ABCD", "seat": 0, "token": "t", "back": true, "lobby": true})
	ok(c.net.state == "lobby" and c.net.seat == 0, "대기실 제자리로 돌아온다")
	c.net.token = ""
	# 다시 시작하면 0턴부터 받고, 옛 판의 잠금은 넘어오지 않는다 (장수 번호를 1부터 다시 매긴다)
	c.locked[1] = true
	c.start_multi(7, 1, two, 0)
	ok(c.locked.is_empty(), "새 멀티 판에는 잠금이 없다")
	c.on_turn(0, [])
	ok(c.state == "play" and c.turn_queue.size() == 1, "새 판은 0턴부터 받는다")
	c.free()
	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
