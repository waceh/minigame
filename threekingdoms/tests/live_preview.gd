extends SceneTree
# 자동 플레이 중간 화면: godot --path threekingdoms --resolution 1280x800 --script tests/live_preview.gd -- <출력 폴더>
const R = preload("res://scripts/roster.gd")
var game
var out := "/tmp"
var targets := [3, 9, 15, 22, 28]
var frame := 0
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	call_deferred("prepare")
func prepare() -> void:
	game = load("res://main.tscn").instantiate()
	game.persist = false
	root.add_child(game)
	game.rng.seed = 3
	game.new_game(1)
	game.set_process(false)
func bot() -> void:
	var order: Array = range(R.RECIPES.size())
	order.sort_custom(func(a, b): return R.data(R.RECIPES[a].result).rank > R.data(R.RECIPES[b].result).rank)
	for k in order:
		if game.can_craft(R.RECIPES[k]):
			game.selected = -1
			game.craft(k)
			break
	if game.gold >= 20 and game.units.size() < game.MAX_UNITS:
		game.summon()
	if game.jade >= 3:
		game.gamble(1)
	for t in range(4):
		if game.gold > game.upgrade_cost(t) + 60:
			game.train(t)
func _process(_dt: float) -> bool:
	frame += 1
	if game == null or frame < 3:
		return false
	if game.state != "play":
		root.get_texture().get_image().save_png(out + "/live_end.png")
		quit()
		return false
	if targets.is_empty():
		quit()
		return false
	if game.wave >= targets[0] and game.wave_time < (game.WAVE_TIME - 8 if game.wave % 5 else game.boss_time - 15):
		root.get_texture().get_image().save_png(out + "/live_w%02d.png" % targets[0])
		targets.pop_front()
		return false
	for i in range(6):
		game.step(0.05)
	if frame % 4 == 0:
		bot()
	return false
