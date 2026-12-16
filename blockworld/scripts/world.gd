extends Node3D

const SIZE = 48
const CHUNK = 12
const SAVE_PATH = "user://island_v1.json"
const BLOCK_NAMES = ["잔디", "흙", "돌", "모래", "나무", "잎", "벽돌"]
const COLORS = [Color("79a94d"), Color("986d49"), Color("8b98a0"), Color("dfca8d"), Color("9d7448"), Color("488a4c"), Color("b66e59")]
const DIRS = [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.UP, Vector3i.DOWN, Vector3i.BACK, Vector3i.FORWARD]
const US = [Vector3.BACK, Vector3.FORWARD, Vector3.RIGHT, Vector3.RIGHT, Vector3.LEFT, Vector3.RIGHT]
const VS = [Vector3.UP, Vector3.UP, Vector3.BACK, Vector3.FORWARD, Vector3.UP, Vector3.UP]
const TOOL_NAMES = ["맨손", "나무 도끼", "나무 칼", "나무 삽", "나무 곡괭이"]
const TOOL_COSTS = [0, 3, 2, 2, 3]
const TOOL_DURABILITY = 60
var wood = 0
var tools = [0, 0, 0, 0, 0]
var equipped = 0
var mining_cell = Vector3i(999, 999, 999)
var mining_hits = 0
var held_tool: Node3D
var swing_time = 0.0
var save_path = SAVE_PATH
var blocks: Dictionary = {}
var edits: Dictionary = {}
var chunks: Dictionary = {}
var material: StandardMaterial3D
var player: CharacterBody3D
var camera: Camera3D
var hud: Control
var outline: MeshInstance3D
var selected = 0
var active = false
var target: Dictionary = {}
var spawn = Vector3.ZERO
var save_timer = -1.0
var message = ""
var message_time = 0.0
var breaking = 0
var placing = 0
var pointer_locked = false
var pointer_callback
const Story = preload("res://scripts/story.gd")
var sfx: Node
var quest = 0
var wood_total = 0
var relics_found = [false, false, false, false, false]
var relic_nodes: Array = []
var beacon_lit = false
var beacon_node: Node3D
var intro_seen = false
var dialog_queue: Array = []
var dialog_time = 0.0
var day_time = 0.0
var sun: DirectionalLight3D
var sky_mat: ProceduralSkyMaterial
var env_settings: Environment
var music_on = true

func _ready():
	if OS.has_feature("web"):
		pointer_callback = JavaScriptBridge.create_callback(_on_pointer_lock)
		JavaScriptBridge.get_interface("window").blockIslandPointer = pointer_callback
	sfx = load("res://scripts/sfx.gd").new()
	add_child(sfx)
	make_environment()
	make_material()
	generate_world()
	load_edits()
	make_relics()
	make_beacon()
	for x in range(-2, 2):
		for z in range(-2, 2): rebuild_chunk(Vector2i(x, z))
	make_player()
	make_outline()
	make_held_tool()
	var layer = CanvasLayer.new()
	add_child(layer)
	hud = load("res://scripts/hud.gd").new()
	hud.world = self
	layer.add_child(hud)

func terrain_height(x: int, z: int) -> int:
	var distance = Vector2(x, z).length()
	return clampi(int(6 + sin(x * 0.19) * 1.8 + cos(z * 0.23) * 1.5 - maxf(0, distance - 14) * 0.55), 1, 10)

func generate_world():
	blocks.clear()
	for x in range(-24, 24):
		for z in range(-24, 24):
			var height = terrain_height(x, z)
			for y in range(height + 1):
				blocks[Vector3i(x, y, z)] = (3 if height <= 3 else 0) if y == height else (1 if y >= height - 2 else 2)
	for tree in [Vector2i(-10, -9), Vector2i(8, -8), Vector2i(14, 6), Vector2i(-12, 9), Vector2i(3, 12), Vector2i(-5, -16), Vector2i(17, -4), Vector2i(-17, -2)]:
		var base = terrain_height(tree.x, tree.y) + 1
		for y in range(base, base + 4): blocks[Vector3i(tree.x, y, tree.y)] = 4
		for x in range(-2, 3):
			for z in range(-2, 3):
				for y in range(3):
					if abs(x) + abs(z) + y < 5:
						var cell = Vector3i(tree.x + x, base + 3 + y, tree.y + z)
						if not blocks.has(cell): blocks[cell] = 5
	# 무너진 등대 터 (3x3 돌 기단)
	var base_y = terrain_height(Story.BEACON.x, Story.BEACON.y) + 1
	for x in range(-1, 2):
		for z in range(-1, 2):
			blocks[Vector3i(Story.BEACON.x + x, base_y, Story.BEACON.y + z)] = 2
	spawn = Vector3(0.5, terrain_height(0, 5) + 1.05, 5.5)

