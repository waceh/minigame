extends Node2D
# 난세의 수호자 — 원랜디식 삼국지 랜덤 디펜스
# 적은 진영을 둘러싼 길을 끝없이 돈다. 살아 있는 적이 한도에 닿거나, 적장을 제한 시간 안에 못 잡으면 패배.
const R = preload("res://scripts/roster.gd")
const D = preload("res://scripts/data.gd")
const Field = preload("res://scripts/field.gd")
const Hud = preload("res://scripts/hud.gd")
const SFX = preload("res://scripts/sfx.gd")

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
const MAX_UNITS := 36
const WAVES := 30
const WAVE_TIME := 30.0
const PREP_TIME := 18.0
const MELEE_REACH := 58.0
const MOVE_SPEED := 130.0
const SAVE_PATH := "user://tk_save_v6.json"
# 밸런스 값 (tests/balance_sim.gd로 조정)
var HP_GROWTH := 1.22
var WAVE_COUNT := 38.0
var BOSS_BASE := 20.0
var BOSS_PER := 0.7

var field
var hud
var sfx
var rng := RandomNumberGenerator.new()
var persist := true
var save := {"best": [0, 0, 0], "clears": [0, 0, 0], "found": [], "games": 0, "kills": 0, "music": true}

# 진행 상태
var state := "title"   # title / play / result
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
var enemies: Array = []
var shots: Array = []
var next_uid := 1
var upgrades := [0, 0, 0, 0]
var kills := 0
var elapsed := 0.0
var merges := 0
var summons := 0
var gambles := 0
var challenge_kills := 0
var challenge_cd := [0.0, 0.0, 0.0]
var missions_done := {}
var mission_timer := 0.0
var result := {}
var danger_timer := 0.0
var found_this_run: Array = []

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

func _ready() -> void:
	Input.emulate_mouse_from_touch = true
	RenderingServer.set_default_clear_color(Color("17121f"))
	rng.randomize()
	load_save()
	field = Field.new()
	field.game = self
	field.position = Vector2(0, FIELD_Y)
	add_child(field)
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

func write_save() -> void:
	if not persist:
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(save))

func discover(id: int) -> bool:
	if save.found.has(id):
		return false
	save.found.append(id)
	found_this_run.append(id)
	write_save()
	return true

# ───────────── 판 시작/끝 ─────────────
func new_game(difficulty: int = 1) -> void:
	diff = clampi(difficulty, 0, 2)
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
	enemies.clear()
	shots.clear()
	selection.clear()
	selected = -1
	pending_order = ""
	upgrades = [0, 0, 0, 0]
	kills = 0
	elapsed = 0
	merges = 0
	summons = 0
	gambles = 0
	challenge_kills = 0
	challenge_cd = [0.0, 0.0, 0.0]
	missions_done = {}
	found_this_run = []
	result = {}
	if field:
		field.reset()
		field.set_chapter(0, false)
	if hud:
		hud.on_new_game()
	if sfx:
		sfx.music("battle")
	save.games = int(save.games) + 1
	write_save()

func end_game(won: bool, reason: String = "") -> void:
	if state != "play":
		return
	state = "result"
	var reached := wave if won else maxi(0, wave - 1)
	var best: Array = save.best
	best[diff] = maxi(int(best[diff]), reached)
	if won:
		var clears: Array = save.clears
		clears[diff] = int(clears[diff]) + 1
	save.kills = int(save.kills) + kills
	write_save()
	var top := units.duplicate()
	top.sort_custom(func(a, b): return a.dmg > b.dmg)
	result = {"won": won, "reason": reason, "wave": wave, "kills": kills, "time": elapsed, "top": top.slice(0, 5),
		"found": found_this_run.duplicate(), "best": best[diff], "merges": merges, "summons": summons}
	pending_order = ""
	dragging = false
	if sfx:
		sfx.music("title" if not won else "victory")
		sfx.play("fanfare" if won else "lose")
	if hud:
		hud.on_result()

func go_title() -> void:
	state = "title"
	paused = false
	units.clear()
	enemies.clear()
	shots.clear()
	selection.clear()
	selected = -1
	if field:
		field.reset()
	if sfx:
		sfx.music("title")

