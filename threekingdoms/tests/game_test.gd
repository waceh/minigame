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
	test_bench_and_altar()
	test_convenience()
	test_traits_and_synergy()
	test_boons()
	test_awaken()
	test_run_modes()
	test_hints()
	await test_storage()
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
	ok(R.DATA.size() == 76, "장수는 76명")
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
	ok(game.units.size() == game.MAX_UNITS, "전장 한도 %d" % game.MAX_UNITS)
	ok(game.summon() and game.bench.size() == 1 and game.units.size() == game.MAX_UNITS, "전장이 가득 차면 보관소로 소환")
	for i in range(150):
		game.summon()
	ok(game.bench.size() == 151, "보관소는 한도가 없다 (%d)" % game.bench.size())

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

func test_bench_and_altar() -> void:
	fresh()
	var a := put(24)
	var b := put(24)
	var c := put(25)
	var d := put(16)
	game.selection = [a.uid, b.uid]
	game.selected = a.uid
	ok(game.bench_store_selected() == 2 and game.units.size() == 2 and game.bench.size() == 2, "고른 장수를 병영으로")
	ok(game.selection.is_empty(), "보관하면 선택에서 빠진다")
	ok(game.owned_count(24) == 2, "병영 장수도 보유 수에 들어간다")
	ok(game.bench_store_rank(0) == 1 and game.bench.size() == 3, "흔함 모두 보관")
	ok(not game.altar_toggle(-5), "없는 장수는 못 올린다")
	ok(game.altar_toggle(a.uid) and game.altar_toggle(b.uid), "윤회단에 올리기")
	game.bench_store([d.uid])
	ok(not game.altar_toggle(d.uid), "다른 등급은 같이 못 올린다")
	ok(game.altar_spin().is_empty(), "셋이 안 되면 못 돌린다")
	ok(game.altar_toggle(c.uid) and game.altar.size() == 3, "셋 채움")
	var invest := int(a.investment) + int(b.investment) + int(c.investment)
	var res: Dictionary = game.altar_spin()
	ok(not res.is_empty() and game.altar.is_empty(), "돌리기")
	ok(game.bench.size() == 2 and game.any_unit(res.uid).investment == invest, "셋이 하나가 되어 병영에 들어온다")
	ok([0, 1].has(int(res.rank)) and R.data(res.id).rank == res.rank, "같은 등급 또는 한 단계 위 (%d)" % res.rank)
	# 확률 확인
	var ups := 0
	for i in range(2000):
		game.bench.clear()
		game.altar.clear()
		for k in range(3):
			var u: Dictionary = game.make_unit(30, Vector2.ZERO)
			game.bench.append(u)
		game.altar_auto()
		if int(game.altar_spin().rank) == 1:
			ups += 1
	ok(ups > 160 and ups < 330, "흔함 윤회 상승 확률 약 12%% (%d/2000)" % ups)
	ok(game.bench_deploy(game.bench[0].uid) and game.bench.is_empty() and game.units.size() == 1, "출전")
	# 병영 재료로 조합
	fresh()
	for i in range(3):
		put(31)
	game.bench_store(game.units.map(func(u): return u.uid))
	var idx3 := -1
	for i in range(R.RECIPES.size()):
		if R.RECIPES[i].result == 44:
			idx3 = i
	ok(game.craft(idx3) and game.bench.is_empty() and game.owned_count(44) == 1 and game.units.size() == 1, "병영 장수로 조합하면 필드로 나온다")
	ok(game.bench_store([game.units[0].uid]) == 1 and game.altar_auto() == false, "희귀 이상 혼자로는 자동 채우기 안 됨")
	# 모두 돌리기: 흔함 10명(1명 잠금) + 안흔함 3명 → 흔함 9명을 셋씩 3번, 안흔함과 잠근 장수는 그대로
	fresh()
	game.bench.clear()
	game.altar.clear()
	for k in range(10):
		game.bench.append(game.make_unit(30 if k % 2 == 0 else 24, Vector2.ZERO))
	for k in range(3):
		game.bench.append(game.make_unit(int(R.SUMMON_POOLS[1][0]), Vector2.ZERO))
	var keep: int = game.bench[0].uid
	var rs: Array = game.altar_spin_all([keep])
	ok(rs.size() == 3 and game.altar.is_empty(), "모두 돌리기: 흔함 9명을 셋씩 3번 (%d)" % rs.size())
	ok(game.bench.size() == 1 + 3 + 3 and game.any_unit(keep).size() > 0, "잠근 장수와 다른 등급은 남고 결과 셋이 들어온다 (%d)" % game.bench.size())
	ok(rs.all(func(r): return [0, 1].has(int(r.rank))), "결과는 흔함 또는 안흔함")
	ok(game.exec(0, ["spin_all", []]), "명령으로도 모두 돌리기")
	game.bench.clear()
	ok(game.altar_spin_all().is_empty(), "장수가 없으면 모두 돌리기 안 됨")