# ───── 이야기 · 퀘스트 ─────
func relic_cell(i: int) -> Vector3i:
	var r: Vector3i = Story.RELICS[i]
	var h = terrain_height(r.x, r.z)
	if r.y == 9: h += 7
	return Vector3i(r.x, h + 1 + mini(r.y, 0), r.z)

func make_relics():
	var mesh = BoxMesh.new()
	mesh.size = Vector3(0.42, 0.42, 0.42)
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color("ffe680")
	mat.emission_enabled = true
	mat.emission = Color("ffd84a")
	mat.emission_energy_multiplier = 2.4
	for i in range(5):
		var node = MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = mat
		node.position = Vector3(relic_cell(i)) + Vector3.ONE * 0.5
		var light = OmniLight3D.new()
		light.light_color = Color("ffd870")
		light.omni_range = 4.0
		light.light_energy = 1.2
		node.add_child(light)
		add_child(node)
		node.visible = not relics_found[i]
		relic_nodes.append(node)

func beacon_base_y() -> int:
	return terrain_height(Story.BEACON.x, Story.BEACON.y) + 1

func tower_height() -> int:
	var best = 0
	for x in range(-1, 2):
		for z in range(-1, 2):
			for y in range(beacon_base_y() + 1, 25):
				if blocks.has(Vector3i(Story.BEACON.x + x, y, Story.BEACON.y + z)): best = maxi(best, y - beacon_base_y())
	return best

func make_beacon():
	beacon_node = Node3D.new()
	add_child(beacon_node)
	var orb = MeshInstance3D.new()
	var sphere = SphereMesh.new()
	sphere.radius = 0.7
	sphere.height = 1.4
	orb.mesh = sphere
	var mat = StandardMaterial3D.new()
	mat.albedo_color = Color("fff2b0")
	mat.emission_enabled = true
	mat.emission = Color("ffe070")
	mat.emission_energy_multiplier = 4.0
	orb.material_override = mat
	beacon_node.add_child(orb)
	var beam = MeshInstance3D.new()
	var box = BoxMesh.new()
	box.size = Vector3(40, 0.6, 0.6)
	beam.mesh = box
	var beam_mat = StandardMaterial3D.new()
	beam_mat.albedo_color = Color(1, 0.95, 0.6, 0.35)
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam.material_override = beam_mat
	beam.name = "Beam"
	beacon_node.add_child(beam)
	var light = OmniLight3D.new()
	light.light_color = Color("ffe28a")
	light.omni_range = 18.0
	light.light_energy = 2.5
	beacon_node.add_child(light)
	beacon_node.visible = beacon_lit

func say(lines: Array):
	for line in lines: dialog_queue.append(line)
	if dialog_time <= 0 and not dialog_queue.is_empty(): dialog_time = line_time(dialog_queue[0])

func line_time(line: Array) -> float:
	return maxf(3.8, String(line[1]).length() * 0.1)

func next_line():
	if dialog_queue.is_empty(): return
	dialog_queue.pop_front()
	dialog_time = line_time(dialog_queue[0]) if not dialog_queue.is_empty() else 0.0

func quest_progress() -> String:
	if quest >= Story.QUESTS.size(): return "모든 퀘스트 완료!"
	match Story.QUESTS[quest].id:
		"wood": return "목재 %d / 3" % mini(wood_total, 3)
		"tool": return "제작한 도구 %d / 1" % (1 if tools.max() > 0 else 0)
		"shelter": return "쌓은 블록 %d / 12" % mini(placing, 12)
		"relics": return "빛의 조각 %d / 5" % relics_found.count(true)
		"beacon": return "탑 높이 %d / 8" % mini(tower_height(), 8)
	return ""

func quest_met() -> bool:
	match Story.QUESTS[quest].id:
		"wood": return wood_total >= 3
		"tool": return tools.max() > 0
		"shelter": return placing >= 12
		"relics": return not relics_found.has(false)
		"beacon": return tower_height() >= 8
	return false

func update_quests():
	if quest >= Story.QUESTS.size(): return
	if quest_met():
		var q: Dictionary = Story.QUESTS[quest]
		say(q.done)
		sfx.play("quest")
		show_message("퀘스트 완료: " + q.title)
		if q.id == "beacon": light_beacon()
		quest += 1
		save_timer = 0.3

