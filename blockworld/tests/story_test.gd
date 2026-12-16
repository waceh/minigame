extends SceneTree
# 퀘스트 흐름: 목재 → 도구 → 쉼터 → 빛의 조각 5개(모두 닿을 수 있는 위치) → 등대 → 엔딩, 저장/불러오기
func _initialize():
	call_deferred("run")

func run():
	var world = load("res://main.tscn").instantiate()
	world.save_path = "user://test_story_world.json"
	if FileAccess.file_exists(world.save_path): DirAccess.remove_absolute(world.save_path)
	root.add_child(world)
	await process_frame
	world.sfx.muted = true
	world.player.set_physics_process(false)
	world.hud.mobile = true
	world.begin()
	assert(world.dialog_queue.size() == world.Story.INTRO.size(), "Intro dialog must play on first start")
	for i in range(10): world.next_line()
	var trunk = Vector3i(8, world.terrain_height(8, -8) + 1, -8)
	for k in range(3):
		var cell = trunk + Vector3i(0, k, 0)
		for h in range(4): world.mine_block(cell)
	world._process(0.016)
	assert(world.quest == 1, "Three wood must finish quest 1")
	world.craft_tool(1)
	world._process(0.016)
	assert(world.quest == 2)
	world.placing = 12
	world._process(0.016)
	assert(world.quest == 3)
	# Every relic must be inside the island and not buried below bedrock
	for i in range(5):
		var c = world.relic_cell(i)
		assert(c.y >= 1 and abs(c.x) < 24 and abs(c.z) < 24, "Relic %d out of bounds" % i)
		world.player.position = world.relic_nodes[i].position - Vector3(0, 0.6, 0)
		world._process(0.016)
	assert(world.relics_found.count(true) == 5)
	world._process(0.016)
	assert(world.quest == 4)
	var b = world.Story.BEACON
	for y in range(1, 9): world.blocks[Vector3i(b.x, world.beacon_base_y() + y, b.y)] = 6
	world._process(0.016)
	assert(world.quest == 5 and world.beacon_lit, "Tower must light the beacon")
	world.save_world()
	world.quest = 0
	world.relics_found = [false, false, false, false, false]
	world.load_edits()
	assert(world.quest == 5 and world.relics_found.count(true) == 5 and world.beacon_lit, "Story progress must persist")
	DirAccess.remove_absolute(world.save_path)
	print("story_test: PASS")
	quit()