func test_convenience() -> void:
	fresh()
	game.save.goal = -1
	put(24)
	put(24)
	put(24)
	game.refresh_ready()
	ok(game.ready_map.size() == 1, "조합할 수 있는 기준 장수 하나에 화살표")
	var uid: int = game.ready_map.keys()[0]
	var u: Dictionary = game.unit_by_uid(uid)
	click(game.field_to_screen(u.pos + Vector2(0, -86)))
	ok(game.units.size() == 1 and game.units[0].id == 40, "화살표를 누르면 바로 조합")
	# 목표 장수
	game.set_goal(209)
	game.refresh_ready()
	ok(game.goal_rows.size() >= 3 and game.goal_progress < 0.5, "목표 재료 목록 (%d줄)" % game.goal_rows.size())
	var p0: float = game.goal_progress
	var liu := put(0)
	game.refresh_ready()
	ok(game.goal_progress > p0 and game.goal_need.has(0), "재료를 가지면 진행도가 오르고 찜해 둔다 (%.2f)" % game.goal_progress)
	put(101)
	put(302)
	game.refresh_ready()
	ok(game.ready_map.has(liu.uid) and R.RECIPES[game.ready_map[liu.uid]].result == 209, "목표 조합이 화살표에 먼저 뜬다")
	# 판매 확인
	game.select_only(liu.uid)
	ok(not game.sell_selected() and not game.unit_by_uid(liu.uid).is_empty(), "귀한 장수는 한 번 더 물어본다")
	ok(game.sell_selected() and game.unit_by_uid(liu.uid).is_empty(), "두 번 누르면 판다")
	game.set_goal(209)
	ok(game.goal_id() == -1, "같은 목표를 다시 누르면 해제")
	# 잠금
	var k := put(38)
	game.select_only(k.uid)
	game.toggle_lock()
	ok(not game.sell_selected() and not game.sell_selected(), "잠근 장수는 두 번 눌러도 못 판다")
	game.toggle_lock()
	ok(game.sell_selected(), "잠금을 풀면 판다")
	# 잠근 장수는 자동 채우기에서 빠진다
	var bs: Array = []
	for i in range(3):
		bs.append(put(30))
	game.bench_store([bs[0].uid, bs[1].uid, bs[2].uid])
	game.locked[bs[0].uid] = true
	ok(not game.exec(0, ["altar_auto", game.locked.keys()]), "잠근 장수를 빼면 셋이 안 된다")
	game.locked.clear()
	ok(game.exec(0, ["altar_auto", []]) and game.altar.size() == 3, "잠금을 풀면 자동 채우기")
	ok(R.LEGENDS.size() == 9 and game.altar_pool(3) == R.LEGENDS, "윤회단 전설은 9명 모두")

