extends SceneTree
# 화면별 스크린샷: godot --path threekingdoms --script tests/preview.gd -- <출력 폴더>
var game
var ticks := 0
var out := "/tmp"
var shots := []
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	call_deferred("prepare")
func prepare() -> void:
	game = load("res://main.tscn").instantiate()
	game.persist = false
	root.add_child(game)
	game.rng.seed = 11
	game.save.found = [24, 25, 26, 30, 31, 32, 36, 37, 38, 2, 4, 16, 17, 0, 1, 9, 201]
func snap(name: String) -> void:
	root.get_texture().get_image().save_png(out + "/" + name + ".png")
func setup_battle() -> void:
	game.new_game(1)
	game.gold = 340
	game.jade = 5
	var ids := [24, 24, 26, 30, 31, 37, 38, 16, 17, 2, 4, 19, 0, 1, 9, 300, 15, 11, 7, 203]
	for i in range(ids.size()):
		var p := Vector2(230 + (i % 10) * 82, 200 + (i / 10) * 140)
		game.add_unit(ids[i], p, p)
	game.hud.cards.clear()
	game.hud.toasts.clear()
	game.hud.banners.clear()
	for i in range(14):
		game.begin_wave()
	game.hud.banners.clear()
	for i in range(40):
		game.step(0.05)
	game.spawn_left = 0
	for i in range(30):
		game.spawn_left = i
		var e: Dictionary = game.spawn_enemy("grunt", 0)
		e.d = 144 + i * 70.0
	game.wave_time = 9.0
	game.step(0.1)
	game.select_only(game.units[1].uid)
	game.set_process(false)
func setup_conv() -> void:
	game.new_game(1)
	game.hud.cards.clear()
	game.hud.toasts.clear()
	game.hud.banners.clear()
	for id in [24, 24, 24, 38, 25, 0, 302, 1, 9, 30, 31]:
		var p: Vector2 = game.free_spot()
		game.add_unit(id, p, p, 20)
	game.save.goal = 209
	game.refresh_ready()
	game.select_only(game.units[5].uid)
	game.locked[game.units[5].uid] = true
	game.set_process(false)

func setup_store() -> void:
	game.new_game(1)
	game.hud.cards.clear()
	game.hud.toasts.clear()
	game.hud.banners.clear()
	game.save.hints = {"arrow": true, "synergy": true, "full": true, "goal": true}
	var ids := [24, 24, 24, 24, 24, 24, 24, 24, 25, 25, 25, 25, 26, 30, 30, 31, 32, 32, 32, 36, 36, 37, 38, 38, 38, 38, 38, 0, 1, 4, 16, 2, 203, 9, 27, 28, 29, 5, 6, 7]
	for id in ids:
		var p: Vector2 = game.free_spot()
		var u: Dictionary = game.add_unit(id, p, p, 20)
		game.bench_store([u.uid])
	for id in [17, 19, 300, 11]:
		var p2: Vector2 = game.free_spot()
		game.add_unit(id, p2, p2, 20)
	game.auto_store = true
	game.altar = [game.bench[3].uid]
	game.refresh_ready()
	game.toggle_store_view()
	var b: Dictionary = game.store_order(game.bench)[10]
	game.select_store_at(game.store_slots(0)[b.uid] + Vector2(0, -30), false, true)
	game.set_process(false)

func _process(_dt: float) -> bool:
	ticks += 1
	match ticks:
		10: snap("01_title")
		12: game.hud.title_page = "help"
		20: snap("02_help")

		22: game.hud.title_page = "book"; game.hud.book_rank = 1; game.hud.book_id = 2
		30: snap("03_book")
		32: game.hud.title_page = "main"; setup_battle()
		40: snap("04_battle")
		42: game.selection.clear(); game.selected = -1
		50: snap("05_noselect")
		52: game.hud.window = "train"
		60: snap("06_train")
		62: game.hud.window = "gamble"
		70: snap("07_gamble")
		72: game.hud.window = "challenge"
		80: snap("08_challenge")
		82: game.hud.window = "mission"
		90: snap("09_mission")
		92: game.hud.window = "book"; game.hud.book_rank = 2; game.hud.book_id = 0
		100: snap("10_book_play")
		102: game.hud.window = ""; game.hud.unit_banner(9, "조합"); game.hud.unit_banner(202, "조합"); game.hud.toast("미션 완료 · 첫 조합  +30금", Color("8cffc0")); game.hud.chapter_banner(2); game.select_all()
		112: snap("11_banners")
		116: game.paused = true; game.hud.banners.clear()
		118: snap("12_pause")
		120: game.paused = false; game.set_process(true); game.end_game(true)
		200: snap("13_result")
		201: game.state = "title"; game.hud.title_page = "help"; game.hud.help_page = 1
		204: snap("02b_help2")
		205: game.hud.help_page = 2
		208: snap("02c_help3")
		209: game.hud.help_page = 0
		210: setup_conv()
		216: snap("14_convenience")
		217: game.hud.mouse = Vector2(100, 70)
		220: snap("15_goal_hover")
		222: game.hud.mouse = Vector2(640, 300); game.boons = {"spear": 1, "wall": 2}; game.offers = [["firearrow", "heir", "banner0"], ["seal", "luck", "crit"]]; game.hud.open_boons()
		230: snap("16_boons")
		232: game.hud.close_boons(); game.hud.mouse = Vector2(-100, -100)
		240: snap("17_offer_button")
		241: setup_store()
		246: snap("18_store")
		247: game.toggle_zoom()
		252: snap("19_store_grid")
		253: game.toggle_zoom(); game.toggle_store_view(); game.hud.store_pulse = 0.0
		258: snap("20_store_tabs")
		259: game.hud.window = "bench"
		264: snap("21_altar")
		265: quit()
	return false
