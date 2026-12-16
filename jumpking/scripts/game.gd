extends Node2D
# 하늘 발판: 콩이의 목도리
# 코스·점프 물리는 기존과 동일하게 유지하고, 표지·이야기·구역·별 조각·모드·기록을 더했다.

const Player = preload("res://scripts/player.gd")
const JumpMath = preload("res://scripts/jump_math.gd")
const Story = preload("res://scripts/story.gd")
const SFX = preload("res://scripts/sfx.gd")
const UI = preload("res://scripts/ui.gd")
const WorldFx = preload("res://scripts/world_fx.gd")
const SkyLayer = preload("res://scripts/sky.gd")
const Backdrop = preload("res://scripts/backdrop.gd")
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
var sky: CanvasLayer
var backdrop: Node2D
var title_cam: Camera2D
var overlay: CanvasLayer
var title_t := 0.0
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

	sky = SkyLayer.new()
	add_child(sky)
	overlay = SkyLayer.Overlay.new()
	overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(overlay)
	backdrop = Backdrop.new()
	backdrop.game = self
	add_child(backdrop)
	fx = WorldFx.new()
	fx.game = self
	add_child(fx)
	player = Player.new()
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	player.position = Vector2(460, 484)
	add_child(player)
	player.connect("launched", _on_player_launched)
	player.connect("landed", _on_player_landed)
	# 화면 단위 카메라: 한 화면(540) 안에서는 고정, 경계를 넘으면 다음 화면으로 빠르게 넘어간다
	camera = Camera2D.new()
	camera.position = Vector2(480, 270)
	add_child(camera)
	camera.make_current()
	title_cam = Camera2D.new()
	title_cam.limit_left = 0
	title_cam.limit_right = 960
	title_cam.limit_bottom = 540
	add_child(title_cam)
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
	title_t = 0.0
	overlay.fade = 1.0
	title_cam.make_current()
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
	if not camera.is_current():
		overlay.fade = 1.0
	camera.make_current()
	snap_camera()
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
	if not camera.is_current():
		overlay.fade = 1.0
		camera.make_current()
		snap_camera()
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
	overlay.fade = 0.8
	snap_camera()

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

const SCREEN_H := 540.0

func screen_index(y: float) -> int:
	return int(floor((540.0 - y) / SCREEN_H))

func camera_target() -> Vector2:
	var idx := screen_index(player.position.y)
	var top := 540.0 - SCREEN_H * (idx + 1)
	var cy := top + SCREEN_H * 0.5
	var view_h := get_viewport_rect().size.y / camera.zoom.y
	if view_h < SCREEN_H:
		# 화면이 납작하면 한 화면 안에서만 콩이를 따라간다
		cy = clampf(player.position.y, top + view_h * 0.5, top + SCREEN_H - view_h * 0.5)
	elif idx == 0:
		cy = 540.0 - view_h * 0.5
	return Vector2(480, cy)

func snap_camera() -> void:
	camera.position = camera_target()

func update_camera_layout() -> void:
	# Keep the whole course width visible; portrait screens reveal more sky.
	camera.zoom = Vector2.ONE * maxf(1.0, get_viewport_rect().size.x / 960.0)
	if title_cam:
		title_cam.zoom = camera.zoom
	if ui:
		var vs := get_viewport_rect().size
		var k := clampf(vs.y / vs.x * 0.82, 1.0, 1.8)
		ui.scale = Vector2(k, k)

# ───────────────────────── 루프 ─────────────────────────
func _process(delta: float) -> void:
	if embedded_shell:
		web_state_timer += delta
		if web_state_timer >= 0.05:
			web_state_timer = 0.0
			var st := JSON.stringify({"type": "jumpking-state", "height": best_height, "charge": player.charge_time / JumpMath.MAX_CHARGE, "charging": player.charging, "won": won, "state": state})
			JavaScriptBridge.eval("window.parent.postMessage(%s, window.location.origin)" % st)
	if state == "title" and title_cam:
		# 표지: 마을에서 별빛 정원까지 천천히 오르내리는 카메라
		title_t += delta
		var top_y: float = PLATFORMS[-1].position.y - 120.0
		var k := 0.5 - 0.5 * cos(title_t * TAU / 90.0)
		title_cam.position = Vector2(480, lerpf(270.0, top_y, k))
	var cam := get_viewport().get_camera_2d()
	if cam:
		var cy := cam.get_screen_center_position().y
		var h := maxf(0.0, (450.0 - cy) / TIER_HEIGHT)
		var zi := floorf(h)
		var alt := clampf(zi + smoothstep(0.72, 1.0, h - zi), 0.0, 4.0)
		sky.set_view(alt, cy)
		backdrop.update_view(Vector2(480, cy), alt, get_viewport_rect().size.y / cam.zoom.y)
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
		if state != "title":
			var target := camera_target()
			camera.position = camera.position.lerp(target, 1.0 - exp(-delta * 16.0))
			if camera.position.distance_to(target) < 0.5:
				camera.position = target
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
		player.stun = 0.85
		sfx.play("thud")
		shake_strength = 8.0
	else:
		sfx.play("land", randf_range(0.9, 1.1))
	write_save()

