extends Node2D
# 스타 편대: 오리온 방어선
# 모든 화면을 _draw()로 그리는 단일 노드 게임. 캠페인 5섹터 + 아케이드 + 격납고.

const D = preload("res://scripts/data.gd")
const SFX = preload("res://scripts/sfx.gd")
const BASE_FONT = preload("res://font.ttf")
var FONT: FontVariation
var BOLD: FontVariation
const W := 480.0
const H := 800.0
const TOP := 58.0
const CYAN := Color("66ebff")
const GOLD := Color("ffcf70")
const PINK := Color("ff718e")
const DIM := Color("8a9cc0")
const SAVE_PATH := "user://starfighter_save.json"

var rng := RandomNumberGenerator.new()
var sfx: Node
var clock := 0.0
var stars: Array = []

# 화면 상태: title, sectors, hangar, records, dialog, playing, warning, clear, gameover, ending
var mode := "title"
var paused := false
var buttons: Array = []
var menu_index := 0
var mouse_pos := Vector2(-1, -1)
var save := {}

# 대화
var dialog_lines: Array = []
var dialog_i := 0
var dialog_shown := 0.0
var dialog_done: Callable
var dialog_title := ""

# 진행
var arcade := false
var sector := 0
var wave_i := 0
var arcade_wave := 0
var score := 0
var run_credits := 0
var kills := 0
var misses := 0
var combo := 0
var combo_t := 0.0
var best_combo := 0
var drop_counter := 0
var phase_t := 0.0
var warning_t := 0.0
var clear_info := {}

# 플레이어
var ship: Dictionary = {}
var player := Vector2(240, 700)
var lives := 3
var bombs := 2
var power := 1
var shield := false
var missiles := 0.0
var invincible := 0.0
var fire_t := 0.0
var missile_t := 0.0
var focus := false
var bomb_flash := 0.0
var shake := 0.0
var dead_t := 0.0

# 개체
var enemies: Array = []
var shots: Array = []
var bullets: Array = []
var lasers: Array = []
var pickups: Array = []
var sparks: Array = []
var texts: Array = []
var rocks: Array = []
var boss = null
var wave_def: Dictionary = {}
var dive_t := 2.0
var stream_left := 0
var stream_t := 0.0
var wave_delay := 0.0

# 터치
var touch_id := -1
var touch_start := Vector2.ZERO
var touch_player := Vector2.ZERO
var bomb_btn := Rect2(398, 706, 70, 70)
var pause_btn := Rect2(428, 4, 48, 48)

# ───────────────────────── 초기화 ─────────────────────────
func make_font(weight: int) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = BASE_FONT
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	return f

func _init():
	FONT = make_font(500)
	BOLD = make_font(800)

func _ready():
	rng.randomize()
	sfx = SFX.new()
	add_child(sfx)
	for i in range(110):
		stars.append(Vector3(rng.randf_range(0, W), rng.randf_range(0, H), rng.randf_range(0.2, 1.0)))
	load_save()
	sfx.muted = not save.sound
	sfx.music_on = save.music
	ship = ship_def(save.ship)
	goto_title()

func load_save():
	save = {"best_campaign": 0, "best_arcade": 0, "cleared": 0, "credits": 0, "upgrades": {}, "ship": "falcon",
		"seen_intro": false, "total_kills": 0, "best_wave": 0, "music": true, "sound": true, "endings": 0}
	if FileAccess.file_exists(SAVE_PATH):
		var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
		if data is Dictionary:
			for k in data: save[k] = data[k]
	# 예전 버전 기록 이어받기
	if FileAccess.file_exists("user://record.txt"):
		save.best_arcade = maxi(int(save.best_arcade), int(FileAccess.get_file_as_string("user://record.txt")))

func write_save():
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(save))

func upgrade_level(id: String) -> int:
	return int(save.upgrades.get(id, 0))

func ship_def(id: String) -> Dictionary:
	for s in D.SHIPS:
		if s.id == id: return s
	return D.SHIPS[0]

func ship_unlocked(s: Dictionary) -> bool:
	return int(save.cleared) >= int(s.unlock)

# ───────────────────────── 화면 전환 ─────────────────────────
func goto_title():
	mode = "title"
	paused = false
	menu_index = 0
	sfx.music("title")

func start_dialog(lines: Array, title: String, done: Callable):
	dialog_lines = lines
	dialog_i = 0
	dialog_shown = 0.0
	dialog_done = done
	dialog_title = title
	mode = "dialog"
	sfx.music("title")

func advance_dialog():
	var line: Array = dialog_lines[dialog_i]
	if dialog_shown < line[1].length():
		dialog_shown = line[1].length()
		return
	sfx.play("select")
	dialog_i += 1
	dialog_shown = 0.0
	if dialog_i >= dialog_lines.size():
		dialog_done.call()

func begin_campaign(s: int):
	arcade = false
	sector = s
	if s == 0 and not save.seen_intro:
		start_dialog(D.STORY.intro, "프롤로그", _after_intro.bind(s))
	else:
		_sector_briefing(s)

func _after_intro(s: int):
	save.seen_intro = true
	write_save()
	_sector_briefing(s)

func _sector_briefing(s: int):
	sector = s
	start_dialog(D.STORY.before[s], D.SECTORS[s].name, start_game)

func open_sectors():
	menu_index = 0
	mode = "sectors"

func open_hangar():
	menu_index = 0
	mode = "hangar"

func open_records():
	menu_index = 0
	mode = "records"

func toggle_music():
	save.music = not save.music
	sfx.set_music_enabled(save.music)
	write_save()

func toggle_sound():
	save.sound = not save.sound
	sfx.muted = not save.sound
	write_save()

func select_ship(id: String):
	save.ship = id
	ship = ship_def(id)
	write_save()

func buy_upgrade(id: String, cost: int, lv: int):
	if int(save.credits) < cost: return
	save.credits = int(save.credits) - cost
	save.upgrades[id] = lv + 1
	write_save()
	sfx.play("power")

func resume_game():
	paused = false

func restart_from_pause():
	paused = false
	if arcade: begin_arcade()
	else: continue_sector()

func quit_to_title():
	paused = false
	bank_credits()
	goto_title()

func begin_arcade():
	arcade = true
	sector = 0
	start_game()

# ───────────────────────── 게임 시작 ─────────────────────────
func start_game():
	ship = ship_def(save.ship)
	score = 0
	run_credits = 0
	kills = 0
	misses = 0
	combo = 0
	best_combo = 0
	drop_counter = 0
	lives = int(ship.lives) + upgrade_level("armor")
	bombs = int(ship.bombs) + upgrade_level("bombs")
	start_sector_state()
	mode = "playing"
	paused = false

func start_sector_state():
	power = 1 + upgrade_level("power")
	shield = false
	missiles = 0.0
	player = Vector2(240, 700)
	invincible = 2.0
	wave_i = -1
	arcade_wave = 0
	enemies.clear()
	shots.clear()
	bullets.clear()
	lasers.clear()
	pickups.clear()
	texts.clear()
	boss = null
	wave_delay = 1.2
	phase_t = 0.0
	rocks.clear()
	if sector_def().get("rocks", false):
		for i in range(9): rocks.append({"p": Vector2(rng.randf_range(0, W), rng.randf_range(-H, H)), "r": rng.randf_range(10, 34), "v": rng.randf_range(30, 70), "a": rng.randf() * TAU})
	sfx.music("stage")

func sector_def() -> Dictionary:
	return D.SECTORS[sector % D.SECTORS.size()]

func difficulty() -> float:
	if arcade: return 1.0 + arcade_wave * 0.06
	return 1.0 + sector * 0.1 + wave_i * 0.02

func next_wave():
	bullets.clear()
	if arcade:
		arcade_wave += 1
		sector = int((arcade_wave - 1) / 6) % D.SECTORS.size()
		if arcade_wave % 6 == 0:
			start_warning()
			return
		var sd: Dictionary = D.SECTORS[mini(4, int(arcade_wave / 5))]
		var wd: Dictionary = sd.waves[rng.randi_range(0, sd.waves.size() - 1)]
		spawn_wave(wd)
		return
	wave_i += 1
	if wave_i >= sector_def().waves.size():
		start_warning()
		return
	spawn_wave(sector_def().waves[wave_i])

func spawn_wave(def: Dictionary):
	wave_def = def
	dive_t = 2.5
	var rows: Array = def.rows
	for r in range(rows.size()):
		var row: String = rows[r]
		for c in range(row.length()):
			var k := row[c]
			if k == " ": continue
			var e := make_enemy(k)
			e.home = Vector2(48 + c * 48, TOP + 64 + r * 44)
			var from_left := r % 2 == 0
			var sx := -40.0 if from_left else W + 40.0
			var side := 1.0 if from_left else -1.0
			e.path = [Vector2(sx, 330 + r * 24), Vector2(W / 2 + side * 170, 640), Vector2(W / 2 - side * 160, 180), e.home]
			e.state = "wait"
			e.delay = r * 0.8 + c * 0.11
			e.dur = 2.0
			e.p = e.path[0]
			enemies.append(e)
	stream_left = int(def.get("streams", 0))
	stream_t = 3.0

func make_enemy(k: String) -> Dictionary:
	var d: Dictionary = D.ENEMIES[k]
	var hp := float(d.hp) * (1.0 + (difficulty() - 1.0) * 0.6)
	return {"k": k, "p": Vector2.ZERO, "home": Vector2.ZERO, "hp": hp, "max": hp, "state": "form", "t": 0.0, "delay": 0.0,
		"path": [], "dur": 2.0, "shoot_t": rng.randf_range(1.0, 3.5), "shield": 3.0 if k == "h" else 0.0, "flash": 0.0,
		"r": float(d.r), "fired": 0, "v": Vector2.ZERO}

