extends Node2D
# 하늘 발판: 콩이의 목도리
# 코스·점프 물리는 기존과 동일하게 유지하고, 표지·이야기·구역·별 조각·모드·기록을 더했다.

const Player = preload("res://scripts/player.gd")
const JumpMath = preload("res://scripts/jump_math.gd")
const Story = preload("res://scripts/story.gd")
const SFX = preload("res://scripts/sfx.gd")
const UI = preload("res://scripts/ui.gd")
const WorldFx = preload("res://scripts/world_fx.gd")
const GameFont = preload("res://fonts/NotoSansKR.ttf")
const COURSE_TIERS := 5
const TIER_HEIGHT := 1680.0
const SAVE_PATH := "user://skysteps_save.json"
# Alternating short taps, near-full jumps and needle landings.
const BASE_PLATFORMS := [
	Rect2(0, 500, 960, 40),
	Rect2(580, 400, 120, 18),
	Rect2(407, 275, 76, 18),
	Rect2(601, 195, 38, 18),
	Rect2(373, 35, 64, 18),
	Rect2(297, -30, 26, 18),
	Rect2(188, -115, 24, 18),
	Rect2(369, -260, 62, 18),
	Rect2(556, -350, 28, 18),
	Rect2(730, -445, 50, 18),
	Rect2(513, -575, 44, 18),
	Rect2(363, -655, 24, 18),
	Rect2(168, -775, 44, 18),
	Rect2(344, -870, 32, 18),
	Rect2(539, -1000, 42, 18),
	Rect2(709, -1080, 22, 18),
	Rect2(503, -1180, 64, 18)
]
static var PLATFORMS: Array[Rect2] = build_course()
# 별 조각: [출발 발판, 출발 x, 충전 프레임, 방향] — 정석 점프 궤적의 꼭짓점에 놓인다
const STAR_JUMPS := [[0, 460, 40, 1], [3, 605.0, 51, -1], [14, 554.3333, 31, 1], [18, 499.25, 29, -1], [19, 352.5, 51, 1], [24, 383.75, 39, -1], [35, 610.0, 51, -1], [40, 570.0, 41, 1], [46, 564.0, 27, 1], [51, 347.5, 51, 1], [56, 390.0, 41, -1], [62, 400.0, 29, -1], [67, 615.0, 51, -1], [72, 570.0, 41, 1], [74, 531.0, 27, -1]]
static var STARS: Array[Vector2] = build_stars()

static func build_course() -> Array[Rect2]:
	var course: Array[Rect2] = [BASE_PLATFORMS[0]]
	for tier in COURSE_TIERS:
		for ledge in range(1, BASE_PLATFORMS.size()):
			var original: Rect2 = BASE_PLATFORMS[ledge]
			var ledge_width := maxf(16.0, original.size.x - float(tier) * 5.0)
			var center_x := original.get_center().x
			if tier % 2 == 1:
				center_x = 960.0 - center_x
			course.append(Rect2(
				center_x - ledge_width * 0.5,
				original.position.y - float(tier) * TIER_HEIGHT,
				ledge_width,
				original.size.y
			))
	return course

static func build_stars() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for j in STAR_JUMPS:
		var source: Rect2 = build_course()[int(j[0])]
		var vy := JumpMath.launch_speed(float(j[2]) / 60.0)
		var t := vy / 1150.0
		out.append(Vector2(float(j[1]) + float(j[3]) * 195.0 * t, source.position.y - 15.0 - vy * vy / (2.0 * 1150.0)))
	return out

static func zone_of(y: float) -> int:
	return clampi(int(floor((450.0 - y) / TIER_HEIGHT)), 0, COURSE_TIERS - 1)

static func camp_ledge(zone: int) -> int:
	return 0 if zone == 0 else 1 + 16 * zone

var player: CharacterBody2D
var camera: Camera2D
var sfx: Node
var ui: Control
var fx: Node2D
var height_label: Label
var message_label: Label
var best_height := 0
var won := false
var shake_strength := 0.0
var shake_time := 0.0
var web_command_callback: JavaScriptObject
var web_state_timer := 0.0
var embedded_shell := false

# 상태: title, dialog, play, ending
var skip_title := false
var state := "title"
var mode := "journey"
var data := {}
var run := {}
var dialog_lines: Array = []
var dialog_i := 0
var dialog_shown := 0.0
var dialog_next := ""
var banner := ""
var banner_t := 0.0
var launch_y := 0.0
var fall_text := ""
var fall_t := 0.0
var was_charging := false
var save_timer := 0.0

