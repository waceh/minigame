extends SceneTree
# 이야기 모드: 관문 도전 → 대전 → 결과 → 다음 관문, 마지막엔 엔딩. 필살기 게이지도 확인한다.
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.sfx.muted = true
	if game.state != "title":
		_fail("Game must open on the title")
		return
	game.save.stage = 0
	game.save.seen_intro = true
	game.open_story()
	game.challenge(0)
	if game.state != "dialog":
		_fail("Challenging must show the pre-fight dialog")
		return
	game.story_ui.skip_dialog()
	if game.state != "intro" or game.fighters[1].max_hp != 100.0:
		_fail("Dialog must lead into the match")
		return
	# 필살기: 게이지 없이는 못 쓰고, 가득 차면 가드를 뚫는다
	var a = game.fighters[0]
	var b = game.fighters[1]
	a.reset_at(Vector3(-0.8, 0, 0))
	b.reset_at(Vector3(0.8, 0, 0))
	if a.attack("special"):
		_fail("Special needs a full meter")
		return
	a.meter = 100.0
	b.guard = true
	if not a.attack("special"):
		_fail("Full meter must allow the special")
		return
	a.step(0.43)
	var hit: Dictionary = a.resolve_hit(b)
	if hit.is_empty() or b.hp >= 100.0:
		_fail("Special must chip through guard: %s" % hit)
		return
	# 각 관문을 이긴 것으로 처리하며 끝까지 진행
	for stage in 5:
		game.story_stage = stage
		game.start_story_match()
		var o: Dictionary = game.Story.OPPONENTS[stage]
		if game.fighters[1].max_hp != float(o.hp):
			_fail("Opponent stats must apply")
			return
		game.fighters[0].wins = 2
		game.state = "end"
		game.phase_time = 0.0
		game._physics_process(1.0 / 60.0)
		if game.state != "story_result":
			_fail("Winning must show the story result, got %s" % game.state)
			return
		game.after_story_match()
		game.story_ui.skip_dialog()
		if int(game.save.stage) != stage + 1:
			_fail("Progress must save")
			return
	if game.state != "ending":
		_fail("Beating the final opponent must reach the ending, got %s" % game.state)
		return
	print("story_test: PASS")
	quit()

func _fail(r: String) -> void:
	push_error(r)
	quit(1)