func light_beacon():
	beacon_lit = true
	beacon_node.visible = true
	sfx.music("ending")

func nearest_relic() -> int:
	var best = -1
	var best_d = 1e9
	for i in range(5):
		if relics_found[i]: continue
		var d = player.position.distance_to(relic_nodes[i].position)
		if d < best_d:
			best_d = d
			best = i
	return best

func update_relics(dt: float):
	for i in range(5):
		var node: MeshInstance3D = relic_nodes[i]
		if relics_found[i]: continue
		node.rotation.y += dt * 1.6
		node.rotation.x += dt * 0.7
		if active and player.position.distance_to(node.position - Vector3(0, 0.9, 0)) < 1.5:
			relics_found[i] = true
			node.visible = false
			sfx.play("pickup")
			show_message("빛의 조각을 찾았어요! (%d / 5)" % relics_found.count(true))
			save_timer = 0.3

func update_sky(dt: float):
	day_time = fmod(day_time + dt / 300.0, 1.0)
	var daylight = clampf(0.5 + 0.7 * cos(day_time * TAU), 0.0, 1.0)
	if not sun: return
	sun.light_energy = lerpf(0.08, 0.95, daylight)
	sun.rotation_degrees.x = -20 - 40 * daylight
	sky_mat.sky_top_color = Color("0b1530").lerp(Color("5c9eca"), daylight)
	sky_mat.sky_horizon_color = Color("3a3560").lerp(Color("d5e7df"), daylight)
	sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
	env_settings.ambient_light_energy = lerpf(0.16, 0.38, daylight)
	if beacon_lit:
		beacon_node.position = Vector3(Story.BEACON.x + 0.5, beacon_base_y() + tower_height() + 1.8, Story.BEACON.y + 0.5)
		beacon_node.get_node("Beam").rotation.y += dt * 0.8

func is_night() -> bool:
	return cos(day_time * TAU) < -0.2

func make_material():
	var image = Image.create(16, 16, false, Image.FORMAT_RGB8)
	var rng = RandomNumberGenerator.new()
	rng.seed = 527
	for x in range(16):
		for y in range(16):
			var value = rng.randf_range(0.82, 1.0)
			if x == 0 or y == 0: value *= 0.88
			image.set_pixel(x, y, Color(value, value, value))
	material = StandardMaterial3D.new()
	material.albedo_texture = ImageTexture.create_from_image(image)
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.roughness = 1.0

func make_environment():
	var env = WorldEnvironment.new()
	var settings = Environment.new()
	settings.background_mode = Environment.BG_SKY
	var sky = Sky.new()
	var atmosphere = ProceduralSkyMaterial.new()
	atmosphere.sky_top_color = Color("5c9eca")
	atmosphere.sky_horizon_color = Color("d5e7df")
	atmosphere.ground_horizon_color = Color("d5e7df")
	atmosphere.ground_bottom_color = Color("759ba6")
	sky.sky_material = atmosphere
	sky_mat = atmosphere
	env_settings = settings
	settings.sky = sky
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color = Color("d6e8f4")
	settings.ambient_light_energy = 0.38
	settings.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = settings
	add_child(env)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -30, 0)
	sun.light_color = Color("fff1cd")
	sun.light_energy = 0.95
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70
	add_child(sun)
	var water = MeshInstance3D.new()
	var plane = PlaneMesh.new()
	plane.size = Vector2(500, 500)
	water.mesh = plane
	water.position.y = 2.65
	var water_material = StandardMaterial3D.new()
	water_material.albedo_color = Color("409ba6")
	water_material.roughness = 0.28
	water.material_override = water_material
	add_child(water)
	# Floating voxel clouds, built as shared meshes instead of thousands of nodes.
	var cloud_material = StandardMaterial3D.new()
	cloud_material.albedo_color = Color("eef5ef")
	var mesh = BoxMesh.new()
	mesh.size = Vector3(8, 1.5, 4)
	for i in range(14):
		var cloud = MeshInstance3D.new()
		cloud.mesh = mesh
		cloud.material_override = cloud_material
		cloud.position = Vector3(sin(i * 5.3) * 65, 28 + i % 3 * 3, cos(i * 3.8) * 65)
		cloud.scale.x = 1 + (i % 3) * 0.4
		add_child(cloud)