func setup_web_controls() -> void:
	if not embedded_shell:
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	web_command_callback = JavaScriptBridge.create_callback(_on_web_command)
	JavaScriptBridge.get_interface("window").minigameCommand = web_command_callback
	JavaScriptBridge.eval("window.parent.postMessage({type:'jumpking-ready'}, window.location.origin)")

func clear_controls() -> void:
	# Interrupted touches must cancel the charge rather than launch a jump.
	player.charging = false
	player.charge_time = 0.0
	for action in ["move_left", "move_right", "jump"]:
		Input.action_release(action)

func _on_web_command(args: Array) -> void:
	if args.is_empty():
		return
	var command = JSON.parse_string(str(args[0]))
	if not command is Dictionary:
		return
	match command.get("type", ""):
		"input":
			var action: String = command.get("action", "")
			if action not in ["move_left", "move_right", "jump"]:
				return
			if command.get("pressed", false) and not get_tree().paused:
				if state != "play":
					# 표지·대화 화면에서는 버튼 입력을 메뉴 조작으로 쓴다
					ui.on_action(action)
					return
				Input.action_press(action, clampf(float(command.get("strength", 1.0)), 0.0, 1.0))
			else:
				Input.action_release(action)
		"cancel":
			clear_controls()
		"pause":
			clear_controls()
			get_tree().paused = bool(command.get("paused", true))
		"restart":
			clear_controls()
			get_tree().paused = false
			start_run(mode, false)
		"title":
			clear_controls()
			get_tree().paused = false
			go_title()
		"warp":
			warp_to_camp()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(player):
		clear_controls()
		if state == "play": write_save()

func _ready() -> void:
	embedded_shell = OS.has_feature("web") and bool(JavaScriptBridge.eval("window.parent !== window"))
	for platform: Rect2 in PLATFORMS:
		var body := StaticBody2D.new()
		body.position = platform.position + platform.size * 0.5
		var shape := RectangleShape2D.new()
		shape.size = platform.size
		var collision := CollisionShape2D.new()
		collision.shape = shape
		body.add_child(collision)
		add_child(body)

	fx = WorldFx.new()
	fx.game = self
	add_child(fx)
	player = Player.new()
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	player.position = Vector2(460, 484)
	add_child(player)
	player.connect("launched", _on_player_launched)
	player.connect("landed", _on_player_landed)
	camera = Camera2D.new()
	camera.position = Vector2(0, -75)
	camera.limit_left = 0
	camera.limit_right = 960
	camera.limit_bottom = 540
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 5.0
	player.add_child(camera)
	camera.make_current()
	get_viewport().size_changed.connect(update_camera_layout)
	update_camera_layout()
	sfx = SFX.new()
	add_child(sfx)
	load_save()
	sfx.muted = not data.sound
	sfx.music_on = data.music
	make_hud()
	setup_web_controls()
	reset_run_stats()
	if skip_title:
		state = "play"
	else:
		go_title()

# ───────────────────────── 저장 ─────────────────────────
func load_save() -> void:
	data = {"music": true, "sound": true, "runs": {}, "records": {"journey": {}, "classic": {}}, "clears": 0, "seen_intro": false}
	if FileAccess.file_exists(SAVE_PATH):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
		if parsed is Dictionary:
			for k in parsed: data[k] = parsed[k]

func write_save() -> void:
	if skip_title:
		return
	if state == "play" and not won:
		data.runs[mode] = {"x": player.position.x, "y": player.position.y, "facing": player.facing, "run": run}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))

func has_saved_run(m: String) -> bool:
	return data.runs.has(m) and data.runs[m] is Dictionary and data.runs[m].has("run")

func reset_run_stats() -> void:
	run = {"time": 0.0, "jumps": 0, "falls": 0, "stars": [], "zones": [0], "camp": 0, "drop": 0.0}

# ───────────────────────── 흐름 ─────────────────────────
func go_title() -> void:
	if state == "play":
		write_save()
	state = "title"
	ui.title_index = 0
	clear_controls()
	player.set_physics_process(false)
	player.position = Vector2(460, 484)
	player.velocity = Vector2.ZERO
	sfx.music("title")
	post_state()