func test_traits_and_synergy() -> void:
	fresh()
	ok(D.WAVE_TRAITS.size() == 30, "30진 모두 구성이 있다")
	var seen := {}
	for w in range(1, 31):
		for n in range(60):
			seen[D.trait_for(w, n)] = true
	ok(seen.has("armor") and seen.has("swift") and seen.has("healer") and seen.has("brute"), "네 병종이 모두 나온다")
	var shield := put(24)
	var archer := put(26)
	ok(R.is_melee(24) and not R.is_melee(26), "근접 24 · 원거리 26")
	game.wave = 3
	var e: Dictionary = game.spawn_enemy("grunt", 0)
	e.trait = "armor"
	var hp0: float = e.hp
	game.hurt(e, 10.0, archer, false, false)
	ok(absf(hp0 - e.hp - 5.0) < 0.01, "방패병은 원거리 피해 절반")
	game.hurt(e, 10.0, shield, false, false)
	ok(absf(hp0 - e.hp - 15.0) < 0.01, "근접은 그대로")
	var s2: Dictionary = game.spawn_enemy("grunt", 0)
	s2.trait = "swift"
	s2.slow = 2.0
	var d0: float = s2.d
	game.update_enemies(0.1)
	ok(absf(s2.d - d0 - s2.spd * 0.1) < 0.01, "기병은 둔화가 듣지 않는다")
	var b: Dictionary = game.spawn_enemy("grunt", 0)
	b.trait = "brute"
	b.stun = 2.0
	game.update_enemies(0.05)
	ok(b.stun == 0.0, "거한은 기절하지 않는다")
	var h: Dictionary = game.spawn_enemy("grunt", 0)
	h.trait = "healer"
	h.heal_cd = 0.01
	e.pos = h.pos
	var before: float = e.hp
	game.update_enemies(0.02)
	ok(e.hp > before, "주술사는 주변 적을 회복한다")
	# 결속
	fresh()
	put(0)
	put(1)
	put(301)
	var c: Array = game.synergy_counts()
	ok(c == [3, 0, 0] and game.synergy_tiers(c) == [1, 0, 0] and game.synergy_tiers([7, 5, 2]) == [3, 2, 0], "결속 단계 (%s)" % str(c))
	put(0)
	put(2)
	put(24)
	ok(game.synergy_counts() == c, "희귀 미만과 겹치는 장수는 세지 않는다")
	put(101)
	ok(game.synergy_counts()[0] == 4, "같은 이름이라도 등급이 다르면 따로 센다")

func test_boons() -> void:
	fresh()
	game.wave = 2
	game.begin_wave()
	ok(game.offers.size() == 1 and game.offers[0].size() == 3, "3진에 카드 셋")
	var hand: Array = game.offers[0]
	ok(hand[0] != hand[1] and hand[1] != hand[2] and hand[0] != hand[2], "서로 다른 카드")
	ok(not game.exec(0, ["boon", 5]), "없는 칸은 못 고른다")
	ok(game.exec(0, ["boon", 1]) and game.offers.is_empty() and game.boon(hand[1]) == 1, "카드를 고르면 남는다")
	game.boons = {"ration": 1, "wall": 2, "drill": 1}
	ok(game.summon_cost() == 17, "군량 보급: 소환 17금")
	ok(game.enemy_cap() == int(D.DIFFS[1].cap) + 16, "성벽 보수: 한도 +16")
	ok(game.upgrade_cost(0) == int(round(30 * 0.75)), "조련: 훈련비 -25%")
	game.boons = {}
	game.offers = [["seal", "draft", "heir"]]
	var j: int = game.jade
	game.pick_boon(0)
	ok(game.jade == j + 6, "옥새 조각: 보옥 +6")
	game.offers = [["draft", "seal", "heir"]]
	var nb: int = game.bench.size()
	game.pick_boon(0)
	ok(game.bench.size() == nb + 4, "징병령: 병영에 흔함 넷")
	game.offers = [["heir", "seal", "draft"]]
	game.pick_boon(0)
	ok(game.bench[-1].rank == 2, "명문가의 후예: 희귀 하나")
	# 다 모은 카드는 다시 안 나온다
	for id in D.BOONS:
		if int(D.BOONS[id].max) < 9:
			game.boons[id] = int(D.BOONS[id].max)
	game.offers.clear()
	game.deal_offer(0)
	var ok_all := true
	for id in game.offers[0]:
		if int(D.BOONS[id].max) < 9:
			ok_all = false
	ok(ok_all, "최대로 모은 카드는 빠진다")
	# 화면 흐름: 혼자 할 때 카드가 오면 창이 열리고 멈춘다 → 1키로 고르면 다시 흐른다
	fresh()
	game.wave = 7
	game.begin_wave()
	ok(game.hud.window == "boon" and game.paused, "카드 창이 열리고 멈춘다")
	key(KEY_1)
	ok(game.offers.is_empty() and not game.paused and game.hud.window == "" and game.boons.size() == 1, "1키로 고르면 닫히고 다시 흐른다")
	game.wave = 12
	game.begin_wave()
	key(KEY_ESCAPE)
	ok(game.offers.size() == 1 and not game.paused and game.hud.window == "", "나중에 고르기")
	key(KEY_T)
	ok(game.hud.window == "boon" and game.paused, "T로 다시 연다")

