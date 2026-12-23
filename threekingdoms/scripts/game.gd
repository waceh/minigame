extends Node2D
# 난세의 수호자 — 원랜디식 삼국지 랜덤 디펜스
# 적은 진영을 둘러싼 길을 끝없이 돈다. 살아 있는 적이 한도에 닿거나, 적장을 제한 시간 안에 못 잡으면 패배.
const R = preload("res://scripts/roster.gd")
const D = preload("res://scripts/data.gd")
const Field = preload("res://scripts/field.gd")
const Hud = preload("res://scripts/hud.gd")
const SFX = preload("res://scripts/sfx.gd")
const Net = preload("res://scripts/net.gd")

const FIELD_Y := 44.0
const FIELD_H := 560.0
const PL := 128.0
const PR := 1152.0
const PT := 96.0
const PB := 476.0
const ENTRY := 144.0
const LOOP := 2.0 * ((PR - PL) + (PB - PT))
const CAMP := Rect2(150, 120, 980, 336)
const SUMMON_POINT := Vector2(640, 284)
const MAX_UNITS := 60
# 보관소 (전장 아래 칸): 싸우지 않고 대기, 조합 재료로는 쓰인다. 한도 없음, 같은 장수는 한 칸에
const STORE_COLS := 10
const STORE_PER_PAGE := 40
const ALTAR_UP := [0.12, 0.08, 0.04]   # 윤회단에서 한 단계 위가 나올 확률 (흔함/안흔함/희귀)
const WAVES := 30
const WAVE_TIME := 30.0
const PREP_TIME := 18.0
const MELEE_REACH := 58.0
const MOVE_SPEED := 130.0
const SAVE_PATH := "user://tk_save_v6.json"
const RUN_PATH := "user://tk_run_v1.dat"     # 혼자 하던 판 이어하기
const MULTI_PATH := "user://tk_multi_v1_%d.dat"   # 멀티: 새로고침해도 돌아오게 (자리마다 하나)
const SNAP_TURNS := 200     # 멀티 판을 저장하는 간격 (20초)
const CATCH_TURNS := 30     # 이만큼 밀리면 따라잡는 중으로 본다
# 멀티: 2×2 네 칸, 칸마다 한 사람. 적은 시계 방향(0→1→3→2)으로 칸을 넘어간다
const RING := [0, 1, 3, 2]
const MAX_SEATS := 2      # 4인은 웹에서 너무 무거워 2인으로
const SEAT_KEYS := ["gold", "jade", "units", "bench", "altar", "upgrades", "kills", "merges", "summons", "gambles",
	"challenge_kills", "challenge_cd", "missions_done", "shots", "mission_timer", "boons", "offers", "auto_store"]
const TICK := 1.0 / 60.0
const TURN_STEPS := 6     # 서버 턴(0.1초)마다 시뮬레이션 6번
# 밸런스 값 (tests/balance_sim.gd로 조정)
var HP_GROWTH := 1.23
var WAVE_COUNT := 38.0
var BOSS_BASE := 20.0
var BOSS_PER := 0.7

var fields: Array = []
var boxes: Array = []
var field:
	get:
		return fields[fx_q] if fx_q < fields.size() and not catching else null
var hud
var sfx
var rng := RandomNumberGenerator.new()
var persist := true
var save := {"best": [0, 0, 0], "clears": [0, 0, 0], "found": [], "games": 0, "kills": 0, "music": true, "goal": -1,
	"endless": [0, 0, 0], "weekly": {}, "shake": true, "numbers": true}

# 진행 상태
var state := "title"   # title / play / result
var endless := false     # 30진을 넘어 계속
var week_mod := -1       # 주간 도전 규칙 (-1이면 일반 판)
var week_id := 0
var run_path := RUN_PATH
var diff := 1
var paused := false
var speed := 1
var gold := 0
var jade := 0
var wave := 0
var wave_time := 0.0
var spawn_left := 0
var spawn_cd := 0.0
var boss_time := 0.0
var boss_uid := -1
var units: Array = []
var bench: Array = []      # 보관소: 싸우지 않고 대기하는 장수 (조합 재료로는 쓰인다)
var auto_store := false     # 소환한 흔함 장수를 곧장 보관소로
var altar: Array = []      # 윤회단에 올린 병영 장수 uid (최대 3)
var enemies: Array = []
var emap: Dictionary = {}   # uid → 적 (빠른 찾기)
var shots: Array = []
var next_uid := 1
var upgrades := [0, 0, 0, 0]
var kills := 0
var kills_saved := 0       # 이 판의 처치 수 가운데 누적 기록에 이미 더한 수
var elapsed := 0.0
var merges := 0
var summons := 0
var gambles := 0
var challenge_kills := 0
var challenge_cd := [0.0, 0.0, 0.0, 0.0]
var missions_done := {}
var mission_timer := 0.0
var boons := {}            # 고른 강화 카드 id → 겹친 수
var offers: Array = []     # 아직 안 고른 카드 묶음 (셋씩)
var result := {}
var danger_timer := 0.0
var found_this_run: Array = []

# 자리(플레이어). 지금 불러온 자리(cur)의 상태는 위 변수들에 들어 있고, 나머지는 seats에 있다.
# 시뮬레이션 밖에서는 언제나 내 자리(local_seat)를 불러 둔다 → HUD는 그냥 gold, units를 읽으면 된다.
var seats: Array = []
var seat_names: Array = ["", "", "", ""]
var active: Array = [0]
var cur := 0
var local_seat := 0
var fx_q := 0
var multi := false
var net
var zoom := true          # true면 한 칸만 크게(기본), false면 칸을 모두 작게 (위: 전장, 아래: 보관소)
var view_q := 0           # 크게 보고 있는 칸 0·1 전장, 2·3 보관소 (남의 칸이면 구경만)
var drag_q := 0           # 드래그를 시작한 칸
var store_page := 0       # 보관소 쪽 (장수 종류가 40을 넘으면)
var boss_uids: Array = []
var seat_phase := false
var enemies_all: Array = []
var turn_queue: Array = []
var turn_steps := 0
var step_budget := 0.0
var last_turn := -1
var next_turn := 0         # 서버에서 받을 차례인 턴 번호
var desynced := false
var last_hash := ""       # 마지막으로 서버에 보낸 상태 요약 (50턴마다)
var catching := false      # 멀티: 놓친 턴을 빠르게 따라잡는 중 (소리·효과를 끈다)
var multi_path := MULTI_PATH

# 선택과 명령
var selection: Array = []
var selected := -1
var pending_order := ""
var dragging := false
var drag_start := Vector2.ZERO
var drag_now := Vector2.ZERO
var touch_mode := false
var last_click_time := 0.0
var last_click_uid := -1

# ───────────── 편의 (화면 전용: 시뮬레이션·동기화와 무관) ─────────────
var ready_map: Dictionary = {}    # 필드 장수 uid → 지금 할 수 있는 조합식 번호 (머리 위 화살표)
var ready_t := 0.0
var goal_need: Dictionary = {}    # 목표 장수까지 아직 필요한 장수 id → 개수 (보유분 포함 재료)
var locked: Dictionary = {}       # 잠근 장수 uid (판매·윤회단 금지)
var sell_confirm := -1
var sell_confirm_t := 0.0

func _ready() -> void:
	Input.emulate_mouse_from_touch = true
	RenderingServer.set_default_clear_color(Color("17121f"))
	rng.randomize()
	load_save()
	for q in range(4):
		var box := Control.new()
		box.clip_contents = true
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(box)
		var f = Field.new()
		f.game = self
		f.q = q
		box.add_child(f)
		boxes.append(box)
		fields.append(f)
	layout_fields()
	net = Net.new()
	net.game = self
	add_child(net)
	sfx = SFX.new()
	add_child(sfx)
	sfx.set_music_enabled(save.get("music", true))
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	hud = Hud.new()
	hud.game = self
	layer.add_child(hud)
	sfx.music("title")

# ───────────── 저장 ─────────────
func load_save() -> void:
	if not persist or not FileAccess.file_exists(SAVE_PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if parsed is Dictionary:
		for k in parsed:
			save[k] = parsed[k]
	var ids: Array = []
	for v in save.found:
		ids.append(int(v))
	save.found = ids

# ───────────── 이어하기 · 무한 진격 · 주간 도전 ─────────────
const RUN_KEYS := ["diff", "wave", "wave_time", "spawn_left", "spawn_cd", "boss_time", "boss_uid", "boss_uids", "enemies",
	"next_uid", "elapsed", "found_this_run", "endless", "week_mod", "week_id", "speed", "locked", "kills_saved"]

static func current_week() -> int:
	return int(Time.get_unix_time_from_system() / 604800.0)

func run_ok() -> bool:
	# 테스트는 다른 파일에 쓴다 (실제 이어하기를 건드리지 않게)
	return persist or run_path != RUN_PATH

func save_run() -> void:
	if multi or not run_ok() or state != "play":
		return
	switch_seat(local_seat)
	var d := {"v": 1}
	for k in RUN_KEYS:
		d[k] = get(k)
	for k in SEAT_KEYS:
		if k != "shots":
			d["s_" + k] = get(k)
	d["rng_seed"] = rng.seed
	d["rng_state"] = rng.state
	var f := FileAccess.open(run_path, FileAccess.WRITE)
	if f:
		f.store_string(var_to_str(d))

func run_info() -> Dictionary:
	if not run_ok() or not FileAccess.file_exists(run_path):
		return {}
	var d = str_to_var(FileAccess.get_file_as_string(run_path))
	if typeof(d) != TYPE_DICTIONARY or int(d.get("v", 0)) != 1:
		return {}
	return d

func clear_run() -> void:
	if run_ok() and FileAccess.file_exists(run_path):
		DirAccess.remove_absolute(run_path)

func resume_run(d: Dictionary = {}) -> bool:
	if d.is_empty():
		d = run_info()
	if d.is_empty():
		return false
	new_game(int(d.diff), [], 0, false, true)
	for k in RUN_KEYS:
		if d.has(k):   # 예전 버전에서 저장한 판에는 없는 항목이 있다
			set(k, d[k])
	for k in SEAT_KEYS:
		if d.has("s_" + k):
			set(k, d["s_" + k])
	shots = []
	rng.seed = int(d.rng_seed)
	rng.state = int(d.rng_state)
	emap.clear()
	for e in enemies:
		emap[e.uid] = e
	for f in fields:
		f.set_chapter(D.chapter_index(wave), false)
	paused = true
	save_run()
	if hud:
		hud.cards.clear()
		hud.banners.clear()
		hud.toast("제%d진에서 이어 갑니다 · P로 시작" % wave, Color("8cffc0"))
	return true

# ───────────── 멀티 이어하기: 새로고침하거나 브라우저가 꺼져도 하던 자리로 ─────────────
# 턴 경계에서 판 전체를 저장해 두고, 돌아오면 그 뒤의 턴만 서버에서 받아 따라잡는다.
# 규칙(시뮬레이션)이 바뀌는 버전에서는 v를 올린다.
func multi_ok() -> bool:
	return persist or multi_path != MULTI_PATH

func multi_state(turn: int) -> Dictionary:
	"""turn번 턴을 실행하기 직전의 판"""
	switch_seat(local_seat)
	for k in SEAT_KEYS:
		seats[cur][k] = get(k)
	var d := {"v": 1, "time": Time.get_unix_time_from_system(), "room": net.room, "token": net.token, "game": net.game_no,
		"seat": local_seat, "turn": turn, "names": seat_names, "active": active, "seats": seats, "paused": paused,
		"rng_seed": rng.seed, "rng_state": rng.state}
	for k in RUN_KEYS:
		d["r_" + k] = get(k)
	return d

func save_multi(turn: int) -> void:
	if not multi or not multi_ok() or net.token == "":
		return
	multi_write(local_seat, multi_state(turn))
	tab_seat(local_seat)

func multi_web() -> bool:
	# 웹의 user://는 탭마다 따로 읽어 두었다가 통째로 덮어써서, 같은 브라우저의 다른 탭이 저장한 판을 지운다
	return OS.has_feature("web") and multi_path == MULTI_PATH

func multi_write(s: int, d: Dictionary) -> void:
	if multi_web():
		JavaScriptBridge.eval("try{localStorage.setItem('tk.multi.%d','%s')}catch(e){}" % [s, Marshalls.variant_to_base64(d)], true)
		return
	var f := FileAccess.open(multi_path % s, FileAccess.WRITE)
	if f:
		f.store_var(d)

func multi_read(s: int):
	if multi_web():
		var v = JavaScriptBridge.eval("(function(){try{return localStorage.getItem('tk.multi.%d')||''}catch(e){return ''}})()" % s, true)
		return Marshalls.base64_to_variant(v) if v is String and v != "" else null
	if not FileAccess.file_exists(multi_path % s):
		return null
	var f := FileAccess.open(multi_path % s, FileAccess.READ)
	return f.get_var() if f else null

func multi_info() -> Dictionary:
	"""돌아갈 수 있는 멀티 판 (이 탭의 자리 먼저, 없으면 가장 최근). 30분이 지났으면 없는 것으로 본다"""
	var best := {}
	if not multi_ok():
		return best
	var mine := tab_seat()
	for s in range(MAX_SEATS):
		var d = multi_read(s)
		if typeof(d) != TYPE_DICTIONARY or int(d.get("v", 0)) != 1 or Time.get_unix_time_from_system() - float(d.time) > 1800.0:
			continue
		if s == mine:
			return d
		if best.is_empty() or float(d.time) > float(best.time):
			best = d
	return best

func clear_multi() -> void:
	tab_seat(-1)
	if not multi_ok() or net.seat < 0:
		return
	if multi_web():
		JavaScriptBridge.eval("try{localStorage.removeItem('tk.multi.%d')}catch(e){}" % net.seat, true)
	elif FileAccess.file_exists(multi_path % net.seat):
		DirAccess.remove_absolute(multi_path % net.seat)

func tab_seat(s = null) -> int:
	"""이 브라우저 탭이 앉아 있던 자리 (같은 브라우저의 두 탭이 서로의 판을 집지 않게). -1이면 지운다"""
	if not OS.has_feature("web") or not persist:
		return -1
	if s != null:
		JavaScriptBridge.eval("try{%s}catch(e){}" % ("sessionStorage.setItem('tk.seat','%d')" % s if s >= 0 else "sessionStorage.removeItem('tk.seat')"), true)
		return s
	var v = JavaScriptBridge.eval("(function(){try{return sessionStorage.getItem('tk.seat')||''}catch(e){return ''}})()", true)
	return int(v) if v != null and String(v) != "" else -1

func restore_multi(d: Dictionary) -> void:
	var list: Array = []
	for s in d.active:
		list.append({"seat": s, "name": d.names[s]})
	new_game(int(d.r_diff), list, int(d.seat), false, true)
	for k in RUN_KEYS:
		set(k, d["r_" + k])
	seats = d.seats
	load_seat(local_seat)
	paused = d.paused
	rng.seed = int(d.rng_seed)
	rng.state = int(d.rng_state)
	next_turn = int(d.turn)
	last_turn = next_turn - 1
	emap.clear()
	for e in enemies:
		emap[e.uid] = e
	for f in fields:
		f.set_chapter(D.chapter_index(wave), false)
	if hud:
		hud.banners.clear()

func set_catching(on: bool) -> void:
	if on == catching:
		return
	catching = on
	if sfx:
		sfx.quiet = on
	if hud and not on:
		hud.clear_notices()
		hud.toast("하던 판을 따라잡았습니다", Color("8cffc0"))

func continue_endless() -> bool:
	"""천하 평정 뒤 무한 진격: 같은 판을 그대로 이어 간다"""
	if multi or state != "result" or not result.get("won", false):
		return false
	state = "play"
	endless = true
	result = {}
	paused = false
	wave_time = 8.0
	if sfx:
		sfx.music("battle")
	if hud:
		hud.big_banner("무한 진격", "적이 끝없이 강해집니다 · 어디까지 버틸까", Color("ff8a6a"))
	return true

func write_save() -> void:
	if not persist:
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(save))

