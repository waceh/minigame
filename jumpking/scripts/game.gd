extends Node2D
# 하늘 발판: 꾹 눌러 모았다가 떼서 뛰는 여우 콩이의 탑 오르기
# 코스·점프 물리는 테스트로 고정되어 있다. 그래픽은 art/ 의 도트 그림(1도트 = 2px)을 쓴다.

const Player = preload("res://scripts/player.gd")
const JumpMath = preload("res://scripts/jump_math.gd")
const Story = preload("res://scripts/story.gd")
const SFX = preload("res://scripts/sfx.gd")
const UI = preload("res://scripts/ui.gd")
const WorldFx = preload("res://scripts/world_fx.gd")
const SkyLayer = preload("res://scripts/sky.gd")
const Backdrop = preload("res://scripts/backdrop.gd")
const GameFont = preload("res://fonts/NotoSansKR.ttf")
const TILES = preload("res://art/tiles.png")
const DECO = preload("res://art/deco.png")
const VILLAGE = preload("res://art/village.png")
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
var backdrop: CanvasLayer
var title_cam: Camera2D
var overlay: CanvasLayer
var title_t := 0.0
var best_height := 0
var won := false
var shake_strength := 0.0
var shake_time := 0.0
var web_command_callback: JavaScriptObject
var web_state_timer := 0.0
var embedded_shell := false

# 상태: title, play, ending
var skip_title := false
var state := "title"
var mode := "journey"   # journey = 캐주얼(가이드·깃발 복귀), classic = 도전
var data := {}
var run := {}
var banner := ""
var banner_t := 0.0
var launch_y := 0.0
var was_charging := false
var save_timer := 0.0
var cam_y := 270.0
var peek := 0.0
var milestone := 0
var max_air_y := 0.0
var record_line_y := 999.0  # 이번 판을 시작할 때의 최고 기록 (기록선은 이 높이에 그린다)

const MODE_NAMES := {"journey": "캐주얼", "classic": "도전"}
const FALL_LINES := ["으앗!", "꼬리부터 떨어졌어…", "괜찮아, 다시!", "바람이 미웠어", "한 번 더!", "아야야…", "앗, 미끄러졌다!"]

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
					# 표지·결과 화면에서는 버튼 입력을 메뉴 조작으로 쓴다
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
	player = Player.new()
	player.process_mode = Node.PROCESS_MODE_PAUSABLE
	player.position = Vector2(460, 484)
	add_child(player)
	fx = WorldFx.new()
	fx.game = self
	add_child(fx)
	player.connect("launched", _on_player_launched)
	player.connect("landed", _on_player_landed)
	camera = Camera2D.new()
	camera.position = Vector2(480, 270)
	add_child(camera)
	camera.make_current()
	title_cam = Camera2D.new()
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
		snap_camera()
	else:
		go_title()

# ───────────────────────── 저장 ─────────────────────────
func load_save() -> void:
	data = {"music": true, "sound": true, "runs": {}, "records": {"journey": {}, "classic": {}}, "clears": 0, "best_y": {}}
	if FileAccess.file_exists(SAVE_PATH):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
		if parsed is Dictionary:
			for k in parsed: data[k] = parsed[k]
	if not data.get("best_y") is Dictionary:
		data.best_y = {}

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
	run = {"time": 0.0, "jumps": 0, "falls": 0, "stars": [], "zones": [0], "camp": 0, "drop": 0.0, "max_fall": 0.0}

func best_record_y() -> float:
	return float(data.best_y.get(mode, 999.0))

func height_m(y: float) -> int:
	return maxi(0, roundi((485.0 - y) / 10.0))

# ───────────────────────── 흐름 ─────────────────────────
func go_title() -> void:
	if state == "play":
		write_save()
	state = "title"
	ui.title_index = 0
	ui.title_page = "main"
	clear_controls()
	player.set_physics_process(false)
	player.cheer = false
	player.stun = 0.0
	player.position = Vector2(460, 484)
	player.velocity = Vector2.ZERO
	sfx.music("title")
	title_t = 0.0
	overlay.fade = 1.0
	title_cam.position = Vector2(480, 270)
	title_cam.make_current()
	post_state()

func start_run(m: String, resume: bool) -> void:
	mode = m
	won = false
	best_height = 0
	milestone = 0
	clear_controls()
	player.velocity = Vector2.ZERO
	player.cheer = false
	player.stun = 0.0
	player.show_guide = m == "journey"
	if resume and has_saved_run(m):
		var saved: Dictionary = data.runs[m]
		run = saved.run
		player.position = Vector2(float(saved.x), float(saved.y) - 2.0)
		player.facing = float(saved.get("facing", 1.0))
		best_height = height_m(player.position.y)
		milestone = best_height / 100
	else:
		reset_run_stats()
		player.position = Vector2(460, 484)
		player.facing = 1.0
		data.runs.erase(m)
	begin_play()