func test_awaken() -> void:
	fresh()
	var t := put(209)
	game.jade = 20
	ok(not game.can_awaken(t), "전설이 없으면 각성 못 한다")
	put(10)
	ok(not game.can_awaken(t), "다른 진영 전설은 안 된다")
	var leg := put(12)
	ok(game.can_awaken(t), "같은 진영 전설과 보옥이 있으면 된다")
	var d0: float = game.damage_mult(t, [])
	ok(game.exec(0, ["awaken", t.uid]) and t.awk and game.jade == 20 - game.AWAKEN_JADE and game.unit_by_uid(leg.uid).is_empty(), "각성: 전설과 보옥을 바친다")
	ok(absf(game.damage_mult(t, []) - d0 * game.AWAKEN_DMG) < 0.001, "각성하면 공격력이 오른다")
	ok(not game.exec(0, ["awaken", t.uid]), "두 번 각성은 없다")
	game.check_missions()
	ok(game.missions_done.has("awaken"), "각성 미션")
	var weak := put(9)
	ok(not game.exec(0, ["awaken", weak.uid]), "초월이 아니면 각성 못 한다")

func click_btn(pos: Vector2, button: int = MOUSE_BUTTON_LEFT) -> void:
	for pressed in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = button
		ev.pressed = pressed
		ev.position = pos
		game._input(ev)