func discover(id: int) -> bool:
	if not me() or save.found.has(id):
		return false
	save.found.append(id)
	found_this_run.append(id)
	write_save()
	return true

# ───────────── 판 시작/끝 ─────────────
func new_game(difficulty: int = 1, seat_list: Array = [], me_seat: int = 0, weekly: bool = false, resuming: bool = false) -> void:
	"""seat_list가 비면 혼자 하기. 멀티면 [{seat, name}, ...]. resuming이면 이어하기라 새 판으로 세지 않는다"""
	diff = clampi(difficulty, 0, 2)
	endless = false
	week_mod = -1
	if weekly and seat_list.is_empty():
		week_id = current_week()
		week_mod = week_id % D.WEEKLY.size()
		diff = 1
		rng.seed = week_id * 7919 + 17
	multi = not seat_list.is_empty()
	seats = []
	active = []
	seat_names = ["", "", "", ""]
	if multi:
		for i in range(MAX_SEATS):
			seats.append(new_seat())
		for d in seat_list:
			active.append(int(d.seat))
			seat_names[int(d.seat)] = String(d.name)
		active.sort()
		local_seat = me_seat
	else:
		seats.append(new_seat())
		active = [0]
		local_seat = 0
	cur = local_seat
	fx_q = local_seat
	catching = false
	load_seat(local_seat)
	boss_uids = []
	turn_queue.clear()
	turn_steps = 0
	step_budget = 0.0
	last_turn = -1
	next_turn = 0
	desynced = false
	zoom = true
	view_q = local_seat
	layout_fields()
	if not multi:
		auto_store = bool(save.get("auto_store", false))
	state = "play"
	paused = false
	speed = 1
	gold = 100
	jade = 0
	wave = 0
	wave_time = PREP_TIME
	spawn_left = 0
	boss_uid = -1
	boss_time = 0
	units.clear()
	bench.clear()
	altar.clear()
	enemies.clear()
	emap.clear()
	shots.clear()
	selection.clear()
	selected = -1
	locked = {}
	pending_order = ""
	upgrades = [0, 0, 0, 0]
	kills = 0
	kills_saved = 0
	elapsed = 0
	merges = 0
	summons = 0
	gambles = 0
	challenge_kills = 0
	challenge_cd = [0.0, 0.0, 0.0, 0.0]
	missions_done = {}
	boons = {}
	offers = []
	found_this_run = []
	result = {}
	for f in fields:
		f.reset()
		f.set_chapter(0, false)
	if hud:
		hud.on_new_game()
	if sfx:
		sfx.music("battle")
	if not resuming:
		save.games = int(save.games) + 1
		write_save()
	if week_mod == 2:
		# 영웅의 주: 희귀 둘을 데리고 시작
		for i in range(2):
			gift_unit(R.SUMMON_POOLS[2][rng.randi_range(0, R.SUMMON_POOLS[2].size() - 1)])
	if not multi and not resuming:
		save_run()

func end_game(won: bool, reason: String = "") -> void:
	if state != "play":
		return
	state = "result"
	if multi:
		clear_multi()
		if catching:
			catching = false
			sfx.quiet = false
			hud.clear_notices()
	else:
		clear_run()
	var reached := wave if won else maxi(0, wave - 1)
	var best: Array = save.best
	best[diff] = maxi(int(best[diff]), reached)
	if endless:
		var eb: Array = save.endless
		eb[diff] = maxi(int(eb[diff]), reached)
	if week_mod >= 0:
		var wk: Dictionary = save.weekly
		if int(wk.get("week", -1)) != week_id:
			wk.clear()
			wk["week"] = week_id
		wk["best"] = maxi(int(wk.get("best", 0)), reached)
		if won:
			wk["won"] = true
	if won:
		var clears: Array = save.clears
		clears[diff] = int(clears[diff]) + 1
	# 무한 진격은 같은 판이 두 번 끝난다: 아직 기록하지 않은 만큼만 더한다
	save.kills = int(save.kills) + kills - kills_saved
	kills_saved = kills
	write_save()
	var top := units.duplicate()
	top.sort_custom(func(a, b): return a.dmg > b.dmg)
	result = {"won": won, "reason": reason, "wave": wave, "kills": kills, "time": elapsed, "top": top.slice(0, 5),
		"found": found_this_run.duplicate(), "best": best[diff], "merges": merges, "summons": summons,
		"endless": endless, "weekly": week_mod}
	pending_order = ""
	dragging = false
	if sfx:
		sfx.music("title" if not won else "victory")
		sfx.play("fanfare" if won else "lose")
	if hud:
		hud.on_result()

func go_title() -> void:
	if state == "play" and not multi:
		save_run()
	state = "title"
	paused = false
	units.clear()
	enemies.clear()
	shots.clear()
	selection.clear()
	selected = -1
	if multi and net:
		net.leave()
		tab_seat(-1)
	catching = false
	multi = false
	seats = [new_seat()]
	active = [0]
	cur = 0
	local_seat = 0
	fx_q = 0
	load_seat(0)
	layout_fields()
	for f in fields:
		f.reset()
	if sfx:
		sfx.music("title")

func enemy_cap() -> int:
	# 사람이 늘면 적도 칸마다 나오므로 한도도 그만큼 (성벽 보수 카드는 더한다)
	var walls := 0
	for q in active:
		walls += int(seat_val(q, "boons").get("wall", 0))
	return int(D.DIFFS[diff].cap) * active.size() + walls * 8

# ───────────── 자리 ─────────────
func new_seat() -> Dictionary:
	return {"gold": 100, "jade": 0, "units": [], "bench": [], "altar": [], "upgrades": [0, 0, 0, 0], "kills": 0,
		"merges": 0, "summons": 0, "gambles": 0, "challenge_kills": 0, "challenge_cd": [0.0, 0.0, 0.0, 0.0],
		"missions_done": {}, "shots": [], "mission_timer": 0.0, "boons": {}, "offers": [], "auto_store": false}

func load_seat(s: int) -> void:
	var d: Dictionary = seats[s]
	for k in SEAT_KEYS:
		set(k, d[k])
	cur = s
	fx_q = s
	if sfx:
		sfx.quiet = catching or (multi and s != local_seat)

func switch_seat(s: int) -> void:
	if s == cur or s >= seats.size():
		fx_q = s if s < fields.size() else fx_q
		return
	var d: Dictionary = seats[cur]
	for k in SEAT_KEYS:
		d[k] = get(k)
	load_seat(s)

func me() -> bool:
	return cur == local_seat

func seat_val(s: int, key: String):
	return get(key) if s == cur else seats[s][key]

func seat_units(s: int) -> Array:
	if s >= seats.size():
		return []
	return units if s == cur else seats[s].units

func seat_bench(s: int) -> Array:
	if s >= seats.size():
		return []
	return bench if s == cur else seats[s].bench

func store_order(list: Array) -> Array:
	"""보관소 자리 순서: 높은 등급 먼저, 같은 장수끼리 붙여서"""
	var out := list.duplicate()
	out.sort_custom(func(a, b):
		if int(a.rank) != int(b.rank):
			return int(a.rank) > int(b.rank)
		if int(a.id) != int(b.id):
			return int(a.id) < int(b.id)
		return int(a.uid) < int(b.uid))
	return out

static func store_slot(i: int) -> Vector2:
	return Vector2(100 + (i % STORE_COLS) * 120, 160 + (i / STORE_COLS) * 114)

func store_groups(s: int) -> Array:
	"""보관소의 장수를 종류별로 묶는다: [{id, rank, uids, unit}] (높은 등급 먼저)"""
	var by := {}
	var out: Array = []
	for u in store_order(seat_bench(s)):
		if not by.has(u.id):
			by[u.id] = {"id": int(u.id), "rank": int(u.rank), "uids": [], "unit": u}
			out.append(by[u.id])
		by[u.id].uids.append(u.uid)
		if u.get("awk", false):
			by[u.id].unit = u
	return out

func store_pages(s: int) -> int:
	return maxi(1, int(ceil(store_groups(s).size() / float(STORE_PER_PAGE))))

func store_tiles(s: int) -> Array:
	"""지금 쪽에 보이는 칸들 (각 묶음에 pos를 붙여서)"""
	var groups := store_groups(s)
	var page := 0
	if s == local_seat:
		store_page = clampi(store_page, 0, maxi(0, int(ceil(groups.size() / float(STORE_PER_PAGE))) - 1))
		page = store_page
	var out: Array = []
	for i in range(page * STORE_PER_PAGE, mini(groups.size(), (page + 1) * STORE_PER_PAGE)):
		var g: Dictionary = groups[i]
		g.pos = store_slot(i - page * STORE_PER_PAGE)
		out.append(g)
	return out

func store_slots(s: int) -> Dictionary:
	"""uid → 보관소 칸 자리 (화면용, 같은 장수는 같은 칸)"""
	var out := {}
	for g in store_tiles(s):
		for uid in g.uids:
			out[uid] = g.pos
	return out

static func store_mat(pos: Vector2) -> Rect2:
	return Rect2(pos + Vector2(-54, -98), Vector2(108, 110))

func store_turn_page(d: int) -> void:
	var n := store_pages(local_seat)
	store_page = (store_page + d + n) % n

func seat_shots(s: int) -> Array:
	if s >= seats.size():
		return []
	return shots if s == cur else seats[s].shots

func seat_add(s: int, g: int, j: int = 0) -> void:
	if s == cur:
		gold += g
		jade += j
	else:
		seats[s].gold = int(seats[s].gold) + g
		seats[s].jade = int(seats[s].jade) + j

func next_seat(q: int) -> int:
	var ring: Array = RING.filter(func(r): return active.has(r))
	var i := ring.find(q)
	return ring[(i + 1) % ring.size()] if i >= 0 else q

# 칸: 0·1은 자리별 전장, 2·3은 그 아래 보관소 (1 2 / 3 4)
static func store_q(s: int) -> int:
	return s + 2

static func quad_seat(q: int) -> int:
	return q - 2 if q >= 2 else q

func quad_used(q: int) -> bool:
	return active.has(quad_seat(q)) if multi else quad_seat(q) == 0

func quad_rect(q: int) -> Rect2:
	if zoom:
		return Rect2(0, FIELD_Y, 1280, FIELD_H) if q == view_q else Rect2()
	if not multi:
		# 혼자: 전장 위, 보관소 아래 (가운데 한 줄)
		return Rect2(320, FIELD_Y + (q / 2) * 280, 640, 280) if q % 2 == 0 else Rect2()
	return Rect2((q % 2) * 640, FIELD_Y + (q / 2) * 280, 640, 280)

func quad_at(p: Vector2) -> int:
	for q in range(4):
		var r := quad_rect(q)
		if r.size.x > 0 and quad_used(q) and r.has_point(p):
			return q
	return -1

func field_scale() -> float:
	return 1.0 if zoom else 0.5

func layout_fields() -> void:
	for q in range(boxes.size()):
		var r := quad_rect(q)
		var show: bool = r.size.x > 0 and quad_used(q)
		boxes[q].visible = show
		boxes[q].position = r.position
		boxes[q].size = r.size if r.size.x > 0 else Vector2(1, 1)
		fields[q].scale = Vector2.ONE * (r.size.x / 1280.0 if r.size.x > 0 else 1.0)

func toggle_zoom() -> void:
	zoom = not zoom
	view_q = local_seat
	layout_fields()
	dragging = false

func toggle_store_view() -> void:
	"""내 전장 ↔ 내 보관소 (Tab)"""
	zoom = true
	view_q = local_seat if view_q == store_q(local_seat) else store_q(local_seat)
	layout_fields()
	dragging = false
	cancel_order()

func view_seat(q: int) -> void:
	"""미니맵에서 고른 칸을 크게 본다. 남의 칸은 구경만"""
	if q < 0 or q > 3 or not quad_used(q):
		return
	zoom = true
	view_q = q
	layout_fields()
	dragging = false
	if q != local_seat:
		cancel_order()

func spectating() -> bool:
	return zoom and view_q != local_seat and view_q != store_q(local_seat)

func viewing_store() -> bool:
	return zoom and view_q == store_q(local_seat)