func make_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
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
	update_camera_layout()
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
	draw_village()
	for i in PLATFORMS.size():
		draw_ledge(i)

# ───────────────────────── 지형 그리기 ─────────────────────────
func draw_village() -> void:
	# 언덕 땅
	var g := PackedVector2Array([Vector2(-10, 600)])
	for k in 25:
		var x := -10.0 + k * 41.0
		g.append(Vector2(x, 500 + sin(k * 0.9) * 1.5))
	g.append(Vector2(980, 600))
	draw_colored_polygon(g, Color("4a6b2e"))
	draw_rect(Rect2(0, 512, 960, 90), Color("3c5726"))
	draw_rect(Rect2(0, 530, 960, 80), Color("5a4430"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for k in 40:
		draw_circle(Vector2(rng.randf_range(0, 960), rng.randf_range(536, 560)), rng.randf_range(2, 5), Color("6e5640"))
	draw_rect(Rect2(0, 498, 960, 5), Color("8fd16b"))
	for k in 120:
		var x := rng.randf_range(0, 960)
		var h := rng.randf_range(3, 9)
		draw_line(Vector2(x, 501), Vector2(x + rng.randf_range(-2, 2), 501 - h), Color("8fd16b").lerp(Color("5f9a40"), rng.randf()), 1.5)
	# 흙길
	draw_colored_polygon(PackedVector2Array([Vector2(160, 501), Vector2(300, 501), Vector2(420, 512), Vector2(120, 512)]), Color("b08a5a"))
	# 우물
	draw_rect(Rect2(318, 478, 36, 22), Color("8a8a96"))
	for k in 3: draw_line(Vector2(318, 484 + k * 6), Vector2(354, 484 + k * 6), Color("6a6a74"), 1)
	draw_rect(Rect2(320, 446, 4, 32), Color("6a4a2a"))
	draw_rect(Rect2(348, 446, 4, 32), Color("6a4a2a"))
	draw_colored_polygon(PackedVector2Array([Vector2(312, 450), Vector2(336, 434), Vector2(360, 450)]), Color("a04a3a"))
	# 울타리
	for k in 9:
		var x := 640.0 + k * 22.0
		draw_rect(Rect2(x, 480, 5, 21), Color("a07a4e"))
		draw_colored_polygon(PackedVector2Array([Vector2(x, 480), Vector2(x + 2.5, 476), Vector2(x + 5, 480)]), Color("a07a4e"))
	draw_rect(Rect2(638, 486, 184, 3), Color("8a6a40"))
	draw_rect(Rect2(638, 494, 184, 3), Color("8a6a40"))
	# 꽃
	for k in 30:
		var p := Vector2(rng.randf_range(20, 940), rng.randf_range(500, 508))
		if p.x > 70 and p.x < 230:
			continue
		var c: Color = [Color("ffd56d"), Color("ff8aa0"), Color("ffffff"), Color("b0a0ff")][k % 4]
		draw_line(p, p + Vector2(0, -6), Color("4a7a30"), 1)
		draw_circle(p + Vector2(0, -7), 2.2, c)
	draw_house(Vector2(140, 500))

func draw_house(base: Vector2) -> void:
	# 그림자
	draw_colored_polygon(PackedVector2Array([base + Vector2(-66, 0), base + Vector2(70, 0), base + Vector2(90, 6), base + Vector2(-50, 6)]), Color(0, 0, 0, 0.18))
	# 벽 (목조)
	draw_rect(Rect2(base + Vector2(-60, -72), Vector2(120, 72)), Color("d8b48a"))
	for k in 6:
		draw_line(base + Vector2(-60, -72 + k * 12), base + Vector2(60, -72 + k * 12), Color("c09a70"), 1)
	draw_rect(Rect2(base + Vector2(-62, -74), Vector2(6, 74)), Color("7a5534"))
	draw_rect(Rect2(base + Vector2(56, -74), Vector2(6, 74)), Color("7a5534"))
	draw_rect(Rect2(base + Vector2(-62, -10), Vector2(124, 10)), Color("8a8a8a"))
	for k in 8: draw_line(base + Vector2(-62 + k * 16, -10), base + Vector2(-62 + k * 16, 0), Color("6a6a6a"), 1)
	# 굴뚝
	draw_rect(Rect2(base + Vector2(28, -138), Vector2(18, 44)), Color("8a5a4a"))
	draw_rect(Rect2(base + Vector2(25, -142), Vector2(24, 6)), Color("6a4a3a"))
	# 지붕 (기와줄)
	var roof := PackedVector2Array([base + Vector2(-80, -68), base + Vector2(0, -128), base + Vector2(80, -68)])
	draw_colored_polygon(roof, Color("b4523e"))
	for k in 5:
		var t := (k + 1) / 6.0
		var l := base + Vector2(-80, -68).lerp(Vector2(0, -128), 1.0 - t)
		var r := base + Vector2(80, -68).lerp(Vector2(0, -128), 1.0 - t)
		draw_line(l, r, Color("8e3a2c"), 2)
	draw_polyline(PackedVector2Array([base + Vector2(-84, -66), base + Vector2(0, -131), base + Vector2(84, -66)]), Color("6e2a20"), 4)
	# 문
	draw_rect(Rect2(base + Vector2(-16, -46), Vector2(32, 46)), Color("6a4226"))
	draw_circle(base + Vector2(0, -46), 16, Color("6a4226"))
	draw_line(base + Vector2(0, -60), base + Vector2(0, 0), Color("4e2e18"), 1.5)
	draw_circle(base + Vector2(9, -22), 2, Color("ffd56d"))
	# 창 (따뜻한 불빛)
	draw_circle(base + Vector2(38, -42), 26, Color(1, 0.85, 0.5, 0.12))
	draw_rect(Rect2(base + Vector2(26, -56), Vector2(24, 22)), Color("ffe3a0"))
	draw_line(base + Vector2(38, -56), base + Vector2(38, -34), Color("7a5534"), 2)
	draw_line(base + Vector2(26, -45), base + Vector2(50, -45), Color("7a5534"), 2)
	draw_rect(Rect2(base + Vector2(24, -58), Vector2(28, 26)), Color("7a5534"), false, 2)
	draw_rect(Rect2(base + Vector2(23, -32), Vector2(30, 6)), Color("4a7a30"))
	for k in 4: draw_circle(base + Vector2(26 + k * 8, -33), 3, [Color("ff8aa0"), Color("ffd56d")][k % 2])
	# 왼쪽 창 (둥근)
	draw_circle(base + Vector2(-38, -44), 10, Color("7a5534"))
	draw_circle(base + Vector2(-38, -44), 8, Color("ffe3a0"))
	# 지붕창 표지판
	draw_rect(Rect2(base + Vector2(-14, -98), Vector2(28, 16)), Color("e8d2a8"))
	draw_circle(base + Vector2(0, -90), 4, Color("e0483a"))

func draw_ledge_shadow(r: Rect2) -> void:
	draw_rect(Rect2(r.position + Vector2(3, 5), r.size), Color(0, 0, 0, 0.13))

func draw_ledge(i: int) -> void:
	var r: Rect2 = PLATFORMS[i]
	if i == 0:
		return
	var z := zone_of(r.position.y)
	var info: Dictionary = Story.ZONES[z]
	var shortcut_landing := (i - 1) % 16 == 5
	var rng := RandomNumberGenerator.new()
	rng.seed = i * 7919
	var x0 := r.position.x
	var x1 := r.end.x
	var y0 := r.position.y
	var y1 := r.end.y
	var w := r.size.x
	match info.deco:
		"forest":
			# 흙덩이 섬 + 나무 판자 + 풀
			var pts := PackedVector2Array([Vector2(x0 - 2, y0 + 6)])
			var n := maxi(3, int(w / 8))
			for k in n + 1:
				var t := float(k) / n
				pts.append(Vector2(x0 - 2 + (w + 4) * t, y1 + (sin(t * PI) * (10 + w * 0.12)) * rng.randf_range(0.7, 1.1)))
			pts.append(Vector2(x1 + 2, y0 + 6))
			draw_colored_polygon(pts, Color("5a3d24"))
			draw_rect(Rect2(x0 - 2, y0 + 6, w + 4, 6), Color("6e4a2c"))
			for k in maxi(1, int(w / 14)):
				var rx := x0 + rng.randf_range(4, w - 4)
				draw_line(Vector2(rx, y1), Vector2(rx + rng.randf_range(-4, 4), y1 + rng.randf_range(10, 22)), Color("4a3020"), 1.5)
			for k in maxi(1, int(w / 12)):
				draw_circle(Vector2(x0 + rng.randf_range(3, w - 3), y0 + rng.randf_range(9, 14)), rng.randf_range(1.2, 2.2), Color("7a5a3a"))
			draw_rect(Rect2(x0 - 3, y0, w + 6, 7), Color("5f9a40"))
			draw_rect(Rect2(x0 - 3, y0, w + 6, 2.5), Color("9be070"))
			for k in int(w / 4):
				var gx := x0 - 2 + k * 4 + rng.randf_range(0, 2)
				draw_line(Vector2(gx, y0 + 1), Vector2(gx + rng.randf_range(-1.5, 1.5), y0 - rng.randf_range(2, 6)), Color("8fd16b"), 1.2)
			if w > 40 and rng.randf() < 0.6:
				var fx_ := x0 + rng.randf_range(6, w - 6)
				draw_circle(Vector2(fx_, y0 - 5), 2, Color("ffd56d") if rng.randf() < 0.5 else Color("ff9ab0"))
			# 덩굴
			if rng.randf() < 0.5:
				var vx := x0 + rng.randf_range(2, w - 2)
				var vl := rng.randf_range(14, 30)
				draw_line(Vector2(vx, y0 + 6), Vector2(vx, y0 + 6 + vl), Color("4f8a38"), 1.5)
				for k in int(vl / 6): draw_circle(Vector2(vx + (2 if k % 2 == 0 else -2), y0 + 10 + k * 6), 2, Color("6fb048"))
		"ruins":
			draw_ledge_shadow(r)
			var stone := Color("8a7a6c")
			draw_rect(Rect2(x0, y0, w, r.size.y + 4), Color("5e5048"))
			draw_rect(Rect2(x0, y0, w, r.size.y), stone)
			# 벽돌 줄눈
			var bw := 14.0
			var row_y := y0 + r.size.y * 0.5
			draw_line(Vector2(x0, row_y), Vector2(x1, row_y), Color("5e5048"), 1)
			var bx := x0 + bw
			while bx < x1 - 2:
				draw_line(Vector2(bx, y0 + 4), Vector2(bx, row_y), Color("5e5048"), 1)
				draw_line(Vector2(bx - bw * 0.5, row_y), Vector2(bx - bw * 0.5, y1), Color("5e5048"), 1)
				bx += bw
			draw_rect(Rect2(x0, y0, w, 4), Color("c9b79c"))
			draw_rect(Rect2(x0, y0, w, 1.5), Color("e6d8c0"))
			# 금
			if w > 30:
				var cx := x0 + rng.randf_range(6, w - 6)
				draw_polyline(PackedVector2Array([Vector2(cx, y0 + 4), Vector2(cx + 3, y0 + 9), Vector2(cx - 1, y0 + 13), Vector2(cx + 2, y1)]), Color("4a3e38"), 1)
			# 담쟁이
			if rng.randf() < 0.7:
				var vx := x0 + rng.randf_range(0, w)
				for k in rng.randi_range(3, 7):
					var p := Vector2(vx + sin(k * 1.7) * 3, y0 + 2 + k * 4.5)
					draw_circle(p, 2.4, Color("5a8a48") if k % 2 == 0 else Color("6fa055"))
		"clouds":
			if shortcut_landing:
				draw_ledge_shadow(r)
				draw_rect(r, Color("937144"))
				draw_rect(Rect2(r.position, Vector2(w, 5)), Color("ffd56d"))
			else:
				var n := maxi(2, int(w / 12))
				var puffs: Array = []
				for k in n + 1:
					var t := float(k) / n
					puffs.append([Vector2(x0 + w * t, y0 + 8 + rng.randf_range(-2, 2)), (9.0 + sin(t * PI) * 5.0) * rng.randf_range(0.85, 1.1)])
				for q in puffs: draw_circle(q[0] + Vector2(2, 6), q[1] + 1.5, Color(0.35, 0.48, 0.75, 0.55))
				for q in puffs: draw_circle(q[0] + Vector2(0, 2), q[1] + 1.2, Color("8fa8d0"))
				for q in puffs: draw_circle(q[0] + Vector2(0, 2), q[1], Color("c8dcf5"))
				for q in puffs: draw_circle(q[0] + Vector2(-1, -1), q[1] * 0.85, Color("f4f9ff"))
				for q in puffs: draw_circle(q[0] + Vector2(-q[1] * 0.25, -q[1] * 0.35), q[1] * 0.4, Color.WHITE)
		"ice":
			draw_ledge_shadow(r)
			draw_rect(Rect2(x0, y0, w, r.size.y), Color("5e9cc8"))
			draw_polygon(PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)]),
				PackedColorArray([Color("bfe6fb"), Color("8cc8ec"), Color("4f8ab8"), Color("6aa8d6")]))
			draw_line(Vector2(x0 + 4, y0 + 6), Vector2(x0 + minf(16, w * 0.4), y0 + 6), Color(1, 1, 1, 0.75), 2)
			draw_line(Vector2(x0 + 6, y0 + 10), Vector2(x0 + 10, y0 + 10), Color(1, 1, 1, 0.5), 1.5)
			draw_rect(Rect2(x0 - 1, y0 - 3, w + 2, 5), Color("f4fcff"))
			for k in int(w / 10):
				draw_circle(Vector2(x0 + 4 + k * 10 + rng.randf_range(-2, 2), y0 - 2), rng.randf_range(2.5, 4), Color("f4fcff"))
			for k in int(w / 7):
				var ix := x0 + 3 + k * 7 + rng.randf_range(-1, 1)
				var il := rng.randf_range(5, 16)
				draw_colored_polygon(PackedVector2Array([Vector2(ix - 2.5, y1 - 1), Vector2(ix, y1 + il), Vector2(ix + 2.5, y1 - 1)]), Color(0.85, 0.95, 1, 0.9))
				draw_line(Vector2(ix - 1, y1), Vector2(ix - 0.3, y1 + il * 0.6), Color(1, 1, 1, 0.8), 1)
		"garden":
			# 수정 받침 + 금빛 테두리 + 빛나는 이끼
			draw_rect(Rect2(x0 - 4, y0 - 4, w + 8, r.size.y + 8), Color(1, 0.84, 0.43, 0.10))
			var pts := PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y0 + 10)])
			var n := maxi(2, int(w / 10))
			for k in range(n, -1, -1):
				var t := float(k) / n
				pts.append(Vector2(x0 + w * t, y0 + 10 + (6.0 + sin(t * PI) * (8.0 + w * 0.15)) * (0.6 + 0.4 * absf(sin(k * 2.3)))))
			pts.append(Vector2(x0, y0 + 10))
			draw_colored_polygon(pts, Color("3a2a6a"))
			for k in n:
				var t := (k + 0.5) / n
				var c := Vector2(x0 + w * t, y0 + 12)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-3, 0), c + Vector2(0, 6 + (k % 3) * 4), c + Vector2(3, 0)]), Color(0.6, 0.45, 1.0, 0.8))
			draw_rect(Rect2(x0, y0, w, 10), Color("6a4a9a"))
			draw_rect(Rect2(x0, y0, w, 3), Color("ffd56d"))
			draw_rect(Rect2(x0, y0 + 3, w, 1), Color("b08a30"))
			for k in int(w / 9):
				draw_circle(Vector2(x0 + 4 + k * 9, y0 + 6.5), 1.3, Color(0.75, 1.0, 0.95, 0.85))
	if shortcut_landing:
		var marker := r.get_center() + Vector2(0, -23)
		var edge := Color("ffd56d")
		draw_circle(marker, 9, Color(1, 0.84, 0.43, 0.18))
		draw_colored_polygon(PackedVector2Array([marker + Vector2(0, -5), marker + Vector2(5, 0), marker + Vector2(0, 5), marker + Vector2(-5, 0)]), edge)