func start_warning():
	mode = "warning"
	warning_t = 2.6
	bullets.clear()
	sfx.play("alarm")
	sfx.music("boss")

func spawn_boss():
	var id: String = sector_def().boss
	var d: Dictionary = D.BOSSES[id]
	var hp := float(d.hp) * (1.0 + (arcade_wave / 6.0 - 1.0) * 0.5 if arcade else 1.0)
	boss = {"id": id, "p": Vector2(240, -140), "hp": hp, "max": hp, "t": 0.0, "pt": 2.0, "step": 0, "flash": 0.0,
		"w": float(d.w), "h": float(d.h), "color": Color(d.color), "name": d.name, "enter": true, "vx": 1.0,
		"parts": [], "spin": 0.0, "dash": 0.0, "target": Vector2(240, 190)}
	match id:
		"argus":
			boss.parts = [part(Vector2(-62, 18), 30), part(Vector2(62, 18), 30)]
		"leviathan":
			boss.parts = [part(Vector2(-90, 20), 40), part(Vector2(-34, 34), 40), part(Vector2(34, 34), 40), part(Vector2(90, 20), 40)]
		"core":
			boss.parts = [part(Vector2(-70, 0), 60), part(Vector2(70, 0), 60), part(Vector2(0, 70), 60)]

func part(off: Vector2, hp: float) -> Dictionary:
	return {"off": off, "hp": hp, "max": hp, "alive": true, "t": rng.randf_range(0.5, 1.5), "flash": 0.0}

# ───────────────────────── 입력 ─────────────────────────
func _notification(what):
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and mode in ["playing", "warning"]:
		paused = true
		touch_id = -1

func _input(event):
	if event is InputEventMouseMotion:
		mouse_pos = event.position
		for i in range(buttons.size()):
			if buttons[i].rect.has_point(mouse_pos) and buttons[i].enabled: menu_index = i
	if event is InputEventKey and event.pressed and not event.echo:
		key_pressed(event.keycode)
	if event is InputEventScreenTouch:
		if event.pressed: tap(event.position, event.index)
		elif event.index == touch_id: touch_id = -1
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		# 마우스 클릭 (터치→마우스 에뮬레이션은 프로젝트 설정에서 끔)
		if event.pressed: tap(event.position, -2)
	if event is InputEventScreenDrag and event.index == touch_id and in_game() and not paused:
		player = (touch_player + (event.position - touch_start) * 1.25).clamp(Vector2(16, TOP + 20), Vector2(W - 16, H - 24))

func in_game() -> bool:
	return mode in ["playing", "warning"]

func key_pressed(code: int):
	if mode == "dialog":
		if code in [KEY_ENTER, KEY_SPACE, KEY_Z]: advance_dialog()
		elif code == KEY_ESCAPE: dialog_done.call()
		return
	if in_game():
		if code in [KEY_P, KEY_ESCAPE]:
			paused = not paused
			menu_index = 0
			return
		if paused:
			menu_key(code)
			return
		if code in [KEY_X, KEY_B, KEY_C]: use_bomb()
		return
	if code == KEY_ESCAPE and mode in ["sectors", "hangar", "records"]:
		sfx.play("select")
		goto_title()
		return
	menu_key(code)

func menu_key(code: int):
	if buttons.is_empty(): return
	if code in [KEY_UP, KEY_W, KEY_LEFT, KEY_A]:
		move_menu(-1)
	elif code in [KEY_DOWN, KEY_S, KEY_RIGHT, KEY_D, KEY_TAB]:
		move_menu(1)
	elif code in [KEY_ENTER, KEY_SPACE, KEY_Z]:
		var b = buttons[clampi(menu_index, 0, buttons.size() - 1)]
		if b.enabled:
			sfx.play("select")
			b.action.call()

func move_menu(dir: int):
	for i in range(buttons.size()):
		menu_index = (menu_index + dir + buttons.size()) % buttons.size()
		if buttons[menu_index].enabled: break
	sfx.play("select", 1.2)

func tap(pos: Vector2, index: int):
	if mode == "dialog":
		advance_dialog()
		return
	if in_game() and not paused:
		if pause_btn.has_point(pos):
			paused = true
			menu_index = 0
			return
		if bomb_btn.grow(10).has_point(pos) and index != -2:
			use_bomb()
			return
		if index >= 0 and touch_id == -1:
			touch_id = index
			touch_start = pos
			touch_player = player
		return
	for i in range(buttons.size()):
		var b = buttons[i]
		if b.enabled and b.rect.has_point(pos):
			menu_index = i
			sfx.play("select")
			b.action.call()
			return

# ───────────────────────── 메인 루프 ─────────────────────────
func _process(dt):
	dt = minf(dt, 0.05)
	clock += dt
	var speed := 1.0 if mode != "title" else 0.6
	for i in range(stars.size()):
		stars[i].y = fmod(stars[i].y + dt * (30 + stars[i].z * 110) * speed, H)
	update_fx(dt)
	if mode == "dialog":
		dialog_shown += dt * 34.0
	elif in_game() and not paused:
		update_game(dt)
	elif mode == "clear":
		phase_t += dt
	queue_redraw()

func update_fx(dt: float):
	for i in range(sparks.size() - 1, -1, -1):
		var s = sparks[i]
		s.p += s.v * dt
		s.v *= 1.0 - dt * 2.0
		s.life -= dt
		if s.life <= 0: sparks.remove_at(i)
	for i in range(texts.size() - 1, -1, -1):
		texts[i].t -= dt
		texts[i].p.y -= 30 * dt
		if texts[i].t <= 0: texts.remove_at(i)
	shake = maxf(0, shake - dt * 30)
	bomb_flash = maxf(0, bomb_flash - dt)

func update_game(dt: float):
	invincible = maxf(0, invincible - dt)
	combo_t -= dt
	if combo_t <= 0: combo = 0
	missiles = maxf(0, missiles - dt)
	for r in rocks:
		r.p.y += r.v * dt
		r.a += dt * 0.5
		if r.p.y > H + 60:
			r.p = Vector2(rng.randf_range(0, W), -60)
	if dead_t > 0:
		dead_t -= dt
		if dead_t <= 0 and lives <= 0: game_over()
	else:
		update_player(dt)
	if mode == "warning":
		warning_t -= dt
		if warning_t <= 0:
			mode = "playing"
			spawn_boss()
	elif boss == null and enemies.is_empty() and stream_left <= 0:
		wave_delay -= dt
		if wave_delay <= 0:
			wave_delay = 1.6
			next_wave()
	update_enemies(dt)
	if boss != null: update_boss(dt)
	update_shots(dt)
	update_bullets(dt)
	update_lasers(dt)
	update_pickups(dt)

