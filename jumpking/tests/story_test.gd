extends SceneTree

# 별 조각은 정석 점프로 닿을 수 있어야 하고, 구역·캠프·정상 기록이 갱신되어야 한다.
func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var game = load("res://main.tscn").instantiate()
	game.skip_title = true
	root.add_child(game)
	for i in 4:
		await physics_frame
	for idx in game.STAR_JUMPS.size():
		var jump: Array = game.STAR_JUMPS[idx]
		game.clear_controls()
		var source: Rect2 = game.PLATFORMS[int(jump[0])]
		game.player.position = Vector2(float(jump[1]), source.position.y - 15.0)
		game.player.velocity = Vector2.ZERO
		for i in 4:
			await physics_frame
		game.player.facing = float(jump[3])
		game.player.charging = true
		game.player.charge_time = float(jump[2]) / 60.0
		for i in 90:
			await physics_frame
			if idx in game.run.stars:
				break
		if not (idx in game.run.stars):
			_fail("Star %d must be collected by its planned jump (star at %s)" % [idx, game.STARS[idx]])
			return
	if game.run.zones.size() != 5 or int(game.run.camp) != 4:
		_fail("Visiting every zone must unlock every camp: %s camp %s" % [game.run.zones, game.run.camp])
		return
	# 캠프 복귀
	game.clear_controls()
	var low: Rect2 = game.PLATFORMS[3]
	game.player.position = Vector2(low.get_center().x, low.position.y - 15.0)
	game.player.velocity = Vector2.ZERO
	for i in 4:
		await physics_frame
	game.warp_to_camp()
	if absf(game.player.position.y - (game.PLATFORMS[65].position.y - 15.0)) > 1.0:
		_fail("Warping must return to the highest camp")
		return
	# 정상 도착
	var top: Rect2 = game.PLATFORMS[-1]
	game.player.position = Vector2(top.get_center().x, top.position.y - 15.0)
	for i in 6:
		await physics_frame
	if not game.won or not game.data.records.journey.has("time"):
		_fail("Reaching the summit must record a clear")
		return
	print("story_test: PASS (15 stars reachable, camps, summit record)")
	quit()

func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)
