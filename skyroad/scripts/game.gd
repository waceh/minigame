extends Node3D

const Track = preload("res://scripts/track.gd")
const FONT = preload("res://font.ttf")
const SpeedLinesScript = preload("res://scripts/speed_lines.gd")
const JoystickScript = preload("res://scripts/joystick.gd")
const Story = preload("res://scripts/story.gd")
const SFX = preload("res://scripts/sfx.gd")
const OverlayScript = preload("res://scripts/overlay.gd")
const Themes = preload("res://scripts/theme.gd")
const Vis = preload("res://scripts/visuals.gd")
const HudScript = preload("res://scripts/hud.gd")
const SAVE_PATH := "user://skyroad_save.json"
const SHIBA_BACK_TEXTURE = preload("res://assets/shiba_astronaut_ufo_back.png")
const SHIBA_CELEBRATE_TEXTURE = preload("res://assets/shiba_astronaut_celebrate.png")
const TILE_SIZE := 4.0
const SHIP_HEIGHT := 0.55
const JUMP_HEIGHT_MULTIPLIER := sqrt(3.0)
const FAST_SPEED := 40.0
const MAX_ACCEL_SPEED := 60.0
const LANE_X := [-8.0, -4.0, 0.0, 4.0, 8.0]

var track = Track.new()
var level := 0
var mode := "title"
var player_x := 0.0
var player_z := -5.0
var player_y := SHIP_HEIGHT
var vertical_speed := 0.0
var speed := 16.0
var boost_time := 0.0
var fuel := 100.0
var oxygen := 100.0
var elapsed := 0.0
var last_pad := ""
var message := ""
var celebration_time := 0.0
var touch_steer := 0.0
var touch_fast := false
var touch_brake := false
var touch_jump := false
var stars: Array[MeshInstance3D] = []
var sfx: Node
var overlay: Control
var save := {}
var parcels: Array[Vector3] = []
var parcels_got: Array[int] = []
var parcel_nodes: Array[Node3D] = []
var skip_story := false
var story_mode := true
var last_result := {}
var was_grounded := true
var attract_z := 0.0

var course_root: Node3D
var sky_mat: ShaderMaterial
var env: Environment
var road_mat: ShaderMaterial
var lamps: Array = []      # [z, MeshInstance3D]
var lamp_next := 0
var lamp_on_mat: Material
var hazards: Array[Node3D] = []
var checkpoints: Array = []  # [row, lane]
var checkpoint_i := -1
var hover_glow: MeshInstance3D
var ship_shadow: MeshInstance3D
var thruster: CPUParticles3D
var shake := 0.0
var countdown := 0.0
var combo := 0
var combo_t := 0.0
var popups: Array = []     # [text, t, color]
var warn_t := 0.0
var crash_t := 0.0
var fx_root: Node3D
var near_misses := 0
var last_row := -1
var hud_draw: Control
var touch_ui := false
var ship: Node3D
var character_sprite: Sprite3D
var camera: Camera3D
var hud: CanvasLayer
var status_label: Label
var help_label: Label
var title_label: Label
var fuel_bar: ProgressBar
var oxygen_bar: ProgressBar
var speed_lines
var joystick
var action_buttons: Dictionary = {}
var action_touches: Dictionary = {}
var mouse_actions: Dictionary = {}

func _ready() -> void:
	Input.emulate_mouse_from_touch = false
	_configure_mobile_view()
	get_window().size_changed.connect(_configure_mobile_view)
	sfx = SFX.new()
	add_child(sfx)
	_load_save()
	sfx.muted = not save.sound
	sfx.music_on = save.music
	_create_world()
	_create_ship()
	_create_hud()
	_build_course()
	_update_display()
	sfx.music("title")

func _configure_mobile_view() -> void:
	if DisplayServer.is_touchscreen_available():
		var portrait := get_window().size.x < get_window().size.y
		get_window().content_scale_size = Vector2i(720, 1280) if portrait else Vector2i(1280, 720)

func _create_world() -> void:
	course_root = Node3D.new()
	add_child(course_root)
	fx_root = Node3D.new()
	add_child(fx_root)
	camera = Camera3D.new()
	camera.fov = 72.0
	camera.far = 900.0
	camera.current = true
	add_child(camera)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_energy = 1.1
	add_child(sun)
	var we := WorldEnvironment.new()
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_mat = Vis.shader_mat(Vis.SKY_SHADER)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("6a78b8")
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_strength = 1.0
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 0.9
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.fog_enabled = true
	env.fog_density = 0.0045
	env.fog_sky_affect = 0.0
	we.environment = env
	add_child(we)
	lamp_on_mat = Vis.emissive(Color("ffe08a"), 4.0)

func _apply_theme() -> void:
	var th: Dictionary = Themes.get_theme(level)
	sky_mat.set_shader_parameter("neb_a", th.neb_a)
	sky_mat.set_shader_parameter("neb_b", th.neb_b)
	sky_mat.set_shader_parameter("space", th.space)
	sky_mat.set_shader_parameter("planet_col", th.planet)
	sky_mat.set_shader_parameter("planet_dir", th.planet_pos)
	sky_mat.set_shader_parameter("planet_size", th.planet_size)
	sky_mat.set_shader_parameter("ring", 1.0 if th.ring else 0.0)
	env.fog_light_color = th.fog
	env.ambient_light_color = Color(th.neb_a).lerp(Color("8090c0"), 0.5)