func test_storage() -> void:
	fresh()
	game.gold = 99999
	# 흔함 자동 보관
	ok(game.exec(0, ["auto_store", true]) and game.auto_store, "흔함 자동 보관 켜기")
	for i in range(30):
		game.summon()
	var commons_on_field: int = game.units.filter(func(u): return int(u.rank) == 0).size()
	var commons_in_store: int = game.bench.filter(func(u): return int(u.rank) == 0).size()
	ok(commons_on_field == 0 and commons_in_store > 0, "흔함은 보관소로 (보관 %d)" % commons_in_store)
	ok(game.bench.filter(func(u): return int(u.rank) > 0).is_empty(), "안흔함 이상은 전장으로")
	game.exec(0, ["auto_store", false])
	var nb: int = game.bench.size()
	for i in range(3):
		game.summon()
	ok(game.bench.size() == nb, "끄면 다시 전장으로")
	# 보관소 자리 순서: 높은 등급 먼저, 같은 장수끼리
	fresh()
	for id in [24, 16, 24, 25, 0, 24]:
		var u: Dictionary = put(id)
		game.bench_store([u.uid])
	var order: Array = game.store_order(game.bench).map(func(u): return int(u.id))
	ok(int(R.data(order[0]).rank) >= int(R.data(order[order.size() - 1]).rank), "보관소는 높은 등급 먼저 (%s)" % str(order))
	var first := order.find(24)
	ok(order.slice(first, first + 3) == [24, 24, 24], "같은 장수는 붙어 있다")
	var slots: Dictionary = game.store_slots(0)
	ok(slots.size() == game.bench.size(), "보관소 자리")
	var tiles: Array = game.store_tiles(0)
	ok(tiles.size() == 4, "같은 장수는 한 칸에 (%d칸)" % tiles.size())
	var b0: Dictionary = game.store_order(game.bench)[first]
	ok(slots[b0.uid] == slots[game.store_order(game.bench)[first + 2].uid], "같은 장수는 같은 자리")
	# 보관소에서 고르기
	game.select_store_at(slots[b0.uid] + Vector2(0, -30), false, false)
	ok(game.selection == [b0.uid] and game.selection_in_store(), "보관소 칸 클릭: 한 명")
	game.select_store_at(slots[b0.uid] + Vector2(0, -30), true, false)
	ok(game.selection.size() == 2, "Shift 클릭: 한 명 더")
	game.select_store_at(slots[b0.uid] + Vector2(0, -30), false, true)
	ok(game.selection.size() == 3, "더블클릭: 같은 장수 모두")
	game.box_select_store(Rect2(0, 0, 1280, 560), false)
	ok(game.selection.size() == game.bench.size(), "보관소 드래그 고르기")
	ok(not game.any_unit(game.selected).is_empty(), "고른 보관소 장수 정보")
	# 전장으로 출전 (우클릭한 곳 근처)
	game.select_store_at(slots[b0.uid] + Vector2(0, -30), false, false)
	var target := Vector2(300, 400)
	ok(game.exec(0, ["deploy", [b0.uid], target.x, target.y]), "보관소 → 전장")
	var dep: Dictionary = game.unit_by_uid(b0.uid)
	ok(not dep.is_empty() and dep.anchor.distance_to(target) < 160, "우클릭한 곳으로 나온다")
	ok(game.selection == [b0.uid] and not game.selection_in_store(), "나온 장수가 계속 선택된다")
	game.store_or_deploy()
	ok(game.bench_index(b0.uid) >= 0, "V: 전장 → 보관소")
	game.selection = [b0.uid]
	game.selected = b0.uid
	game.store_or_deploy()
	ok(game.unit_index(b0.uid) >= 0, "V: 보관소 → 전장")
	# 보관소 장수 판매
	var cheap: Dictionary = game.store_order(game.bench).back()
	var g0: int = game.gold
	game.selection = [cheap.uid]
	game.selected = cheap.uid
	ok(game.sell_selected() and game.gold > g0 and game.bench_index(cheap.uid) < 0, "보관소 장수 판매")
	# 조합 화살표: 기준 장수가 보관소에만 있어도
	fresh()
	for i in range(3):
		var u2: Dictionary = put(24)
		game.bench_store([u2.uid])
	game.refresh_ready()
	var arrow := -1
	for uid in game.ready_map:
		if game.bench_index(uid) >= 0:
			arrow = uid
	ok(arrow >= 0, "보관소 장수에도 조합 화살표")
	var at: Vector2 = game.store_slots(0)[arrow]
	ok(game.ready_at(at + Vector2(0, -86), true) == arrow, "보관소 화살표 누르기")
	# 화면: Tab으로 보관소, 남의 칸 아님
	game.toggle_store_view()
	ok(game.viewing_store() and not game.spectating() and game.quad_rect(2).size.x == 1280, "Tab: 보관소 크게 보기")
	ok(game.my_quad_at(Vector2(640, 300)) == 2, "보관소 칸 누르기")
	# 마우스: 보관소 장수를 고르고 전장에 우클릭
	game.hud.window = ""
	var su: Dictionary = game.bench[0]
	var sp: Vector2 = game.field_to_screen(game.store_slots(0)[su.uid] + Vector2(0, -30), 2)
	click(sp)
	ok(game.selection.has(su.uid), "마우스로 보관소 장수 고르기")
	game.toggle_zoom()
	ok(not game.zoom and game.quad_rect(0).size.x == 640 and game.quad_rect(2).position.y > game.quad_rect(0).position.y, "작게 보기: 전장 위, 보관소 아래")
	click_btn(game.field_to_screen(Vector2(640, 300), 0), MOUSE_BUTTON_RIGHT)
	ok(game.unit_index(su.uid) >= 0, "전장에 우클릭하면 출전")
	game.selection = [su.uid]
	game.selected = su.uid
	click_btn(game.field_to_screen(Vector2(640, 300), 2), MOUSE_BUTTON_RIGHT)
	ok(game.bench_index(su.uid) >= 0, "보관소에 우클릭하면 보관")
	game.toggle_zoom()
	await draw_hud()
	ok(true, "보관소 화면 그리기")
	# 종류가 40을 넘으면 쪽으로 나눈다
	fresh()
	for id in R.DATA.keys().slice(0, 45):
		game.gift_unit(id)
	game.gift_unit(24)
	ok(game.store_pages(0) == 2 and game.store_tiles(0).size() == 40, "40종이 넘으면 다음 쪽")
	game.store_turn_page(1)
	ok(game.store_tiles(0).size() == 5, "다음 쪽에 나머지")
	game.store_turn_page(1)
	ok(game.store_page == 0, "쪽 넘기기는 돈다")
	# 윤회단: 칸을 누르면 그 장수 하나씩
	game.hud.activate("altar_group", 24, true)
	game.hud.activate("altar_group", 24, true)
	ok(game.altar.size() == 2 and game.any_unit(game.altar[0]).id == 24 and game.any_unit(game.altar[1]).id == 24, "윤회단: 같은 장수 칸에서 하나씩")
	game.toggle_store_view()
	await draw_hud()
	ok(true, "많은 보관소 그리기")