# ───────────── 길 ─────────────
func path_pos(d: float) -> Vector2:
	if d < ENTRY:
		return Vector2(-16.0 + d, PT)
	var t := fmod(d - ENTRY, LOOP)
	var w := PR - PL
	var h := PB - PT
	if t < w:
		return Vector2(PL + t, PT)
	t -= w
	if t < h:
		return Vector2(PR, PT + t)
	t -= h
	if t < w:
		return Vector2(PR - t, PB)
	t -= w
	return Vector2(PL, PB - t)

func path_dir(d: float) -> float:
	if d < ENTRY:
		return 1.0
	var t := fmod(d - ENTRY, LOOP)
	var w := PR - PL
	var h := PB - PT
	if t < w:
		return 1.0
	if t < w + h:
		return 1.0
	if t < w + h + w:
		return -1.0
	return -1.0

# ───────────── 장수 ─────────────
func make_unit(id: int, pos: Vector2) -> Dictionary:
	var u := {"uid": next_uid, "id": id, "rank": int(R.data(id).rank), "pos": pos, "anchor": pos, "face": 1.0,
		"order": "guard", "cd": 0.3, "atk": 0.0, "mana": 0.0, "hits": 0, "investment": R.material_cost(id),
		"dmg": 0.0, "moving": false, "focus": -1, "haste": 0.0, "born": 0.0, "walk": 0.0, "phase": rng.randf() * 10.0, "awk": false}
	next_uid += 1
	return u

func unit_by_uid(uid: int) -> Dictionary:
	for u in units:
		if u.uid == uid:
			return u
	return {}

func unit_index(uid: int) -> int:
	for i in range(units.size()):
		if units[i].uid == uid:
			return i
	return -1

func spots() -> Array:
	"""자리 순서: 길 안쪽 둘레를 고르게 돌아가며 채운 뒤 안쪽 줄로 들어간다"""
	var rings: Array = [[], [], []]
	for row in range(6):
		for col in range(19):
			var p := Vector2(196 + col * 49, 150 + row * 56)
			var ring := mini(mini(row, 5 - row), mini(col, 18 - col))
			if ring < 3:
				rings[ring].append(p)
	var out: Array = []
	for ring in rings:
		ring.sort_custom(func(a, b): return (a - SUMMON_POINT).angle() < (b - SUMMON_POINT).angle())
		var n: int = ring.size()
		var used := {}
		var i := 0
		while used.size() < n:
			var k := int(fmod(i * 0.6180339, 1.0) * n)
			while used.has(k):
				k = (k + 1) % n
			used[k] = true
			out.append(ring[k])
			i += 1
	return out

var _spots_cache: Array = []
func free_spot(near: Vector2 = SUMMON_POINT) -> Vector2:
	if _spots_cache.is_empty():
		_spots_cache = spots()
	var list: Array = _spots_cache
	if near != SUMMON_POINT:
		list = _spots_cache.duplicate()
		list.sort_custom(func(a, b): return a.distance_squared_to(near) < b.distance_squared_to(near))
	for p in list:
		var taken := false
		for u in units:
			if u.anchor.distance_to(p) < 30 or (u.moving and u.anchor.distance_to(p) < 30):
				taken = true
				break
		if not taken:
			return p
	return SUMMON_POINT + Vector2(rng.randf_range(-200, 200), rng.randf_range(-100, 100))

func add_unit(id: int, from: Vector2, dest: Vector2, investment: int = -1) -> Dictionary:
	var u := make_unit(id, from)
	if investment >= 0:
		u.investment = investment
	u.anchor = dest
	u.moving = from.distance_to(dest) > 2
	units.append(u)
	discover(id)
	return u

func can_play() -> bool:
	return state == "play" and not paused

func summon() -> bool:
	if not can_play():
		return false
	if gold < summon_cost():
		notify("금화가 부족합니다 (소환 %d금)" % summon_cost(), true)
		return false
	var field_full := units.size() >= MAX_UNITS
	gold -= summon_cost()
	summons += 1
	var rank := R.summon_rank(rng.randi_range(0, 9999), luck_level())
	var pool: Array = R.SUMMON_POOLS[rank]
	var id: int = pool[rng.randi_range(0, pool.size() - 1)]
	if field_full or (auto_store and rank == 0):
		# 보관소로 곧장
		var b := make_unit(id, SUMMON_POINT)
		b.investment = summon_cost()
		bench.append(b)
		discover(id)
		if sfx:
			sfx.play("summon%d" % mini(b.rank, 5))
		if me():
			if field:
				field.float_text(SUMMON_POINT + Vector2(0, -40), "%s → 보관소" % R.data(id).name, P_STORE)
			if hud:
				hud.on_stored(b, field_full)
				if b.rank >= 1:
					hud.unit_banner(b.id, "소환")
		return true
	var u := add_unit(id, SUMMON_POINT, free_spot())
	u.investment = summon_cost()
	select_only(u.uid)
	announce_unit(u, "소환")
	return true

const P_STORE := Color("8cffc0")

func announce_unit(u: Dictionary, how: String) -> void:
	if field:
		field.summon_fx(u.pos, u.rank)
	if sfx:
		sfx.play("summon%d" % mini(u.rank, 5))
	if hud and u.rank >= 1 and me():
		hud.unit_banner(u.id, how)

func select_only(uid: int) -> void:
	if not me():
		return
	selection = [uid]
	selected = uid

# ───────────── 조합 ─────────────
func recipe_units(recipe: Dictionary, prefer: int = -2) -> Array:
	"""재료로 쓸 장수 uid 목록 (부족하면 빈 배열). 선택한 기준 장수를 먼저 쓴다."""
	var used: Array = []
	var base_uid := -1
	var sel := any_unit(selected if prefer == -2 else prefer)
	if not sel.is_empty() and sel.id == recipe.base:
		base_uid = sel.uid
	for m in recipe.materials:
		var need: int = m[1]
		var got := 0
		if m[0] == recipe.base and base_uid >= 0:
			used.append(base_uid)
			got += 1
		for u in units + bench:
			if got >= need:
				break
			if u.id == m[0] and not used.has(u.uid):
				used.append(u.uid)
				got += 1
		if got < need:
			return []
	return used

func owned_count(id: int) -> int:
	var n := 0
	for u in units + bench:
		if u.id == id:
			n += 1
	return n

func can_craft(recipe: Dictionary) -> bool:
	return not recipe_units(recipe).is_empty()

func recipes_from_base(id: int) -> Array:
	var out: Array = []
	for i in range(R.RECIPES.size()):
		if R.RECIPES[i].base == id:
			out.append(i)
	return out

func craft(index: int, prefer: int = -2) -> bool:
	if not can_play() or index < 0 or index >= R.RECIPES.size():
		return false
	if prefer == -2:
		prefer = selected
	var recipe: Dictionary = R.RECIPES[index]
	var used := recipe_units(recipe, prefer)
	if used.is_empty():
		notify("재료가 부족합니다: " + recipe_text(recipe), true)
		if sfx:
			sfx.play("deny")
		return false
	var base: Dictionary = {}
	var sel := unit_by_uid(prefer)
	if not sel.is_empty() and used.has(sel.uid) and sel.id == recipe.base:
		base = sel
	else:
		# 필드에 있는 기준 장수를 먼저, 없으면 병영에서
		for uid in used:
			var u := unit_by_uid(uid)
			if not u.is_empty() and u.id == recipe.base:
				base = u
				break
		if base.is_empty():
			for uid in used:
				var u := any_unit(uid)
				if u.id == recipe.base:
					base = u
					break
	var from_bench: bool = unit_index(base.uid) < 0
	var invest := 0
	var froms: Array = []
	var field_used := 0
	for uid in used:
		var u := any_unit(uid)
		invest += int(u.investment)
		if unit_index(uid) >= 0:
			field_used += 1
			if uid != base.uid:
				froms.append(u.pos)
	var spot: Vector2 = base.anchor
	var pos: Vector2 = base.pos
	var hold: bool = base.order == "hold"
	units = units.filter(func(u): return not used.has(u.uid))
	bench = bench.filter(func(u): return not used.has(u.uid))
	altar = altar.filter(func(uid): return not used.has(uid))
	selection = selection.filter(func(uid): return not used.has(uid))
	if from_bench:
		# 기준 장수가 병영에 있었으면 진영 한가운데서 나와 빈자리로
		pos = SUMMON_POINT
		spot = free_spot()
		if units.size() >= MAX_UNITS:
			var b := make_unit(recipe.result, SUMMON_POINT)
			b.investment = invest
			bench.append(b)
			discover(recipe.result)
			merges += 1
			if sfx:
				sfx.play("merge" if b.rank < 3 else "legend")
			if hud and me():
				hud.unit_banner(b.id, "조합")
				hud.toast("전장이 가득 차 %s은(는) 보관소에 들어갔습니다" % R.title(b.id), Color("8cffc0"))
			return true
	var p := add_unit(recipe.result, pos, spot, invest)
	p.moving = from_bench
	p.pos = pos
	if hold:
		p.order = "hold"
	merges += 1
	select_only(p.uid)
	if field:
		field.merge_fx(froms, pos, p.rank)
	if sfx:
		sfx.play("merge" if p.rank < 3 else "legend")
	if hud and me():
		hud.unit_banner(p.id, "조합")
		if p.rank >= 3:
			hud.flash(R.RANK_COLORS[p.rank])
	return true

func recipe_text(recipe: Dictionary) -> String:
	var parts: Array = []
	for m in recipe.materials:
		parts.append("%s%s" % [R.title(m[0]), (" ×%d" % m[1]) if m[1] > 1 else ""])
	return " + ".join(parts)

# ───────────── 병영 · 윤회단 ─────────────
func any_unit(uid: int) -> Dictionary:
	var u := unit_by_uid(uid)
	if not u.is_empty():
		return u
	for b in bench:
		if b.uid == uid:
			return b
	return {}

func bench_index(uid: int) -> int:
	for i in range(bench.size()):
		if bench[i].uid == uid:
			return i
	return -1

func bench_store(uids: Array) -> int:
	"""필드의 장수를 병영으로 보낸다. 보낸 수를 돌려준다."""
	if not can_play():
		return 0
	var n := 0
	for uid in uids:
		var i := unit_index(uid)
		if i < 0:
			continue
		var u: Dictionary = units[i]
		units.remove_at(i)
		u.moving = false
		u.order = "guard"
		u.focus = -1
		u.atk = 0.0
		bench.append(u)
		n += 1
		if field:
			field.sparkle(u.pos, Color("8cffc0"), 8)
			field.float_text(u.pos + Vector2(0, -34), "보관소", Color("8cffc0"))
	if n > 0:
		if me():
			selection = selection.filter(func(uid): return unit_index(uid) >= 0)
		prune_selection()
		if sfx:
			sfx.play("click")
	return n

func bench_store_selected() -> int:
	if selection.is_empty():
		notify("보관소에 보낼 장수를 먼저 고르세요", true)
		return 0
	var ids: Array = selection.filter(func(uid): return unit_index(uid) >= 0)
	if ids.is_empty():
		return 0
	if multi:
		issue(["store", ids])
		return ids.size()
	return bench_store(ids)

func store_or_deploy() -> void:
	"""V: 전장 장수는 보관소로, 보관소 장수는 전장으로"""
	if selection_in_store():
		deploy_selected()
	else:
		bench_store_selected()

func selection_in_store() -> bool:
	return not selection.is_empty() and bench_index(selection[0]) >= 0

func deploy_selected(target = null) -> void:
	var ids: Array = selection.filter(func(uid): return bench_index(uid) >= 0)
	if ids.is_empty():
		notify("보관소에서 내보낼 장수를 먼저 고르세요", true)
		return
	var c: Array = ["deploy", ids]
	if target is Vector2:
		c.append_array([target.x, target.y])
	issue(c)

func bench_store_rank(rank: int) -> int:
	var uids: Array = []
	for u in units:
		if u.rank == rank:
			uids.append(u.uid)
	if uids.is_empty():
		notify("필드에 %s 장수가 없습니다" % R.RANKS[rank], true)
		return 0
	return bench_store(uids)

func bench_deploy_many(uids: Array, near = null) -> int:
	var n := 0
	for uid in uids:
		if units.size() >= MAX_UNITS:
			notify("전장이 가득 찼습니다 (%d명)" % MAX_UNITS, true)
			break
		if bench_deploy(uid, near):
			n += 1
	if n > 0 and me():
		selection = selection.filter(func(x): return unit_index(x) >= 0 or not uids.has(x))
		for uid in uids:
			if unit_index(uid) >= 0 and not selection.has(uid):
				selection.append(uid)
		selected = selection[0] if not selection.is_empty() else -1
	return n

func bench_deploy(uid: int, near = null) -> bool:
	if not can_play():
		return false
	var i := bench_index(uid)
	if i < 0:
		return false
	if units.size() >= MAX_UNITS:
		notify("전장이 가득 찼습니다. 조합하거나 판매하세요.", true)
		if sfx:
			sfx.play("deny")
		return false
	var u: Dictionary = bench[i]
	bench.remove_at(i)
	altar.erase(uid)
	u.pos = SUMMON_POINT
	u.anchor = free_spot(near if near is Vector2 else SUMMON_POINT)
	u.moving = true
	u.order = "guard"
	units.append(u)
	if field:
		field.summon_fx(u.pos, u.rank)
	if sfx:
		sfx.play("click")
	return true

func bench_deploy_all() -> int:
	var n := 0
	for u in bench.duplicate():
		if units.size() >= MAX_UNITS:
			break
		if bench_deploy(u.uid):
			n += 1
	return n

func altar_rank() -> int:
	if altar.is_empty():
		return -1
	return int(any_unit(altar[0]).rank)

func altar_toggle(uid: int) -> bool:
	"""병영 장수를 윤회단에 올리거나 내린다"""
	if altar.has(uid):
		altar.erase(uid)
		return true
	var u: Dictionary = bench[bench_index(uid)] if bench_index(uid) >= 0 else {}
	if u.is_empty():
		return false
	if int(u.rank) > 2:
		notify("윤회단에는 희귀 이하만 올릴 수 있습니다", true)
		return false
	if altar.size() >= 3:
		notify("윤회단이 가득 찼습니다. 돌리기를 누르세요", true)
		return false
	if not altar.is_empty() and int(u.rank) != altar_rank():
		notify("같은 등급 장수 셋을 올려야 합니다 (%s)" % R.RANKS[altar_rank()], true)
		return false
	altar.append(uid)
	return true