func update_player(dt: float):
	focus = Input.is_physical_key_pressed(KEY_SHIFT)
	var axis := Vector2(
		float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
	var spd: float = ship.speed * (0.45 if focus else 1.0)
	player += axis.normalized() * spd * dt
	player = player.clamp(Vector2(16, TOP + 20), Vector2(W - 16, H - 24))
	fire_t -= dt
	if fire_t <= 0:
		fire_t = float(ship.fire) * pow(0.9, upgrade_level("rapid"))
		fire()
	if missiles > 0:
		missile_t -= dt
		if missile_t <= 0:
			missile_t = 0.45
			for side in [-1, 1]:
				shots.append({"p": player + Vector2(side * 14, 4), "v": Vector2(side * 140, -200), "dmg": 2.0, "pierce": 1, "kind": "missile", "t": 0.0})

func fire():
	var id: String = ship.id
	var angles: Array = []
	match power:
		1: angles = [0.0]
		2: angles = [-0.0001, 0.0001]
		3: angles = [-0.0001, 0.0001, -0.14, 0.14]
		4: angles = [0.0, -0.0001, 0.0001, -0.16, 0.16]
		_: angles = [0.0, -0.0001, 0.0001, -0.14, 0.14, -0.3, 0.3]
	var spread := 0.5 if focus else 1.0
	if id == "bastion": spread *= 1.5
	if id == "lancer": spread *= 0.45
	for a in angles:
		var off := 0.0
		if a == -0.0001: off = -8.0
		elif a == 0.0001: off = 8.0
		var ang: float = a * spread
		var v := Vector2(0, -760).rotated(ang)
		if id == "lancer":
			shots.append({"p": player + Vector2(off * 0.7, -22), "v": v * 1.15, "dmg": 0.8, "pierce": 3, "kind": "laser", "t": 0.0})
		else:
			shots.append({"p": player + Vector2(off, -20), "v": v, "dmg": 1.0, "pierce": 1, "kind": "shot", "t": 0.0})
	sfx.play("laser" if id == "lancer" else "shot", rng.randf_range(0.95, 1.05))

func use_bomb():
	if bombs <= 0 or not in_game() or dead_t > 0: return
	bombs -= 1
	bomb_flash = 0.6
	shake = 16
	invincible = maxf(invincible, 1.5)
	sfx.play("bomb")
	for b in bullets: burst(b.p, Color("ffe9a8"), 1, 80)
	bullets.clear()
	lasers.clear()
	for e in enemies.duplicate():
		if e.state != "wait": damage_enemy(e, 12.0)
	if boss != null and not boss.enter: damage_boss(25.0, boss.p)

# ───────────────────────── 적 ─────────────────────────
func update_enemies(dt: float):
	var sway := Vector2(sin(clock * 0.9) * 22, 0)
	var formed := 0
	for e in enemies: if e.state == "form": formed += 1
	# 대형에서 급강하
	dive_t -= dt
	if dive_t <= 0 and formed > 0 and boss == null:
		dive_t = float(wave_def.get("dive", 2.0)) * rng.randf_range(0.7, 1.3) / sqrt(difficulty())
		var n := 1 + int(rng.randf() < 0.45) + int(rng.randf() < 0.2 * difficulty())
		for i in range(n): start_dive()
	# 카미카제 흐름
	if stream_left > 0:
		stream_t -= dt
		if stream_t <= 0:
			stream_t = 0.35
			stream_left -= 1
			var e := make_enemy("k")
			e.p = Vector2(rng.randf_range(30, W - 30), TOP - 30)
			e.state = "stream"
			e.v = Vector2(0, 300 * sqrt(difficulty()))
			enemies.append(e)
	var bspeed := 190.0 * sqrt(difficulty())
	for i in range(enemies.size() - 1, -1, -1):
		var e = enemies[i]
		e.flash = maxf(0, e.flash - dt)
		match e.state:
			"wait":
				e.delay -= dt
				if e.delay <= 0: e.state = "enter"
			"enter":
				e.t += dt / e.dur
				e.p = bez(e.path, minf(e.t, 1.0))
				if e.t >= 1.0:
					e.state = "form"
					e.t = 0.0
			"form":
				var breathe: float = (e.home.x - 240) * sin(clock * 1.3) * 0.06
				e.p = e.p.move_toward(e.home + sway + Vector2(breathe, 0), 200 * dt)
				e.shoot_t -= dt
				if e.k in ["g", "a"] and e.shoot_t <= 0:
					e.shoot_t = rng.randf_range(2.2, 3.6) / sqrt(difficulty())
					var aim: float = (player - e.p).angle()
					if e.k == "g":
						for s in [-0.25, 0.0, 0.25]: enemy_bullet(e.p, aim + s, bspeed)
					else:
						for j in range(3): enemy_bullet(e.p, aim + rng.randf_range(-0.05, 0.05), bspeed * (1.0 + j * 0.15))
				if e.k == "h": e.shield = minf(3.0, e.shield + dt * 0.25)
			"dive":
				e.t += dt / e.dur
				e.p = bez(e.path, minf(e.t, 1.0))
				if e.k == "s" and e.fired < 2 and e.t > 0.25 + e.fired * 0.2:
					e.fired += 1
					enemy_bullet(e.p, (player - e.p).angle(), bspeed * 1.1)
				elif e.k == "d" and e.fired == 0 and e.t > 0.3:
					e.fired = 1
					if rng.randf() < 0.4: enemy_bullet(e.p, (player - e.p).angle(), bspeed)
				elif e.k == "m" and e.t > 0.2 + e.fired * 0.18 and e.fired < 4:
					e.fired += 1
					bullets.append({"p": e.p, "v": Vector2(0, 60), "r": 9.0, "kind": "mine", "fuse": 1.4})
				elif e.k == "a" and e.fired == 0 and e.t > 0.4:
					e.fired = 1
					for j in range(10): enemy_bullet(e.p, j * TAU / 10, bspeed * 0.8)
				if e.t >= 1.0:
					e.state = "return"
					e.p = Vector2(e.home.x, TOP - 30)
			"return":
				e.p = e.p.move_toward(e.home + sway, 260 * dt)
				if e.p.distance_to(e.home + sway) < 4: e.state = "form"
			"stream":
				var dir: Vector2 = (player - e.p).normalized()
				if e.p.y < player.y - 60: e.v = e.v.lerp(dir * e.v.length(), dt * 1.6)
				e.p += e.v * dt
				if e.p.y > H + 40 or e.p.x < -60 or e.p.x > W + 60:
					enemies.remove_at(i)
					continue
		if e.state in ["dive", "stream", "form", "return"] and dead_t <= 0 and e.p.distance_to(player) < e.r * 0.8 + 6:
			hit_player()
			if e.k == "k": damage_enemy(e, 99.0)

func start_dive():
	var pool: Array = []
	for e in enemies:
		if e.state == "form": pool.append(e)
	if pool.is_empty(): return
	var e = pool[rng.randi_range(0, pool.size() - 1)]
	e.state = "dive"
	e.t = 0.0
	e.fired = 0
	var side := 1.0 if e.p.x < player.x else -1.0
	if e.k == "k":
		e.dur = 1.3
		e.path = [e.p, e.p + Vector2(0, -40), player + Vector2(0, -80), player + Vector2(0, 160) + Vector2(0, 200)]
	else:
		e.dur = rng.randf_range(2.0, 2.8) / sqrt(difficulty())
		var tx := clampf(player.x + rng.randf_range(-90, 90), 30, W - 30)
		e.path = [e.p, e.p + Vector2(-side * 110, -90), Vector2(tx, 560), Vector2(tx + side * rng.randf_range(80, 200), H + 50)]

func bez(path: Array, t: float) -> Vector2:
	return path[0].bezier_interpolate(path[1], path[2], path[3], t)

func enemy_bullet(p: Vector2, angle: float, speed: float, r: float = 5.0, kind: String = "dot"):
	if bullets.size() > 420: return
	bullets.append({"p": p, "v": Vector2.from_angle(angle) * speed, "r": r, "kind": kind})
	if rng.randf() < 0.3: sfx.play("eshot", rng.randf_range(0.9, 1.2))

func damage_enemy(e: Dictionary, dmg: float, from_below: bool = false):
	if e.k == "h" and e.shield > 0 and from_below and e.state == "form":
		e.shield -= dmg
		e.flash = 0.05
		return
	e.hp -= dmg
	e.flash = 0.08
	if e.hp > 0:
		sfx.play("hit", rng.randf_range(0.9, 1.3))
		return
	enemies.erase(e)
	kills += 1
	combo += 1
	combo_t = 1.6
	best_combo = maxi(best_combo, combo)
	var mult := mini(8, 1 + int(combo / 8))
	var base: int = D.ENEMIES[e.k].score * (2 if e.state == "dive" else 1)
	add_score(base * mult, e.p, mult)
	burst(e.p, Color(D.ENEMIES[e.k].color), 16, 220)
	shake = maxf(shake, 3)
	sfx.play("boom", rng.randf_range(0.9, 1.2))
	if rng.randf() < 0.35: pickups.append({"p": e.p, "kind": "c", "v": Vector2(rng.randf_range(-40, 40), -80), "val": 1})
	drop_counter += 1
	if e.k == "a": drop_item(e.p, "P")
	elif drop_counter % 14 == 0:
		var r := rng.randf()
		drop_item(e.p, "P" if r < 0.45 else "M" if r < 0.65 else "S" if r < 0.85 else "B")

func drop_item(p: Vector2, kind: String):
	pickups.append({"p": p, "kind": kind, "v": Vector2(0, -60), "val": 1})

func add_score(n: int, p: Vector2, mult: int = 1):
	score += n
	texts.append({"p": p, "s": str(n) + ("" if mult <= 1 else " x%d" % mult), "t": 0.7, "c": GOLD if mult > 1 else Color.WHITE})

# ───────────────────────── 보스 ─────────────────────────
func update_boss(dt: float):
	var b = boss
	b.t += dt
	b.flash = maxf(0, b.flash - dt)
	for pt in b.parts: pt.flash = maxf(0, pt.flash - dt)
	if b.enter:
		b.p = b.p.move_toward(Vector2(240, 190), 120 * dt)
		if b.p.y >= 189: b.enter = false
		return
	var ratio: float = b.hp / b.max
	var bspeed := 170.0 * sqrt(difficulty())
	b.pt -= dt
	match b.id:
		"argus":
			b.p.x = 240 + sin(b.t * 0.7) * 130
			for pt in b.parts:
				if not pt.alive: continue
				pt.t -= dt
				if pt.t <= 0:
					pt.t = 1.2
					var pp: Vector2 = b.p + pt.off
					enemy_bullet(pp, (player - pp).angle(), bspeed * 1.1)
			if b.pt <= 0:
				b.step += 1
				if ratio > 0.5 or b.step % 2 == 0:
					b.pt = 2.2
					var aim: float = (player - b.p).angle()
					for i in range(-3, 4): enemy_bullet(b.p + Vector2(0, 30), aim + i * 0.14, bspeed)
				else:
					b.pt = 2.6
					for i in range(28): enemy_bullet(b.p, i * TAU / 28 + b.t, bspeed * 0.75, 6.0, "big")
		"mauler":
			if b.dash > 0:
				b.dash -= dt
				b.p.y = 190 + sin((1.0 - b.dash / 1.6) * PI) * 380
				if b.dash <= 0: b.p.y = 190
			else:
				b.p.x = move_toward(b.p.x, player.x, 90 * dt)
			if b.pt <= 0 and b.dash <= 0:
				b.step += 1
				var choice: int = b.step % (3 if ratio > 0.5 else 2)
				if choice == 0:
					b.dash = 1.6
					b.pt = 2.4
					shake = 8
				else:
					b.pt = 1.6 if ratio > 0.5 else 1.1
					for i in range(3 if ratio > 0.5 else 5):
						bullets.append({"p": b.p + Vector2(rng.randf_range(-60, 60), 30), "v": Vector2(rng.randf_range(-90, 90), rng.randf_range(120, 170)), "r": 13.0, "kind": "rock", "fuse": rng.randf_range(0.9, 1.5)})
		"seraph":
			b.spin += dt * (1.6 if ratio > 0.5 else 2.4)
			if b.pt <= 0:
				b.step += 1
				if b.step % 3 == 0:
					b.pt = 1.0
					b.p = Vector2(rng.randf_range(100, 380), rng.randf_range(150, 260))
					burst(b.p, b.color, 24, 200)
				elif b.step % 3 == 1:
					b.pt = 2.4
					var n := 5 if ratio > 0.5 else 7
					for i in range(n):
						lasers.append({"o": b.p, "a": (player - b.p).angle() + (i - n / 2) * 0.3, "warn": 0.9, "on": 0.5, "w": 14.0})
				else:
					b.pt = 2.0
			if int(b.t * 12) % 2 == 0 and b.step % 3 == 2:
				for k in range(3 if ratio > 0.5 else 4):
					enemy_bullet(b.p, b.spin + k * TAU / (3 if ratio > 0.5 else 4), bspeed * 0.8)
		"leviathan":
			b.p.x = 240 + sin(b.t * 0.4) * 60
			for pt in b.parts:
				if not pt.alive: continue
				pt.t -= dt
				if pt.t <= 0:
					pt.t = 1.6
					var pp: Vector2 = b.p + pt.off
					bullets.append({"p": pp, "v": Vector2(0, 120), "r": 7.0, "kind": "homing", "life": 3.0})
			if b.pt <= 0:
				b.step += 1
				if b.step % 2 == 0:
					b.pt = 2.0
					for i in range(11): enemy_bullet(b.p + Vector2(-110 + i * 22, 40), PI / 2, bspeed * 0.9)
				else:
					b.pt = 2.8
					if ratio < 0.6:
						lasers.append({"o": b.p + Vector2(0, 40), "a": PI / 2 + rng.randf_range(-0.5, 0.5), "warn": 1.0, "on": 0.8, "w": 26.0})
					var aim: float = (player - b.p).angle()
					for i in range(-4, 5): enemy_bullet(b.p, aim + i * 0.1, bspeed * 1.2)
		"core":
			b.spin += dt * (0.8 if ratio > 0.66 else 1.2 if ratio > 0.33 else 1.8)
			b.p = Vector2(240 + sin(b.t * 0.5) * 50, 200 + sin(b.t * 0.8) * 20)
			if b.pt <= 0:
				b.step += 1
				if ratio > 0.66:
					b.pt = 1.4
					for i in range(18): enemy_bullet(b.p, b.spin + i * TAU / 18, bspeed * 0.7, 6.0, "big")
				elif ratio > 0.33:
					b.pt = 1.8
					if b.step % 2 == 0:
						for i in range(4):
							var e := make_enemy("k")
							e.p = b.p + Vector2.from_angle(i * TAU / 4) * 60
							e.state = "stream"
							e.v = Vector2.from_angle(i * TAU / 4 + PI / 4) * 200
							enemies.append(e)
					for i in range(24): enemy_bullet(b.p, -b.spin + i * TAU / 24, bspeed * 0.8)
				else:
					b.pt = 2.6
					for i in range(4):
						lasers.append({"o": b.p, "a": b.spin + i * PI / 2, "warn": 0.8, "on": 1.2, "w": 18.0, "follow": true, "rot": 0.6})
					for i in range(12): enemy_bullet(b.p, (player - b.p).angle() + i * TAU / 12, bspeed)
	for pt in b.parts:
		if pt.alive and b.id == "core" and ratio <= 0.33: pt.alive = false
	if not b.enter and b.p.distance_to(player) < 40: hit_player()

func damage_boss(dmg: float, at: Vector2):
	var b = boss
	if b == null or b.enter: return
	for pt in b.parts:
		if pt.alive and at.distance_to(b.p + pt.off) < 22:
			pt.hp -= dmg
			pt.flash = 0.06
			if pt.hp <= 0:
				pt.alive = false
				burst(b.p + pt.off, Color("ffb36b"), 26, 260)
				add_score(2000, b.p + pt.off)
				sfx.play("boom", 0.7)
				shake = 8
			return
	var armor := 1.0
	for pt in b.parts:
		if pt.alive: armor = 0.6
	b.hp -= dmg * armor
	b.flash = 0.05
	if rng.randf() < 0.3: sfx.play("hit", 0.7)
	if b.hp <= 0: boss_defeated()

func boss_defeated():
	var b = boss
	boss = null
	lasers.clear()
	for e in enemies: burst(e.p, Color.WHITE, 6, 100)
	enemies.clear()
	bullets.clear()
	add_score(10000 * (sector + 1), b.p)
	for i in range(8): burst(b.p + Vector2(rng.randf_range(-60, 60), rng.randf_range(-40, 40)), [b.color, GOLD, Color.WHITE][i % 3], 30, 320)
	for i in range(12): pickups.append({"p": b.p + Vector2(rng.randf_range(-50, 50), 0), "kind": "c", "v": Vector2(rng.randf_range(-120, 120), -160), "val": 5})
	shake = 24
	bomb_flash = 0.4
	sfx.play("bigboom")
	if arcade:
		drop_item(b.p, "P")
		drop_item(b.p + Vector2(30, 0), "B")
		sfx.music("stage")
		wave_delay = 3.0
		return
	# 섹터 클리어
	var bonus_lives := lives * 3000
	var bonus_bombs := bombs * 1000
	var nomiss := 20000 if misses == 0 else 0
	score += bonus_lives + bonus_bombs + nomiss
	clear_info = {"lives": bonus_lives, "bombs": bonus_bombs, "nomiss": nomiss, "boss": b.name}
	mode = "clear"
	phase_t = 0.0
	menu_index = 0
	sfx.play("clear")
	sfx.music("")
	var first := int(save.cleared) < sector + 1
	save.cleared = maxi(int(save.cleared), sector + 1)
	bank_credits()
	if first: texts.append({"p": Vector2(240, 300), "s": "새 섹터 해금!", "t": 2.0, "c": GOLD})

# ───────────────────────── 탄환 ─────────────────────────
func update_shots(dt: float):
	for i in range(shots.size() - 1, -1, -1):
		var s = shots[i]
		s.t += dt
		if s.kind == "missile":
			var target = nearest_target(s.p)
			if target != null:
				var want: Vector2 = (target - s.p).normalized() * 560
				s.v = s.v.lerp(want, minf(1, dt * 5))
			else:
				s.v = s.v.lerp(Vector2(0, -560), dt * 3)
		s.p += s.v * dt
		var gone: bool = s.p.y < TOP - 20 or s.p.x < -20 or s.p.x > W + 20
		if not gone:
			for e in enemies.duplicate():
				if e.state == "wait": continue
				if s.p.distance_to(e.p) < e.r + 4:
					damage_enemy(e, s.dmg, s.v.y < 0)
					burst(s.p, GOLD, 2, 90)
					s.pierce -= 1
					if s.pierce <= 0:
						gone = true
						break
		if not gone and boss != null and not boss.enter:
			var hit := false
			for pt in boss.parts:
				if pt.alive and s.p.distance_to(boss.p + pt.off) < 22: hit = true
			if hit or (absf(s.p.x - boss.p.x) < boss.w / 2 and absf(s.p.y - boss.p.y) < boss.h / 2):
				damage_boss(s.dmg, s.p)
				burst(s.p, GOLD, 2, 90)
				gone = true
		if gone: shots.remove_at(i)

func nearest_target(p: Vector2):
	var best = null
	var bd := 1e9
	for e in enemies:
		if e.state == "wait": continue
		var d: float = p.distance_squared_to(e.p)
		if d < bd:
			bd = d
			best = e.p
	if boss != null and not boss.enter:
		var d: float = p.distance_squared_to(boss.p)
		if d < bd: best = boss.p
	return best

func update_bullets(dt: float):
	var hit_r := 4.0 if focus else 5.0
	for i in range(bullets.size() - 1, -1, -1):
		if i >= bullets.size(): continue
		var b = bullets[i]
		if b.kind == "homing":
			b.life -= dt
			if b.life > 1.2: b.v = b.v.lerp((player - b.p).normalized() * 170, dt * 1.5)
		b.p += b.v * dt
		if b.has("fuse"):
			b.fuse -= dt
			if b.fuse <= 0:
				bullets.remove_at(i)
				var n := 8 if b.kind == "mine" else 5
				for k in range(n): enemy_bullet(b.p, k * TAU / n + rng.randf() * 0.3, 150 * sqrt(difficulty()))
				burst(b.p, Color("ffcf70"), 8, 120)
				continue
		if dead_t <= 0 and b.p.distance_to(player) < b.r * 0.8 + hit_r:
			bullets.remove_at(i)
			hit_player()
			continue
		if b.p.y > H + 30 or b.p.y < TOP - 60 or b.p.x < -30 or b.p.x > W + 30:
			bullets.remove_at(i)

func update_lasers(dt: float):
	for i in range(lasers.size() - 1, -1, -1):
		var l = lasers[i]
		if l.get("follow", false) and boss != null: l.o = boss.p
		if l.has("rot"): l.a += l.rot * dt
		if l.warn > 0:
			l.warn -= dt
			continue
		l.on -= dt
		if l.on <= 0:
			lasers.remove_at(i)
			continue
		var dir := Vector2.from_angle(l.a)
		var rel: Vector2 = player - l.o
		var along := rel.dot(dir)
		if along > 0 and absf(rel.cross(dir)) < l.w / 2 + 3 and dead_t <= 0: hit_player()

func update_pickups(dt: float):
	var magnet := 70.0 + upgrade_level("magnet") * 60.0
	for i in range(pickups.size() - 1, -1, -1):
		var k = pickups[i]
		var d: float = k.p.distance_to(player)
		if k.kind == "c" and d < magnet:
			k.v = k.v.lerp((player - k.p).normalized() * 520, dt * 8)
		else:
			k.v.y = minf(k.v.y + 220 * dt, 110)
			k.v.x *= 1.0 - dt * 2
		k.p += k.v * dt
		if d < 26 and dead_t <= 0:
			pickups.remove_at(i)
			collect(k)
		elif k.p.y > H + 30:
			pickups.remove_at(i)

func collect(k: Dictionary):
	match k.kind:
		"c":
			run_credits += int(k.val)
			score += 10 * int(k.val)
			sfx.play("coin", rng.randf_range(0.95, 1.1))
		"P":
			if power < 5:
				power += 1
				texts.append({"p": player + Vector2(0, -30), "s": "화력 Lv%d" % power, "t": 1.0, "c": CYAN})
			else:
				add_score(5000, player)
			sfx.play("power")
		"M":
			missiles = 14.0
			texts.append({"p": player + Vector2(0, -30), "s": "유도 미사일!", "t": 1.0, "c": Color("ffb36b")})
			sfx.play("power")
		"S":
			shield = true
			texts.append({"p": player + Vector2(0, -30), "s": "보호막!", "t": 1.0, "c": Color("6bd8ff")})
			sfx.play("shield")
		"B":
			bombs = mini(bombs + 1, 6)
			texts.append({"p": player + Vector2(0, -30), "s": "폭탄 +1", "t": 1.0, "c": PINK})
			sfx.play("power")

func hit_player():
	if invincible > 0 or dead_t > 0: return
	if shield:
		shield = false
		invincible = 1.2
		burst(player, Color("6bd8ff"), 20, 200)
		sfx.play("shield", 0.6)
		return
	lives -= 1
	misses += 1
	combo = 0
	power = maxi(1, power - 1)
	missiles = 0
	invincible = 3.0
	dead_t = 1.0
	shake = 14
	burst(player, CYAN, 40, 280)
	sfx.play("hurt")
	bullets.clear()
	if lives <= 0: dead_t = 1.2

func game_over():
	mode = "gameover"
	menu_index = 0
	sfx.music("")
	bank_credits()

var last_kills := 0
var last_credits := 0

func bank_credits():
	last_kills = kills
	last_credits = run_credits
	save.credits = int(save.credits) + run_credits
	run_credits = 0
	save.total_kills = int(save.total_kills) + kills
	kills = 0
	if arcade:
		save.best_arcade = maxi(int(save.best_arcade), score)
		save.best_wave = maxi(int(save.best_wave), arcade_wave)
	else:
		save.best_campaign = maxi(int(save.best_campaign), score)
	write_save()

func burst(p: Vector2, color: Color, n: int, speed: float = 200.0):
	for i in range(n):
		if sparks.size() > 500: sparks.pop_front()
		sparks.append({"p": p, "v": Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.2, 1.0) * speed, "life": rng.randf_range(0.25, 0.7), "c": color})

