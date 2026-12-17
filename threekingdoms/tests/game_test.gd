extends SceneTree
# 규칙 검증: godot --headless --path threekingdoms --script tests/game_test.gd
const R = preload("res://scripts/roster.gd")
const D = preload("res://scripts/data.gd")
var game
var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("run")

func ok(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		print("FAIL: ", msg)

func fresh(diff: int = 1) -> void:
	if game:
		game.free()
	game = load("res://main.tscn").instantiate()
	game.persist = false
	root.add_child(game)
	game.set_process(false)
	game.rng.seed = 99
	game.new_game(diff)

func put(id: int) -> Dictionary:
	var p: Vector2 = game.free_spot()
	return game.add_unit(id, p, p, R.material_cost(id))

func draw_hud() -> void:
	game.hud.queue_redraw()
	await process_frame
	await process_frame

func click(p: Vector2) -> void:
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = p
	game._input(down)
	var up := down.duplicate()
	up.pressed = false
	game._input(up)

func key(code: int) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	game._input(e)

func run() -> void:
	test_roster()
	test_summon()
	test_craft()
	test_sell_and_train()
	test_gamble_and_challenge()
	test_missions()
	test_losses()
	await test_hud_input()
	await test_draw()
	print("%d checks, %d failures" % [checks, failures])
	game.free()
	quit(1 if failures > 0 else 0)

func test_roster() -> void:
	var results := {}
	for r in R.RECIPES:
		ok(not results.has(r.result), "조합 결과 %d가 하나의 조합식만 가진다" % r.result)
		results[r.result] = true
		var has_base := false
		for m in r.materials:
			ok(R.DATA.has(m[0]), "재료 %d가 존재한다" % m[0])
			if m[0] == r.base:
				has_base = true
		ok(has_base, "기준 장수 %d가 재료에 들어 있다" % r.result)
	for id in R.DATA:
		if R.DATA[id].rank > 0:
			ok(results.has(id) or R.SUMMON_POOLS[1].has(id) or R.SUMMON_POOLS[2].has(id), "%s는 얻을 방법이 있다" % R.title(id))
	ok(R.DATA.size() == 60, "장수는 60명")
	var odds := R.summon_odds(0)
	ok(odds[0] + odds[1] + odds[2] == 10000, "소환 확률 합 100%")
	odds = R.summon_odds(10)
	ok(odds[0] + odds[1] + odds[2] == 10000, "최대 운에서도 확률 합 100%")
	ok(FileAccess.get_file_as_string("res://art/units_index.txt").split(",").size() == R.DATA.size(), "모든 장수에 그림이 있다")

func test_summon() -> void:
	fresh()
	ok(game.gold == 100, "시작 금화 100")
	ok(game.summon(), "소환 성공")
	ok(game.gold == 100 - R.SUMMON_COST, "소환 비용 차감")
	ok(game.units.size() == 1 and game.selected == game.units[0].uid, "소환한 장수가 선택된다")
	game.gold = 5
	ok(not game.summon(), "금화가 모자라면 소환 실패")
	ok(game.units.size() == 1, "실패하면 장수가 늘지 않는다")
	game.gold = 99999
	while game.units.size() < game.MAX_UNITS:
		game.summon()
	ok(not game.summon(), "병력 한도 %d" % game.MAX_UNITS)

func test_craft() -> void:
	fresh()
	# 황충(안흔함) = 관평 + 미축 + 한당
	var idx := -1
	for i in range(R.RECIPES.size()):
		if R.RECIPES[i].result == 16:
			idx = i
	var a := put(24)
	put(26)
	put(37)
	var spare := put(25)
	game.select_only(a.uid)
	ok(game.recipes_from_base(24).has(idx), "관평 기준 조합에 황충이 있다")
	ok(game.can_craft(R.RECIPES[idx]), "재료가 있으면 조합 가능")
	var before_pos: Vector2 = a.anchor
	ok(game.craft(idx), "조합 성공")
	ok(game.units.size() == 2, "재료 3명이 1명이 된다")
	ok(game.owned_count(16) == 1 and game.owned_count(25) == 1, "재료 아닌 장수는 남는다")
	var made: Dictionary = game.unit_by_uid(game.selected)
	ok(made.id == 16 and made.anchor == before_pos, "결과는 기준 장수 자리에 선다")
	ok(made.investment == R.SUMMON_COST * 3, "투입 금화 합산")
	ok(game.merges == 1, "조합 횟수")
	ok(not game.craft(idx), "재료가 없으면 실패")
	ok(game.unit_by_uid(spare.uid).size() > 0, "실패해도 아무것도 소비하지 않는다")
	# 같은 장수 3명
	fresh()
	for i in range(3):
		put(31)
	var idx3 := -1
	for i in range(R.RECIPES.size()):
		if R.RECIPES[i].result == 44:
			idx3 = i
	ok(game.craft(idx3) and game.owned_count(44) == 1 and game.units.size() == 1, "같은 흔함 3명 조합")

func test_sell_and_train() -> void:
	fresh()
	var u := put(16)
	u.investment = 60
	game.gold = 0
	ok(game.sell(u.uid), "판매 성공")
	ok(game.gold == 42, "투입 금화의 70%%를 돌려준다 (%d)" % game.gold)
	game.gold = 1000
	var c0: int = game.upgrade_cost(0)
	ok(game.train(0) and game.upgrades[0] == 1 and game.gold == 1000 - c0, "훈련")
	ok(game.upgrade_cost(0) > c0, "훈련 비용이 오른다")
	var v := put(24)
	ok(is_equal_approx(game.damage_mult(v, []), 1.1), "흔함 공격력 +10%")
	var w := put(9)
	ok(is_equal_approx(game.damage_mult(w, []), 1.0), "전설은 병졸 훈련의 영향을 받지 않는다")
	game.upgrades[3] = 10
	ok(not game.train(3), "소환 운 최대치를 넘지 않는다")

func test_gamble_and_challenge() -> void:
	fresh()
	game.jade = 0
	ok(not game.gamble(0), "보옥 없으면 점괘 실패")
	game.jade = 12
	ok(game.gamble(2), "전설 점괘")
	ok(game.jade == 0 and [9, 10, 11].has(game.units[-1].id), "전설 점괘는 전설 장수")
	game.gold = 30
	ok(game.gamble(3) and game.gambles == 2, "군자금 점괘")
	ok([0, 30, 60, 120].has(game.gold), "군자금 점괘 결과 (%d)" % game.gold)
	ok(not game.challenge(1), "잠긴 도전은 못 부른다")
	game.wave = 1
	ok(game.challenge(0), "도전 보스 호출")
	ok(not game.challenge(0), "재정비 중에는 다시 못 부른다")
	var boss: Dictionary = game.enemies[-1]
	ok(boss.kind == "side", "도전 보스가 길에 나온다")
	var j: int = game.jade
	game.hurt(boss, boss.hp + 1, null, false, false)
	ok(game.jade == j + int(D.CHALLENGES[0].jade) and game.challenge_kills == 1, "도전 보상")

func test_missions() -> void:
	fresh()
	for id in [0, 1, 2]:
		put(id)
	var j: int = game.jade
	game.check_missions()
	ok(game.missions_done.has("oath"), "도원결의 달성")
	ok(game.missions_done.has("rare"), "희귀 보유 달성")
	ok(game.jade > j, "미션 보옥 보상")
	var again: int = game.jade
	game.check_missions()
	ok(game.jade == again, "미션 보상은 한 번만")

func test_losses() -> void:
	fresh(1)
	for i in range(game.enemy_cap()):
		game.spawn_enemy("grunt", 0)
	game.step(0.01)
	ok(game.state == "result" and not game.result.won, "적이 한도에 닿으면 패배")
	fresh(1)
	for i in range(5):
		game.begin_wave()
	ok(game.boss_alive(), "5진에 적장")
	ok(game.spawn_left > 0, "적장과 함께 호위병")
	game.enemies = game.enemies.filter(func(e): return e.kind == "boss")
	game.spawn_left = 0
	for i in range(int(game.boss_time / 0.5) + 2):
		game.step(0.5)
		if game.state != "play":
			break
	ok(game.state == "result" and String(game.result.reason).find("제한 시간") >= 0, "적장 시간 초과 패배")
	fresh(0)
	game.wave = 29
	game.begin_wave()
	var b: Dictionary = game.enemy_by_uid(game.boss_uid)
	game.hurt(b, b.hp + 1, null, false, false)
	ok(game.state == "result" and game.result.won, "30진 적장을 잡으면 승리")

func test_hud_input() -> void:
	fresh()
	await draw_hud()
	var gold: int = game.gold
	click(Vector2(378, 700))
	ok(game.units.size() == 1 and game.gold == gold - R.SUMMON_COST, "소환 버튼 클릭")
	key(KEY_U)
	ok(game.hud.window == "train", "U키로 훈련 창")
	await draw_hud()
	key(KEY_ESCAPE)
	ok(game.hud.window == "", "Esc로 창 닫기")
	key(KEY_SPACE)
	ok(game.units.size() == 2, "Space로 소환")
	game.paused = true
	key(KEY_SPACE)
	ok(game.units.size() == 2, "일시정지 중에는 소환되지 않는다")
	key(KEY_P)
	ok(not game.paused, "P로 일시정지 해제")
	game.go_title()
	await draw_hud()
	key(KEY_3)
	key(KEY_ENTER)
	ok(game.state == "play" and game.diff == 2, "타이틀에서 난이도 고르고 출진")

func test_draw() -> void:
	# 모든 화면을 한 번씩 그려 오류가 없는지 확인
	fresh()
	for id in [24, 9, 15, 201, 300]:
		put(id)
	game.select_all()
	for w in ["train", "gamble", "challenge", "mission", "book", ""]:
		game.hud.window = w
		await draw_hud()
	game.selection.clear()
	game.selected = -1
	await draw_hud()
	game.paused = true
	await draw_hud()
	game.paused = false
	game.end_game(false, "테스트")
	game.hud.result_t = 2.0
	await draw_hud()
	game.go_title()
	for page in ["main", "help", "book"]:
		game.hud.title_page = page
		await draw_hud()
	ok(true, "모든 화면 그리기")