func start_run(m: String, resume: bool) -> void:
	mode = m
	won = false
	best_height = 0
	clear_controls()
	player.velocity = Vector2.ZERO
	if resume and has_saved_run(m):
		var saved: Dictionary = data.runs[m]
		run = saved.run
		player.position = Vector2(float(saved.x), float(saved.y) - 2.0)
		player.facing = float(saved.get("facing", 1.0))
		best_height = roundi((485.0 - player.position.y) / 10.0)
		begin_play()
	else:
		reset_run_stats()
		player.position = Vector2(460, 484)
		player.facing = 1.0
		data.runs.erase(m)
		if not data.seen_intro:
			data.seen_intro = true
			play_dialog(Story.INTRO, "play")
		else:
			begin_play()

func begin_play() -> void:
	state = "play"
	launch_y = player.position.y
	player.set_physics_process(true)
	var z := zone_of(player.position.y)
	sfx.music("zone%d" % z)
	show_banner(Story.ZONES[z].name)
	post_state()

func play_dialog(lines: Array, next_state: String) -> void:
	dialog_lines = lines
	dialog_i = 0
	dialog_shown = 0.0
	dialog_next = next_state
	state = "dialog"
	clear_controls()
	player.set_physics_process(false)
	post_state()

func advance_dialog() -> void:
	if dialog_i >= dialog_lines.size():
		return
	var line: Array = dialog_lines[dialog_i]
	if dialog_shown < String(line[1]).length():
		dialog_shown = String(line[1]).length()
		return
	sfx.play("select")
	dialog_i += 1
	dialog_shown = 0.0
	if dialog_i >= dialog_lines.size():
		finish_dialog()

func finish_dialog() -> void:
	if dialog_next == "play":
		begin_play()
	elif dialog_next == "ending":
		state = "ending"
		ui.ending_t = 0.0
		sfx.music("ending")
		post_state()
	else:
		go_title()

func show_banner(text: String) -> void:
	banner = text
	banner_t = 3.0

func warp_to_camp() -> void:
	if state != "play" or mode != "journey" or not player.is_on_floor():
		return
	var ledge: Rect2 = PLATFORMS[camp_ledge(int(run.camp))]
	clear_controls()
	player.position = Vector2(ledge.get_center().x, ledge.position.y - 15.0)
	player.velocity = Vector2.ZERO
	sfx.play("warp")
	player.spawn_particles(14, Color("ffd56d"), 1.0)

func toggle_music() -> void:
	data.music = not data.music
	sfx.set_music_enabled(data.music)
	write_save()

func toggle_sound() -> void:
	data.sound = not data.sound
	sfx.muted = not data.sound
	write_save()

func post_state() -> void:
	if not embedded_shell:
		return
	JavaScriptBridge.eval("window.parent.postMessage(%s, window.location.origin)" % JSON.stringify({"type": "jumpking-mode", "state": state, "mode": mode}))

func update_camera_layout() -> void:
	# Keep the whole course width visible; portrait screens reveal more sky.
	camera.zoom = Vector2.ONE * maxf(1.0, get_viewport_rect().size.x / 960.0)

# ───────────────────────── 루프 ─────────────────────────
func _process(delta: float) -> void:
	if embedded_shell:
		web_state_timer += delta
		if web_state_timer >= 0.05:
			web_state_timer = 0.0
			var st := JSON.stringify({"type": "jumpking-state", "height": best_height, "charge": player.charge_time / JumpMath.MAX_CHARGE, "charging": player.charging, "won": won, "state": state})
			JavaScriptBridge.eval("window.parent.postMessage(%s, window.location.origin)" % st)
	if get_tree().paused:
		return
	if state == "dialog":
		dialog_shown += delta * 30.0
	banner_t = maxf(0.0, banner_t - delta)
	fall_t = maxf(0.0, fall_t - delta)
	shake_time += delta
	shake_strength = move_toward(shake_strength, 0.0, delta * 15.0)
	if camera:
		camera.offset = Vector2(sin(shake_time * 47.0), cos(shake_time * 39.0)) * shake_strength
	if state == "play":
		run.time = float(run.time) + delta
		if player.charging and not was_charging:
			sfx.start_charge()
		elif not player.charging and was_charging:
			sfx.stop_charge()
		was_charging = player.charging
		save_timer += delta
		if save_timer > 5.0 and player.is_on_floor():
			save_timer = 0.0
			write_save()

func _on_player_launched() -> void:
	shake_strength = 2.0
	launch_y = player.position.y
	run.jumps = int(run.jumps) + 1
	sfx.stop_charge()
	sfx.play("bigjump" if player.velocity.y < -600 else "jump", randf_range(0.95, 1.05))