func begin_play() -> void:
	state = "play"
	record_line_y = best_record_y()
	overlay.fade = 1.0
	camera.make_current()
	snap_camera()
	launch_y = player.position.y
	max_air_y = player.position.y
	player.set_physics_process(true)
	var z := zone_of(player.position.y)
	sfx.music("zone%d" % z)
	show_banner(Story.ZONES[z].name)
	post_state()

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
	player.stun = 0.0
	launch_y = player.position.y
	sfx.play("warp")
	fx.sparkle(player.position, Color("ff7a5a"), 18)
	overlay.fade = 0.7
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

# ───────────────────────── 카메라 ─────────────────────────
# 콩이를 화면 아래쪽 2/3 지점에 두고 부드럽게 따라간다. 위로 갈 곳이 늘 보이도록.
func view_h() -> float:
	return get_viewport_rect().size.y / camera.zoom.y

func camera_target() -> Vector2:
	var vh := view_h()
	var cy := player.position.y - vh * 0.16 - peek
	return Vector2(480, minf(cy, 540.0 - vh * 0.5))

func snap_camera() -> void:
	peek = 0.0
	cam_y = camera_target().y
	camera.position = Vector2(480, cam_y)

func update_camera_layout() -> void:
	# 코스 폭 960을 늘 다 보여 준다. 세로 화면은 위쪽이 더 보인다.
	camera.zoom = Vector2.ONE * maxf(1.0, get_viewport_rect().size.x / 960.0)
	if title_cam:
		title_cam.zoom = camera.zoom
	if ui:
		var vs := get_viewport_rect().size
		var k := clampf(minf(vs.x / 960.0, vs.y / 540.0), 1.0, 2.0)
		if vs.y > vs.x:
			k = clampf(vs.x / 480.0, 1.0, 2.0)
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
		title_t += delta
		title_cam.position = Vector2(480, 540.0 - view_h() * 0.5)
	var cam := get_viewport().get_camera_2d()
	if cam:
		var cy := cam.get_screen_center_position().y
		var h := maxf(0.0, (450.0 - cy) / TIER_HEIGHT)
		var zi := floorf(h)
		var alt := clampf(zi + smoothstep(0.8, 1.0, h - zi), 0.0, 4.0)
		sky.set_view(alt, cy, 2.0 * cam.zoom.x * get_viewport().get_final_transform().get_scale().x)
		backdrop.update_view(Vector2(480, cy), alt, view_h())
	if get_tree().paused:
		return
	banner_t = maxf(0.0, banner_t - delta)
	shake_time += delta
	shake_strength = move_toward(shake_strength, 0.0, delta * 18.0)
	if state != "title":
		# 엿보기: 충전 중에는 살짝, ↑/W를 누르고 있으면 크게
		var want := 0.0
		player.peeking = false
		if state == "play" and player.is_on_floor():
			if player.charging:
				want = 60.0 * player.charge_time / JumpMath.MAX_CHARGE
			elif Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W):
				want = view_h() * 0.38
				player.peeking = true
		peek = lerpf(peek, want, 1.0 - exp(-delta * 5.0))
		var target := camera_target().y
		var rate := 6.0 if target < cam_y else 9.0
		cam_y = lerpf(cam_y, target, 1.0 - exp(-delta * rate))
		camera.position = Vector2(480, roundf(cam_y))
		var sh := shake_strength
		camera.offset = Vector2(roundf(sin(shake_time * 53.0) * sh / 2.0) * 2.0, roundf(cos(shake_time * 41.0) * sh / 2.0) * 2.0)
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
	max_air_y = player.position.y
	run.jumps = int(run.jumps) + 1
	sfx.stop_charge()
	sfx.play("bigjump" if player.velocity.y < -600 else "jump", randf_range(0.95, 1.05))

func _on_player_landed(strength: float) -> void:
	shake_strength = 2.0 + strength * 4.0
	var drop := player.position.y - launch_y
	launch_y = player.position.y
	if drop > 260.0 and int(run.jumps) > 0:
		run.falls = int(run.falls) + 1
		run.drop = float(run.drop) + drop
		run.max_fall = maxf(float(run.get("max_fall", 0.0)), drop)
		fx.popup("%s  -%dm" % [FALL_LINES[randi() % FALL_LINES.size()], roundi(drop / 10.0)], player.position + Vector2(0, -40), Color("ffb0b0"), true)
		player.stun = 0.85
		sfx.play("thud")
		shake_strength = 10.0
	else:
		sfx.play("land", randf_range(0.9, 1.1))
	write_save()