func altar_auto(skip: Array = []) -> bool:
	"""병영에서 같은 등급 셋을 골라 윤회단을 채운다 (낮은 등급, 겹치는 장수부터)"""
	for rank in range(3):
		if not altar.is_empty() and altar_rank() != rank:
			continue
		var pool: Array = []
		for u in bench:
			if int(u.rank) == rank and not altar.has(u.uid) and not skip.has(u.uid):
				pool.append(u)
		if altar.size() + pool.size() < 3:
			continue
		var counts := {}
		for u in pool:
			counts[u.id] = int(counts.get(u.id, 0)) + 1
		pool.sort_custom(func(a, b): return counts[a.id] > counts[b.id] if counts[a.id] != counts[b.id] else a.id < b.id)
		for u in pool:
			if altar.size() >= 3:
				break
			altar.append(u.uid)
		return true
	notify("보관소에 같은 등급(희귀 이하) 장수가 셋 이상 있어야 합니다", true)
	return false

func altar_pool(rank: int) -> Array:
	return R.SUMMON_POOLS[rank] if rank < 3 else R.LEGENDS

func altar_spin_all(skip: Array = []) -> Array:
	"""윤회단에 올린 등급(비었으면 가장 낮은 등급)의 장수를 셋씩 묶어 되는 만큼 한 번에 돌린다.
	잠근 장수와 이번에 새로 나온 장수는 쓰지 않는다."""
	if not can_play():
		return []
	var rank := altar_rank()
	if rank < 0:
		for r in range(3):
			if bench.filter(func(u): return int(u.rank) == r and not skip.has(u.uid)).size() >= 3:
				rank = r
				break
	if rank < 0:
		notify("보관소에 같은 등급(희귀 이하) 장수가 셋 이상 있어야 합니다", true)
		if sfx:
			sfx.play("deny")
		return []
	var avoid: Array = skip.duplicate()
	for u in bench:
		if int(u.rank) != rank:
			avoid.append(u.uid)
	var results: Array = []
	while results.size() < 300:
		if altar.size() < 3:
			var pool := bench.filter(func(u): return not avoid.has(u.uid) and not altar.has(u.uid))
			if altar.size() + pool.size() < 3:
				break
			altar_auto(avoid)
		if altar.size() < 3:
			break
		var res := altar_spin(true)
		if res.is_empty():
			break
		avoid.append(int(res.uid))
		results.append(res)
	if results.is_empty():
		return []
	if sfx:
		sfx.play("legend" if results.any(func(r): return r.up) else "merge")
	if hud and me():
		hud.altar_batch(results)
	return results

func altar_spin(quiet := false) -> Dictionary:
	"""윤회단의 셋을 무작위 한 명으로. 낮은 확률로 한 단계 위."""
	if not can_play():
		return {}
	if altar.size() < 3:
		notify("같은 등급 장수 셋을 올려야 돌릴 수 있습니다", true)
		if sfx:
			sfx.play("deny")
		return {}
	var rank := altar_rank()
	var from: Array = []
	var invest := 0
	for uid in altar:
		var u := any_unit(uid)
		from.append(u.id)
		invest += int(u.investment)
	bench = bench.filter(func(u): return not altar.has(u.uid))
	altar.clear()
	var up := rng.randf() < float(ALTAR_UP[rank])
	var r2 := rank + 1 if up else rank
	var pool: Array = altar_pool(r2)
	var id: int = pool[rng.randi_range(0, pool.size() - 1)]
	var u := make_unit(id, SUMMON_POINT)
	u.investment = invest
	bench.append(u)
	discover(id)
	var res := {"uid": u.uid, "id": id, "rank": r2, "up": up, "from": from}
	if quiet:
		return res
	if sfx:
		sfx.play("legend" if up else "merge")
	if hud and me():
		hud.altar_result(res)
	return res

# ───────────── 강화 카드 ─────────────
func boon(id: String) -> int:
	return int(boons.get(id, 0))

func summon_cost() -> int:
	return R.SUMMON_COST - 3 * boon("ration") + (5 if week_mod == 1 else 0)

func luck_level() -> int:
	return int(upgrades[3]) + 2 * boon("luck")

func cc_mult() -> float:
	return 1.5 if boon("chain") > 0 else 1.0

func deal_offer(q: int) -> void:
	"""q자리에 카드 셋을 나눠 준다 (난수는 모두가 같은 순서로)"""
	var prev := cur
	switch_seat(q)
	var pool: Array = []
	for id in D.BOONS:
		if boon(id) < int(D.BOONS[id].max):
			pool.append(id)
	var hand: Array = []
	for i in range(mini(3, pool.size())):
		var k := rng.randi_range(0, pool.size() - 1)
		hand.append(pool[k])
		pool.remove_at(k)
	if not hand.is_empty():
		offers.append(hand)
		if hud and me():
			hud.on_offer()
	switch_seat(prev)

func pick_boon(slot: int) -> bool:
	# 혼자 할 때는 카드 창이 게임을 멈춰 두므로 멈춤 중에도 고를 수 있어야 한다
	if state != "play" or offers.is_empty():
		return false
	var hand: Array = offers[0]
	if slot < 0 or slot >= hand.size():
		return false
	var id: String = hand[slot]
	offers.remove_at(0)
	boons[id] = boon(id) + 1
	match id:
		"seal":
			jade += 6
		"draft":
			for i in range(4):
				gift_unit(R.SUMMON_POOLS[0][rng.randi_range(0, R.SUMMON_POOLS[0].size() - 1)])
		"heir":
			gift_unit(R.SUMMON_POOLS[2][rng.randi_range(0, R.SUMMON_POOLS[2].size() - 1)])
	if hud and me():
		hud.toast("강화 · %s  %s" % [D.BOONS[id].name, D.BOONS[id].desc], P_GOLD)
	if sfx:
		sfx.play("legend" if id == "heir" else "card")
	return true

const P_GOLD := Color("ffd166")

func gift_unit(id: int) -> void:
	"""보관소에 장수를 넣는다"""
	var u := make_unit(id, SUMMON_POINT)
	u.investment = R.material_cost(id)
	bench.append(u)
	discover(id)

# ───────────── 각성: 초월 장수의 마지막 단계 ─────────────
const AWAKEN_JADE := 15
const AWAKEN_DMG := 1.6

func awaken_material(u: Dictionary) -> Dictionary:
	"""각성에 쓸 같은 진영 전설 (병영 먼저, 싼 것부터)"""
	var f: int = R.data(u.id).faction
	var best: Dictionary = {}
	for list in [bench, units]:
		for m in list:
			if int(m.rank) == 3 and R.data(m.id).faction == f and m.uid != u.uid:
				if best.is_empty() or int(m.investment) < int(best.investment):
					best = m
		if not best.is_empty():
			return best
	return best

func can_awaken(u: Dictionary) -> bool:
	return not u.is_empty() and int(u.rank) == 5 and not u.get("awk", false) and jade >= AWAKEN_JADE and not awaken_material(u).is_empty()

func awaken(uid: int) -> bool:
	if not can_play():
		return false
	var u := any_unit(uid)
	if u.is_empty() or int(u.rank) != 5 or u.get("awk", false):
		return false
	var m := awaken_material(u)
	if m.is_empty() or jade < AWAKEN_JADE:
		notify("각성에는 같은 진영 전설 1명과 보옥 %d이 필요합니다" % AWAKEN_JADE, true)
		if sfx:
			sfx.play("deny")
		return false
	jade -= AWAKEN_JADE
	units = units.filter(func(x): return x.uid != m.uid)
	bench = bench.filter(func(x): return x.uid != m.uid)
	altar.erase(m.uid)
	if me():
		selection.erase(m.uid)
	u.awk = true
	u.investment = int(u.investment) + int(m.investment)
	merges += 1
	if field and unit_index(uid) >= 0:
		field.merge_fx([], u.pos, 5)
		field.shake(6)
	if sfx:
		sfx.play("awaken")
	if hud and me():
		hud.unit_banner(u.id, "각성")
		hud.flash(Color("ffe9a0"))
	return true

# ───────────── 함께하기 (멀티) ─────────────
const GIVE_AMOUNTS := [50, 100]
const PINGS := ["도와줘!", "좋아!", "적장 간다!", "금화 부탁해"]

func partner() -> int:
	return next_seat(cur) if multi else cur

func give_gold(amount: int) -> bool:
	var to := partner()
	if not can_play() or to == cur or not GIVE_AMOUNTS.has(amount):
		return false
	if gold < amount:
		notify("금화가 부족합니다", true)
		return false
	gold -= amount
	seat_add(to, amount)
	if hud:
		if me():
			hud.toast("%s에게 금화 %d을 보냈습니다" % [seat_names[to], amount], Color("ffe066"))
		elif local_seat == to:
			hud.toast("%s이(가) 금화 %d을 보냈습니다!" % [seat_names[cur], amount], Color("ffe066"))
	if sfx and (me() or local_seat == to):
		sfx.quiet = false
		sfx.play("coin")
		sfx.quiet = multi and cur != local_seat
	return true

func gift_to_partner(uid: int) -> bool:
	"""내 장수를 상대 병영으로 보낸다"""
	var to := partner()
	if not can_play() or to == cur:
		return false
	var u := any_unit(uid)
	if u.is_empty():
		return false
	var dest: Array = seats[to].bench
	units = units.filter(func(x): return x.uid != uid)
	bench = bench.filter(func(x): return x.uid != uid)
	altar.erase(uid)
	if me():
		selection.erase(uid)
		selected = selection[0] if not selection.is_empty() else -1
	u.order = "guard"
	u.focus = -1
	u.moving = false
	u.pos = SUMMON_POINT
	u.anchor = SUMMON_POINT
	dest.append(u)
	if hud:
		if me():
			hud.toast("%s을(를) %s의 보관소로 보냈습니다" % [R.title(u.id), seat_names[to]], Color("8cffc0"))
		elif local_seat == to:
			hud.toast("%s이(가) %s을(를) 보냈습니다! (보관소 Tab)" % [seat_names[cur], R.title(u.id)], Color("8cffc0"))
			hud.unit_banner(u.id, "선물")
	return true

func ping(kind: int) -> bool:
	if not multi or kind < 0 or kind >= PINGS.size():
		return false
	if hud:
		hud.ping(cur, PINGS[kind])
	return true

# ───────────── 판매 · 훈련 · 점괘 · 도전 ─────────────
func sell_value(u: Dictionary) -> int:
	return int(floor(u.investment * 0.7))

func sell(uid: int) -> bool:
	if not can_play():
		return false
	var i := unit_index(uid)
	var bi := bench_index(uid)
	if i < 0 and bi < 0:
		return false
	var u: Dictionary = units[i] if i >= 0 else bench[bi]
	var value := sell_value(u)
	gold += value
	if i >= 0:
		units.remove_at(i)
	else:
		bench.remove_at(bi)
		altar.erase(uid)
	if me():
		selection.erase(uid)
		selected = selection[0] if not selection.is_empty() else -1
	var f = field if i >= 0 else (fields[store_q(cur)] if store_q(cur) < fields.size() else null)
	var at: Vector2 = u.pos if i >= 0 else store_slots(cur).get(uid, store_slot(0))
	if f:
		f.float_text(at + Vector2(0, -30), "+%d" % value, Color("ffe066"))
		f.sparkle(at, Color("ffe066"), 10)
	if sfx:
		sfx.play("coin")
	return true

func sell_selected() -> bool:
	if selected < 0:
		return false
	var u := any_unit(selected)
	if u.is_empty():
		return false
	if locked.has(selected):
		notify("잠근 장수입니다. L로 잠금을 풀어야 팝니다", true)
		if sfx:
			sfx.play("deny")
		return false
	var why := sell_warning(u)
	if why != "" and not (sell_confirm == selected and sell_confirm_t > 0):
		sell_confirm = selected
		sell_confirm_t = 2.5
		notify("%s · 한 번 더 누르면 팝니다" % why, true)
		if sfx:
			sfx.play("deny")
		return false
	sell_confirm = -1
	if multi:
		return issue(["sell", [selected]])
	return sell(selected)

func sell_warning(u: Dictionary) -> String:
	"""팔기 전에 한 번 더 물어볼 까닭 (없으면 빈 문자열)"""
	if int(u.rank) >= 2:
		return "%s은(는) 귀한 장수입니다" % R.title(u.id)
	if goal_need.has(u.id) and owned_count(u.id) <= int(goal_need[u.id]):
		return "목표 %s의 재료입니다" % R.data(goal_id()).name
	for i in ready_map.values():
		if recipe_units(R.RECIPES[i], -1).has(u.uid):
			return "지금 %s 조합에 쓰입니다" % R.data(R.RECIPES[i].result).name
	return ""

func upgrade_cost(track: int) -> int:
	var lv: int = upgrades[track]
	var base := 0
	match track:
		0: base = 30 + lv * 15
		1: base = 60 + lv * 30
		2: base = 120 + lv * 50
		_: base = 50 + lv * 40
	return int(round(base * (1.0 - 0.25 * boon("drill"))))

func train(track: int) -> bool:
	if not can_play() or upgrades[track] >= D.UPGRADE_MAX[track]:
		return false
	var cost := upgrade_cost(track)
	if gold < cost:
		notify("훈련에 금화 %d가 필요합니다." % cost, true)
		if sfx:
			sfx.play("deny")
		return false
	gold -= cost
	upgrades[track] += 1
	if sfx:
		sfx.play("upgrade")
	if field:
		for u in units:
			if track == 3 or R.upgrade_track(u.id) == track:
				field.sparkle(u.pos, Color("8cff9a"), 3)
	return true