func enemy_cap() -> int:
	return int(D.DIFFS[diff].cap)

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
		"dmg": 0.0, "moving": false, "focus": -1, "haste": 0.0, "born": 0.0, "walk": 0.0, "phase": rng.randf() * 10.0}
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
	if gold < R.SUMMON_COST:
		notify("금화가 부족합니다 (소환 %d금)" % R.SUMMON_COST, true)
		return false
	if units.size() >= MAX_UNITS:
		notify("병력이 가득 찼습니다. 조합하거나 판매하세요.", true)
		return false
	gold -= R.SUMMON_COST
	summons += 1
	var rank := R.summon_rank(rng.randi_range(0, 9999), upgrades[3])
	var pool: Array = R.SUMMON_POOLS[rank]
	var id: int = pool[rng.randi_range(0, pool.size() - 1)]
	var u := add_unit(id, SUMMON_POINT, free_spot())
	u.investment = R.SUMMON_COST
	select_only(u.uid)
	announce_unit(u, "소환")
	return true

func announce_unit(u: Dictionary, how: String) -> void:
	if field:
		field.summon_fx(u.pos, u.rank)
	if sfx:
		sfx.play("summon%d" % mini(u.rank, 5))
	if hud and u.rank >= 1:
		hud.unit_banner(u.id, how)

func select_only(uid: int) -> void:
	selection = [uid]
	selected = uid

# ───────────── 조합 ─────────────
func recipe_units(recipe: Dictionary) -> Array:
	"""재료로 쓸 장수 uid 목록 (부족하면 빈 배열). 선택한 기준 장수를 먼저 쓴다."""
	var used: Array = []
	var base_uid := -1
	var sel := unit_by_uid(selected)
	if not sel.is_empty() and sel.id == recipe.base:
		base_uid = sel.uid
	for m in recipe.materials:
		var need: int = m[1]
		var got := 0
		if m[0] == recipe.base and base_uid >= 0:
			used.append(base_uid)
			got += 1
		for u in units:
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
	for u in units:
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

func craft(index: int) -> bool:
	if not can_play() or index < 0 or index >= R.RECIPES.size():
		return false
	var recipe: Dictionary = R.RECIPES[index]
	var used := recipe_units(recipe)
	if used.is_empty():
		notify("재료가 부족합니다: " + recipe_text(recipe), true)
		if sfx:
			sfx.play("deny")
		return false
	var base: Dictionary = {}
	var sel := unit_by_uid(selected)
	if not sel.is_empty() and used.has(sel.uid) and sel.id == recipe.base:
		base = sel
	else:
		for uid in used:
			var u := unit_by_uid(uid)
			if u.id == recipe.base:
				base = u
				break
	var invest := 0
	var froms: Array = []
	for uid in used:
		var u := unit_by_uid(uid)
		invest += int(u.investment)
		if uid != base.uid:
			froms.append(u.pos)
	var spot: Vector2 = base.anchor
	var pos: Vector2 = base.pos
	var hold: bool = base.order == "hold"
	units = units.filter(func(u): return not used.has(u.uid))
	selection = selection.filter(func(uid): return not used.has(uid))
	var p := add_unit(recipe.result, pos, spot, invest)
	p.moving = false
	p.pos = pos
	if hold:
		p.order = "hold"
	merges += 1
	select_only(p.uid)
	if field:
		field.merge_fx(froms, pos, p.rank)
	if sfx:
		sfx.play("merge" if p.rank < 3 else "legend")
	if hud:
		hud.unit_banner(p.id, "조합")
		if p.rank >= 3:
			hud.flash(R.RANK_COLORS[p.rank])
	return true

func recipe_text(recipe: Dictionary) -> String:
	var parts: Array = []
	for m in recipe.materials:
		parts.append("%s%s" % [R.title(m[0]), (" ×%d" % m[1]) if m[1] > 1 else ""])
	return " + ".join(parts)

# ───────────── 판매 · 훈련 · 점괘 · 도전 ─────────────
func sell_value(u: Dictionary) -> int:
	return int(floor(u.investment * 0.7))