func _material(color: Color, glow := false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.2
	mat.roughness = 0.36
	if glow:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 1.5
	return mat

func _box(parent: Node3D, size: Vector3, position: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	node.mesh = mesh
	node.material_override = _material(color, glow)
	node.position = position
	parent.add_child(node)
	return node

func _road_batch(transforms: Array[Transform3D], color: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(3.85, 0.42, 3.85)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = transforms.size()
	for index in range(transforms.size()):
		batch.set_instance_transform(index, transforms[index])
	var node := MultiMeshInstance3D.new()
	node.multimesh = batch
	node.material_override = road_mat
	course_root.add_child(node)

func _create_ship() -> void:
	ship = Node3D.new()
	add_child(ship)
	character_sprite = Sprite3D.new()
	character_sprite.texture = SHIBA_BACK_TEXTURE
	character_sprite.pixel_size = 0.003
	character_sprite.position.y = 1.65
	character_sprite.shaded = false
	character_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	ship.add_child(character_sprite)
	ship.position = Vector3(player_x, player_y, player_z)
	# 엔진 불꽃
	thruster = CPUParticles3D.new()
	thruster.amount = 48
	thruster.lifetime = 0.45
	thruster.direction = Vector3(0, 0, 1)
	thruster.spread = 12.0
	thruster.initial_velocity_min = 4.0
	thruster.initial_velocity_max = 7.0
	thruster.gravity = Vector3.ZERO
	thruster.scale_amount_min = 0.6
	thruster.scale_amount_max = 1.2
	thruster.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	thruster.emission_sphere_radius = 0.25
	var q := QuadMesh.new()
	q.size = Vector2(0.55, 0.55)
	q.material = Vis.shader_mat(Vis.GLOW_BB_SHADER, {"col": Color("7fdcff"), "strength": 1.6})
	thruster.mesh = q
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 1))
	ramp.set_color(1, Color(0.4, 0.3, 1.0, 0))
	thruster.color_ramp = ramp
	thruster.local_coords = false
	thruster.position = Vector3(0, 0.85, 0.9)
	ship.add_child(thruster)
	# 바닥의 호버 빛과 그림자
	hover_glow = MeshInstance3D.new()
	var gq := QuadMesh.new()
	gq.size = Vector2(4.2, 4.2)
	hover_glow.mesh = gq
	hover_glow.rotation_degrees.x = -90
	hover_glow.material_override = Vis.shader_mat(Vis.GLOW_SHADER, {"col": Color("5fd0ff"), "strength": 0.9})
	add_child(hover_glow)
	ship_shadow = MeshInstance3D.new()
	var sq := QuadMesh.new()
	sq.size = Vector2(2.6, 2.0)
	ship_shadow.mesh = sq
	ship_shadow.rotation_degrees.x = -90
	ship_shadow.material_override = Vis.shader_mat(Vis.SHADOW_SHADER)
	add_child(ship_shadow)

func _build_course() -> void:
	for child in course_root.get_children():
		child.queue_free()
	_apply_theme()
	var th: Dictionary = Themes.get_theme(level)
	hazards.clear()
	lamps.clear()
	lamp_next = 0
	road_mat = Vis.shader_mat(Vis.ROAD_SHADER, {"base": th.road, "base2": th.road2, "edge": th.edge})
	var roads: Array[Transform3D] = []
	var pad_mats := {
		Track.Tile.FUEL: Vis.shader_mat(Vis.PAD_SHADER, {"col": Color("37bfff"), "kind": 0.0, "speed": 1.2}),
		Track.Tile.OXYGEN: Vis.shader_mat(Vis.PAD_SHADER, {"col": Color("54ecae"), "kind": 1.0}),
		Track.Tile.BOOST: Vis.shader_mat(Vis.PAD_SHADER, {"col": Color("ffcf5a"), "kind": 2.0, "speed": 3.0}),
		Track.Tile.HAZARD: Vis.shader_mat(Vis.PAD_SHADER, {"col": Color("ff3a5a"), "kind": 3.0}),
	}
	var pad_mesh := PlaneMesh.new()
	pad_mesh.size = Vector2(3.6, 3.6)
	for row in range(track.length(level)):
		for lane in range(5):
			var kind: int = track.tile_at(level, row, lane)
			if kind == Track.Tile.GAP:
				continue
			var x: float = LANE_X[lane]
			var z := -(float(row) + 0.5) * TILE_SIZE
			roads.append(Transform3D(Basis.IDENTITY, Vector3(x, -0.24, z)))
			if kind == Track.Tile.ROAD:
				continue
			var pad := MeshInstance3D.new()
			pad.mesh = pad_mesh
			pad.material_override = pad_mats[kind]
			pad.position = Vector3(x, 0.0, z)
			course_root.add_child(pad)
			if kind == Track.Tile.HAZARD:
				_make_hazard(Vector3(x, 0.85, z))
	_road_batch(roads, Color.WHITE)
	_build_parcels()
	_build_decor(th)
	_build_lamps()
	_build_checkpoints(th)
	_build_finish(th)
	# 하이퍼 점프 구간: 궤적을 따라 빛 고리
	var g: float = Track.GRAVITY[level]
	var vy: float = 22.0 * JUMP_HEIGHT_MULTIPLIER
	for k in range(1, 10):
		var tt: float = k / 10.0 * 2.0 * vy / g
		var rz: float = -(float(Track.LAUNCH_ROWS[level]) + 0.5) * TILE_SIZE - 66.0 * tt
		var ry: float = SHIP_HEIGHT + vy * tt - 0.5 * g * tt * tt + 1.6
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 2.6
		tm.outer_radius = 2.85
		tm.rings = 32
		tm.ring_segments = 6
		ring.mesh = tm
		ring.rotation_degrees.x = 90
		ring.position = Vector3(0, ry, rz)
		ring.material_override = Vis.emissive(Color(th.accent), 2.5)
		course_root.add_child(ring)

func _make_hazard(pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	course_root.add_child(root)
	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 16
	sm.rings = 8
	core.mesh = sm
	core.material_override = Vis.solid(Color("2a1018"), 0.8, 0.3)
	root.add_child(core)
	var glow_core := MeshInstance3D.new()
	var gs := SphereMesh.new()
	gs.radius = 0.3
	gs.height = 0.6
	glow_core.mesh = gs
	glow_core.material_override = Vis.emissive(Color("ff2a4a"), 5.0)
	glow_core.position = Vector3(0, 0, 0)
	root.add_child(glow_core)
	var spike_mesh := CylinderMesh.new()
	spike_mesh.top_radius = 0.0
	spike_mesh.bottom_radius = 0.18
	spike_mesh.height = 0.75
	spike_mesh.radial_segments = 6
	var spike_mat := Vis.emissive(Color("ff5a6a"), 2.0)
	for d in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK, Vector3(1, 1, 1).normalized(), Vector3(-1, 1, -1).normalized(), Vector3(1, -1, -1).normalized(), Vector3(-1, -1, 1).normalized()]:
		var sp := MeshInstance3D.new()
		sp.mesh = spike_mesh
		sp.material_override = spike_mat
		sp.position = d * 0.62
		sp.basis = Basis(Quaternion(Vector3.UP, d))
		root.add_child(sp)
	var halo := MeshInstance3D.new()
	var hq := QuadMesh.new()
	hq.size = Vector2(3.2, 3.2)
	halo.mesh = hq
	halo.material_override = Vis.shader_mat(Vis.GLOW_BB_SHADER, {"col": Color("ff2a4a"), "strength": 0.7})
	root.add_child(halo)
	hazards.append(root)

func _build_decor(th: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + level
	var length_z := track.length(level) * TILE_SIZE
	var deco: String = th.deco
	var mesh: Mesh
	var mat: Material
	match deco:
		"crystal", "ice":
			var pm := CylinderMesh.new()
			pm.top_radius = 0.0
			pm.bottom_radius = 1.0
			pm.height = 3.0
			pm.radial_segments = 5
			pm.rings = 1
			mesh = pm
			mat = Vis.emissive(Color(th.accent).darkened(0.35), 0.5) if deco == "crystal" else Vis.solid(Color(th.rock), 0.3, 0.15)
		_:
			var sm := SphereMesh.new()
			sm.radius = 1.0
			sm.height = 2.0
			sm.radial_segments = 7
			sm.rings = 5
			mesh = sm
			mat = Vis.solid(Color(th.rock), 0.05, 0.9)
	var count := int(length_z / 9.0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	for i in count:
		var side := -1.0 if i % 2 == 0 else 1.0
		var x := side * rng.randf_range(20.0, 72.0)
		var y := rng.randf_range(-28.0, 22.0)
		var z := -rng.randf_range(-30.0, length_z + 60.0)
		var sc := rng.randf_range(0.6, 3.6) * (1.0 + absf(x) / 60.0)
		var basis := Basis(Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)).normalized(), rng.randf_range(0, TAU))
		basis = basis.scaled(Vector3(sc * rng.randf_range(0.7, 1.3), sc * rng.randf_range(0.6, 1.2), sc * rng.randf_range(0.7, 1.3)))
		mm.set_instance_transform(i, Transform3D(basis, Vector3(x, y, z)))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	course_root.add_child(node)
	# 용암 위성: 빛나는 균열 조각 / 은하: 금빛 고리 / 유성: 빛나는 유성 꼬리
	if deco in ["lava", "meteor", "galaxy"]:
		var col: Color = th.accent
		for i in int(length_z / 40.0):
			var p := Vector3((-1.0 if i % 2 == 0 else 1.0) * rng.randf_range(20, 60), rng.randf_range(-10, 25), -rng.randf_range(0, length_z))
			var mi := MeshInstance3D.new()
			if deco == "galaxy":
				var tm := TorusMesh.new()
				tm.inner_radius = 3.0
				tm.outer_radius = 3.3
				mi.mesh = tm
				mi.rotation_degrees = Vector3(rng.randf_range(0, 90), rng.randf_range(0, 90), 0)
			else:
				var cm := CylinderMesh.new()
				cm.top_radius = 0.02
				cm.bottom_radius = 0.35
				cm.height = rng.randf_range(8, 18)
				mi.mesh = cm
				mi.rotation_degrees = Vector3(70, rng.randf_range(-30, 30), rng.randf_range(-20, 20)) if deco == "meteor" else Vector3(0, 0, 0)
				if deco == "lava":
					var sm2 := SphereMesh.new()
					sm2.radius = rng.randf_range(0.6, 1.6)
					sm2.height = sm2.radius * 2.0
					mi.mesh = sm2
			mi.material_override = Vis.emissive(col, 2.5)
			mi.position = p
			course_root.add_child(mi)
	# 멀리 보이는 거대한 성운 기둥 (깊이감)
	var pillar := CylinderMesh.new()
	pillar.top_radius = 6.0
	pillar.bottom_radius = 12.0
	pillar.height = 120.0
	for i in 6:
		var mi2 := MeshInstance3D.new()
		mi2.mesh = pillar
		mi2.material_override = Vis.solid(Color(th.rock).darkened(0.5), 0.0, 1.0)
		mi2.position = Vector3((-1.0 if i % 2 == 0 else 1.0) * rng.randf_range(110, 170), -80, -rng.randf_range(0, length_z))
		course_root.add_child(mi2)

func _build_lamps() -> void:
	# 꺼진 별길 신호등: 콩떡이 지나가면 하나씩 켜진다
	var pole := CylinderMesh.new()
	pole.top_radius = 0.07
	pole.bottom_radius = 0.12
	pole.height = 2.4
	pole.radial_segments = 6
	var pole_mat := Vis.solid(Color("3a4468"), 0.6, 0.4)
	var lamp_mesh := SphereMesh.new()
	lamp_mesh.radius = 0.3
	lamp_mesh.height = 0.6
	lamp_mesh.radial_segments = 10
	lamp_mesh.rings = 6
	var off_mat := Vis.solid(Color("2a3048"), 0.3, 0.4)
	for row in range(4, track.length(level) - 2, 6):
		var gap_zone: bool = row > Track.LAUNCH_ROWS[level] + 1 and row <= Track.SKY_GAP_ENDS[level]
		var z := -(float(row) + 0.5) * TILE_SIZE
		for side in [-1.0, 1.0]:
			var base := Vector3(side * 11.0, 0.0, z)
			if gap_zone:
				base.y = -1.0
			var p := MeshInstance3D.new()
			p.mesh = pole
			p.material_override = pole_mat
			p.position = base + Vector3(0, 1.0, 0)
			course_root.add_child(p)
			var lamp := MeshInstance3D.new()
			lamp.mesh = lamp_mesh
			lamp.material_override = off_mat
			lamp.position = base + Vector3(0, 2.35, 0)
			course_root.add_child(lamp)
			lamps.append([z, lamp])

func _build_checkpoints(th: Dictionary) -> void:
	checkpoints.clear()
	checkpoint_i = -1
	var length_rows := track.length(level)
	var start: int = Track.LANDING_ROWS[level] + 2
	var targets := [start, start + int((length_rows - start) * 0.33), start + int((length_rows - start) * 0.66)]
	for target in targets:
		var row: int = target
		var found := -1
		while row < length_rows - 10:
			var ok := true
			for r in range(row, row + 3):
				for lane in 5:
					if track.tile_at(level, r, lane) in [Track.Tile.GAP, Track.Tile.HAZARD]:
						ok = false
			if ok:
				found = row
				break
			row += 1
		if found < 0:
			continue
		checkpoints.append(found)
		var z := -(float(found) + 0.5) * TILE_SIZE
		var arch := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 11.2
		tm.outer_radius = 11.7
		tm.rings = 64
		tm.ring_segments = 8
		arch.mesh = tm
		arch.rotation_degrees.x = 90
		arch.position = Vector3(0, -1.5, z)
		arch.material_override = Vis.emissive(Color(th.edge), 2.2)
		course_root.add_child(arch)

func _build_finish(th: Dictionary) -> void:
	var finish_z := -track.length(level) * TILE_SIZE + 2.0
	for lane in range(5):
		var stripe := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(3.8, 0.05, 1.0)
		stripe.mesh = bm
		stripe.position = Vector3(LANE_X[lane], 0.01, finish_z + 1.0)
		stripe.material_override = Vis.emissive(Color.WHITE if lane % 2 == 0 else Color(th.accent), 2.0)
		course_root.add_child(stripe)
	# 우체국 정류장 아치
	for side in [-1.0, 1.0]:
		var pillar := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.6
		cm.bottom_radius = 0.9
		cm.height = 9.0
		pillar.mesh = cm
		pillar.position = Vector3(side * 11.5, 4.0, finish_z)
		pillar.material_override = Vis.solid(Color("e8e0f8"), 0.3, 0.4)
		course_root.add_child(pillar)
		var cap := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 1.0
		sm.height = 2.0
		cap.mesh = sm
		cap.position = Vector3(side * 11.5, 9.0, finish_z)
		cap.material_override = Vis.emissive(Color(th.accent), 3.0)
		course_root.add_child(cap)
	var arc := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 11.0
	tm.outer_radius = 12.0
	tm.rings = 64
	arc.mesh = tm
	arc.rotation_degrees.x = 90
	arc.position = Vector3(0, 4.0, finish_z)
	arc.material_override = Vis.emissive(Color(th.accent), 2.5)
	course_root.add_child(arc)
	var sign_box := MeshInstance3D.new()
	var bm2 := BoxMesh.new()
	bm2.size = Vector3(9.0, 1.8, 0.4)
	sign_box.mesh = bm2
	sign_box.position = Vector3(0, 13.5, finish_z)
	sign_box.material_override = Vis.solid(Color("c84a3a"), 0.2, 0.5)
	course_root.add_child(sign_box)
	var label := Label3D.new()
	label.text = "은하 우체국 정류장"
	label.font = FONT
	label.font_size = 72
	label.pixel_size = 0.012
	label.position = Vector3(0, 13.5, finish_z + 0.25)
	label.modulate = Color("fff3d0")
	label.outline_size = 0
	course_root.add_child(label)

func _build_parcels() -> void:
	parcels.clear()
	parcel_nodes.clear()
	var n := 0
	for row in range(12, track.length(level) - 10, 9):
		if row >= Track.LAUNCH_ROWS[level] - 2 and row <= Track.SKY_GAP_ENDS[level] + 2:
			continue
		var lane := (row * 7 + level * 3) % 5
		var tries := 0
		while tries < 5 and track.tile_at(level, row, lane) in [Track.Tile.GAP, Track.Tile.HAZARD]:
			lane = (lane + 1) % 5
			tries += 1
		if tries >= 5:
			continue
		var high := n % 4 == 3
		var pos := Vector3(LANE_X[lane], 3.2 if high else 1.3, -(float(row) + 0.5) * TILE_SIZE)
		parcels.append(pos)
		var node := Node3D.new()
		node.position = pos
		course_root.add_child(node)
		_box(node, Vector3(1.0, 0.8, 1.0), Vector3.ZERO, Color("c88a4a"), false)
		_box(node, Vector3(1.05, 0.12, 0.25), Vector3(0, 0.36, 0), Color("ffe281"), true)
		_box(node, Vector3(0.25, 0.12, 1.05), Vector3(0, 0.36, 0), Color("ffe281"), true)
		_parcel_halo(node, 2.6)
		parcel_nodes.append(node)
		n += 1
	# 하이퍼 점프 궤적 위에도 소포 세 개
	var g: float = Track.GRAVITY[level]
	var vy: float = 22.0 * JUMP_HEIGHT_MULTIPLIER
	for k in [0.3, 0.5, 0.7]:
		var tt: float = k * 2.0 * vy / g
		var z: float = -(float(Track.LAUNCH_ROWS[level]) + 0.5) * TILE_SIZE - 66.0 * tt
		var y: float = SHIP_HEIGHT + vy * tt - 0.5 * g * tt * tt
		var pos2 := Vector3(0.0, y + 0.6, z)
		parcels.append(pos2)
		var node2 := Node3D.new()
		node2.position = pos2
		course_root.add_child(node2)
		_box(node2, Vector3(1.4, 1.1, 1.4), Vector3.ZERO, Color("e0a050"), false)
		_box(node2, Vector3(1.45, 0.15, 0.3), Vector3(0, 0.5, 0), Color("fff7ad"), true)
		_parcel_halo(node2, 3.4)
		parcel_nodes.append(node2)

func _parcel_halo(node: Node3D, sz: float) -> void:
	var halo := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(sz, sz)
	halo.mesh = q
	halo.material_override = Vis.shader_mat(Vis.GLOW_BB_SHADER, {"col": Color("ffcf6a"), "strength": 0.8})
	node.add_child(halo)

func _label(parent: Node, text_value: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text_value
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func _create_hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	var ui := Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var theme := Theme.new()
	var fv := FontVariation.new()
	fv.base_font = FONT
	fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 650}
	theme.default_font = fv
	ui.theme = theme
	hud.add_child(ui)
	touch_ui = DisplayServer.is_touchscreen_available()
	speed_lines = SpeedLinesScript.new()
	speed_lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	speed_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(speed_lines)
	hud_draw = HudScript.new()
	hud_draw.game = self
	hud_draw.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := HBoxContainer.new()
	top.position = Vector2(24, 20)
	top.size = Vector2(1230, 46)
	ui.add_child(top)
	status_label = _label(top, "", 22, Color("e8f4ff"))
	var meter_panel := VBoxContainer.new()
	meter_panel.position = Vector2(24, 73)
	meter_panel.size = Vector2(220, 75)
	ui.add_child(meter_panel)
	_label(meter_panel, "FUEL", 14, Color("77daff"))
	fuel_bar = ProgressBar.new()
	fuel_bar.max_value = 100
	fuel_bar.show_percentage = false
	meter_panel.add_child(fuel_bar)
	_label(meter_panel, "OXYGEN", 14, Color("80f4c1"))
	oxygen_bar = ProgressBar.new()
	oxygen_bar.max_value = 100
	oxygen_bar.show_percentage = false
	meter_panel.add_child(oxygen_bar)
	for pair in [[fuel_bar, Color("37bfff")], [oxygen_bar, Color("54ecae")]]:
		var bar: ProgressBar = pair[0]
		bar.custom_minimum_size = Vector2(220, 14)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.05, 0.08, 0.2, 0.8)
		bg.set_corner_radius_all(6)
		var fill := StyleBoxFlat.new()
		fill.bg_color = pair[1]
		fill.set_corner_radius_all(6)
		bar.add_theme_stylebox_override("background", bg)
		bar.add_theme_stylebox_override("fill", fill)
	title_label = _label(ui, "", 44, Color("ffffff"))
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.anchor_left = 0.03
	title_label.anchor_right = 0.97
	title_label.anchor_top = 0.32
	title_label.anchor_bottom = 0.32
	title_label.offset_bottom = 70
	help_label = _label(ui, "", 23, Color("d5e7ff"))
	help_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help_label.anchor_left = 0.03
	help_label.anchor_right = 0.97
	help_label.anchor_top = 0.42
	help_label.anchor_bottom = 0.42
	help_label.offset_bottom = 140
	joystick = JoystickScript.new()
	joystick.anchor_top = 1.0
	joystick.anchor_bottom = 1.0
	joystick.offset_left = 20
	joystick.offset_right = 210
	joystick.offset_top = -200
	joystick.offset_bottom = -10
	joystick.changed.connect(func(value: float): touch_steer = value)
	ui.add_child(joystick)
	var buttons := HBoxContainer.new()
	buttons.anchor_left = 0.46
	buttons.anchor_right = 1.0
	buttons.anchor_top = 1.0
	buttons.anchor_bottom = 1.0
	buttons.offset_left = 0
	buttons.offset_right = -20
	buttons.offset_top = -145
	buttons.offset_bottom = -30
	buttons.add_theme_constant_override("separation", 14)
	ui.add_child(buttons)
	for spec in [["감속", "brake"], ["가속", "fast"], ["점프", "jump"]]:
		var button := Button.new()
		button.text = spec[0]
		button.custom_minimum_size = Vector2(100, 110)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 23)
		var is_jump: bool = spec[1] == "jump"
		for st in ["normal", "hover", "pressed", "focus"]:
			var sb := StyleBoxFlat.new()
			sb.set_corner_radius_all(55)
			sb.anti_aliasing = true
			var base := Color("ffcf5a") if is_jump else Color(0.08, 0.14, 0.32)
			sb.bg_color = Color(base, 0.9 if st != "pressed" else 1.0)
			if st == "pressed":
				sb.bg_color = base.lightened(0.25)
			sb.border_color = Color("fff3c8") if is_jump else Color(0.55, 0.9, 1.0, 0.6)
			sb.set_border_width_all(2)
			sb.shadow_color = Color(0, 0, 0, 0.35)
			sb.shadow_size = 6
			button.add_theme_stylebox_override(st, sb)
		button.add_theme_color_override("font_color", Color("2a1a08") if is_jump else Color.WHITE)
		button.add_theme_color_override("font_pressed_color", Color("2a1a08") if is_jump else Color.WHITE)
		button.add_theme_color_override("font_hover_color", Color("2a1a08") if is_jump else Color.WHITE)
		buttons.add_child(button)
		action_buttons[spec[1]] = button
		button.button_down.connect(_touch_down.bind(spec[1]))
		button.button_up.connect(_touch_up.bind(spec[1]))
		button.mouse_exited.connect(_touch_up.bind(spec[1]))
	ui.add_child(hud_draw)
	overlay = OverlayScript.new()
	overlay.game = self
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(overlay)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_set_action_touch(event.index, _action_at(event.position))
		elif action_touches.has(event.index):
			_set_action_touch(event.index, "")
	elif event is InputEventScreenDrag and action_touches.has(event.index):
		_set_action_touch(event.index, _action_at(event.position))