func after_clear():
	# 섹터 클리어 화면 이후: 대화 → 다음 섹터 또는 엔딩
	start_dialog(D.STORY.after[sector], D.SECTORS[sector].name + " · 임무 완료", _after_sector_story)

func _after_sector_story():
	var next := sector + 1
	if next >= D.SECTORS.size():
		save.endings = int(save.endings) + 1
		write_save()
		mode = "ending"
		phase_t = 0.0
		menu_index = 0
		sfx.music("ending")
	else:
		sector = next
		start_dialog(D.STORY.before[sector], D.SECTORS[sector].name, _resume_next_sector)

func _resume_next_sector():
	start_sector_state()
	mode = "playing"

func continue_sector():
	score = 0
	lives = int(ship.lives) + upgrade_level("armor")
	bombs = int(ship.bombs) + upgrade_level("bombs")
	misses = 0
	start_sector_state()
	mode = "playing"

# ───────────────────────── 그리기 도우미 ─────────────────────────
func text(s: String, pos: Vector2, size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0):
	draw_string(FONT, pos, s, align, width, size, color)

func centered(s: String, y: float, size: int, color: Color, x := 240.0):
	var w := FONT.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(FONT, Vector2(x - w / 2, y), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func outlined(s: String, y: float, size: int, color: Color, x := 240.0):
	var w := BOLD.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var pos := Vector2(x - w / 2, y)
	draw_string_outline(BOLD, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 8, Color(0, 0, 0, 0.75))
	draw_string(BOLD, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func wrap_text(s: String, size: int, max_w: float) -> Array:
	var lines: Array = []
	var cur := ""
	for word in s.split(" "):
		var t := word if cur == "" else cur + " " + word
		if FONT.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > max_w and cur != "":
			lines.append(cur)
			cur = word
		else:
			cur = t
	if cur != "": lines.append(cur)
	return lines

func box(r: Rect2, bg: Color, border: Color = Color(0, 0, 0, 0), radius := 10, bw := 1):
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.set_corner_radius_all(radius)
	if border.a > 0:
		st.border_color = border
		st.set_border_width_all(bw)
	draw_style_box(st, r)

func button(r: Rect2, label: String, action: Callable, enabled := true, sub := ""):
	var idx := buttons.size()
	buttons.append({"rect": r, "action": action, "enabled": enabled})
	var sel := idx == menu_index and enabled
	var bg := Color(0.4, 0.92, 1.0, 0.95) if sel else Color(0.06, 0.12, 0.24, 0.85)
	box(r, bg, CYAN if enabled else Color(0.3, 0.4, 0.5, 0.5), 10, 1)
	var col := Color("061423") if sel else (Color.WHITE if enabled else Color(0.5, 0.55, 0.65))
	if sub == "":
		centered(label, r.position.y + r.size.y / 2 + 7, 19, col, r.position.x + r.size.x / 2)
	else:
		centered(label, r.position.y + r.size.y / 2 + 1, 18, col, r.position.x + r.size.x / 2)
		centered(sub, r.position.y + r.size.y / 2 + 19, 11, col.darkened(0.15) if sel else DIM, r.position.x + r.size.x / 2)

func poly(points: Array, pos: Vector2, scale: float, color: Color, rot := 0.0, fill_a := 0.25, width := 1.8):
	var shape := PackedVector2Array()
	for p in points: shape.append(pos + (p * scale).rotated(rot))
	draw_colored_polygon(shape, Color(color, fill_a))
	shape.append(shape[0])
	draw_polyline(shape, color, width, true)

# ───────────────────────── 기체·적 그림 ─────────────────────────
const PLAYER_SHAPES = {
	"falcon": [Vector2(0, -24), Vector2(7, -8), Vector2(22, 10), Vector2(22, 18), Vector2(7, 12), Vector2(0, 18), Vector2(-7, 12), Vector2(-22, 18), Vector2(-22, 10), Vector2(-7, -8)],
	"lancer": [Vector2(0, -30), Vector2(5, -10), Vector2(16, 6), Vector2(14, 20), Vector2(5, 14), Vector2(0, 20), Vector2(-5, 14), Vector2(-14, 20), Vector2(-16, 6), Vector2(-5, -10)],
	"bastion": [Vector2(0, -20), Vector2(12, -12), Vector2(26, 4), Vector2(26, 20), Vector2(10, 16), Vector2(0, 22), Vector2(-10, 16), Vector2(-26, 20), Vector2(-26, 4), Vector2(-12, -12)],
}

func draw_player_ship(pos: Vector2, s: Dictionary, scale := 1.0):
	var col := Color(s.color)
	var flame := 8.0 + sin(clock * 40) * 4.0
	for side in [-7, 7]:
		draw_line(pos + Vector2(side, 18) * scale, pos + Vector2(side * 0.6, 18 + flame) * scale, GOLD, 3 * scale)
		draw_circle(pos + Vector2(side, 20) * scale, 3 * scale, Color(1, 0.8, 0.4, 0.6))
	poly(PLAYER_SHAPES[s.id], pos, scale, col, 0.0, 0.3, 2.0 * scale)
	draw_circle(pos + Vector2(0, -4) * scale, 4.5 * scale, Color(col, 0.9))
	draw_circle(pos + Vector2(0, -5) * scale, 2 * scale, Color.WHITE)

func draw_enemy(e: Dictionary):
	var col := Color(D.ENEMIES[e.k].color)
	if e.flash > 0: col = Color.WHITE
	var p: Vector2 = e.p
	var flap := sin(clock * 10 + p.x * 0.05) * 0.15
	var rot := 0.0
	if e.state in ["dive", "stream"]:
		var nxt: Vector2 = bez(e.path, minf(1.0, e.t + 0.02)) if e.state == "dive" else p + e.v
		rot = (nxt - p).angle() - PI / 2
	match e.k:
		"d":
			poly([Vector2(0, 14), Vector2(9, 4), Vector2(18, 10 + flap * 20), Vector2(15, -8), Vector2(6, -12), Vector2(0, -4), Vector2(-6, -12), Vector2(-15, -8), Vector2(-18, 10 + flap * 20), Vector2(-9, 4)], p, 1.0, col, rot)
		"s":
			poly([Vector2(0, 18), Vector2(6, 2), Vector2(18, -4), Vector2(8, -14), Vector2(0, -8), Vector2(-8, -14), Vector2(-18, -4), Vector2(-6, 2)], p, 1.0, col, rot)
			draw_circle(p, 3, Color.WHITE)
		"g":
			poly([Vector2(-16, -12), Vector2(16, -12), Vector2(20, 2), Vector2(8, 16), Vector2(-8, 16), Vector2(-20, 2)], p, 1.0, col, rot)
			draw_line(p, p + Vector2(0, 20).rotated(rot), col, 4)
		"h":
			poly([Vector2(0, 16), Vector2(14, 6), Vector2(14, -10), Vector2(0, -16), Vector2(-14, -10), Vector2(-14, 6)], p, 1.0, col, rot)
			if e.shield > 0 and e.state == "form":
				draw_arc(p, 26, 0.15 * PI, 0.85 * PI, 18, Color(0.42, 0.85, 1, 0.3 + 0.2 * e.shield / 3.0), 5, true)
		"k":
			poly([Vector2(0, 18), Vector2(8, -6), Vector2(4, -14), Vector2(-4, -14), Vector2(-8, -6)], p, 1.0, col, rot, 0.5)
			draw_circle(p + Vector2(0, -16).rotated(rot), 3 + sin(clock * 30) * 1.5, GOLD)
		"m":
			draw_circle(p, 15, Color(col, 0.25))
			draw_arc(p, 15, 0, TAU, 20, col, 2, true)
			for i in range(6):
				var a := clock * 2 + i * TAU / 6
				draw_line(p + Vector2.from_angle(a) * 15, p + Vector2.from_angle(a) * 21, col, 3)
		"a":
			poly([Vector2(0, 20), Vector2(10, 6), Vector2(24, 12), Vector2(20, -6), Vector2(10, -18), Vector2(0, -10), Vector2(-10, -18), Vector2(-20, -6), Vector2(-24, 12), Vector2(-10, 6)], p, 1.0, col, rot, 0.4, 2.4)
			draw_circle(p, 5, Color.WHITE)
	if e.hp < e.max and e.max > 2:
		draw_rect(Rect2(p + Vector2(-14, -e.r - 8), Vector2(28, 3)), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(p + Vector2(-14, -e.r - 8), Vector2(28.0 * e.hp / e.max, 3)), col)

func draw_boss():
	var b = boss
	var col: Color = Color.WHITE if b.flash > 0 else b.color
	var p: Vector2 = b.p
	match b.id:
		"argus":
			poly([Vector2(0, 40), Vector2(30, 20), Vector2(76, 30), Vector2(80, 0), Vector2(50, -30), Vector2(0, -36), Vector2(-50, -30), Vector2(-80, 0), Vector2(-76, 30), Vector2(-30, 20)], p, 1.0, col, 0.0, 0.3, 2.5)
			draw_circle(p, 16, Color(col, 0.5))
			draw_circle(p, 8 + sin(clock * 6) * 2, Color.WHITE)
		"mauler":
			poly([Vector2(-80, -30), Vector2(80, -30), Vector2(86, 10), Vector2(40, 30), Vector2(-40, 30), Vector2(-86, 10)], p, 1.0, col, 0.0, 0.35, 2.5)
			var spin := clock * (20 if b.dash > 0 else 6)
			for i in range(3):
				var x := -30 + i * 30
				poly([Vector2(-10, 0), Vector2(10, 0), Vector2(0, 40)], p + Vector2(x, 28), 1.0, Color("e0e0e0"), sin(spin + i) * 0.1, 0.5)
			draw_circle(p + Vector2(0, -8), 12, Color(1, 0.4, 0.2, 0.7 + sin(clock * 8) * 0.3))
		"seraph":
			for i in range(6):
				var a: float = b.spin + i * TAU / 6
				poly([Vector2(0, -8), Vector2(60, 0), Vector2(0, 8)], p, 1.0, col, a, 0.25, 1.5)
			draw_circle(p, 34, Color(col, 0.35))
			draw_arc(p, 40, 0, TAU, 32, col, 2, true)
			draw_circle(p, 14, Color.WHITE)
		"leviathan":
			poly([Vector2(-110, -40), Vector2(110, -40), Vector2(120, 0), Vector2(100, 30), Vector2(40, 46), Vector2(-40, 46), Vector2(-100, 30), Vector2(-120, 0)], p, 1.0, col, 0.0, 0.35, 2.5)
			for i in range(7): draw_rect(Rect2(p + Vector2(-90 + i * 28, -30), Vector2(14, 6)), Color(1, 0.85, 0.5, 0.6))
			draw_circle(p + Vector2(0, 10), 14, Color(1, 0.3, 0.3, 0.8))
		"core":
			var pulse := 1.0 + sin(clock * 4) * 0.06
			for i in range(3):
				draw_arc(p, (60 + i * 16) * pulse, b.spin * (1 if i % 2 else -1), b.spin * (1 if i % 2 else -1) + PI * 1.4, 28, Color(col, 0.6 - i * 0.15), 4, true)
			draw_circle(p, 46 * pulse, Color(col, 0.35))
			draw_circle(p, 26 * pulse, Color(1, 0.6, 0.7))
			draw_circle(p + Vector2((player - p).normalized() * 8), 10, Color("1a0010"))
	for pt in b.parts:
		if not pt.alive: continue
		var pp: Vector2 = p + pt.off
		var pc := Color.WHITE if pt.flash > 0 else Color("ffd08a")
		draw_circle(pp, 16, Color(pc, 0.3))
		draw_arc(pp, 16, 0, TAU, 18, pc, 2, true)
		draw_line(pp, pp + (player - pp).normalized() * 20, pc, 5)

# ───────────────────────── 배경 ─────────────────────────
func draw_background(sd: Dictionary):
	var c1 := Color(sd.sky[0])
	var c2 := Color(sd.sky[1])
	for i in range(16):
		draw_rect(Rect2(0, i * H / 16, W, H / 16 + 1), c1.lerp(c2, i / 15.0))
	if sd.has("nebula"):
		var nc := Color(sd.nebula)
		for i in range(6):
			var np := Vector2(fmod(i * 157.0, W), fmod(i * 233.0 + clock * 12, H + 300) - 150)
			draw_circle(np, 120 + i * 10, Color(nc, 0.06))
			draw_circle(np + Vector2(40, 20), 70, Color(nc, 0.07))
	var pc := Color(sd.planet)
	var pp := Vector2(400, fmod(clock * 6, H + 500) - 250)
	draw_circle(pp, 90, Color(pc, 0.08))
	draw_circle(pp, 70, pc.darkened(0.5))
	draw_circle(pp + Vector2(-12, -12), 58, pc.darkened(0.3))
	if sd.short == "토성 고리":
		draw_arc(pp, 110, -0.3, PI + 0.3, 40, Color(pc, 0.5), 5, true)
	for s in stars:
		draw_circle(Vector2(s.x, s.y), s.z * 1.4, Color(0.7, 0.85, 1, s.z * 0.8))
	if sd.get("fleet", false):
		for i in range(3):
			var fp := Vector2(fmod(i * 190 + clock * 8, W + 300) - 150, 300 + i * 160)
			draw_colored_polygon(PackedVector2Array([fp + Vector2(-80, 0), fp + Vector2(80, -6), fp + Vector2(100, 4), fp + Vector2(-70, 12)]), Color(0.3, 0.35, 0.5, 0.25))
	if sd.get("core", false):
		draw_circle(Vector2(240, -200), 360 + sin(clock) * 10, Color(1, 0.2, 0.4, 0.06))
	for r in rocks:
		var pts := PackedVector2Array()
		for k in range(7):
			pts.append(r.p + Vector2.from_angle(r.a + k * TAU / 7) * r.r * (0.75 + 0.25 * sin(k * 2.3)))
		draw_colored_polygon(pts, Color("3a2f2a"))
		var outline := pts.duplicate()
		outline.append(pts[0])
		draw_polyline(outline, Color("6a5a4a"), 1.5)

# ───────────────────────── 그리기 ─────────────────────────
func _draw():
	buttons.clear()
	var off := Vector2(rng.randf_range(-shake, shake), rng.randf_range(-shake, shake)) * 0.5
	draw_set_transform(off)
	match mode:
		"title": draw_title()
		"sectors":
			draw_title_bg()
			draw_sectors()
		"hangar":
			draw_title_bg()
			draw_hangar()
		"records":
			draw_title_bg()
			draw_records()
		"dialog": draw_dialog()
		"ending": draw_ending()
		_: draw_game()
	draw_set_transform(Vector2.ZERO)
	if bomb_flash > 0: draw_rect(Rect2(0, 0, W, H), Color(1, 0.95, 0.85, bomb_flash * 0.8))
	if paused and in_game(): draw_pause()
	if menu_index >= buttons.size(): menu_index = 0

func draw_title_bg():
	draw_background(D.SECTORS[0])
	draw_rect(Rect2(0, 0, W, H), Color(0.01, 0.02, 0.06, 0.55))

func draw_title():
	draw_background(D.SECTORS[2 if int(clock / 12) % 2 else 0])
	# 편대 비행
	for i in range(5):
		var t := fmod(clock * 0.25 + i * 0.2, 1.0)
		var p := Vector2(60 + i * 90 + sin(clock + i) * 20, H + 40 - t * (H + 120))
		draw_player_ship(p, D.SHIPS[i % 3], 0.6)
	draw_circle(Vector2(240, 205), 150, Color(0.4, 0.92, 1, 0.05))
	draw_player_ship(Vector2(240, 225 + sin(clock * 2) * 6), ship_def(save.ship), 2.6)
	outlined("STAR SQUADRON", 330, 44, Color.WHITE)
	outlined("스타 편대", 372, 28, CYAN)
	centered("— 오리온 방어선 —", 400, 15, GOLD)
	var labels := [["캠페인", "5개 섹터 · 스토리"], ["아케이드", "끝없는 웨이브 · 최고 점수"], ["격납고", "기체 · 강화"], ["기록", ""]]
	var acts := [open_sectors, begin_arcade, open_hangar, open_records]
	for i in range(4):
		button(Rect2(110, 430 + i * 62, 260, 52), labels[i][0], acts[i], true, labels[i][1])
	button(Rect2(110, 682, 125, 40), "음악 " + ("ON" if save.music else "OFF"), toggle_music)
	button(Rect2(245, 682, 125, 40), "효과음 " + ("ON" if save.sound else "OFF"), toggle_sound)
	centered("크레딧  %d    ·    최고  %07d" % [int(save.credits), maxi(int(save.best_campaign), int(save.best_arcade))], 752, 13, GOLD)
	centered("이동 WASD·방향키·드래그  |  Shift 정밀  |  X 폭탄  |  P 일시정지", 780, 11, DIM)

func draw_sectors():
	centered("캠페인 · 섹터 선택", 80, 24, Color.WHITE)
	centered("기체: %s  (격납고에서 변경)" % ship.name, 108, 13, DIM)
	for i in range(D.SECTORS.size()):
		var sd: Dictionary = D.SECTORS[i]
		var unlocked := i <= int(save.cleared)
		var cleared := i < int(save.cleared)
		var label: String = ("★ " if cleared else "") + sd.name if unlocked else "[잠김] " + sd.name
		button(Rect2(50, 140 + i * 82, 380, 68), label, begin_campaign.bind(i), unlocked, "보스: " + D.BOSSES[sd.boss].name if unlocked else "이전 섹터를 클리어하세요")
	button(Rect2(140, 570 + 0, 200, 46), "← 돌아가기", goto_title)
	if int(save.cleared) >= 5: centered("모든 섹터 클리어! 엔딩 %d회 달성" % int(save.endings), 660, 14, GOLD)

func draw_hangar():
	centered("격납고", 80, 26, Color.WHITE)
	centered("크레딧  %d" % int(save.credits), 108, 16, GOLD)
	for i in range(D.SHIPS.size()):
		var s: Dictionary = D.SHIPS[i]
		var r := Rect2(16 + i * 152, 128, 144, 190)
		var unlocked := ship_unlocked(s)
		var sel: bool = save.ship == s.id
		var idx := buttons.size()
		buttons.append({"rect": r, "enabled": unlocked, "action": select_ship.bind(s.id)})
		box(r, Color(0.08, 0.16, 0.3, 0.9) if idx != menu_index else Color(0.15, 0.3, 0.5, 0.95), GOLD if sel else Color(0.3, 0.5, 0.7, 0.6), 10, 2 if sel else 1)
		if unlocked: draw_player_ship(r.position + Vector2(72, 62), s, 1.6)
		else:
			draw_player_ship(r.position + Vector2(72, 62), s, 1.6)
			draw_rect(Rect2(r.position + Vector2(8, 20), Vector2(128, 90)), Color(0.03, 0.06, 0.13, 0.75))
			centered("잠김", r.position.y + 72, 20, DIM, r.position.x + 72)
		centered(s.name, r.position.y + 122, 18, Color.WHITE if unlocked else DIM, r.position.x + 72)
		var lines := wrap_text(s.desc if unlocked else "섹터 %d 클리어 시 해금" % s.unlock, 11, 130)
		for j in range(lines.size()): centered(lines[j], r.position.y + 144 + j * 15, 11, DIM, r.position.x + 72)
		if sel: centered("탑승 중", r.position.y + 182, 11, GOLD, r.position.x + 72)
	for i in range(D.UPGRADES.size()):
		var u: Dictionary = D.UPGRADES[i]
		var lv := upgrade_level(u.id)
		var y := 336 + i * 70
		box(Rect2(16, y, 448, 62), Color(0.05, 0.1, 0.2, 0.85), Color(0.3, 0.5, 0.7, 0.4))
		text(u.name, Vector2(30, y + 26), 17, Color.WHITE)
		text(u.desc, Vector2(30, y + 48), 12, DIM)
		for k in range(int(u.max)):
			draw_rect(Rect2(200 + k * 18, y + 16, 14, 6), CYAN if k < lv else Color(1, 1, 1, 0.15))
		if lv >= int(u.max):
			centered("최대", y + 38, 14, GOLD, 405)
		else:
			var cost: int = u.cost[lv]
			button(Rect2(350, y + 12, 104, 38), "%d" % cost, buy_upgrade.bind(u.id, cost, lv), int(save.credits) >= cost)
	button(Rect2(140, 696, 200, 46), "← 돌아가기", goto_title)

func draw_records():
	centered("기록", 90, 26, Color.WHITE)
	var rows := [["캠페인 최고 점수", "%07d" % int(save.best_campaign)], ["아케이드 최고 점수", "%07d" % int(save.best_arcade)],
		["아케이드 최고 웨이브", str(save.best_wave)], ["클리어한 섹터", "%d / 5" % int(save.cleared)], ["엔딩 횟수", str(save.endings)],
		["누적 격추", str(save.total_kills)], ["보유 크레딧", str(save.credits)]]
	for i in range(rows.size()):
		box(Rect2(50, 130 + i * 60, 380, 50), Color(0.05, 0.1, 0.2, 0.85))
		text(rows[i][0], Vector2(68, 162 + i * 60), 16, DIM)
		text(rows[i][1], Vector2(250, 162 + i * 60), 18, GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 160)
	button(Rect2(140, 580, 200, 46), "← 돌아가기", goto_title)

func draw_portrait(who: String, c: Vector2, r: float):
	draw_circle(c, r, Color("0b1429"))
	match who:
		"유나":
			draw_circle(c + Vector2(0, 4), r * 0.62, Color("f0d0b0"))
			draw_arc(c, r * 0.72, PI, TAU, 24, Color("e8f4ff"), r * 0.3, true)
			draw_rect(Rect2(c + Vector2(-r * 0.45, -r * 0.12), Vector2(r * 0.9, r * 0.22)), Color(0.4, 0.92, 1, 0.85))
		"한 대령":
			draw_circle(c + Vector2(0, 6), r * 0.6, Color("e0b896"))
			draw_rect(Rect2(c + Vector2(-r * 0.6, -r * 0.7), Vector2(r * 1.2, r * 0.35)), Color("3a4a6a"))
			draw_rect(Rect2(c + Vector2(-r * 0.7, -r * 0.4), Vector2(r * 1.4, r * 0.1)), Color("2a3a5a"))
			draw_circle(c + Vector2(-r * 0.2, 2), 2.5, Color.BLACK)
			draw_circle(c + Vector2(r * 0.2, 2), 2.5, Color.BLACK)
			draw_line(c + Vector2(-r * 0.25, r * 0.35), c + Vector2(r * 0.25, r * 0.35), Color("ccc"), 3)
		"MIRA":
			for i in range(3): draw_arc(c, r * (0.4 + i * 0.18), clock * (1 + i), clock * (1 + i) + PI * 1.3, 20, Color(0.4, 0.92, 1, 0.8 - i * 0.2), 2, true)
			draw_circle(c, r * 0.22, Color(0.7, 1, 1))
		"SERAPH", "베일":
			draw_circle(c, r * 0.7, Color(1, 0.2, 0.4, 0.3))
			draw_circle(c, r * 0.35, Color(1, 0.3, 0.45))
			draw_circle(c, r * 0.12, Color.BLACK)
		_:
			draw_circle(c, r * 0.5, Color(1, 0.8, 0.4, 0.3))
			draw_player_ship(c, D.SHIPS[0], r / 40.0)
	draw_arc(c, r, 0, TAU, 32, CYAN, 2, true)

func draw_dialog():
	var sd: Dictionary = D.SECTORS[sector % D.SECTORS.size()]
	draw_background(sd)
	draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.45))
	outlined(dialog_title, 160, 24, GOLD)
	draw_player_ship(Vector2(240, 330 + sin(clock * 2) * 8), ship, 2.0)
	if dialog_i >= dialog_lines.size(): return
	var line: Array = dialog_lines[dialog_i]
	box(Rect2(14, 520, 452, 230), Color(0.02, 0.05, 0.12, 0.95), CYAN, 14, 2)
	draw_portrait(line[0], Vector2(66, 580), 40)
	text(line[0], Vector2(118, 566), 18, GOLD)
	var shown: String = line[1].substr(0, int(dialog_shown))
	var lines := wrap_text(shown, 17, 420)
	for i in range(lines.size()):
		text(lines[i], Vector2(32, 640 + i * 26), 17, Color.WHITE)
	if int(dialog_shown) >= line[1].length():
		centered("▼ 터치 / Enter", 738, 12, Color(CYAN, 0.5 + 0.5 * sin(clock * 5)))
	text("%d / %d   Esc 건너뛰기" % [dialog_i + 1, dialog_lines.size()], Vector2(330, 540), 11, DIM)