func _on_player_landed(strength: float) -> void:
	shake_strength = 3.0 + strength * 5.0
	var drop := player.position.y - launch_y
	launch_y = player.position.y
	if drop > 260.0 and int(run.jumps) > 0:
		run.falls = int(run.falls) + 1
		run.drop = float(run.drop) + drop
		fall_text = "%s  -%d m" % [Story.FALL_LINES[randi() % Story.FALL_LINES.size()], roundi(drop / 10.0)]
		fall_t = 2.2
		sfx.play("thud")
		shake_strength = 8.0
	else:
		sfx.play("land", randf_range(0.9, 1.1))
	write_save()

func make_hud() -> void:
	var layer := CanvasLayer.new()
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	height_label = Label.new()
	height_label.visible = false
	layer.add_child(height_label)
	message_label = Label.new()
	message_label.visible = false
	layer.add_child(message_label)
	ui = UI.new()
	ui.game = self
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(ui)
	# The web shell provides controls in CSS pixels outside the game viewport.
	if not embedded_shell:
		add_touch_button(layer, "move_left", Vector2(30, 402), "left")
		add_touch_button(layer, "move_right", Vector2(170, 402), "right")
		add_touch_button(layer, "jump", Vector2(795, 402), "up")

func add_touch_button(layer: CanvasLayer, action_name: String, button_position: Vector2, direction: String) -> void:
	var button := TouchScreenButton.new()
	button.action = action_name
	button.position = button_position
	button.texture_normal = make_touch_texture(direction)
	button.visibility_mode = TouchScreenButton.VISIBILITY_TOUCHSCREEN_ONLY
	layer.add_child(button)

func make_touch_texture(direction: String) -> ImageTexture:
	var image := Image.create(108, 108, false, Image.FORMAT_RGBA8)
	var triangle := PackedVector2Array()
	match direction:
		"left":
			triangle = PackedVector2Array([Vector2(28, 54), Vector2(70, 25), Vector2(70, 83)])
		"right":
			triangle = PackedVector2Array([Vector2(80, 54), Vector2(38, 25), Vector2(38, 83)])
		_:
			triangle = PackedVector2Array([Vector2(54, 20), Vector2(24, 74), Vector2(84, 74)])
	for y in 108:
		for x in 108:
			var point := Vector2(x, y)
			if point.distance_to(Vector2(54, 54)) <= 51.0:
				image.set_pixel(x, y, Color(0.12, 0.20, 0.32, 0.78))
			if Geometry2D.is_point_in_polygon(point, triangle):
				image.set_pixel(x, y, Color("f7e8bb"))
	image.resize(132, 132, Image.INTERPOLATE_BILINEAR)
	return ImageTexture.create_from_image(image)

func _physics_process(_delta: float) -> void:
	if get_tree().paused:
		return
	best_height = maxi(best_height, roundi((485.0 - player.position.y) / 10.0))
	if state != "play":
		return
	# 별 조각
	for i in STARS.size():
		if i in run.stars:
			continue
		if player.position.distance_to(STARS[i]) < 26.0:
			run.stars.append(i)
			sfx.play("star")
			fx.sparkle(STARS[i])
	# 새 구역 도착: 캠프 갱신과 이야기
	if player.is_on_floor():
		var z := zone_of(player.position.y)
		if z > int(run.camp) and player.position.y <= PLATFORMS[camp_ledge(z)].position.y:
			run.camp = z
		if not (z in run.zones):
			run.zones.append(z)
			sfx.play("zone")
			sfx.music("zone%d" % z)
			show_banner(Story.ZONES[z].name)
			if Story.ZONE_TALK[z].size() > 0 and not skip_title:
				play_dialog(Story.ZONE_TALK[z], "play")
	if not won and player.is_on_floor() and player.position.y < PLATFORMS[-1].position.y - 5.0:
		won = true
		on_summit()