func _action_at(position: Vector2) -> String:
	for action in action_buttons:
		var button: Button = action_buttons[action]
		if button.get_global_rect().has_point(position):
			return action
	return ""

func _set_action_touch(index: int, action: String) -> void:
	if action.is_empty():
		action_touches.erase(index)
	else:
		if mode in ["failed", "paused"]:
			_retry()
		action_touches[index] = action
	_refresh_actions()

func _refresh_actions() -> void:
	var held: Array = action_touches.values()
	touch_fast = mouse_actions.has("fast") or held.has("fast")
	touch_brake = mouse_actions.has("brake") or held.has("brake")
	touch_jump = mouse_actions.has("jump") or held.has("jump")

func _touch_down(action: String) -> void:
	if mode in ["failed", "paused"]:
		_retry()
	mouse_actions[action] = true
	_refresh_actions()

func _touch_up(action: String) -> void:
	mouse_actions.erase(action)
	_refresh_actions()

func _start() -> void:
	mode = "playing"
	player_x = 0
	player_z = -5
	player_y = SHIP_HEIGHT
	vertical_speed = 0
	speed = 16
	boost_time = 0
	fuel = 100
	oxygen = 100
	elapsed = 0
	last_pad = ""
	message = ""
	celebration_time = 0.0
	touch_steer = 0.0
	action_touches.clear()
	mouse_actions.clear()
	_refresh_actions()
	parcels_got.clear()
	_build_course()
	checkpoint_i = -1
	near_misses = 0
	last_row = -1
	combo = 0
	combo_t = 0.0
	popups.clear()
	crash_t = 0.0
	countdown = 0.0
	character_sprite.visible = true
	thruster.emitting = true
	_update_character_pose(0.0)
	_update_display()
	was_grounded = true
	if sfx: sfx.music("course%d" % (level % 3))

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey:
		return
	if not event.pressed or event.echo:
		return
	if overlay and overlay.handles_mode():
		overlay.on_key(event.keycode)
		return
	if event.keycode in [KEY_ENTER, KEY_SPACE, KEY_KP_ENTER] and mode == "failed":
		if crash_t > 0.4: _retry()
	elif event.keycode == KEY_R and mode in ["playing", "failed", "paused"]:
		restart_course()
	elif event.keycode == KEY_ESCAPE and mode == "playing":
		mode = "paused"
	elif event.keycode == KEY_ESCAPE and mode == "paused":
		mode = "playing"
	elif event.keycode == KEY_Q and mode in ["paused", "failed"]:
		go_title()