func draw_game():
	var sd: Dictionary = sector_def()
	draw_background(sd)
	for k in pickups:
		if k.kind == "c":
			draw_circle(k.p, 6, Color("ffd54a"))
			draw_circle(k.p, 3, Color("fff6c0"))
		else:
			var col: Color = {"P": CYAN, "M": Color("ffb36b"), "S": Color("6bd8ff"), "B": PINK}[k.kind]
			draw_circle(k.p, 15 + sin(clock * 6) * 1.5, Color(col, 0.25))
			draw_arc(k.p, 15, 0, TAU, 20, col, 2, true)
			centered(k.kind, k.p.y + 6, 16, col, k.p.x)
	for l in lasers:
		var dir := Vector2.from_angle(l.a)
		var a: Vector2 = l.o
		var b: Vector2 = l.o + dir * 1200
		if l.warn > 0:
			draw_line(a, b, Color(1, 0.3, 0.5, 0.25 + 0.25 * sin(clock * 30)), 2)
		else:
			draw_line(a, b, Color(1, 0.3, 0.5, 0.4), l.w * 1.8)
			draw_line(a, b, Color(1, 0.8, 0.9), l.w * 0.6)
	for e in enemies: draw_enemy(e)
	if boss != null: draw_boss()
	for s in shots:
		match s.kind:
			"shot":
				draw_line(s.p, s.p - s.v.normalized() * 16, Color(CYAN, 0.25), 8)
				draw_line(s.p, s.p - s.v.normalized() * 12, CYAN, 3)
			"laser":
				draw_line(s.p, s.p - s.v.normalized() * 26, Color(0.7, 1, 0.4, 0.3), 7)
				draw_line(s.p, s.p - s.v.normalized() * 24, Color("d8ff9a"), 2.5)
			"missile":
				draw_line(s.p, s.p - s.v.normalized() * 10, Color("ffb36b"), 4)
				draw_circle(s.p - s.v.normalized() * 12, 3, Color(1, 0.6, 0.2, 0.5))
	if dead_t <= 0 and (invincible <= 0 or int(clock * 14) % 2 == 0):
		draw_player_ship(player, ship)
		if shield: draw_arc(player, 30, 0, TAU, 32, Color(0.42, 0.85, 1, 0.6 + 0.3 * sin(clock * 8)), 3, true)
		if focus:
			draw_circle(player, 6, Color.WHITE)
			draw_arc(player, 6, 0, TAU, 16, PINK, 2, true)
	for b in bullets:
		match b.kind:
			"rock":
				draw_circle(b.p, b.r, Color("6a5040"))
				draw_arc(b.p, b.r, 0, TAU, 12, Color("d0a070"), 2)
			"mine":
				draw_circle(b.p, b.r, Color(1, 0.8, 0.3, 0.3))
				draw_circle(b.p, 5, Color(1, 0.8, 0.3) if int(clock * 10) % 2 else Color.WHITE)
			_:
				var col := Color("ff718e") if b.kind == "dot" else Color("ffb36b") if b.kind == "homing" else Color("ff4da6")
				draw_circle(b.p, b.r + 3, Color(col, 0.3))
				draw_circle(b.p, b.r, col)
				draw_circle(b.p, b.r * 0.45, Color.WHITE)
	for s in sparks: draw_circle(s.p, 2.2, Color(s.c, minf(1, s.life * 2.5)))
	for t in texts:
		centered(t.s, t.p.y, 14, Color(t.c, minf(1, t.t * 2)), t.p.x)
	draw_hud()
	if mode == "warning":
		var a := 0.5 + 0.5 * sin(clock * 10)
		draw_rect(Rect2(0, 330, W, 90), Color(0.6, 0, 0.1, 0.35 * a))
		outlined("!! WARNING !!", 370, 40, Color(1, 0.3, 0.4, a))
		centered(D.BOSSES[sector_def().boss].name + " 접근 중", 402, 16, Color.WHITE)
	elif boss == null and enemies.is_empty() and mode == "playing" and stream_left <= 0 and wave_delay > 0.2:
		if arcade: outlined("WAVE %d" % (arcade_wave + 1), 360, 32, GOLD)
		elif wave_i + 1 < sector_def().waves.size(): outlined("WAVE %d / %d" % [wave_i + 2, sector_def().waves.size()], 360, 30, GOLD)
	if mode == "clear": draw_clear()
	elif mode == "gameover": draw_gameover()