func chunk_of(cell: Vector3i) -> Vector2i:
	return Vector2i(floori(float(cell.x) / CHUNK), floori(float(cell.z) / CHUNK))

func rebuild_chunk(key: Vector2i):
	if chunks.has(key):
		remove_child(chunks[key])
		chunks[key].queue_free()
		chunks.erase(key)
	var vertices = PackedVector3Array()
	var normals = PackedVector3Array()
	var colors = PackedColorArray()
	var uvs = PackedVector2Array()
	var indices = PackedInt32Array()
	for x in range(key.x * CHUNK, (key.x + 1) * CHUNK):
		for z in range(key.y * CHUNK, (key.y + 1) * CHUNK):
			for y in range(0, 25):
				var cell = Vector3i(x, y, z)
				if not blocks.has(cell): continue
				var kind: int = blocks[cell]
				for face in range(6):
					if blocks.has(cell + DIRS[face]): continue
					var center = Vector3(cell) + Vector3.ONE * 0.5 + Vector3(DIRS[face]) * 0.5
					var color: Color = COLORS[kind]
					if kind == 0 and face != 2: color = Color("8b7950") if face != 3 else COLORS[1]
					color = color * ([0.82, 0.74, 1.0, 0.58, 0.85, 0.78][face])
					color.a = 1.0
					var offset = vertices.size()
					for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
						vertices.append(center + US[face] * corner.x * 0.5 + VS[face] * corner.y * 0.5)
						normals.append(Vector3(DIRS[face]))
						colors.append(color)
						uvs.append((corner + Vector2.ONE) * 0.5)
					for index in [0, 1, 2, 0, 2, 3]: indices.append(offset + index)
	if vertices.is_empty(): return
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node = MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	add_child(node)
	node.create_trimesh_collision()
	chunks[key] = node

func make_player():
	player = load("res://scripts/player.gd").new()
	player.world = self
	var shape = CollisionShape3D.new()
	var capsule = CapsuleShape3D.new()
	capsule.radius = 0.28
	capsule.height = 1.75
	shape.shape = capsule
	shape.position.y = 0.9
	player.add_child(shape)
	camera = Camera3D.new()
	camera.position.y = 1.62
	camera.fov = 75
	camera.far = 240
	player.add_child(camera)
	player.camera = camera
	add_child(player)
	player.position = spawn
	player.rotation.y = 0.35
	camera.rotation.x = -0.16

func craft_tool(index: int) -> bool:
	if index < 1 or index >= TOOL_NAMES.size(): return false
	if tools[index] > 0:
		equipped = index
		save_timer = 0.8
		return true
	if wood < TOOL_COSTS[index]:
		show_message("목재가 부족해요. 나무 줄기를 먼저 캐세요")
		return false
	wood -= TOOL_COSTS[index]
	sfx.play("craft")
	tools[index] = TOOL_DURABILITY
	equipped = index
	save_timer = 0.8
	show_message(TOOL_NAMES[index] + " 제작 완료!")
	return true

func cycle_tool():
	for step in range(1, 6):
		var index = (equipped + step) % 5
		if index == 0 or tools[index] > 0:
			equipped = index
			save_timer = 0.8
			return

func required_hits(kind: int) -> int:
	if (equipped == 1 and kind == 4) or (equipped == 2 and kind == 5) or (equipped == 3 and kind in [0, 1, 3]) or (equipped == 4 and kind in [2, 6]): return 1
	return [3, 3, 6, 3, 4, 2, 6][kind]

func mine_block(cell: Vector3i) -> bool:
	if not blocks.has(cell) or cell.y <= 0: return false
	if mining_cell != cell:
		mining_cell = cell
		mining_hits = 0
	mining_hits += 1
	swing_time = 0.2
	var kind: int = blocks[cell]
	var needed = required_hits(kind)
	if mining_hits < needed:
		sfx.play("dig", 0.8 + 0.1 * kind)
		show_message("%s 채굴 %d / %d" % [BLOCK_NAMES[kind], mining_hits, needed])
		return false
	mining_hits = 0
	set_block(cell, -1)
	sfx.play("break", 0.8 + 0.1 * kind)
	breaking += 1
	if kind == 4:
		wood += 1
		wood_total += 1
		show_message("목재 +1 · 보유 %d · C 제작 메뉴" % wood)
	if equipped > 0:
		tools[equipped] -= 1
		if tools[equipped] <= 0:
			show_message(TOOL_NAMES[equipped] + "이 부서졌어요. 다시 제작하세요")
			equipped = 0
	return true