func sell(uid: int) -> bool:
	if not can_play():
		return false
	var i := unit_index(uid)
	if i < 0:
		return false
	var u: Dictionary = units[i]
	var value := sell_value(u)
	gold += value
	units.remove_at(i)
	selection.erase(uid)
	selected = selection[0] if not selection.is_empty() else -1
	if field:
		field.float_text(u.pos + Vector2(0, -30), "+%d" % value, Color("ffe066"))
		field.sparkle(u.pos, Color("ffe066"), 10)
	if sfx:
		sfx.play("coin")
	return true

func sell_selected() -> bool:
	if selected < 0:
		return false
	return sell(selected)

func upgrade_cost(track: int) -> int:
	var lv: int = upgrades[track]
	match track:
		0: return 30 + lv * 15
		1: return 60 + lv * 30
		2: return 120 + lv * 50
		_: return 50 + lv * 40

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
		var pool: Array = R.SUMMON_POOLS[1] if kind == 0 else (R.SUMMON_POOLS[2] if kind == 1 else [9, 10, 11])
		var id: int = pool[rng.randi_range(0, pool.size() - 1)]
		var u := add_unit(id, SUMMON_POINT, free_spot())
		u.investment = R.material_cost(id)
		select_only(u.uid)
		announce_unit(u, "점괘")
		if kind == 2 and hud:
			hud.flash(R.RANK_COLORS[3])
		return true
	var roll := rng.randi_range(0, 99)
	var win := 0 if roll < 50 else (30 if roll < 75 else (60 if roll < 90 else 120))
	gold += win
	if hud:
		hud.gamble_result(win)
	if sfx:
		sfx.play("coin" if win > 0 else "deny")
		if win >= 120:
			sfx.play("fanfare")
	return true

func challenge_ready(i: int) -> bool:
	if challenge_cd[i] > 0 or wave < int(D.CHALLENGES[i].unlock):
		return false
	for e in enemies:
		if e.kind == "side" and e.side == i:
			return false
	return true

func challenge(i: int) -> bool:
	if not can_play() or not challenge_ready(i):
		return false
	var c: Dictionary = D.CHALLENGES[i]
	var e := spawn_enemy("side", i)
	e.hp = grunt_hp(maxi(wave, 1)) * float(c.hp)
	e.max = e.hp
	e.timer = D.CHALLENGE_TIME
	e.spd = 70.0
	challenge_cd[i] = float(c.cooldown)
	if hud:
		hud.big_banner(c.name + " 출현!", "%d초 안에 처치하면 보상" % int(D.CHALLENGE_TIME), Color("ffb84a"))
	if sfx:
		sfx.play("horn")
	return true

# ───────────── 진(웨이브) ─────────────
func grunt_hp(w: int) -> float:
	return (24.0 * pow(HP_GROWTH, w - 1) + w * 6.0) * float(D.DIFFS[diff].hp)

func wave_bonus(w: int) -> int:
	return 20 + w * 3

func begin_wave() -> void:
	wave += 1
	var ch := D.chapter(wave)
	if wave > 1 and (wave - 1) % 5 == 0 and field:
		field.set_chapter(D.chapter_index(wave), true)
	if (wave - 1) % 5 == 0 and hud:
		hud.chapter_banner(D.chapter_index(wave))
	gold += wave_bonus(wave)
	if wave % 5 == 0:
		var b := spawn_enemy("boss", D.chapter_index(wave))
		boss_uid = b.uid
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
	if not can_play() or wave >= WAVES or spawn_left > 0 or boss_alive():
		return false
	var bonus := int(wave_time)
	gold += bonus
	if bonus > 0 and hud:
		hud.toast("다음 진 조기 호출 · +%d금" % bonus, Color("ffe066"))
	begin_wave()
	return true

func boss_alive() -> bool:
	return not enemy_by_uid(boss_uid).is_empty()