func draw_hud():
	draw_rect(Rect2(0, 0, W, TOP), Color(0.03, 0.06, 0.13, 0.92))
	draw_line(Vector2(0, TOP), Vector2(W, TOP), Color("24405b"), 1)
	text("%07d" % score, Vector2(12, 30), 24, Color.WHITE)
	var label := "ARCADE · WAVE %d" % arcade_wave if arcade else "%s · %s" % [sector_def().short, ("BOSS" if wave_i >= sector_def().waves.size() else "WAVE %d" % (wave_i + 1))]
	text(label, Vector2(12, 50), 11, CYAN)
	for i in range(mini(lives, 6)):
		poly(PLAYER_SHAPES[ship.id], Vector2(178 + i * 20, 22), 0.4, Color(ship.color), 0.0, 0.5, 1.2)
	for i in range(mini(bombs, 6)):
		draw_circle(Vector2(180 + i * 20, 44), 6, Color(PINK, 0.3))
		draw_arc(Vector2(180 + i * 20, 44), 6, 0, TAU, 12, PINK, 1.5)
	for i in range(5):
		draw_rect(Rect2(310 + i * 13, 14, 10, 8), CYAN if i < power else Color(1, 1, 1, 0.12))
	text("PWR", Vector2(310, 44), 11, DIM)
	if missiles > 0: text("M %.0f" % missiles, Vector2(342, 44), 11, Color("ffb36b"))
	if combo >= 8:
		text("x%d" % mini(8, 1 + int(combo / 8)), Vector2(378, 36), 18, GOLD)
	text("Ⅱ", Vector2(444, 38), 22, CYAN)
	if boss != null:
		draw_rect(Rect2(20, TOP + 8, 440, 8), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(20, TOP + 8, 440.0 * maxf(0, boss.hp) / boss.max, 8), boss.color)
		text(boss.name, Vector2(22, TOP + 32), 12, boss.color)
	# 모바일 폭탄 버튼
	if DisplayServer.is_touchscreen_available():
		draw_circle(bomb_btn.get_center(), 32, Color(PINK, 0.18))
		draw_arc(bomb_btn.get_center(), 32, 0, TAU, 24, PINK, 2, true)
		centered("B×%d" % bombs, bomb_btn.get_center().y + 6, 15, PINK, bomb_btn.get_center().x)