func on_summit() -> void:
	sfx.stop_charge()
	data.clears = int(data.clears) + 1
	var rec: Dictionary = data.records.get(mode, {})
	var t := float(run.time)
	var new_best := not rec.has("time") or t < float(rec.time)
	if new_best:
		rec.time = t
	rec.stars = maxi(int(rec.get("stars", 0)), run.stars.size())
	rec.best_falls = mini(int(rec.get("best_falls", 99999)), int(run.falls))
	rec.clears = int(rec.get("clears", 0)) + 1
	data.records[mode] = rec
	run.new_best = new_best
	data.runs.erase(mode)
	write_save()
	if skip_title:
		return
	play_dialog(Story.ENDING, "ending")

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if state != "play":
		ui.on_key(event.physical_keycode)
		return
	if event.physical_keycode == KEY_R:
		start_run(mode, false)
	elif event.physical_keycode == KEY_C:
		warp_to_camp()
	elif event.physical_keycode == KEY_ESCAPE:
		if embedded_shell:
			JavaScriptBridge.eval("window.parent.postMessage({type:'jumpking-menu'}, window.location.origin)")
		else:
			go_title()

func _exit_tree() -> void:
	if embedded_shell:
		JavaScriptBridge.get_interface("window").minigameCommand = null

# ───────────────────────── 배경 (정적) ─────────────────────────
func zone_top(z: int) -> float:
	return 450.0 - (z + 1) * TIER_HEIGHT

func zone_bottom(z: int) -> float:
	return 600.0 if z == 0 else 450.0 - z * TIER_HEIGHT

func _draw() -> void:
	var world_top: float = PLATFORMS[-1].position.y - 700.0
	for z in COURSE_TIERS:
		var info: Dictionary = Story.ZONES[z]
		var top := world_top if z == COURSE_TIERS - 1 else zone_top(z)
		var bottom := zone_bottom(z)
		var c_top := Color(info.sky_top)
		var c_bottom := Color(info.sky_bottom)
		# 다음 구역으로 부드럽게 이어지도록 위쪽 300px은 다음 구역의 아래 색으로 섞는다
		var next_bottom := c_top if z == COURSE_TIERS - 1 else Color(Story.ZONES[z + 1].sky_bottom)
		draw_polygon(PackedVector2Array([Vector2(0, top), Vector2(960, top), Vector2(960, top + 300), Vector2(0, top + 300)]),
			PackedColorArray([c_top.lerp(next_bottom, 0.6), c_top.lerp(next_bottom, 0.6), c_top, c_top]))
		draw_polygon(PackedVector2Array([Vector2(0, top + 300), Vector2(960, top + 300), Vector2(960, bottom), Vector2(0, bottom)]),
			PackedColorArray([c_top, c_top, c_bottom, c_bottom]))
		draw_zone_decor(z, top, bottom)
	# 땅과 마을
	draw_rect(Rect2(0, 500, 960, 100), Color("3d5a2a"))
	draw_rect(Rect2(0, 500, 960, 6), Color("8fd16b"))
	draw_house(Vector2(140, 500))
	for i in PLATFORMS.size():
		draw_ledge(i)