func spawn_enemy(kind: String, idx: int) -> Dictionary:
	var ch := D.chapter(maxi(wave, 1))
	var hp := grunt_hp(maxi(wave, 1)) * float(ch.hp)
	var spd := (78.0 + wave * 1.2) * float(ch.speed)
	var e := {"uid": next_uid, "kind": kind, "sprite": idx, "d": 0.0, "hp": hp, "max": hp, "spd": spd, "slow": 0.0,
		"stun": 0.0, "burn": 0.0, "burn_dps": 0.0, "flash": 0.0, "elite": false, "side": -1, "timer": 0.0,
		"pos": path_pos(0), "dir": 1.0, "dead": false, "phase": rng.randf() * 4.0}
	next_uid += 1
	if kind == "grunt":
		e.sprite = int(ch.sprite)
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
	return e

func enemy_by_uid(uid: int) -> Dictionary:
	if uid < 0:
		return {}
	for e in enemies:
		if e.uid == uid and not e.dead:
			return e
	return {}

func alive_count() -> int:
	var n := 0
	for e in enemies:
		if not e.dead:
			n += 1
	return n

# ───────────── 시뮬레이션 ─────────────
func _process(dt: float) -> void:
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
	for i in range(3):
		challenge_cd[i] = maxf(0.0, challenge_cd[i] - dt)
	update_wave(dt)
	update_enemies(dt)
	update_units(dt)
	update_shots(dt)
	cleanup()
	mission_timer -= dt
	if mission_timer <= 0:
		mission_timer = 0.5
		check_missions()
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
			spawn_enemy("grunt", 0)
			spawn_left -= 1
			spawn_cd = 0.52
	if boss_uid >= 0:
		if boss_alive():
			boss_time -= dt
			if boss_time <= 0:
				end_game(false, "적장 %s을(를) 제한 시간 안에 잡지 못했습니다." % D.chapter(wave).boss)
				return
		else:
			boss_uid = -1
	if wave_time <= 0 and wave < WAVES:
		begin_wave()

func update_enemies(dt: float) -> void:
	for e in enemies:
		if e.dead:
			continue
		e.flash = maxf(0.0, e.flash - dt)
		e.slow = maxf(0.0, e.slow - dt)
		if e.burn > 0:
			e.burn = maxf(0.0, e.burn - dt)
			hurt(e, e.burn_dps * dt, null, false, false)
			if e.dead:
				continue
		if e.stun > 0:
			e.stun = maxf(0.0, e.stun - dt)
		else:
			e.d += e.spd * dt * (0.62 if e.slow > 0 else 1.0)
		e.pos = path_pos(e.d)
		e.dir = path_dir(e.d)
		if e.kind == "side":
			e.timer -= dt
			if e.timer <= 0:
				e.dead = true
				e.escaped = true
				if hud:
					hud.toast("%s이(가) 달아났습니다" % D.CHALLENGES[e.side].name, Color("c8c8d8"))

func aura_units() -> Array:
	var out: Array = []
	for u in units:
		if R.data(u.id).kind == "aura":
			out.append(u)
	return out

func damage_mult(u: Dictionary, auras: Array) -> float:
	var m: float = 1.0 + upgrades[R.upgrade_track(u.id)] * 0.1
	for a in auras:
		if a.uid != u.uid and a.pos.distance_to(u.pos) < 190:
			m *= 1.2
			break
	return m

func reach(u: Dictionary) -> float:
	return MELEE_REACH if R.is_melee(u.id) else float(R.data(u.id).range)

func find_target(u: Dictionary, r: float) -> Dictionary:
	var f := enemy_by_uid(u.focus)
	if not f.is_empty() and f.pos.distance_to(u.pos) <= r:
		return f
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
	return best