func restart_course() -> void:
	_start()
	countdown = 2.4

func _retry() -> void:
	if mode == "failed" and checkpoint_i >= 0:
		_resume_checkpoint()
		return
	_start()
	countdown = 2.4

# 체크포인트에서 다시: 소포·시간은 유지, 연료·산소는 최소 70
func _resume_checkpoint() -> void:
	var row: int = checkpoints[checkpoint_i]
	var kept_parcels := parcels_got.duplicate()
	var kept_time := elapsed
	var kept_cp := checkpoint_i
	var kept_fuel := maxf(fuel, 70.0)
	var kept_oxy := maxf(oxygen, 70.0)
	_start()
	checkpoint_i = kept_cp
	parcels_got = kept_parcels
	for i in parcels_got:
		parcel_nodes[i].visible = false
	elapsed = kept_time + 3.0
	fuel = kept_fuel
	oxygen = kept_oxy
	player_z = -(float(row) + 0.5) * TILE_SIZE
	speed = 16.0
	countdown = 1.6
	_light_lamps_until(player_z)
	_popup("체크포인트에서 다시 출발  +3초", Color("8be9ff"))

func _light_lamps_until(z: float) -> void:
	while lamp_next < lamps.size() and float(lamps[lamp_next][0]) >= z:
		(lamps[lamp_next][1] as MeshInstance3D).material_override = lamp_on_mat
		lamp_next += 1