func make_held_tool():
	held_tool = Node3D.new()
	camera.add_child(held_tool)
	var timber = StandardMaterial3D.new()
	timber.albedo_color = Color("b5864f")
	for i in range(3):
		var part = MeshInstance3D.new()
		var box = BoxMesh.new()
		box.size = Vector3(0.07, 0.48, 0.07) if i == 0 else Vector3(0.28, 0.12, 0.10)
		part.mesh = box
		part.material_override = timber
		held_tool.add_child(part)

func update_held_tool(dt):
	swing_time = maxf(0, swing_time - dt)
	held_tool.visible = active and equipped > 0
	held_tool.position = Vector3(0.38, -0.32, -0.72)
	held_tool.rotation = Vector3(-sin(swing_time / 0.2 * PI) * 0.8, 0, -0.35)
	var head = held_tool.get_child(1)
	head.position = Vector3(0.05, 0.23, 0)
	head.scale = Vector3.ONE
	if equipped == 2:
		head.scale = Vector3(0.38, 3.4, 0.6)
		head.position = Vector3(0, 0.36, 0)
	elif equipped == 3: head.scale = Vector3(0.65, 1.8, 0.6)
	elif equipped == 4: head.scale = Vector3(1.6, 0.6, 0.7)
	held_tool.get_child(2).visible = equipped == 2
	held_tool.get_child(2).position = Vector3(0, 0.1, 0)
	held_tool.get_child(2).scale = Vector3(0.8, 0.4, 0.8)

func make_outline():
	outline = MeshInstance3D.new()
	var mesh = ImmediateMesh.new()
	var line_material = StandardMaterial3D.new()
	line_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line_material.albedo_color = Color("fff4bf")
	mesh.surface_begin(Mesh.PRIMITIVE_LINES, line_material)
	for axis in range(3):
		for a in [0.0, 1.0]:
			for b in [0.0, 1.0]:
				var start = Vector3.ZERO
				start[(axis + 1) % 3] = a
				start[(axis + 2) % 3] = b
				var finish = start
				finish[axis] = 1
				mesh.surface_add_vertex((start - Vector3.ONE * 0.5) * 1.006)
				mesh.surface_add_vertex((finish - Vector3.ONE * 0.5) * 1.006)
	mesh.surface_end()
	outline.mesh = mesh
	outline.visible = false
	add_child(outline)

func _process(dt):
	if not is_instance_valid(player): return
	update_held_tool(dt)
	if active:
		var query = PhysicsRayQueryParameters3D.create(camera.global_position, camera.global_position - camera.global_basis.z * 6.0)
		query.exclude = [player.get_rid()]
		target = get_world_3d().direct_space_state.intersect_ray(query)
		outline.visible = not target.is_empty()
		if outline.visible:
			outline.position = Vector3(hit_cell(false)) + Vector3.ONE * 0.5
	else: outline.visible = false
	if target.is_empty() or (not target.is_empty() and hit_cell(false) != mining_cell):
		mining_hits = 0
		mining_cell = Vector3i(999, 999, 999)
	if save_timer >= 0:
		save_timer -= dt
		if save_timer < 0: save_world()
	message_time = maxf(0, message_time - dt)
	update_relics(dt)
	update_quests()
	update_sky(dt)
	if dialog_time > 0:
		dialog_time -= dt
		if dialog_time <= 0: next_line()

func hit_cell(adjacent: bool) -> Vector3i:
	var point: Vector3 = target.position + target.normal * (0.02 if adjacent else -0.02)
	return Vector3i(floori(point.x), floori(point.y), floori(point.z))

func can_place(cell: Vector3i) -> bool:
	if cell.x < -24 or cell.x >= 24 or cell.z < -24 or cell.z >= 24 or cell.y < 1 or cell.y > 24 or blocks.has(cell): return false
	var body = AABB(player.position + Vector3(-0.3, 0.03, -0.3), Vector3(0.6, 1.75, 0.6))
	return not body.intersects(AABB(Vector3(cell), Vector3.ONE))

func edit_target(place: bool):
	if not active or target.is_empty(): return
	var cell = hit_cell(place)
	if place:
		if not can_place(cell):
			show_message("여기에는 블록을 놓을 수 없어요")
			return
		if selected == 4:
			if wood <= 0:
				show_message("나무를 놓으려면 목재가 필요해요")
				return
			wood -= 1
		set_block(cell, selected)
		sfx.play("place", 0.9 + 0.05 * selected)
		placing += 1
	else:
		if cell.y <= 0:
			show_message("섬의 바닥은 부술 수 없어요")
			return
		mine_block(cell)