func gamble(kind: int) -> bool:
	if not can_play():
		return false
	var g: Dictionary = D.GAMBLES[kind]
	if jade < int(g.cost_jade) or gold < int(g.cost_gold):
		notify("%s: %s" % [g.name, "보옥이 부족합니다" if g.cost_jade > 0 else "금화가 부족합니다"], true)
		if sfx:
			sfx.play("deny")
		return false
	if kind < 3 and units.size() >= MAX_UNITS:
		notify("병력이 가득 찼습니다.", true)
		return false
	jade -= int(g.cost_jade)
	gold -= int(g.cost_gold)
	gambles += 1
	if kind < 3:
		var pool: Array = R.SUMMON_POOLS[1] if kind == 0 else (R.SUMMON_POOLS[2] if kind == 1 else R.LEGENDS)
		var id: int = pool[rng.randi_range(0, pool.size() - 1)]
		var u := add_unit(id, SUMMON_POINT, free_spot())
		u.investment = R.material_cost(id)
		select_only(u.uid)
		announce_unit(u, "점괘")
		if kind == 2 and hud and me():
			hud.flash(R.RANK_COLORS[3])
		return true
	var roll := rng.randi_range(0, 99)
	var win := 0 if roll < 50 else (30 if roll < 75 else (60 if roll < 90 else 120))
	gold += win
	if hud and me():
		hud.gamble_result(win)
	if sfx:
		sfx.play("coin" if win > 0 else "deny")
		if win >= 120:
			sfx.play("fanfare")
	return true

func challenge_ready(i: int) -> bool:
	var c: Dictionary = D.CHALLENGES[i]
	if c.get("coop", false) and not multi:
		return false
	if challenge_cd[i] > 0 or wave < int(c.unlock):
		return false
	var pool: Array = enemies_all if seat_phase else enemies
	for e in pool:
		# 내 칸의 같은 도전 보스 (연합 보스는 어느 칸에 있든 하나만)
		if e.kind == "side" and e.side == i and not e.dead and (e.q == cur or c.get("coop", false)):
			return false
	return true

func challenge(i: int) -> bool:
	if not can_play() or not challenge_ready(i):
		return false
	var c: Dictionary = D.CHALLENGES[i]
	var e := spawn_enemy("side", i, cur)
	e.hp = grunt_hp(maxi(wave, 1)) * float(c.hp)
	e.max = e.hp
	e.timer = float(c.get("time", D.CHALLENGE_TIME))
	e.spd = 70.0
	e.coop = c.get("coop", false)
	challenge_cd[i] = float(c.cooldown)
	if hud and (me() or e.coop):
		hud.big_banner(c.name + " 출현!", ("%s이(가) 불렀습니다 · 함께 잡으면 모두에게 보상" % seat_names[cur]) if e.coop else "%d초 안에 처치하면 보상" % int(D.CHALLENGE_TIME), Color("ffb84a"))
	if sfx:
		sfx.play("horn")
	return true

# ───────────── 진(웨이브) ─────────────
func grunt_hp(w: int) -> float:
	return (24.0 * pow(HP_GROWTH, w - 1) + w * 6.0) * float(D.DIFFS[diff].hp) * (1.2 if week_mod == 2 else 1.0)

func wave_bonus(w: int) -> int:
	return int((20 + w * 3) * (1.5 if week_mod == 1 else 1.0))

func boon_wave(w: int) -> bool:
	if week_mod == 3:
		return w % 3 == 0
	if w > WAVES:
		return w % 5 == 3
	return D.BOON_WAVES.has(w)

func enemy_trait(w: int, n: int) -> String:
	var t := D.trait_for(w, n)
	if week_mod == 0 and t == "" and (n * 53 + w * 7) % 100 < 30:
		t = "swift"
	return t

func begin_wave() -> void:
	wave += 1
	var ch := D.chapter(wave)
	if wave > 1 and (wave - 1) % 5 == 0:
		for f in fields:
			f.set_chapter(D.chapter_index(wave), true)
	if (wave - 1) % 5 == 0 and hud:
		hud.chapter_banner(D.chapter_index(wave))
	for q in active:
		seat_add(q, wave_bonus(wave) + 25 * int(seat_val(q, "boons").get("loot", 0)))
	if not multi and wave > 1:
		call_deferred("save_run")
	if boon_wave(wave):
		for q in active:
			deal_offer(q)
	if wave % 5 == 0:
		boss_uids = []
		for q in active:
			var b := spawn_enemy("boss", D.chapter_index(wave), q)
			boss_uids.append(b.uid)
		boss_uid = boss_uids[0]
		boss_time = float(D.DIFFS[diff].boss_time)
		wave_time = boss_time
		# 적장과 함께 호위병도 밀려온다: 적장만 노리면 한도가 차오른다
		spawn_left = int(round(WAVE_COUNT * 0.5 * float(ch.count)))
		spawn_cd = 1.5
		if hud:
			hud.boss_banner(ch.boss, boss_time)
		if sfx:
			sfx.play("boss")
	else:
		spawn_left = int(round(WAVE_COUNT * float(ch.count)))
		spawn_cd = 0.0
		wave_time = WAVE_TIME
		if hud and (wave - 1) % 5 != 0:
			hud.wave_banner(wave)
		if sfx:
			sfx.play("horn")

func call_next_wave() -> bool:
	"""남은 준비 시간을 금화로 바꾸고 다음 진을 바로 부른다"""
	if not can_play() or (wave >= WAVES and not endless) or spawn_left > 0 or boss_alive():
		return false
	var bonus := int(wave_time)
	for q in active:
		seat_add(q, bonus)
	if bonus > 0 and hud:
		hud.toast(("%s 진격! " % seat_names[cur] if multi else "다음 진 조기 호출 · ") + "+%d금" % bonus, Color("ffe066"))
	begin_wave()
	return true

func boss_alive() -> bool:
	var pool: Array = enemies_all if seat_phase else enemies
	for e in pool:
		if not e.dead and boss_uids.has(e.uid):
			return true
	return false

func any_boss() -> Dictionary:
	"""HUD에 띄울 적장: 내 칸에 있는 것 먼저"""
	var pool: Array = enemies_all if seat_phase else enemies
	var best: Dictionary = {}
	for e in pool:
		if not e.dead and boss_uids.has(e.uid):
			if e.q == local_seat:
				return e
			if best.is_empty():
				best = e
	return best

func spawn_enemy(kind: String, idx: int, q: int = -1) -> Dictionary:
	if q < 0:
		q = cur
	var ch := D.chapter(maxi(wave, 1))
	var hp := grunt_hp(maxi(wave, 1)) * float(ch.hp)
	var spd := (78.0 + wave * 1.2) * float(ch.speed)
	var e := {"uid": next_uid, "kind": kind, "sprite": idx, "d": 0.0, "hp": hp, "max": hp, "spd": spd, "slow": 0.0,
		"stun": 0.0, "burn": 0.0, "burn_dps": 0.0, "flash": 0.0, "elite": false, "side": -1, "timer": 0.0,
		"pos": path_pos(0), "dir": 1.0, "dead": false, "phase": rng.randf() * 4.0, "q": q, "trait": "", "heal_cd": 1.5}
	next_uid += 1
	if kind == "grunt":
		e.sprite = int(ch.sprite)
		e.trait = enemy_trait(wave, spawn_left)
		match e.trait:
			"swift":
				e.spd *= 1.55
				e.hp *= 0.75
			"healer":
				e.hp *= 0.9
			"brute":
				e.hp *= 2.6
				e.spd *= 0.72
		e.max = e.hp
		if wave >= 6 and spawn_left % 9 == 4:
			e.elite = true
			e.hp *= 3.2
			e.max = e.hp
	elif kind == "boss":
		e.hp = hp * (BOSS_BASE + wave * BOSS_PER)
		e.max = e.hp
		e.spd = spd * 0.55
		e.sprite = int(ch.boss_sprite)
	elif kind == "side":
		e.side = idx
		e.sprite = int(D.CHALLENGES[idx].sprite)
	enemies.append(e)
	emap[e.uid] = e
	return e

func enemy_by_uid(uid: int) -> Dictionary:
	if uid < 0:
		return {}
	var e = emap.get(uid)
	if e == null or e.dead:
		return {}
	# 자리별 계산 중에는 그 칸의 적만
	if seat_phase and active.size() > 1 and e.q != cur:
		return {}
	return e

func alive_count() -> int:
	var n := 0
	for e in enemies:
		if not e.dead:
			n += 1
	return n

# ───────────── 시뮬레이션 ─────────────
func _process(dt: float) -> void:
	ready_t -= dt
	sell_confirm_t -= dt
	if ready_t <= 0 and state == "play":
		refresh_ready()
	if multi:
		run_turns(dt)
		return
	if state == "play" and not paused:
		var t := minf(dt, 0.05) * speed
		# 큰 배속에서도 안정적으로: 잘게 나눠 계산
		var n := int(ceil(t / 0.034))
		for i in range(n):
			step(t / n)

func step(dt: float) -> void:
	if state != "play":
		return
	elapsed += dt
	update_wave(dt)
	if state != "play":
		return
	update_enemies(dt)
	# 자리마다: 내 칸의 적만 보고 싸운다
	var all := enemies
	enemies_all = all
	seat_phase = true
	for s in active:
		switch_seat(s)
		for i in range(challenge_cd.size()):
			challenge_cd[i] = maxf(0.0, challenge_cd[i] - dt)
		enemies = all if active.size() == 1 else all.filter(func(e): return e.q == s)
		update_units(dt)
		update_shots(dt)
		enemies = all
		mission_timer -= dt
		if mission_timer <= 0:
			mission_timer = 0.5
			check_missions()
		if state != "play":
			break
	seat_phase = false
	enemies = all
	switch_seat(local_seat)
	cleanup()
	if state != "play":
		return
	var count := alive_count()
	if count >= enemy_cap():
		end_game(false, "적이 %d명까지 쌓여 진영이 무너졌습니다." % enemy_cap())
		return
	if count >= enemy_cap() * 0.75:
		danger_timer -= dt
		if danger_timer <= 0:
			danger_timer = 2.0
			if sfx:
				sfx.play("alarm")
	else:
		danger_timer = 0.0

func update_wave(dt: float) -> void:
	wave_time -= dt
	if wave == 0:
		if wave_time <= 0:
			begin_wave()
		return
	if spawn_left > 0:
		spawn_cd -= dt
		if spawn_cd <= 0:
			for q in active:
				spawn_enemy("grunt", 0, q)
			spawn_left -= 1
			spawn_cd = 0.52
	if not boss_uids.is_empty():
		if boss_alive():
			boss_time -= dt
			var b := any_boss()
			boss_uid = b.uid if not b.is_empty() else -1
			if boss_time <= 0:
				end_game(false, "적장 %s을(를) 제한 시간 안에 잡지 못했습니다." % D.chapter(wave).boss)
				return
		else:
			boss_uids = []
			boss_uid = -1
	if wave_time <= 0 and (wave < WAVES or endless):
		begin_wave()

func update_enemies(dt: float) -> void:
	var transfer := active.size() > 1
	for e in enemies:
		if e.dead:
			continue
		fx_q = e.q
		e.flash = maxf(0.0, e.flash - dt)
		e.slow = maxf(0.0, e.slow - dt)
		if e.burn > 0:
			e.burn = maxf(0.0, e.burn - dt)
			# 불 피해로 쓰러지면 그 칸 사람의 몫
			switch_seat(e.q)
			hurt(e, e.burn_dps * dt, null, false, false)
			if e.dead:
				continue
		var tr: String = e.trait
		if tr == "brute":
			e.stun = 0.0
		elif tr == "healer":
			e.heal_cd -= dt
			if e.heal_cd <= 0:
				e.heal_cd = 2.5
				heal_around(e)
		if e.stun > 0:
			e.stun = maxf(0.0, e.stun - dt * (2.0 if tr == "swift" else 1.0))
		else:
			e.d += e.spd * dt * (0.62 if e.slow > 0 and tr != "swift" else 1.0)
		# 한 바퀴를 돈 적은 다음 사람 칸으로 넘어간다 (도전 보스는 제 칸에 남는다)
		if transfer and (e.kind != "side" or e.get("coop", false)) and e.d >= ENTRY + LOOP:
			if field:
				field.sparkle(e.pos, Color("ff8a6a"), 6)
			e.q = next_seat(e.q)
			e.d = 0.0
			fx_q = e.q
		e.pos = path_pos(e.d)
		e.dir = path_dir(e.d)
		if e.kind == "side":
			e.timer -= dt
			if e.timer <= 0:
				e.dead = true
				e.escaped = true
				if hud and e.q == local_seat:
					hud.toast("%s이(가) 달아났습니다" % D.CHALLENGES[e.side].name, Color("c8c8d8"))
	switch_seat(local_seat)
	fx_q = local_seat

func heal_around(h: Dictionary) -> void:
	"""주술사: 주변 같은 칸 적을 최대 체력의 5%씩 회복"""
	var any := false
	for e in enemies:
		if e.dead or e.q != h.q or e.hp >= e.max:
			continue
		if e.pos.distance_to(h.pos) <= 140.0:
			e.hp = minf(e.max, e.hp + e.max * 0.05)
			any = true
	if any and field and h.q == fx_q:
		field.heal_fx(h.pos)
		if sfx and h.q == local_seat and elapsed - heal_sfx_t > 0.6:
			heal_sfx_t = elapsed
			sfx.play("heal", randf_range(0.95, 1.1))

func aura_units() -> Array:
	var out: Array = []
	for u in units:
		if R.data(u.id).kind == "aura":
			out.append(u)
	return out

func damage_mult(u: Dictionary, auras: Array) -> float:
	var m: float = 1.0 + upgrades[R.upgrade_track(u.id)] * 0.1
	m += 0.25 * boon("spear") if R.is_melee(u.id) else 0.2 * boon("bow")
	if u.get("awk", false):
		m *= AWAKEN_DMG
	for a in auras:
		if a.uid != u.uid and a.pos.distance_to(u.pos) < 190:
			m *= 1.2
			break
	return m

func reach(u: Dictionary) -> float:
	return MELEE_REACH if R.is_melee(u.id) else float(R.data(u.id).range)

var scan_every := 0.12   # 대상 다시 고르는 간격 (매번 모든 적을 훑지 않는다)