func draw_pause():
	draw_rect(Rect2(0, 0, W, H), Color(0.01, 0.02, 0.06, 0.82))
	outlined("일시정지", 300, 36, CYAN)
	button(Rect2(120, 360, 240, 52), "계속하기", resume_game)
	button(Rect2(120, 424, 240, 52), "처음부터", restart_from_pause)
	button(Rect2(120, 488, 240, 52), "타이틀로", quit_to_title)
	centered("Shift 정밀 이동 · X 폭탄 · 화력은 P 아이템", 590, 12, DIM)

func draw_clear():
	draw_rect(Rect2(0, 0, W, H), Color(0, 0.02, 0.08, minf(0.85, phase_t)))
	outlined("섹터 클리어!", 230, 38, GOLD)
	centered(clear_info.get("boss", "") + " 격파", 268, 15, Color.WHITE)
	var rows := [["생명 보너스", clear_info.get("lives", 0)], ["폭탄 보너스", clear_info.get("bombs", 0)], ["노미스 보너스", clear_info.get("nomiss", 0)]]
	for i in range(rows.size()):
		if phase_t < 0.5 + i * 0.4: break
		text(rows[i][0], Vector2(110, 330 + i * 36), 17, DIM)
		text("+%d" % rows[i][1], Vector2(250, 330 + i * 36), 17, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 120)
	if phase_t > 1.8:
		centered("총점  %07d" % score, 460, 24, Color.WHITE)
		button(Rect2(120, 500, 240, 54), "계속" if sector < 4 else "엔딩 보기", after_clear)