func _popup(text_value: String, color: Color) -> void:
	popups.append([text_value, 0.0, color])
	if popups.size() > 4:
		popups.remove_at(0)

# ───────── 흐름 ─────────
func _load_save() -> void:
	save = {"music": true, "sound": true, "cleared": 0, "best": {}, "seen_intro": false, "finished": false}
	if FileAccess.file_exists(SAVE_PATH):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
		if parsed is Dictionary:
			for k in parsed: save[k] = parsed[k]

func write_save() -> void:
	if skip_story: return
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(save))

func go_title() -> void:
	mode = "title"
	level = 0
	_build_course()
	sfx.music("title")

func begin_course(idx: int, story: bool) -> void:
	level = idx
	story_mode = story
	if story and not skip_story:
		var lines: Array = Story.BEFORE[idx]
		if idx == 0 and not save.seen_intro:
			save.seen_intro = true
			write_save()
			lines = Story.INTRO + lines
		overlay.show_dialog(lines, _start_from_dialog)
		mode = "dialog"
		_build_course()
	else:
		_start()
		countdown = 3.2

func _start_from_dialog() -> void:
	_start()
	countdown = 3.2

# 시간 메달 기준(초): 금·은·동
func medal_times(lv: int) -> Array:
	var dist: float = track.length(lv) * TILE_SIZE
	return [snappedf(dist / 44.0, 0.5), snappedf(dist / 36.0, 0.5), snappedf(dist / 28.0, 0.5)]