func update_units(dt: float) -> void:
	var auras := aura_units()
	for u in units:
		u.born += dt
		u.atk = maxf(0.0, u.atk - dt)
		u.haste = maxf(0.0, u.haste - dt)
		u.cd -= dt * (1.5 if u.haste > 0 else 1.0)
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
					for e in enemies:
						if e.dead:
							continue
						var da: float = e.pos.distance_to(u.anchor)
						if da < leash:
							var du: float = e.pos.distance_to(u.pos)
							if du < nd:
								nd = du
								near = e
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
	for i in range(units.size()):
		var a: Dictionary = units[i]
		for j in range(i + 1, units.size()):
			var b: Dictionary = units[j]
			var off: Vector2 = a.pos - b.pos
			var dist := off.length()
			if dist < 24 and dist > 0.01:
				var a_rest: bool = a.order == "hold" or (not a.moving and a.pos.distance_to(a.anchor) < 3)
				var b_rest: bool = b.order == "hold" or (not b.moving and b.pos.distance_to(b.anchor) < 3)
				if a_rest and b_rest:
					continue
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
	var crit := rng.randf() < 0.1
	if crit:
		dmg *= 2.0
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
				target.stun = maxf(target.stun, 1.0)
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
				sfx.play("zap", rng.randf_range(0.9, 1.2))
		_:
			shots.append({"pos": u.pos + Vector2(u.face * 10, -22), "target": target.uid, "last": target.pos, "kind": kind,
				"dmg": dmg, "crit": crit, "unit": u.uid, "rank": u.rank, "speed": 620.0 if kind == "rapid" else 460.0, "col": col})
	if u.rank >= 2:
		u.mana += 14.0 * st.rate
		if u.mana >= 100.0:
			u.mana = 0.0
			cast_skill(u, target, dmg / (2.0 if crit else 1.0))
	if sfx and kind in ["melee", "cleave", "stun"]:
		sfx.play("hit", rng.randf_range(0.85, 1.25))

func area(center: Vector2, rad: float, dmg: float, u, crit: bool, effect: String = "") -> void:
	for e in enemies:
		if e.dead:
			continue
		if e.pos.distance_to(center) <= rad:
			hurt(e, dmg, u, crit, crit)
			if effect == "slow":
				e.slow = maxf(e.slow, 2.0)
			elif effect == "burn":
				e.burn = 3.0
				e.burn_dps = maxf(e.burn_dps if e.burn > 0 else 0.0, dmg * 0.22)
			elif effect == "stun":
				e.stun = maxf(e.stun, 1.5)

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
			pool.shuffle()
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
				t.slow = maxf(t.slow, 2.5)
			if field:
				field.impact(t.pos, s.col)

func hurt(e: Dictionary, amount: float, u, crit: bool, show: bool) -> void:
	if e.dead or amount <= 0:
		return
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
	var g := 1
	if e.elite:
		g = 5
	if e.kind == "boss":
		g = 100 + wave * 5
		jade += 2 + D.chapter_index(wave)
		if hud:
			hud.big_banner("적장 %s 격파!" % D.chapter(wave).boss, "+%d금 · 보옥 +%d" % [g, 2 + D.chapter_index(wave)], Color("ffd166"))
		if field:
			field.shake(8)
			field.boss_death(e.pos)
		if sfx:
			sfx.play("fanfare")
		if wave >= WAVES:
			gold += g
			end_game(true)
			return
		wave_time = minf(wave_time, 6.0)
	elif e.kind == "side":
		var c: Dictionary = D.CHALLENGES[e.side]
		g = int(c.gold)
		jade += int(c.jade)
		challenge_kills += 1
		if hud:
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
		sfx.play("pop", rng.randf_range(0.8, 1.3))

func cleanup() -> void:
	enemies = enemies.filter(func(e): return not e.dead)

# ───────────── 미션 ─────────────
func mission_progress(m: Dictionary) -> Array:
	match String(m.kind):
		"merges": return [merges, m.need]
		"kills": return [kills, m.need]
		"gambles": return [gambles, m.need]
		"challenges": return [challenge_kills, m.need]
		"upgrades": return [upgrades[0] + upgrades[1] + upgrades[2] + upgrades[3], m.need]
		"rank":
			var top := 0
			for u in units:
				if u.rank >= int(m.need):
					top = 1
			return [top, 1]
		"count_rank1":
			var n := 0
			for u in units:
				if u.rank == 1:
					n += 1
			return [n, m.need]
		"distinct_rank0":
			var ids := {}
			for u in units:
				if u.rank == 0:
					ids[u.id] = true
			return [ids.size(), m.need]
		"names":
			var have := 0
			for name in m.names:
				for u in units:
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
			if hud:
				var reward := ("+%d금 " % m.gold if m.gold > 0 else "") + ("보옥 +%d" % m.jade if m.jade > 0 else "")
				hud.toast("미션 완료 · %s  %s" % [m.name, reward], Color("8cffc0"))
			if sfx:
				sfx.play("mission")