func find_target(u: Dictionary, r: float) -> Dictionary:
	var f := enemy_by_uid(u.focus)
	if not f.is_empty() and f.pos.distance_to(u.pos) <= r:
		return f
	if u.get("scan", 0.0) > 0.0:
		var tg := int(u.get("tgt", -1))
		if tg < 0:
			return {}   # 방금 훑었는데 없었다
		var c := enemy_by_uid(tg)
		if not c.is_empty() and c.pos.distance_to(u.pos) <= r:
			return c
	u.scan = scan_every
	var best: Dictionary = {}
	var score := -INF
	var melee := R.is_melee(u.id)
	for e in enemies:
		if e.dead:
			continue
		var dist: float = e.pos.distance_to(u.pos)
		if dist > r:
			continue
		var s: float = (-dist if melee else e.d) + (100000.0 if e.kind == "boss" and not melee else 0.0)
		if s > score:
			score = s
			best = e
	u.tgt = best.uid if not best.is_empty() else -1
	return best

var heal_sfx_t := -10.0
var syn := [0, 0, 0]   # 지금 계산 중인 자리의 진영 결속 단계 (매 스텝 다시 센다)

func synergy_counts(list: Array = []) -> Array:
	"""희귀 이상, 서로 다른 장수를 진영별로 센다"""
	var seen := {}
	var c := [0, 0, 0]
	for u in (units if list.is_empty() else list):
		if int(u.rank) >= 2 and not seen.has(R.data(u.id).name + str(u.rank)):
			seen[R.data(u.id).name + str(u.rank)] = true
			c[R.data(u.id).faction] += 1
	for f in range(3):
		if boon("banner%d" % f) > 0:
			c[f] += 2
	return c

func synergy_tiers(counts: Array) -> Array:
	var t := [0, 0, 0]
	for f in range(3):
		for need in D.SYN_STEPS:
			if counts[f] >= need:
				t[f] += 1
	return t

func update_units(dt: float) -> void:
	syn = synergy_tiers(synergy_counts())
	var shu_haste: float = 1.0 + (float(D.SYNERGY[0].vals[syn[0] - 1]) if syn[0] > 0 else 0.0)
	var auras := aura_units()
	for u in units:
		u.born += dt
		u.atk = maxf(0.0, u.atk - dt)
		u.haste = maxf(0.0, u.haste - dt)
		u.cd -= dt * (1.5 if u.haste > 0 else 1.0) * (shu_haste if R.data(u.id).faction == 0 else 1.0)
		u.scan = u.get("scan", 0.0) - dt
		u.cscan = u.get("cscan", 0.0) - dt
		var r := reach(u)
		var target := find_target(u, r)
		var dest: Vector2 = u.pos
		var melee := R.is_melee(u.id)
		match u.order:
			"move":
				dest = u.anchor
				if u.pos.distance_to(u.anchor) < 3:
					u.order = "guard"
			"amove":
				dest = u.anchor if target.is_empty() else u.pos
				if u.pos.distance_to(u.anchor) < 3:
					u.order = "guard"
			"attack":
				var f := enemy_by_uid(u.focus)
				if f.is_empty():
					u.order = "guard"
					u.focus = -1
					u.anchor = u.pos
				else:
					dest = u.pos if f.pos.distance_to(u.pos) <= r * 0.92 else f.pos
					if f.pos.distance_to(u.pos) <= r:
						target = f
			"hold":
				dest = u.pos
			_:
				dest = u.anchor
				if melee and target.is_empty():
					# 근접 장수: 자기 자리에서 사거리(경계 반경) 안의 적을 쫓아간다
					var leash: float = float(R.data(u.id).range)
					var near: Dictionary = {}
					var nd := INF
					var chase_id := int(u.get("chase", -1))
					var chase := enemy_by_uid(chase_id)
					var cached: bool = u.get("cscan", 0.0) > 0.0
					if cached and not chase.is_empty() and chase.pos.distance_to(u.anchor) < leash:
						near = chase
					var rescan: bool = not cached or (chase_id >= 0 and near.is_empty())
					if rescan:
						u.cscan = scan_every
					for e in (enemies if rescan else []):
						if e.dead:
							continue
						var da: float = e.pos.distance_to(u.anchor)
						if da < leash:
							var du: float = e.pos.distance_to(u.pos)
							if du < nd:
								nd = du
								near = e
					u.chase = near.uid if not near.is_empty() else -1
					if not near.is_empty():
						dest = near.pos
				elif melee and not target.is_empty():
					dest = u.pos
		if u.moving or u.order in ["move", "amove"] or dest.distance_to(u.pos) > 2:
			var to: Vector2 = dest - u.pos
			var dist: float = to.length()
			if dist > 2:
				var stop_at := 0.0 if u.order in ["move", "amove", "guard"] and dest == u.anchor else MELEE_REACH * 0.7
				if dist > stop_at:
					u.pos += to / dist * minf(dist - stop_at, MOVE_SPEED * dt)
					u.walk += dt
					if absf(to.x) > 3:
						u.face = signf(to.x)
			else:
				u.pos = dest
				u.moving = false
		else:
			u.moving = false
		u.pos.x = clampf(u.pos.x, PL + 14, PR - 14)
		u.pos.y = clampf(u.pos.y, PT + 22, PB - 10)
		if u.cd <= 0 and not target.is_empty():
			attack(u, target, auras)
	separate(dt)

func separate(dt: float) -> void:
	# 둘 다 제자리에 서 있는 쌍은 건너뛴다 (대부분이 그렇다)
	var n := units.size()
	var rest: Array = []
	rest.resize(n)
	var any_moving := false
	for i in range(n):
		var u: Dictionary = units[i]
		rest[i] = u.order == "hold" or (not u.moving and u.pos.distance_to(u.anchor) < 3)
		if not rest[i]:
			any_moving = true
	if not any_moving:
		return
	for i in range(n):
		var a: Dictionary = units[i]
		var a_rest: bool = rest[i]
		for j in range(i + 1, n):
			var b_rest: bool = rest[j]
			if a_rest and b_rest:
				continue
			var b: Dictionary = units[j]
			var off: Vector2 = a.pos - b.pos
			var dist := off.length()
			if dist < 24 and dist > 0.01:
				var push := off / dist * minf((24 - dist) * 0.5, 60 * dt)
				if a_rest:
					b.pos -= push
				elif b_rest:
					a.pos += push
				else:
					a.pos += push * 0.5
					b.pos -= push * 0.5

func attack(u: Dictionary, target: Dictionary, auras: Array) -> void:
	var st := R.stats(u, 0)
	var dmg: float = st.damage * damage_mult(u, auras)
	var crit_p := 0.1 + 0.08 * boon("crit")
	if syn[2] > 0 and R.data(u.id).faction == 2:
		crit_p += float(D.SYNERGY[2].vals[syn[2] - 1])
	var crit := rng.randf() < crit_p
	if crit:
		dmg *= 2.0 + 0.5 * boon("crit")
	if boon("firearrow") > 0 and rng.randf() < 0.12 * boon("firearrow"):
		target.burn = 3.0
		target.burn_dps = maxf(target.burn_dps, dmg * 0.15)
	u.cd = st.rate
	u.atk = 0.22
	u.hits += 1
	if absf(target.pos.x - u.pos.x) > 4:
		u.face = signf(target.pos.x - u.pos.x)
	var kind: String = st.kind
	var col: Color = R.COLORS[R.data(u.id).faction]
	match kind:
		"melee":
			hurt(target, dmg, u, crit, crit)
			if field:
				field.slash(target.pos, u.face, col, false)
		"stun":
			hurt(target, dmg, u, crit, crit)
			if u.hits % 4 == 0:
				target.stun = maxf(target.stun, 1.0 * cc_mult())
				if field:
					field.stars(target.pos)
			if field:
				field.impact(target.pos, col)
		"cleave":
			var rad: float = 48.0 + u.rank * 12.0
			area(target.pos, rad, dmg, u, crit)
			if field:
				field.slash(target.pos, u.face, col, true, rad)
		"storm":
			var rad2: float = 50.0 + u.rank * 10.0
			area(target.pos, rad2, dmg, u, crit, "slow")
			if field:
				field.bolt(target.pos, rad2, Color("b8a8ff") if u.rank < 4 else R.RANK_COLORS[u.rank])
			if sfx:
				sfx.play("zap", randf_range(0.9, 1.2))
		_:
			shots.append({"pos": u.pos + Vector2(u.face * 10, -22), "target": target.uid, "last": target.pos, "kind": kind,
				"dmg": dmg, "crit": crit, "unit": u.uid, "rank": u.rank, "speed": 620.0 if kind == "rapid" else 460.0, "col": col})
	if u.rank >= 2:
		u.mana += 14.0 * st.rate * (1.0 + 0.35 * boon("tactics")) * (1.3 if u.get("awk", false) else 1.0)
		if u.mana >= 100.0:
			u.mana = 0.0
			cast_skill(u, target, dmg / (2.0 if crit else 1.0))
	if sfx and kind in ["melee", "cleave", "stun"]:
		sfx.play("hit", randf_range(0.85, 1.25))

func area(center: Vector2, rad: float, dmg: float, u, crit: bool, effect: String = "") -> void:
	for e in enemies:
		if e.dead:
			continue
		if e.pos.distance_to(center) <= rad:
			hurt(e, dmg, u, crit, crit)
			if effect == "slow":
				e.slow = maxf(e.slow, 2.0 * cc_mult())
			elif effect == "burn":
				e.burn = 3.0
				e.burn_dps = maxf(e.burn_dps if e.burn > 0 else 0.0, dmg * 0.22)
			elif effect == "stun":
				e.stun = maxf(e.stun, 1.5 * cc_mult())

func cast_skill(u: Dictionary, target: Dictionary, base: float) -> void:
	var kind: String = R.data(u.id).kind
	var col: Color = R.RANK_COLORS[u.rank]
	if field:
		field.skill_name(u.pos, R.skill_name(u.id), col)
	if sfx:
		sfx.play("skill")
	match kind:
		"cleave", "melee":
			area(target.pos, 120.0, base * 4.0, u, false)
			if field:
				field.slash(target.pos, u.face, col, true, 120.0)
				field.shake(4)
		"storm":
			var pool := enemies.filter(func(e): return not e.dead and e.pos.distance_to(u.pos) < float(R.data(u.id).range) * 1.3)
			for i in range(pool.size() - 1, 0, -1):
				var j := rng.randi_range(0, i)
				var tmp = pool[i]
				pool[i] = pool[j]
				pool[j] = tmp
			for i in range(mini(6, pool.size())):
				var e: Dictionary = pool[i]
				area(e.pos, 40.0, base * 3.0, u, false, "slow")
				if field:
					field.bolt(e.pos, 40.0, col)
		"fire":
			area(target.pos, 110.0, base * 3.0, u, false, "burn")
			if field:
				field.fire_burst(target.pos, 110.0)
				field.shake(3)
		"rapid":
			var pool2 := enemies.filter(func(e): return not e.dead and e.pos.distance_to(u.pos) < float(R.data(u.id).range) * 1.2)
			pool2.sort_custom(func(a, b): return a.d > b.d)
			for i in range(mini(8, pool2.size())):
				shots.append({"pos": u.pos + Vector2(u.face * 10, -24), "target": pool2[i].uid, "last": pool2[i].pos, "kind": "rapid",
					"dmg": base * 2.5, "crit": false, "unit": u.uid, "rank": u.rank, "speed": 700.0, "col": col})
		"stun":
			area(target.pos, 110.0, base * 3.0, u, false, "stun")
			if field:
				field.quake(target.pos, 110.0)
				field.shake(5)
		"aura":
			for a in units:
				if a.pos.distance_to(u.pos) < 240:
					a.haste = 6.0
			hurt(target, base * 3.0, u, false, true)
			if field:
				field.war_drum(u.pos)
		"slow":
			area(target.pos, 90.0, base * 2.0, u, false, "slow")

func update_shots(dt: float) -> void:
	var keep: Array = []
	for s in shots:
		var t := enemy_by_uid(s.target)
		if not t.is_empty():
			s.last = t.pos
		var aim: Vector2 = s.last + Vector2(0, -12)
		var to: Vector2 = aim - s.pos
		var step_len: float = s.speed * dt
		if to.length() <= step_len + 4:
			land_shot(s, t)
		else:
			s.pos += to.normalized() * step_len
			keep.append(s)
	shots = keep

func land_shot(s: Dictionary, t: Dictionary) -> void:
	var u := unit_by_uid(s.unit)
	var src = null if u.is_empty() else u
	match s.kind:
		"fire":
			var rad: float = 40.0 + s.rank * 10.0
			area(s.last, rad, s.dmg, src, s.crit, "burn")
			if field:
				field.fire_burst(s.last, rad)
		_:
			if t.is_empty():
				return
			hurt(t, s.dmg, src, s.crit, s.crit)
			if s.kind == "slow":
				t.slow = maxf(t.slow, 2.5 * cc_mult())
			if field:
				field.impact(t.pos, s.col)

func hurt(e: Dictionary, amount: float, u, crit: bool, show: bool) -> void:
	if e.dead or amount <= 0:
		return
	if u != null:
		if e.trait == "armor" and not R.is_melee(u.id):
			amount *= 0.5
		# 위 결속: 적장·정예·도전 보스에게 더 아프게
		if syn[1] > 0 and R.data(u.id).faction == 1 and (e.kind != "grunt" or e.elite):
			amount *= 1.0 + float(D.SYNERGY[1].vals[syn[1] - 1])
	var dealt := minf(amount, e.hp)
	e.hp -= amount
	e.flash = 0.09
	if u != null:
		u.dmg += dealt
	if field and (show or (e.kind != "grunt" and amount > e.max * 0.02)):
		field.damage_number(e.pos, amount, crit)
	if e.hp <= 0:
		e.dead = true
		on_kill(e)