func set_block(cell: Vector3i, kind: int):
	if kind < 0: blocks.erase(cell)
	else: blocks[cell] = kind
	edits["%d,%d,%d" % [cell.x, cell.y, cell.z]] = kind
	var affected = {chunk_of(cell): true}
	for direction in DIRS: affected[chunk_of(cell + direction)] = true
	for key in affected: rebuild_chunk(key)
	save_timer = 0.8

func show_message(text: String):
	message = text
	message_time = 3.0

func save_world():
	var file = FileAccess.open(save_path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({"version": 2, "edits": edits, "wood": wood, "tools": tools, "equipped": equipped, "quest": quest, "wood_total": wood_total, "placing": placing, "relics": relics_found, "intro": intro_seen, "day": day_time, "music": music_on}))
		show_message("월드 저장 완료")
	else: show_message("저장하지 못했어요. 브라우저 저장 공간을 확인하세요")

func load_edits():
	if not FileAccess.file_exists(save_path): return
	var data = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not data is Dictionary or not data.get("edits") is Dictionary: return
	wood = clampi(int(data.get("wood", 0)), 0, 999999)
	var saved_tools = data.get("tools", [])
	tools = [0, 0, 0, 0, 0]
	if saved_tools is Array and saved_tools.size() == 5:
		for i in range(1, 5): tools[i] = clampi(int(saved_tools[i]), 0, TOOL_DURABILITY)
	equipped = clampi(int(data.get("equipped", 0)), 0, 4)
	if tools[equipped] == 0: equipped = 0
	quest = clampi(int(data.get("quest", 0)), 0, Story.QUESTS.size())
	wood_total = int(data.get("wood_total", 0))
	placing = int(data.get("placing", 0))
	intro_seen = bool(data.get("intro", false))
	day_time = float(data.get("day", 0.0))
	music_on = bool(data.get("music", true))
	var saved_relics = data.get("relics", [])
	if saved_relics is Array and saved_relics.size() == 5:
		for i in range(5): relics_found[i] = bool(saved_relics[i])
	beacon_lit = quest >= Story.QUESTS.size()
	for key in data.edits:
		var parts = str(key).split(",")
		if parts.size() != 3: continue
		var cell = Vector3i(int(parts[0]), int(parts[1]), int(parts[2]))
		var kind = int(data.edits[key])
		if cell.x < -24 or cell.x >= 24 or cell.z < -24 or cell.z >= 24 or cell.y < 1 or cell.y > 24 or kind < -1 or kind > 6: continue
		edits[key] = kind
		if kind == -1: blocks.erase(cell)
		else: blocks[cell] = kind

func begin():
	active = true
	sfx.set_music_enabled(music_on)
	if beacon_lit: sfx.music("ending")
	else: sfx.music("island")
	if not intro_seen:
		intro_seen = true
		say(Story.INTRO)
	if not hud.mobile:
		if OS.has_feature("web"): JavaScriptBridge.eval("window.blockIslandSetCapture(true)")
		else: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.refresh_overlay()

func pause_game():
	active = false
	pointer_locked = false
	if OS.has_feature("web"): JavaScriptBridge.eval("window.blockIslandSetCapture(false)")
	else: Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.clear_touch()
	if not edits.is_empty(): save_world()
	hud.refresh_overlay()

func respawn():
	# Find a safe landing height even if the spawn column was edited.
	var top = terrain_height(0, 5)
	for y in range(25):
		if blocks.has(Vector3i(0, y, 5)): top = y
	player.position = Vector3(0.5, top + 1.05, 5.5)
	player.velocity = Vector3.ZERO
	show_message("섬의 시작 지점으로 돌아왔어요")

func _notification(what):
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and active and is_instance_valid(hud): pause_game()

func _on_pointer_lock(args: Array):
	pointer_locked = bool(args[0])
	if bool(args[1]):
		show_message("게임 화면을 클릭하면 마우스가 고정됩니다")
	elif not pointer_locked and active and not hud.mobile:
		pause_game()

func mouse_captured() -> bool:
	return pointer_locked or (not OS.has_feature("web") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)

func toggle_music():
	music_on = not music_on
	sfx.set_music_enabled(music_on)
	if music_on: sfx.music("ending" if beacon_lit else "island")
	save_timer = 0.3

func reset_island():
	if FileAccess.file_exists(save_path): DirAccess.remove_absolute(save_path)
	get_tree().reload_current_scene()
