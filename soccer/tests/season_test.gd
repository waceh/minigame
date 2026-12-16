extends SceneTree
# 시즌: 새 시즌 → 5경기(상대 유니폼·전력 적용) → 순위표 갱신 → 엔딩
func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.sfx.muted = true
	if game.state != "title":
		_fail("Must open on title")
		return
	game.new_season()
	game.season_ui.skip_dialog()
	if game.state != "hub" or game.save.season.table.size() != 6:
		_fail("New season must open the hub with a 6-team table")
		return
	for rd in 5:
		game.play_next_match()
		game.season_ui.skip_dialog()
		if game.state != "kickoff" or game.players[12].shirt_mat.albedo_color != Color(game.Season.CLUBS[rd].shirt):
			_fail("Round %d must kick off with the rival kit" % rd)
			return
		game.state = "play"
		game.score = [2, 1]
		game.remaining = 0.01
		game._physics_process(0.05)
		if game.state != "result":
			_fail("Full time must show the result, got %s" % game.state)
			return
		game.after_result()
		game.season_ui.skip_dialog()
	var played := 0
	for r in game.save.season.table: played += int(r.p)
	if played != 30:
		_fail("Every club must play once per round (got %d)" % played)
		return
	if game.state != "ending" or not game.last_champion or game.final_points != 15:
		_fail("Five wins must end as champion: %s %s %s" % [game.state, game.last_champion, game.final_points])
		return
	print("season_test: PASS")
	quit()

func _fail(r: String) -> void:
	push_error(r)
	quit(1)