func draw_zone_decor(z: int, top: float, bottom: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1000 + z
	match Story.ZONES[z].deco:
		"forest":
			for i in 14:
				var x := rng.randf_range(-20, 980)
				var h := rng.randf_range(120, 260)
				var base := 500.0
				var col := Color("2a5a3a").lerp(Color("1a3a2a"), rng.randf())
				draw_colored_polygon(PackedVector2Array([Vector2(x - h * 0.35, base), Vector2(x, base - h), Vector2(x + h * 0.35, base)]), col)
			for i in 40:
				var p := Vector2(rng.randf_range(0, 960), rng.randf_range(top + 200, bottom - 200))
				draw_circle(p, rng.randf_range(20, 60), Color(1, 1, 1, 0.05))
		"ruins":
			for i in 10:
				var x := rng.randf_range(0, 960)
				var y := rng.randf_range(top + 100, bottom - 100)
				var w := rng.randf_range(40, 80)
				var h := rng.randf_range(160, 380)
				var col := Color(0.25, 0.18, 0.25, 0.35)
				draw_rect(Rect2(x, y, w, h), col)
				for k in 4:
					draw_rect(Rect2(x - 6, y + k * h / 4, w + 12, 8), Color(0.2, 0.14, 0.2, 0.4))
				draw_arc(Vector2(x + w + 50, y + 20), 50, PI, TAU, 16, col, 14)
		"clouds":
			for i in 26:
				var p := Vector2(rng.randf_range(-50, 1010), rng.randf_range(top, bottom))
				var s := rng.randf_range(30, 70)
				for k in 4:
					draw_circle(p + Vector2(k * s * 0.6, sin(k) * s * 0.2), s * (0.7 + 0.2 * (k % 2)), Color(1, 1, 1, 0.35))
		"ice":
			for i in 18:
				var x := rng.randf_range(0, 960)
				var y := rng.randf_range(top, bottom)
				var h := rng.randf_range(60, 180)
				draw_colored_polygon(PackedVector2Array([Vector2(x - 18, y), Vector2(x, y - h), Vector2(x + 18, y)]), Color(0.85, 0.95, 1, 0.2))
			for i in 3:
				var y := rng.randf_range(top + 200, bottom - 400)
				var pts := PackedVector2Array()
				for k in 25: pts.append(Vector2(k * 40, y + sin(k * 0.5 + i) * 40))
				draw_polyline(pts, Color(0.5, 1, 0.8, 0.12), 40)
		"garden":
			for i in 160:
				var p := Vector2(rng.randf_range(0, 960), rng.randf_range(top, bottom))
				draw_circle(p, rng.randf_range(0.8, 2.2), Color(1, 1, 0.9, rng.randf_range(0.3, 0.9)))
			draw_circle(Vector2(780, top + 260), 70, Color(1, 0.95, 0.8, 0.15))
			draw_circle(Vector2(780, top + 260), 46, Color("fff3c8"))

func draw_house(base: Vector2) -> void:
	draw_rect(Rect2(base + Vector2(-60, -70), Vector2(120, 70)), Color("c9a27a"))
	draw_colored_polygon(PackedVector2Array([base + Vector2(-75, -70), base + Vector2(0, -125), base + Vector2(75, -70)]), Color("a04a3a"))
	draw_rect(Rect2(base + Vector2(-15, -42), Vector2(30, 42)), Color("6a4a2a"))
	draw_rect(Rect2(base + Vector2(25, -55), Vector2(22, 20)), Color("ffe9a8"))
	draw_rect(Rect2(base + Vector2(30, -128), Vector2(14, 30)), Color("6a5a4a"))

func draw_ledge(i: int) -> void:
	var platform: Rect2 = PLATFORMS[i]
	if i == 0:
		return
	var z := zone_of(platform.position.y)
	var info: Dictionary = Story.ZONES[z]
	var shortcut_landing := (i - 1) % 16 == 5
	var body := Color("937144") if shortcut_landing else Color(info.plat)
	var edge := Color("ffd56d") if shortcut_landing else Color(info.edge)
	match info.deco:
		"clouds":
			if not shortcut_landing:
				draw_rect(platform, Color(info.plat))
				for k in maxi(2, int(platform.size.x / 14)):
					draw_circle(platform.position + Vector2(7 + k * 14, 2), 9, Color.WHITE)
			else:
				draw_rect(platform, body)
				draw_rect(Rect2(platform.position, Vector2(platform.size.x, 5)), edge)
		"ice":
			draw_rect(platform, body)
			draw_rect(Rect2(platform.position, Vector2(platform.size.x, 5)), edge)
			for k in int(platform.size.x / 10):
				draw_colored_polygon(PackedVector2Array([platform.position + Vector2(k * 10 + 1, 18), platform.position + Vector2(k * 10 + 5, 28 + (k % 3) * 4), platform.position + Vector2(k * 10 + 9, 18)]), Color(0.85, 0.95, 1, 0.8))
		"ruins":
			draw_rect(platform, body)
			draw_rect(Rect2(platform.position, Vector2(platform.size.x, 5)), edge)
			for k in int(platform.size.x / 16):
				draw_line(platform.position + Vector2(k * 16 + 8, 5), platform.position + Vector2(k * 16 + 8, 18), Color(0, 0, 0, 0.25), 1)
		"garden":
			draw_rect(platform, body)
			draw_rect(Rect2(platform.position, Vector2(platform.size.x, 5)), edge)
			draw_rect(Rect2(platform.position - Vector2(2, 2), platform.size + Vector2(4, 4)), Color(1, 0.84, 0.43, 0.15))
		_:
			draw_rect(platform, body)
			draw_rect(Rect2(platform.position, Vector2(platform.size.x, 5)), edge)
			for k in int(platform.size.x / 8):
				draw_line(platform.position + Vector2(k * 8 + 4, 0), platform.position + Vector2(k * 8 + 2, -4), Color(info.edge), 1.5)
	if shortcut_landing:
		var marker := platform.get_center() + Vector2(0, -23)
		draw_colored_polygon(PackedVector2Array([marker + Vector2(0, -4), marker + Vector2(4, 0), marker + Vector2(0, 4), marker + Vector2(-4, 0)]), edge)