func draw_gameover():
	draw_rect(Rect2(0, 0, W, H), Color(0.02, 0.0, 0.04, 0.85))
	outlined("MISSION FAILED" if not arcade else "GAME OVER", 270, 36, PINK)
	centered("%07d" % score, 330, 40, Color.WHITE)
	centered("격추 %d  ·  최대 콤보 %d  ·  크레딧 +%d" % [last_kills, best_combo, last_credits], 366, 15, CYAN)
	if arcade: centered("도달 웨이브 %d   ·   최고 %07d" % [arcade_wave, int(save.best_arcade)], 392, 14, GOLD)
	if arcade:
		button(Rect2(120, 440, 240, 52), "다시 출격", begin_arcade)
	else:
		button(Rect2(120, 440, 240, 52), "이어하기", continue_sector, true, "현재 섹터 처음부터 · 점수 초기화")
	button(Rect2(120, 504, 240, 52), "타이틀로", goto_title)

func draw_ending():
	phase_t += get_process_delta_time()
	draw_background(D.SECTORS[0])
	draw_rect(Rect2(0, 0, W, H), Color(0, 0, 0, 0.35))
	var credits := ["STAR SQUADRON", "", "오리온 방어선은 지켜졌다", "", "조종사  유나", "지휘  한 대령", "항법 AI  MIRA", "", "그리고 잠든 모든 베일에게", "", "THANK YOU FOR PLAYING"]
	for i in range(credits.size()):
		var y := H + 40 + i * 42 - phase_t * 40
		if y > -20 and y < H + 20: centered(credits[i], y, 26 if i == 0 or i == credits.size() - 1 else 17, GOLD if i == 0 else Color.WHITE)
	for i in range(5):
		draw_player_ship(Vector2(120 + i * 60, 680 - absi(i - 2) * 20 + sin(clock + i) * 4), D.SHIPS[i % 3], 0.8)
	if phase_t > 12:
		button(Rect2(120, 720, 240, 50), "타이틀로", goto_title)