func medal_for(lv: int, sec: float) -> int:
	var mt := medal_times(lv)
	for i in 3:
		if sec <= float(mt[i]):
			return 3 - i
	return 0

func finish_course() -> void:
	var key := str(level)
	var rec: Dictionary = save.best.get(key, {})
	var got := parcels_got.size()
	var total := parcels.size()
	var stars_n := 1
	if got >= int(total * 0.6): stars_n = 2
	if got >= int(ceil(total * 0.9)): stars_n = 3
	var new_time := not rec.has("time") or elapsed < float(rec.time)
	if new_time: rec.time = elapsed
	rec.parcels = maxi(int(rec.get("parcels", 0)), got)
	rec.stars = maxi(int(rec.get("stars", 0)), stars_n)
	var medal := medal_for(level, elapsed)
	rec.medal = maxi(int(rec.get("medal", 0)), medal)
	save.best[key] = rec
	save.cleared = maxi(int(save.cleared), level + 1)
	last_result = {"time": elapsed, "got": got, "total": total, "stars": stars_n, "new_time": new_time, "level": level, "medal": medal, "checkpoint": checkpoint_i, "near": near_misses}
	write_save()
	sfx.play("clear")
	sfx.music("")

func continue_after_result() -> void:
	var done := level
	if not story_mode:
		mode = "select"
		sfx.music("title")
		return
	var lines: Array = Story.AFTER[done].duplicate()
	if done == track.level_count() - 1:
		if not save.finished:
			save.finished = true
			write_save()
		overlay.show_dialog(lines + Story.ENDING, _show_ending)
		sfx.music("ending")
		mode = "dialog"
		return
	overlay.show_dialog(lines, begin_course.bind(done + 1, true))
	mode = "dialog"

func _show_ending() -> void:
	mode = "ending"

func toggle_music() -> void:
	save.music = not save.music
	sfx.set_music_enabled(save.music)
	write_save()

func toggle_sound() -> void:
	save.sound = not save.sound
	sfx.muted = not save.sound
	write_save()