func make_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	ui = UI.new()
	ui.game = self
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_PASS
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
	var image := Image.create(54, 54, false, Image.FORMAT_RGBA8)
	var triangle := PackedVector2Array()
	match direction:
		"left":
			triangle = PackedVector2Array([Vector2(14, 27), Vector2(35, 12), Vector2(35, 42)])
		"right":
			triangle = PackedVector2Array([Vector2(40, 27), Vector2(19, 12), Vector2(19, 42)])
		_:
			triangle = PackedVector2Array([Vector2(27, 10), Vector2(12, 37), Vector2(42, 37)])
	for y in 54:
		for x in 54:
			var point := Vector2(x, y)
			if point.distance_to(Vector2(27, 27)) <= 25.0:
				image.set_pixel(x, y, Color(0.16, 0.09, 0.14, 0.7))
			if Geometry2D.is_point_in_polygon(point, triangle):
				image.set_pixel(x, y, Color("fff0d6"))
	image.resize(132, 132, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(image)

func _physics_process(_delta: float) -> void:
	if get_tree().paused:
		return
	var h := height_m(player.position.y)
	best_height = maxi(best_height, h)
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
			fx.popup("별 조각 %d/%d" % [run.stars.size(), STARS.size()], STARS[i] + Vector2(0, -16), Color("ffe04a"))
	if player.is_on_floor():
		# 기록선과 100m마다 축하
		var by: float = best_record_y()
		if player.position.y < by - 1.0 and not skip_title:
			if by < 400.0 and player.position.y < by - 20.0 and not run.get("beat", false):
				run.beat = true
				fx.popup("최고 기록 돌파!", player.position + Vector2(0, -50), Color("7ee06a"), true)
				sfx.play("zone")
			data.best_y[mode] = player.position.y
		if h / 100 > milestone:
			milestone = h / 100
			fx.popup("%dm!" % (milestone * 100), player.position + Vector2(0, -46), Color.WHITE, true)
			fx.sparkle(player.position + Vector2(0, -10), Color("5ab4ff"), 12)
			sfx.play("star", 0.8)
		var z := zone_of(player.position.y)
		if z > int(run.camp) and player.position.y <= PLATFORMS[camp_ledge(z)].position.y:
			run.camp = z
			fx.popup("깃발 도착!" if mode == "journey" else "구간 통과!", PLATFORMS[camp_ledge(z)].get_center() + Vector2(0, -40), Color("ff9a7a"), true)
			sfx.play("flag")
		if not (z in run.zones):
			run.zones.append(z)
			sfx.play("zone")
			sfx.music("zone%d" % z)
			show_banner(Story.ZONES[z].name)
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
	state = "ending"
	ui.ending_t = 0.0
	clear_controls()
	player.cheer = true
	player.set_physics_process(false)
	fx.ring_bell()
	fx.confetti(PLATFORMS[-1].get_center() + Vector2(0, -60), 90)
	sfx.play("bell")
	sfx.music("ending")
	post_state()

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

# ───────────────────────── 지형 (도트 타일) ─────────────────────────
func _draw() -> void:
	# 땅 아래
	draw_rect(Rect2(-40, 540, 1040, 400), Color("5c3420"))
	draw_texture_rect(VILLAGE, Rect2(0, 400, 960, 140), false)
	for i in range(1, PLATFORMS.size()):
		draw_ledge(i)

func draw_ledge(i: int) -> void:
	var r: Rect2 = PLATFORMS[i]
	var z := zone_of(r.position.y)
	var row := 5 if (i - 1) % 16 == 5 else z
	var x0 := roundf(r.position.x / 2.0) * 2.0
	var w := maxf(16.0, roundf(r.size.x / 2.0) * 2.0)
	var y := roundf(r.position.y / 2.0) * 2.0 - 4.0
	var sy := row * 18
	# 아래 그림자
	draw_rect(Rect2(x0 + 4, y + 26, w - 4, 6), Color(0.1, 0.05, 0.15, 0.12))
	draw_texture_rect_region(TILES, Rect2(x0, y, 8, 36), Rect2(0, sy, 4, 18))
	var x := x0 + 8.0
	var end := x0 + w - 8.0
	while x < end:
		var cw := minf(16.0, end - x)
		draw_texture_rect_region(TILES, Rect2(x, y, cw, 36), Rect2(4, sy, cw / 2.0, 18))
		x += cw
	draw_texture_rect_region(TILES, Rect2(end, y, 8, 36), Rect2(12, sy, 4, 18))
	# 넓은 발판에는 구역 소품
	var rng := RandomNumberGenerator.new()
	rng.seed = i * 7919
	if w >= 44.0 and rng.randf() < 0.75 and i != camp_ledge(z):
		var v := rng.randi() % 4
		var dx := x0 + (8.0 if rng.randf() < 0.5 else w - 40.0)
		draw_texture_rect_region(DECO, Rect2(dx, y + 4 - 32, 32, 32), Rect2(v * 16, z * 16, 16, 16))
