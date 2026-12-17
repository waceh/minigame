extends SceneTree
# 무난한 자동 플레이어로 난이도별 도달 진을 잰다: godot --headless --path threekingdoms --script tests/balance_sim.gd
const R = preload("res://scripts/roster.gd")
var game
func _initialize() -> void:
	call_deferred("run")
func bot_turn() -> void:
	# 조합: 높은 등급 결과부터
	var order: Array = range(R.RECIPES.size())
	order.sort_custom(func(a, b): return R.data(R.RECIPES[a].result).rank > R.data(R.RECIPES[b].result).rank)
	var crafted := true
	while crafted:
		crafted = false
		for k in order:
			if game.can_craft(R.RECIPES[k]):
				game.selected = -1
				game.craft(k)
				crafted = true
				break
	while game.gold >= 20 and game.units.size() < game.MAX_UNITS:
		game.summon()
	if game.units.size() >= game.MAX_UNITS:
		for u in game.units:
			if u.rank == 0:
				game.sell(u.uid)
				break
	if game.jade >= 12:
		game.gamble(2)
	elif game.jade >= 3 and game.wave < 20:
		game.gamble(1)
	var best := -1
	for t in range(4):
		if game.upgrades[t] < 20 and (best < 0 or game.upgrade_cost(t) < game.upgrade_cost(best)):
			best = t
	if best >= 0 and game.gold >= game.upgrade_cost(best) + 40:
		game.train(best)
	if game.challenge_ready(0) and game.alive_count() < game.enemy_cap() * 0.4:
		game.challenge(0)
	if game.challenge_ready(1) and game.alive_count() < game.enemy_cap() * 0.3:
		game.challenge(1)
func run() -> void:
	for d in range(3):
		for seed in [1, 2, 3, 4]:
			game = load("res://main.tscn").instantiate()
			game.persist = false
			root.add_child(game)
			game.set_process(false)
			game.rng.seed = seed
			var args := OS.get_cmdline_user_args()
			if args.size() >= 4:
				game.HP_GROWTH = float(args[0]); game.WAVE_COUNT = float(args[1]); game.BOSS_BASE = float(args[2]); game.BOSS_PER = float(args[3])
			game.new_game(d)
			var t := 0.0
			var peak := 0
			while game.state == "play" and t < 3600:
				for i in range(10):
					game.step(0.05)
				t += 0.5
				peak = maxi(peak, game.alive_count())
				bot_turn()
			var ranks := [0, 0, 0, 0, 0, 0]
			for u in game.units:
				ranks[u.rank] += 1
			print("diff=%d seed=%d won=%s wave=%d peak=%d kills=%d time=%d units=%s up=%s | %s" % [d, seed, str(game.result.get("won", false)), game.wave, peak, game.kills, int(game.elapsed), str(ranks), str(game.upgrades), game.result.get("reason", "")])
			game.queue_free()
			await process_frame
	quit()