func _physics_process(delta: float) -> void:
	for node in parcel_nodes:
		node.rotation.y += delta * 2.0
	for h in hazards:
		h.rotation.y += delta * 1.6
		h.rotation.x += delta * 0.9
	shake = maxf(0.0, shake - delta * 2.5)
	combo_t = maxf(0.0, combo_t - delta)
	if combo_t <= 0.0:
		combo = 0
	for pp in popups:
		pp[1] += delta
	popups = popups.filter(func(pp): return pp[1] < 1.6)
	if mode == "failed":
		crash_t += delta
	_update_ship_fx(delta)
	if mode == "playing" and countdown > 0.0:
		var before := int(ceil(countdown))
		countdown = maxf(0.0, countdown - delta)
		var after := int(ceil(countdown))
		if after != before and sfx:
			sfx.play("blip" if after > 0 else "boost", 1.0 if after > 0 else 1.4)
		ship.position = Vector3(player_x, player_y, player_z)
		_update_camera(delta)
		_update_display()
		return
	if mode != "playing":
		if mode in ["title", "select", "records", "dialog", "ending"]:
			# 표지 뒤에서 천천히 달리는 장면
			attract_z -= delta * 14.0
			if -attract_z > Track.LAUNCH_ROWS[level] * TILE_SIZE - 12.0:
				attract_z = -5.0
			player_z = attract_z
			player_x = sin(elapsed * 0.6) * 2.0
			elapsed += delta
			player_y = SHIP_HEIGHT + sin(elapsed * 2.0) * 0.15
			ship.position = Vector3(player_x, player_y, player_z)
		_update_character_pose(delta)
		_update_camera(delta)
		_update_display()
		return
	var dt := minf(delta, 0.05)
	elapsed += dt
	boost_time = maxf(0.0, boost_time - dt)
	var key_steer := float(Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A))
	var steer := clampf(key_steer + touch_steer, -1.0, 1.0)
	player_x = clampf(player_x + steer * 9.5 * dt, -10.8, 10.8)
	var accelerating := Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W) or touch_fast
	var braking := Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S) or touch_brake
	var target_speed := 66.0 if boost_time > 0.0 else (MAX_ACCEL_SPEED if accelerating else (9.0 if braking else 16.0))
	var speed_change := 18.0
	if accelerating and boost_time <= 0.0:
		if speed < FAST_SPEED:
			target_speed = FAST_SPEED
		elif speed <= MAX_ACCEL_SPEED:
			speed_change = 5.0
	speed = move_toward(speed, target_speed, speed_change * dt)
	var lane := clampi(int(round(player_x / TILE_SIZE)) + 2, 0, 4)
	var row := int(floor(-player_z / TILE_SIZE))
	var tile: int = track.tile_at(level, row, lane)
	var grounded := player_y >= SHIP_HEIGHT - 0.05 and player_y <= SHIP_HEIGHT + 0.02 and vertical_speed <= 0 and tile != Track.Tile.GAP
	var previous_y := player_y
	if grounded:
		player_y = SHIP_HEIGHT
		vertical_speed = 0
		if Input.is_key_pressed(KEY_SPACE) or touch_jump:
			vertical_speed = 10.0
			if sfx: sfx.play("jump", randf_range(0.95, 1.05))
	if not grounded:
		vertical_speed -= Track.GRAVITY[level] * dt
		player_y += vertical_speed * dt
	player_z -= speed * dt
	row = int(floor(-player_z / TILE_SIZE))
	lane = clampi(int(round(player_x / TILE_SIZE)) + 2, 0, 4)
	tile = track.tile_at(level, row, lane)
	if tile != Track.Tile.GAP and previous_y >= SHIP_HEIGHT and player_y <= SHIP_HEIGHT and vertical_speed <= 0:
		player_y = SHIP_HEIGHT
		vertical_speed = 0
	if absf(player_x) > 10.2 or player_y < -4.0:
		_fail("길 밖으로 떨어졌습니다")
	elif tile == Track.Tile.HAZARD and player_y < 1.7:
		_fail("장애물에 부딪혔습니다")
	elif tile != Track.Tile.GAP and player_y < 0.9:
		var pad_key := str(row) + ":" + str(lane)
		if last_pad != pad_key:
			last_pad = pad_key
			match tile:
				Track.Tile.FUEL:
					fuel = minf(100, fuel + 60)
					Vis.burst(fx_root, Vector3(player_x, 0.6, player_z), Color("37bfff"), 20, 7.0)
					_popup("연료 +60", Color("77daff"))
					if sfx: sfx.play("fuel")
				Track.Tile.OXYGEN:
					oxygen = minf(100, oxygen + 38)
					Vis.burst(fx_root, Vector3(player_x, 0.6, player_z), Color("54ecae"), 20, 7.0)
					_popup("산소 +38", Color("80f4c1"))
					if sfx: sfx.play("oxygen")
				Track.Tile.BOOST:
					if sfx: sfx.play("boost")
					shake = 0.6
					_popup("하이퍼 점프!", Color("ffe281"))
					boost_time = 4.5
					speed = 66.0
					vertical_speed = 22.0 * JUMP_HEIGHT_MULTIPLIER
					player_y = maxf(player_y, SHIP_HEIGHT + 0.04)
	for i in parcels.size():
		if i in parcels_got: continue
		var pp: Vector3 = parcels[i]
		if absf(pp.z - player_z) < 2.0 and absf(pp.x - player_x) < 2.0 and absf(pp.y - (player_y + 0.8)) < 1.6:
			parcels_got.append(i)
			parcel_nodes[i].visible = false
			combo = combo + 1 if combo_t > 0.0 else 1
			combo_t = 4.0
			Vis.burst(fx_root, pp, Color("ffcf6a"), 26, 9.0)
			_popup("소포 +1" if combo < 2 else "소포 연속 x%d!" % combo, Color("ffe281"))
			if sfx: sfx.play("parcel", 1.0 + mini(combo, 8) * 0.06)
	var grounded_now := player_y <= SHIP_HEIGHT + 0.001 and vertical_speed == 0.0
	if grounded_now and not was_grounded:
		shake = maxf(shake, 0.35)
		Vis.burst(fx_root, Vector3(player_x, 0.2, player_z), Color(Themes.get_theme(level).edge), 14, 5.0, 0.5)
		if sfx: sfx.play("land")
	was_grounded = grounded_now
	_light_lamps_until(player_z)
	# 아슬아슬: 옆 차선의 장애물을 빠르게 스쳐 지나감
	if row != last_row:
		last_row = row
		if speed > 30.0 and player_y < 1.7 and tile != Track.Tile.HAZARD:
			for dl in [-1, 1]:
				if track.tile_at(level, row, lane + dl) == Track.Tile.HAZARD and absf(player_x - LANE_X[clampi(lane + dl, 0, 4)]) < 4.6:
					near_misses += 1
					fuel = minf(100.0, fuel + 3.0)
					_popup("아슬아슬!  연료 +3", Color("ff9ab0"))
					if sfx: sfx.play("blip", 1.6)
					break
	for ci in range(checkpoint_i + 1, checkpoints.size()):
		if -player_z >= (float(checkpoints[ci]) + 0.5) * TILE_SIZE:
			checkpoint_i = ci
			_popup("체크포인트 %d/%d" % [ci + 1, checkpoints.size()], Color("8be9ff"))
			Vis.burst(fx_root, Vector3(player_x, 1.5, player_z - 2.0), Color("8be9ff"), 40, 12.0)
			if sfx: sfx.play("clear", 1.5)
	warn_t += dt
	if (fuel < 25.0 or oxygen < 25.0) and warn_t > 1.2:
		warn_t = 0.0
		if sfx: sfx.play("warn")
	fuel = maxf(0, fuel - dt * (3.0 + maxf(0, speed - 16) * 0.08))
	oxygen = maxf(0, oxygen - dt * 3.8)
	if fuel <= 0:
		_fail("연료가 떨어졌습니다")
	elif oxygen <= 0:
		_fail("산소가 떨어졌습니다")
	elif -player_z >= track.length(level) * TILE_SIZE - 3:
		if level == track.level_count() - 1:
			mode = "complete"
			message = "모든 코스를 완주했습니다!"
		else:
			mode = "clear"
			message = "코스 통과!"
		finish_course()
	ship.position = Vector3(player_x, player_y, player_z)
	ship.rotation.z = lerpf(ship.rotation.z, -steer * 0.16, dt * 8)
	_update_character_pose(dt)
	speed_lines.intensity = clampf((speed - 21.0) / 45.0, 0.0, 1.0)
	speed_lines.motion += dt * speed * 4.0
	speed_lines.queue_redraw()
	_update_camera(dt)
	_update_display()