# ───────────── 명령 ─────────────
func selected_units() -> Array:
	var out: Array = []
	for uid in selection:
		var u := unit_by_uid(uid)
		if not u.is_empty():
			out.append(u)
	return out

func prune_selection() -> void:
	selection = selection.filter(func(uid): return unit_index(uid) >= 0)
	if not selection.has(selected):
		selected = selection[0] if not selection.is_empty() else -1

func command_move(point: Vector2, attack_move: bool = false) -> void:
	var list := selected_units()
	if list.is_empty():
		return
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
	if field:
		field.move_marker(point, attack_move)
	if sfx:
		sfx.play("click")

func enemy_at(point: Vector2, radius: float = 30.0) -> Dictionary:
	var best: Dictionary = {}
	var bd := radius
	for e in enemies:
		if e.dead:
			continue
		var big := 1.6 if e.kind != "grunt" else 1.0
		var d: float = (e.pos + Vector2(0, -14 * big)).distance_to(point)
		if d < bd * big:
			bd = d
			best = e
	return best

func command_at(point: Vector2, attack_move: bool = false) -> void:
	var e := enemy_at(point)
	if not e.is_empty() and not selection.is_empty():
		for u in selected_units():
			u.focus = e.uid
			u.order = "attack"
		if field:
			field.target_marker(e.uid)
		if sfx:
			sfx.play("click")
		return
	command_move(point, attack_move)

func command_stop() -> void:
	for u in selected_units():
		u.order = "guard"
		u.anchor = u.pos
		u.focus = -1
		u.moving = false

func command_hold() -> void:
	for u in selected_units():
		u.order = "hold"
		u.anchor = u.pos
		u.focus = -1
		u.moving = false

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

func box_select(rect: Rect2, additive: bool) -> void:
	if not additive:
		selection.clear()
	for u in units:
		if rect.grow(8).has_point(u.pos + Vector2(0, -14)) and not selection.has(u.uid):
			selection.append(u.uid)
	prune_selection()
	if not selection.is_empty() and not selection.has(selected):
		selected = selection[0]

func select_all() -> void:
	selection.clear()
	for u in units:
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
	if hud:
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

# ───────────── 입력 ─────────────
func to_field(p: Vector2) -> Vector2:
	return p - Vector2(0, FIELD_Y)

func in_field(p: Vector2) -> bool:
	return p.y >= FIELD_Y and p.y < FIELD_Y + FIELD_H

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
			KEY_SPACE: summon()
			KEY_DELETE, KEY_BACKSPACE: sell_selected()
			KEY_N: call_next_wave()
			KEY_P: toggle_pause()
			KEY_F: toggle_speed()
			KEY_H: command_hold()
			KEY_S: command_stop()
			KEY_A:
				if event.ctrl_pressed or event.meta_pressed:
					select_all()
				else:
					begin_attack_order()
			KEY_ESCAPE:
				if pending_order != "":
					cancel_order()
				else:
					selection.clear()
					selected = -1
		return
	if paused:
		return
	if event is InputEventMouseButton:
		var p := to_field(event.position)
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and in_field(event.position):
			cancel_order()
			command_at(p)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and in_field(event.position):
				if pending_order == "attack":
					cancel_order()
					command_at(p, true)
					return
				dragging = true
				drag_start = p
				drag_now = p
			elif not event.pressed and dragging:
				dragging = false
				if drag_start.distance_to(p) < 10:
					var now := Time.get_ticks_msec() / 1000.0
					var u := unit_at(p)
					var dbl: bool = event.double_click or (not u.is_empty() and u.uid == last_click_uid and now - last_click_time < 0.35)
					last_click_time = now
					last_click_uid = u.uid if not u.is_empty() else -1
					if u.is_empty() and touch_mode and not selection.is_empty():
						command_at(p)
					else:
						select_at(p, event.shift_pressed, dbl)
				else:
					box_select(Rect2(drag_start, p - drag_start).abs(), event.shift_pressed)
	elif event is InputEventMouseMotion and dragging:
		drag_now = to_field(event.position)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		dragging = false