func test_hints() -> void:
	game.new_game(1)
	game.save["hints"] = {}
	game.hud.toasts.clear()
	game.hud.window = ""
	game.wave = 8
	game.hud.check_hints()
	var n: int = game.hud.toasts.filter(func(t): return String(t.text).begins_with("도움말")).size()
	ok(n == 1, "첫 안내는 하나씩 (%d)" % n)
	var seen: int = game.save.hints.size()
	game.hud.check_hints()
	ok(game.save.hints.size() == seen, "앞 안내가 떠 있으면 다음 안내를 미룬다")
	game.hud.toasts.clear()
	game.hud.check_hints()
	ok(game.save.hints.size() == seen + 1, "앞 안내가 사라지면 다음 안내")
	var keys: Array = game.save.hints.keys()
	game.hud.toasts.clear()
	for k in keys:
		ok(not game.hud.hint(k, "x"), "본 안내는 다시 뜨지 않는다 " + k)

func test_run_modes() -> void:
	# 이어하기: 저장한 판을 그대로 되살린다
	fresh()
	game.run_path = "user://tk_run_test.dat"
	game.clear_run()
	for id in [24, 9, 209]:
		put(id)
	game.bench.append(game.make_unit(30, Vector2.ZERO))
	game.wave = 11
	game.gold = 777
	game.jade = 9
	game.boons = {"spear": 2}
	game.upgrades = [3, 2, 1, 0]
	game.units[2].awk = true
	var e: Dictionary = game.spawn_enemy("grunt", 0)
	e.trait = "healer"
	var kept: int = game.units[0].uid
	game.locked[kept] = true
	game.save_run()
	var info: Dictionary = game.run_info()
	ok(int(info.get("wave", 0)) == 11, "판을 저장한다")
	var draws: Array = []
	for i in range(5):
		draws.append(game.rng.randi())
	fresh()
	game.run_path = "user://tk_run_test.dat"
	ok(game.locked.is_empty(), "새 판에는 잠금이 없다")
	var games0 := int(game.save.games)
	ok(game.resume_run(), "이어하기")
	ok(int(game.save.games) == games0, "이어하기는 판 수를 늘리지 않는다")
	ok(game.locked.size() == 1 and game.locked.has(kept), "잠금이 그대로")
	var old: Dictionary = game.run_info()
	old.erase("locked")
	old.erase("kills_saved")
	ok(game.resume_run(old) and game.wave == 11 and game.locked.is_empty(), "예전 버전에서 저장한 판도 열린다")
	ok(game.resume_run(info), "다시 이어하기")
	ok(game.wave == 11 and game.gold == 777 and game.jade == 9 and game.units.size() == 3 and game.bench.size() == 1, "진·금화·보옥·부대·병영이 그대로")
	ok(game.boon("spear") == 2 and game.upgrades == [3, 2, 1, 0] and game.units[2].awk, "강화·훈련·각성이 그대로")
	ok(game.enemies.size() == 1 and game.enemies[0].trait == "healer" and game.enemy_by_uid(game.enemies[0].uid) == game.enemies[0], "적도 그대로")
	ok(game.units[0].pos is Vector2, "위치는 Vector2로")
	var again: Array = []
	for i in range(5):
		again.append(game.rng.randi())
	ok(again == draws, "난수도 이어진다")
	ok(game.paused, "이어하면 멈춘 채로 시작")
	game.paused = false
	game.end_game(false, "test")
	ok(game.run_info().is_empty(), "판이 끝나면 이어하기는 지운다")
	# 누적 처치 수: 무한 진격으로 두 번 끝나도(중간에 이어하기를 해도) 한 번만 센다
	fresh()
	game.run_path = "user://tk_run_test.dat"
	var total0 := int(game.save.kills)
	game.wave = game.WAVES
	game.kills = 1000
	game.end_game(true)
	ok(int(game.save.kills) == total0 + 1000, "이기면 처치 수를 더한다")
	ok(game.continue_endless(), "무한 진격으로 이어 간다")
	game.save_run()
	ok(game.resume_run(), "무한 진격 이어하기")
	game.paused = false
	game.kills = 1100
	game.end_game(false, "test")
	ok(int(game.save.kills) == total0 + 1100, "무한 진격 뒤에는 늘어난 만큼만 더한다")
	# 무한 진격
	fresh()
	game.wave = 30
	game.end_game(true)
	ok(game.continue_endless() and game.state == "play" and game.endless, "평정 뒤 무한 진격")
	game.begin_wave()
	ok(game.wave == 31 and D.chapter_index(31) == 0, "31진부터 장을 다시 돈다")
	for i in range(4):
		game.begin_wave()
	var boss: Dictionary = game.any_boss()
	ok(game.wave == 35 and not boss.is_empty(), "35진 적장")
	game.hurt(boss, boss.hp + 1, null, false, false)
	ok(game.state == "play", "무한 진격에서는 적장을 잡아도 계속")
	game.wave_time = 0.0
	game.spawn_left = 0
	game.update_wave(0.01)
	ok(game.wave == 36, "다음 진이 이어진다")
	ok(game.boon_wave(38) and not game.boon_wave(36), "무한 진격에도 카드")
	# 주간 도전
	fresh()
	game.new_game(2, [], 0, true)
	ok(game.week_mod == game.week_id % D.WEEKLY.size() and game.diff == 1, "주간 도전은 보통 난이도 · 주마다 규칙")
	var first: int = game.rng.randi()
	game.new_game(0, [], 0, true)
	ok(game.rng.randi() == first or game.week_mod == 2, "같은 주에는 같은 시작 난수")
	game.week_mod = 1
	ok(game.summon_cost() == 25, "궁핍한 주: 소환 25금")
	game.week_mod = 3
	ok(game.boon_wave(6) and game.boon_wave(9), "카드의 주: 3진마다")
	game.week_mod = 0
	var sw := 0
	for n in range(100):
		if game.enemy_trait(2, n) == "swift":
			sw += 1
	ok(sw >= 25, "기병의 주: 기병이 섞인다 (%d)" % sw)
	game.week_mod = -1
	game.clear_run()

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
	ok(game.jade == 0 and R.LEGENDS.has(game.units[-1].id), "전설 점괘는 전설 장수")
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
	for w in ["train", "gamble", "challenge", "mission", "bench", "book", ""]:
		game.hud.window = w
		await draw_hud()
	# 병영과 윤회 연출
	game.bench_store([game.units[0].uid])
	for i in range(3):
		game.bench.append(game.make_unit(30, Vector2.ZERO))
	game.altar_auto()
	game.hud.window = "bench"
	await draw_hud()
	game.hud.spin_altar()
	for t in [0.5, 1.2, 2.0]:
		game.hud.altar_fx.t = t
		await draw_hud()
	game.hud.window = ""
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