func on_kill(e: Dictionary) -> void:
	kills += 1
	var g := 1 + boon("merchant")
	if e.elite:
		g = 5
	if e.kind == "boss":
		g = 100 + wave * 5
		var jd: int = 2 + D.chapter_index(wave)
		# 적장 보상은 모두에게 (함께 잡는 적)
		for q in active:
			seat_add(q, g if q != cur else 0, jd)
		var left := boss_alive()
		if hud:
			var title := "적장 %s 격파!" % D.chapter(wave).boss
			if multi and left:
				title = "적장 %s 하나 격파!" % D.chapter(wave).boss
			hud.big_banner(title, "+%d금 · 보옥 +%d" % [g, jd] + (" · 모두에게" if multi else ""), Color("ffd166"))
		if field:
			field.shake(8)
			field.boss_death(e.pos)
		var was_quiet: bool = sfx.quiet if sfx else false
		if sfx:
			sfx.quiet = false
			sfx.play("fanfare")
			sfx.quiet = was_quiet
		if not left:
			if wave >= WAVES and not endless:
				gold += g
				end_game(true)
				return
			wave_time = minf(wave_time, 6.0)
	elif e.kind == "side" and e.get("coop", false):
		var cc: Dictionary = D.CHALLENGES[e.side]
		for q in active:
			seat_add(q, int(cc.gold), int(cc.jade))
		g = 0
		challenge_kills += 1
		if hud:
			hud.big_banner("%s 토벌!" % cc.name, "모두에게 금 %d · 보옥 %d" % [int(cc.gold), int(cc.jade)], Color("8cffc0"))
		if field:
			field.shake(6)
			field.boss_death(e.pos)
		if sfx:
			sfx.play("fanfare")
	elif e.kind == "side":
		var c: Dictionary = D.CHALLENGES[e.side]
		g = int(c.gold)
		jade += int(c.jade)
		challenge_kills += 1
		if hud and me():
			hud.big_banner("%s 토벌!" % c.name, ("+%d금 " % g if g > 0 else "") + ("보옥 +%d" % c.jade if c.jade > 0 else ""), Color("8cffc0"))
		if field:
			field.shake(5)
			field.boss_death(e.pos)
		if sfx:
			sfx.play("fanfare")
	gold += g
	if field:
		field.death_fx(e)
		if g > 1:
			field.float_text(e.pos + Vector2(0, -34), "+%d" % g, Color("ffe066"))
	if sfx and e.kind == "grunt":
		sfx.play("pop", randf_range(0.8, 1.3))

func cleanup() -> void:
	var keep: Array = []
	for e in enemies:
		if e.dead:
			emap.erase(e.uid)
		else:
			keep.append(e)
	enemies = keep

# ───────────── 미션 ─────────────
func mission_progress(m: Dictionary) -> Array:
	match String(m.kind):
		"merges": return [merges, m.need]
		"kills": return [kills, m.need]
		"gambles": return [gambles, m.need]
		"challenges": return [challenge_kills, m.need]
		"awaken":
			var na := 0
			for u in units + bench:
				if u.get("awk", false):
					na += 1
			return [na, m.need]
		"upgrades": return [upgrades[0] + upgrades[1] + upgrades[2] + upgrades[3], m.need]
		"rank":
			var top := 0
			for u in units + bench:
				if u.rank >= int(m.need):
					top = 1
			return [top, 1]
		"count_rank1":
			var n := 0
			for u in units + bench:
				if u.rank == 1:
					n += 1
			return [n, m.need]
		"distinct_rank0":
			var ids := {}
			for u in units + bench:
				if u.rank == 0:
					ids[u.id] = true
			return [ids.size(), m.need]
		"names":
			var have := 0
			for name in m.names:
				for u in units + bench:
					if R.data(u.id).name == name:
						have += 1
						break
			return [have, m.names.size()]
	return [0, 1]

func check_missions() -> void:
	for m in D.MISSIONS:
		if missions_done.has(m.id):
			continue
		var p := mission_progress(m)
		if p[0] >= p[1]:
			missions_done[m.id] = true
			gold += int(m.gold)
			jade += int(m.jade)
			if hud and me():
				var reward := ("+%d금 " % m.gold if m.gold > 0 else "") + ("보옥 +%d" % m.jade if m.jade > 0 else "")
				hud.toast("미션 완료 · %s  %s" % [m.name, reward], Color("8cffc0"))
			if sfx:
				sfx.play("mission")

# ───────────── 명령 ─────────────
func selected_units() -> Array:
	"""고른 장수 (전장이든 보관소든)"""
	var out: Array = []
	for uid in selection:
		var u := any_unit(uid)
		if not u.is_empty():
			out.append(u)
	return out

func prune_selection() -> void:
	if not me():
		return
	selection = selection.filter(func(uid): return unit_index(uid) >= 0 or bench_index(uid) >= 0)
	if not selection.has(selected):
		selected = selection[0] if not selection.is_empty() else -1

func units_from(uids) -> Array:
	if uids == null:
		return selected_units().filter(func(u): return unit_index(u.uid) >= 0)
	var out: Array = []
	for uid in uids:
		var u := unit_by_uid(int(uid))
		if not u.is_empty():
			out.append(u)
	return out

func command_move(point: Vector2, attack_move: bool = false, uids = null) -> bool:
	var list := units_from(uids)
	if list.is_empty():
		return false
	var cols := int(ceil(sqrt(list.size())))
	var rows := int(ceil(float(list.size()) / cols))
	for i in range(list.size()):
		var u: Dictionary = list[i]
		var off := Vector2((i % cols - (cols - 1) * 0.5) * 34, (i / cols - (rows - 1) * 0.5) * 34)
		var p := point + off
		p.x = clampf(p.x, PL + 14, PR - 14)
		p.y = clampf(p.y, PT + 22, PB - 10)
		u.anchor = p
		u.order = "amove" if attack_move else "move"
		u.moving = true
		u.focus = -1
	return true

func command_focus(uids: Array, euid: int) -> bool:
	var e := enemy_by_uid(euid)
	if e.is_empty() or e.q != cur:
		return false
	for u in units_from(uids):
		u.focus = e.uid
		u.order = "attack"
	return true

func enemy_at(point: Vector2, radius: float = 30.0) -> Dictionary:
	var best: Dictionary = {}
	var bd := radius
	for e in enemies:
		if e.dead or e.q != local_seat:
			continue
		var big := 1.6 if e.kind != "grunt" else 1.0
		var d: float = (e.pos + Vector2(0, -14 * big)).distance_to(point)
		if d < bd * big:
			bd = d
			best = e
	return best

func command_at(point: Vector2, attack_move: bool = false) -> void:
	"""내 클릭: 적이면 집중 공격, 아니면 이동"""
	if selection.is_empty():
		return
	var e := enemy_at(point)
	if not e.is_empty():
		issue(["focus", selection.duplicate(), e.uid])
		if field:
			field.target_marker(e.uid)
	else:
		issue(["move", selection.duplicate(), point.x, point.y, attack_move])
		if field:
			field.move_marker(point, attack_move)
	if sfx:
		sfx.play("click")

func command_stop(uids = null) -> bool:
	var list := units_from(uids)
	for u in list:
		u.order = "guard"
		u.anchor = u.pos
		u.focus = -1
		u.moving = false
	return not list.is_empty()

func command_hold(uids = null) -> bool:
	var list := units_from(uids)
	for u in list:
		u.order = "hold"
		u.anchor = u.pos
		u.focus = -1
		u.moving = false
	return not list.is_empty()

func unit_at(point: Vector2) -> Dictionary:
	var best: Dictionary = {}
	var bd := 26.0
	for u in units:
		var d: float = (u.pos + Vector2(0, -18)).distance_to(point)
		if d < bd:
			bd = d
			best = u
	return best

func select_at(point: Vector2, additive: bool, double: bool) -> void:
	var u := unit_at(point)
	if u.is_empty():
		if not additive:
			selection.clear()
			selected = -1
		return
	if double:
		selection.clear()
		for o in units:
			if o.id == u.id:
				selection.append(o.uid)
		selected = u.uid
		return
	if selection_in_store():
		additive = false
	if additive:
		if selection.has(u.uid):
			selection.erase(u.uid)
		else:
			selection.append(u.uid)
		prune_selection()
		if selection.has(u.uid):
			selected = u.uid
	else:
		select_only(u.uid)
	if sfx:
		sfx.play("select", 1.0 + u.rank * 0.05)

# 보관소 고르기 (같은 장수는 한 칸)
func store_tile_at(point: Vector2) -> Dictionary:
	for t in store_tiles(local_seat):
		if store_mat(t.pos).has_point(point):
			return t
	return {}

func store_unit_at(point: Vector2) -> Dictionary:
	var t := store_tile_at(point)
	return any_unit(t.uids[0]) if not t.is_empty() else {}

func select_store_at(point: Vector2, additive: bool, double: bool) -> void:
	"""클릭: 그 칸의 한 명 · Shift: 한 명 더 · 더블클릭: 그 칸 모두"""
	var t := store_tile_at(point)
	if not selection_in_store():
		selection.clear()
	if t.is_empty():
		if not additive:
			selection.clear()
			selected = -1
		return
	var uids: Array = t.uids
	var pick: int = uids[0]
	if double:
		if not additive:
			selection.clear()
		for uid in uids:
			if not selection.has(uid):
				selection.append(uid)
	elif additive:
		var next := -1
		for uid in uids:
			if not selection.has(uid):
				next = uid
				break
		if next >= 0:
			selection.append(next)
			pick = next
		else:
			selection = selection.filter(func(x): return not uids.has(x))
	else:
		selection = [pick]
	selected = pick if selection.has(pick) else (selection[0] if not selection.is_empty() else -1)
	if sfx:
		sfx.play("select", 1.0 + int(t.rank) * 0.05)

func box_select_store(rect: Rect2, additive: bool) -> void:
	if not additive or not selection_in_store():
		selection.clear()
	for t in store_tiles(local_seat):
		if rect.intersects(store_mat(t.pos)):
			for uid in t.uids:
				if not selection.has(uid):
					selection.append(uid)
	selected = selection[0] if not selection.is_empty() else -1

func box_select(rect: Rect2, additive: bool) -> void:
	if not additive or selection_in_store():
		selection.clear()
	for u in units:
		if rect.grow(8).has_point(u.pos + Vector2(0, -14)) and not selection.has(u.uid):
			selection.append(u.uid)
	prune_selection()
	if not selection.is_empty() and not selection.has(selected):
		selected = selection[0]

func select_all() -> void:
	selection.clear()
	for u in (bench if viewing_store() else units):
		selection.append(u.uid)
	selected = selection[0] if not selection.is_empty() else -1

func begin_attack_order() -> void:
	if selection.is_empty():
		return
	pending_order = "attack"
	Input.set_default_cursor_shape(Input.CURSOR_CROSS)

func cancel_order() -> void:
	pending_order = ""
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)

func notify(text: String, warn: bool = false) -> void:
	if hud and me():
		hud.toast(text, Color("ff9a8a") if warn else Color("ffffff"))

func toggle_pause() -> void:
	if state == "play":
		paused = not paused

func toggle_speed() -> void:
	speed = 1 if speed >= 3 else speed + 1

func toggle_music() -> void:
	save.music = not bool(save.get("music", true))
	sfx.set_music_enabled(save.music)
	write_save()

# ───────────── 명령 (멀티에서는 서버를 거쳐 모두에게 같은 순서로) ─────────────
func issue(c: Array) -> bool:
	"""내 조작. 혼자면 바로 실행하고, 멀티면 서버로 보내 다음 턴에 모두가 함께 실행한다."""
	if multi:
		if state != "play":
			return false
		if net.state == "back" or catching:
			notify("다시 연결하는 중입니다", true)
			return false
		net.send({"t": "cmd", "c": c})
		return true
	return exec(local_seat, c)

func ids_of(v) -> Array:
	var out: Array = []
	if v is Array:
		for x in v:
			out.append(int(x))
	return out

# 명령별 필요한 인자 수 (잘못된 명령이 와도 모두의 게임이 멈추지 않게)
const CMD_ARGS := {"summon": 1, "sell": 2, "craft": 3, "stop": 2, "hold": 2, "move": 5, "focus": 3, "train": 2, "gamble": 2,
	"challenge": 2, "next": 1, "store": 2, "store_rank": 2, "deploy": 2, "deploy_all": 1, "altar": 2, "altar_auto": 1, "spin_all": 1, "auto_store": 2,
	"spin": 1, "pause": 1, "speed": 1, "leave": 1, "lost": 1, "back": 1, "boon": 2, "give": 2, "gift": 2, "ping": 2, "awaken": 2}

func exec(s: int, c: Array) -> bool:
	if c.is_empty() or not active.has(s):
		return false
	var name := String(c[0])
	if not CMD_ARGS.has(name) or c.size() < int(CMD_ARGS[name]):
		return false
	for i in range(1, c.size()):
		if not (c[i] is int or c[i] is float or c[i] is bool or c[i] is Array):
			return false
	if name in ["train", "gamble"] and (int(c[1]) < 0 or int(c[1]) > 3):
		return false
	if name == "challenge" and (int(c[1]) < 0 or int(c[1]) >= D.CHALLENGES.size()):
		return false
	if name == "craft" and (int(c[1]) < 0 or int(c[1]) >= R.RECIPES.size()):
		return false
	switch_seat(s)
	var ok := false
	match String(c[0]):
		"summon": ok = summon()
		"sell":
			for uid in ids_of(c[1]):
				ok = sell(uid) or ok
		"craft": ok = craft(int(c[1]), int(c[2]))
		"stop": ok = command_stop(ids_of(c[1]))
		"hold": ok = command_hold(ids_of(c[1]))
		"move": ok = command_move(Vector2(float(c[2]), float(c[3])), bool(c[4]), ids_of(c[1]))
		"focus": ok = command_focus(ids_of(c[1]), int(c[2]))
		"train": ok = train(int(c[1]))
		"gamble": ok = gamble(int(c[1]))
		"challenge": ok = challenge(int(c[1]))
		"next": ok = call_next_wave()
		"store": ok = bench_store(ids_of(c[1])) > 0
		"store_rank": ok = bench_store_rank(int(c[1])) > 0
		"deploy":
			var near = Vector2(clampf(float(c[2]), PL, PR), clampf(float(c[3]), PT, PB)) if c.size() >= 4 else null
			ok = bench_deploy_many(ids_of(c[1]) if c[1] is Array else [int(c[1])], near) > 0
		"auto_store":
			auto_store = bool(c[1])
			ok = true
		"deploy_all": ok = bench_deploy_all() > 0
		"altar": ok = altar_toggle(int(c[1]))
		"altar_auto": ok = altar_auto(c[1] if c.size() > 1 and c[1] is Array else [])
		"boon": ok = pick_boon(int(c[1]))
		"give": ok = give_gold(int(c[1]))
		"gift": ok = gift_to_partner(int(c[1]))
		"ping": ok = ping(int(c[1]))
		"awaken": ok = awaken(int(c[1]))
		"spin": ok = not altar_spin().is_empty()
		"spin_all": ok = not altar_spin_all(c[1] if c.size() > 1 and c[1] is Array else []).is_empty()
		"pause":
			toggle_pause()
			ok = true
			if multi and hud:
				hud.toast("%s: %s" % [seat_names[s], "일시정지" if paused else "다시 시작"], Color("ffe066"))
		"speed":
			toggle_speed()
			ok = true
		"leave":
			if multi and hud:
				hud.toast("%s님이 나갔습니다. 장수는 그 자리를 계속 지킵니다" % seat_names[s], Color("ff9a8a"))
			seat_note(s, " (나감)")
		"lost":
			seat_note(s, " (끊김)")
			if hud and s != local_seat:
				hud.toast("%s 연결이 끊겼습니다. 돌아올 때까지 장수가 자리를 지킵니다" % base_name(s), Color("ff9a8a"))
		"back":
			seat_note(s, "")
			if hud and s != local_seat:
				hud.toast("%s님이 돌아왔습니다!" % base_name(s), Color("8cffc0"))
	switch_seat(local_seat)
	prune_selection()
	return ok