func _update_character_pose(delta: float) -> void:
	if mode in ["clear", "complete"]:
		celebration_time += delta
		character_sprite.texture = SHIBA_CELEBRATE_TEXTURE
		character_sprite.position.y = 1.65 + absf(sin(celebration_time * 7.0)) * 0.45
		character_sprite.rotation.z = sin(celebration_time * 5.0) * 0.1
		ship.rotation.z = lerpf(ship.rotation.z, 0.0, minf(1.0, delta * 5.0))
	else:
		character_sprite.texture = SHIBA_BACK_TEXTURE
		character_sprite.position.y = 1.65
		character_sprite.rotation.z = 0.0

func _update_ship_fx(_delta: float) -> void:
	if hover_glow == null:
		return
	var lane := clampi(int(round(player_x / TILE_SIZE)) + 2, 0, 4)
	var row := int(floor(-player_z / TILE_SIZE))
	var over_road: bool = track.tile_at(level, row, lane) != Track.Tile.GAP and absf(player_x) < 10.2
	var height := maxf(0.0, player_y - SHIP_HEIGHT)
	var k := clampf(1.0 - height / 8.0, 0.0, 1.0)
	hover_glow.visible = over_road and character_sprite.visible
	ship_shadow.visible = hover_glow.visible
	hover_glow.position = Vector3(player_x, 0.02, player_z)
	ship_shadow.position = Vector3(player_x, 0.015, player_z + 0.2)
	hover_glow.scale = Vector3.ONE * (0.7 + 0.5 * k)
	(hover_glow.material_override as ShaderMaterial).set_shader_parameter("strength", 0.35 + 0.6 * k + (0.5 if boost_time > 0.0 else 0.0))
	ship_shadow.scale = Vector3.ONE * (0.6 + 0.4 * k)
	(ship_shadow.material_override as ShaderMaterial).set_shader_parameter("strength", 0.6 * k)
	var spd := clampf((speed - 9.0) / 57.0, 0.0, 1.0)
	thruster.initial_velocity_min = 3.0 + spd * 10.0
	thruster.initial_velocity_max = 6.0 + spd * 16.0
	thruster.scale_amount_max = 1.0 + spd * 1.2 + (0.8 if boost_time > 0.0 else 0.0)

func _update_camera(dt: float) -> void:
	var desired := Vector3(player_x * 0.45, maxf(5.0, player_y + (5.0 if boost_time > 0.0 else 4.3)), player_z + (15.0 if boost_time > 0.0 else 12.0))
	camera.position = camera.position.lerp(desired, minf(1.0, dt * 5))
	camera.fov = lerpf(camera.fov, 96.0 if boost_time > 0.0 else 72.0 + clampf((speed - 16.0) / 44.0, 0.0, 1.0) * 8.0, minf(1.0, dt * 3.5))
	camera.look_at(Vector3(player_x * 0.45, 0, player_z - 17), Vector3.UP)
	if shake > 0.0:
		var a := shake * shake * 0.5
		camera.position += Vector3(randf_range(-a, a), randf_range(-a, a), 0)

	for star in stars:
		if star.global_position.z > camera.position.z + 35:
			star.global_position.z -= 210

func _fail(reason: String) -> void:
	if mode == "playing":
		mode = "failed"
		message = reason
		crash_t = 0.0
		shake = 1.2
		if fx_root:
			Vis.burst(fx_root, ship.position + Vector3(0, 1.2, 0), Color("ff8a4a"), 60, 16.0, 1.1)
			Vis.burst(fx_root, ship.position + Vector3(0, 1.2, 0), Color("ffe281"), 30, 9.0, 0.8)
		if character_sprite and reason != "연료가 떨어졌습니다" and reason != "산소가 떨어졌습니다":
			character_sprite.visible = false
		if thruster: thruster.emitting = false
		if sfx: sfx.play("fail")

func _update_display() -> void:
	status_label.text = "SKYROAD  /  %d·%d  %s    속도 %02d    %d%%" % [level + 1, track.level_count(), Track.NAMES[level], int(speed * 10), int(clampf(-player_z / (track.length(level) * TILE_SIZE) * 100, 0, 100))]
	fuel_bar.value = fuel
	oxygen_bar.value = oxygen
	var overlay_mode := mode in ["title", "select", "records", "dialog", "ending", "clear", "complete"]
	status_label.get_parent().visible = false
	fuel_bar.get_parent().visible = false
	# 숨겨도 배치가 유지되도록 투명도로만 감춘다
	var show_touch := touch_ui and not overlay_mode and mode != "failed" and mode != "paused"
	if joystick:
		joystick.modulate.a = 1.0 if show_touch else 0.0
		joystick.mouse_filter = Control.MOUSE_FILTER_STOP if touch_ui else Control.MOUSE_FILTER_IGNORE
	for b in action_buttons.values():
		b.modulate.a = 1.0 if show_touch else 0.0
		b.mouse_filter = Control.MOUSE_FILTER_STOP if touch_ui else Control.MOUSE_FILTER_IGNORE
	if mode == "playing" or mode == "paused" or mode == "failed":
		status_label.text = "%s  %s   속도 %02d   %d%%   소포 %d/%d   %s" % ["코스 %d" % (level + 1), Track.NAMES[level], int(speed * 10), int(clampf(-player_z / (track.length(level) * TILE_SIZE) * 100, 0, 100)), parcels_got.size(), parcels.size(), _fmt(elapsed)]
	match mode:
		_:
			title_label.text = ""
			help_label.text = ""

func _fmt(sec: float) -> String:
	return "%d:%04.1f" % [int(sec) / 60, fmod(sec, 60.0)]
