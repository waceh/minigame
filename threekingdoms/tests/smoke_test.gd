extends SceneTree
# 실제 게임 루프를 빠르게 돌려 오류 없이 진행·조합·점괘·도전·결과까지 가는지 확인
var game
var frames := 0
func _initialize() -> void:
	call_deferred("prepare")
func prepare() -> void:
	game = load("res://main.tscn").instantiate()
	game.persist = false
	root.add_child(game)
	game.rng.seed = 7
func fail(msg: String) -> void:
	push_error(msg)
	print("FAIL: ", msg)
	quit(1)
func _process(_dt: float) -> bool:
	frames += 1
	if frames == 2:
		game.new_game(0)
		game.gold = 100000
		game.jade = 100
	if frames > 2 and game.state == "play":
		# 자동 플레이: 소환하고 가능한 조합을 바로 한다
		for i in range(3):
			if game.units.size() < game.MAX_UNITS - 2:
				game.summon()
		for k in range(R_RECIPES().size()):
			if game.can_craft(R_RECIPES()[k]):
				game.craft(k)
		if frames % 60 == 0:
			game.gamble(frames / 60 % 4)
			for t in range(4):
				game.train(t)
			for c in range(3):
				game.challenge(c)
			game.hud.window = ["train", "gamble", "challenge", "mission", "book", ""][frames / 60 % 6]
		if frames % 37 == 0 and not game.units.is_empty():
			game.selected = game.units[0].uid
			game.selection = [game.selected]
			game.command_move(Vector2(400, 300), frames % 2 == 0)
		for s in range(20):
			game.step(0.05)
	if frames == 3000 or game.state == "result":
		print("state=", game.state, " wave=", game.wave, " units=", game.units.size(), " kills=", game.kills, " merges=", game.merges, " result=", game.result.get("won", "-"), " ", game.result.get("reason", ""))
		quit(0)
	return false
func R_RECIPES() -> Array:
	return preload("res://scripts/roster.gd").RECIPES