func base_name(s: int) -> String:
	return String(seat_names[s]).trim_suffix(" (끊김)").trim_suffix(" (나감)")

func seat_note(s: int, note: String) -> void:
	seat_names[s] = base_name(s) + note

# ───────────── 멀티 턴 진행 ─────────────
func start_multi(seed: int, difficulty: int, seat_list: Array, me_seat: int) -> void:
	rng.seed = seed
	next_uid = 1
	elapsed = 0.0
	mission_timer = 0.0
	new_game(difficulty, seat_list, me_seat)
	if bool(save.get("auto_store", false)):
		issue(["auto_store", true])

func on_turn(n: int, cmds: Array) -> void:
	if not multi or state != "play":
		return
	if n < next_turn:
		return   # 이미 받은 턴
	if n > next_turn:
		# 턴이 빠지면 상대와 다른 판이 된다: 빠진 턴부터 다시 받는다. 그럴 수 없는 서버면 멈춘다
		if net.token != "":
			net.go_back()
			return
		on_net_closed("서버 신호를 놓쳐 상대와 판이 어긋났습니다. 방을 다시 만들어 주세요.")
		net.leave()
		return
	next_turn += 1
	turn_queue.append([n, cmds])

func run_turns(dt: float) -> void:
	if state != "play":
		turn_queue.clear()
		return
	step_budget = minf(step_budget + dt * 60.0 * speed, 24.0)
	if turn_queue.size() > CATCH_TURNS:
		set_catching(true)
	elif catching and turn_queue.size() <= 3:
		set_catching(false)
	var began := Time.get_ticks_msec()
	var behind := turn_queue.size() > 3
	var guard := 0
	while guard < 600:
		guard += 1
		if turn_steps > 0:
			if step_budget < 1.0 and not behind:
				break
			if catching and Time.get_ticks_msec() - began > 40:
				break   # 따라잡는 동안에도 화면이 멈추지 않게 나눠서 계산
			step(TICK)
			turn_steps -= 1
			step_budget -= 1.0
			if state != "play":
				break
		elif turn_queue.size() >= 2 or (not turn_queue.is_empty() and step_budget >= 6.0):
			# 한 턴을 미리 받아 두고 실행: 서버 턴이 조금 늦게 와도 멈칫하지 않는다
			var t: Array = turn_queue.pop_front()
			last_turn = int(t[0])
			if last_turn % SNAP_TURNS == 0 and not catching:
				save_multi(last_turn)
			if last_turn % 50 == 0 and last_turn > 0:
				last_hash = state_hash()
				net.send({"t": "hash", "n": last_turn, "h": last_hash})
			for c in t[1]:
				if c is Array and c.size() >= 2 and c[1] is Array:
					exec(int(c[0]), c[1])
			turn_steps = 0 if paused else TURN_STEPS * speed
			behind = turn_queue.size() > 3
		else:
			break
	step_budget = maxf(step_budget, 0.0)

func state_hash() -> String:
	var parts: Array = [next_uid, wave, enemies.size(), snappedf(elapsed, 0.001)]
	var hp := 0.0
	for e in enemies:
		hp += e.hp + e.d
	parts.append(snappedf(hp, 0.01))
	for q in active:
		var su := seat_units(q)
		var ux := 0.0
		for u in su:
			ux += u.pos.x + u.pos.y
		parts.append_array([seat_val(q, "gold"), seat_val(q, "jade"), su.size(), seat_bench(q).size(), snappedf(ux, 0.01)])
	return str(parts).md5_text().substr(0, 12)

func on_net_closed(msg: String) -> void:
	if multi and state == "play":
		state = "result"
		result = {"won": false, "reason": msg, "wave": wave, "kills": kills, "time": elapsed, "top": [], "found": found_this_run.duplicate(),
			"best": int(save.best[diff]), "merges": merges, "summons": summons, "net": true}
		if hud:
			hud.on_result()

# ───────────── 편의: 조합 알림 · 목표 장수 · 잠금 ─────────────
var goal_rows: Array = []     # [장수 id, 깊이, 가진 수, 필요 수]
var goal_progress := 0.0

func refresh_ready() -> void:
	ready_t = 0.25
	refresh_goal()
	ready_map.clear()
	var best := {}
	var g := goal_id()
	for i in range(R.RECIPES.size()):
		var rc: Dictionary = R.RECIPES[i]
		var used := recipe_units(rc, -1)
		if used.is_empty():
			continue
		var score: int = int(R.data(rc.result).rank) + (10 if rc.result == g or goal_need.has(rc.result) else 0)
		# 화살표는 필드에 선 기준 장수 하나에만
		var pick := -1
		for uid in used:
			var u := any_unit(uid)
			if not u.is_empty() and u.id == rc.base and (pick < 0 or unit_index(uid) >= 0):
				pick = uid
				if unit_index(uid) >= 0:
					break
		if pick < 0:
			continue
		if not ready_map.has(pick) or int(best[pick]) < score:
			ready_map[pick] = i
			best[pick] = score

func goal_id() -> int:
	return int(save.get("goal", -1))

func set_goal(id: int) -> void:
	save.goal = -1 if id == goal_id() else id
	write_save()
	ready_t = 0.0
	if hud and state == "play":
		hud.toast("목표 해제" if goal_id() < 0 else "목표: %s · 필요한 재료가 왼쪽 위에 보입니다" % R.title(id), Color("ffd166"))

func refresh_goal() -> void:
	goal_rows.clear()
	goal_need.clear()
	goal_progress = 0.0
	var g := goal_id()
	if g < 0 or not R.DATA.has(g) or state != "play":
		return
	var have := {}
	for u in units + bench:
		have[u.id] = int(have.get(u.id, 0)) + 1
	if int(have.get(g, 0)) > 0:
		goal_progress = 1.0
		return
	if R.recipe_for(g).is_empty():
		return
	var got := expand_goal(g, 1, have, true)
	goal_progress = clampf(got / float(maxi(1, R.material_cost(g))), 0.0, 0.99)

func expand_goal(id: int, depth: int, have: Dictionary, show: bool) -> float:
	"""목표 조합 트리를 펼친다. 가진 재료는 '찜'하고, 없는 재료는 그 재료의 조합식으로 내려간다."""
	var got := 0.0
	for m in R.recipe_for(id).materials:
		var mid: int = m[0]
		var n: int = m[1]
		var k := mini(int(have.get(mid, 0)), n)
		if k > 0:
			have[mid] = int(have[mid]) - k
			goal_need[mid] = int(goal_need.get(mid, 0)) + k
			got += R.material_cost(mid) * k
		if show and depth <= 2:
			goal_rows.append([mid, depth, k, n])
		for c in range(n - k):
			if not R.recipe_for(mid).is_empty():
				got += expand_goal(mid, depth + 1, have, show and c == 0 and depth < 2)
	return got

func toggle_auto_store() -> void:
	var on := not auto_store
	save["auto_store"] = on
	write_save()
	issue(["auto_store", on])
	notify("흔함 장수를 소환하면 보관소로 보냅니다" if on else "소환한 장수가 전장으로 나옵니다")

func toggle_lock() -> void:
	var ids: Array = selection.duplicate() if not selection.is_empty() else ([selected] if selected >= 0 else [])
	if ids.is_empty():
		notify("잠글 장수를 먼저 고르세요", true)
		return
	var lock := not locked.has(ids[0])
	for uid in ids:
		if lock:
			locked[uid] = true
		else:
			locked.erase(uid)
	notify(("%d명 잠금 · 팔거나 윤회단에 올리지 않습니다" if lock else "%d명 잠금 해제") % ids.size())
	if sfx:
		sfx.play("click")

func ready_at(p: Vector2, in_store: bool = false) -> int:
	"""머리 위 조합 화살표를 눌렀는지"""
	var slots := store_slots(local_seat) if in_store else {}
	for uid in ready_map:
		var at = null
		if in_store:
			at = slots.get(uid)
		else:
			var u := unit_by_uid(uid)
			if not u.is_empty():
				at = u.pos
		if at is Vector2 and Rect2(at + Vector2(-18, -96 if in_store else -104), Vector2(36, 36)).has_point(p):
			return uid
	return -1

# ───────────── 입력 ─────────────
func to_field(p: Vector2, q: int = -1) -> Vector2:
	var r := quad_rect(local_seat if q < 0 else q)
	return (p - r.position) / field_scale()

func in_field(p: Vector2) -> bool:
	if spectating():
		return false
	return quad_rect(local_seat).has_point(p)

func my_quad_at(p: Vector2) -> int:
	"""누른 곳이 내 전장(0·1)이나 내 보관소(2·3)면 그 칸"""
	var q := quad_at(p)
	return q if q == local_seat or q == store_q(local_seat) else -1

func field_to_screen(p: Vector2, q: int = -1) -> Vector2:
	var r := quad_rect(local_seat if q < 0 else q)
	return r.position + p * field_scale()

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		touch_mode = true
	elif event is InputEventMouseMotion and event.relative.length() > 0 and event.device != -1 and not Input.is_emulating_mouse_from_touch():
		pass
	if hud and hud.handle_input(event):
		get_viewport().set_input_as_handled()
		return
	if state != "play":
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_SPACE: issue(["summon"])
			KEY_DELETE, KEY_BACKSPACE: sell_selected()
			KEY_N: issue(["next"])
			KEY_P: issue(["pause"])
			KEY_F: issue(["speed"])
			KEY_H: issue(["hold", selection.duplicate()])
			KEY_S: issue(["stop", selection.duplicate()])
			KEY_Z: toggle_zoom()
			KEY_TAB: toggle_store_view()
			KEY_L: toggle_lock()
			KEY_F1, KEY_F2: view_seat(event.physical_keycode - KEY_F1)
			KEY_A:
				if event.ctrl_pressed or event.meta_pressed:
					select_all()
				else:
					begin_attack_order()
			KEY_ESCAPE:
				if spectating():
					view_seat(local_seat)
				elif pending_order != "":
					cancel_order()
				else:
					selection.clear()
					selected = -1
		return
	if paused:
		return
	if event is InputEventMouseButton:
		var mq := my_quad_at(event.position)
		var in_store := mq >= 2
		if in_store and event.pressed and (event.button_index == MOUSE_BUTTON_WHEEL_DOWN or event.button_index == MOUSE_BUTTON_WHEEL_UP):
			if store_pages(local_seat) > 1:
				store_turn_page(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
			return
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and mq >= 0:
			cancel_order()
			var rp := to_field(event.position, mq)
			if in_store:
				# 전장 장수를 보관소 칸에 우클릭 → 보관
				if not selection_in_store() and not selection.is_empty():
					bench_store_selected()
			elif selection_in_store():
				# 보관소 장수를 전장에 우클릭 → 그쪽으로 출전
				deploy_selected(rp)
				if field:
					field.move_marker(rp, false)
			else:
				command_at(rp)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and mq >= 0:
				var p0 := to_field(event.position, mq)
				if pending_order == "attack" and not in_store:
					cancel_order()
					command_at(p0, true)
					return
				var ru := ready_at(p0, in_store)
				if ru >= 0:
					issue(["craft", ready_map[ru], ru])
					ready_t = 0.0
					return
				dragging = true
				drag_q = mq
				drag_start = p0
				drag_now = p0
			elif not event.pressed and dragging:
				dragging = false
				var p := to_field(event.position, drag_q)
				if drag_q >= 2:
					if drag_start.distance_to(p) < 10:
						var su := store_unit_at(p)
						var now2 := Time.get_ticks_msec() / 1000.0
						var dbl2: bool = event.double_click or (not su.is_empty() and su.uid == last_click_uid and now2 - last_click_time < 0.35)
						last_click_time = now2
						last_click_uid = su.uid if not su.is_empty() else -1
						select_store_at(p, event.shift_pressed, dbl2)
					else:
						box_select_store(Rect2(drag_start, p - drag_start).abs(), event.shift_pressed)
					return
				if drag_start.distance_to(p) < 10:
					var now := Time.get_ticks_msec() / 1000.0
					var u := unit_at(p)
					var dbl: bool = event.double_click or (not u.is_empty() and u.uid == last_click_uid and now - last_click_time < 0.35)
					last_click_time = now
					last_click_uid = u.uid if not u.is_empty() else -1
					if u.is_empty() and touch_mode and selection_in_store():
						deploy_selected(p)
					elif u.is_empty() and touch_mode and not selection.is_empty():
						command_at(p)
					else:
						select_at(p, event.shift_pressed, dbl)
				else:
					box_select(Rect2(drag_start, p - drag_start).abs(), event.shift_pressed)
	elif event is InputEventMouseMotion and dragging:
		drag_now = to_field(event.position, drag_q)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		dragging = false
