extends SceneTree
# 헤드리스 검증: 모든 섹터·보스·아케이드를 시뮬레이션해 런타임 오류와 진행을 확인한다.

func _initialize():
	call_deferred("run")

func step(game, seconds: float, god := true):
	for i in range(int(seconds * 60)):
		if god: game.invincible = 1.0
		game.update_game(1.0 / 60.0)

func run():
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	game.sfx.muted = true
	game.save.cleared = 0
	assert(game.mode == "title")

	# 웨이브 생성과 격추 점수
	game.arcade = false
	game.sector = 0
	game.start_game()
	assert(game.mode == "playing" and game.lives == 3 + game.upgrade_level("armor"))
	game.wave_i = 0
	game.spawn_wave(game.sector_def().waves[0])
	assert(game.enemies.size() == 12)
	var e = game.enemies[0]
	e.state = "form"
	e.p = Vector2(240, 300)
	var before = game.score
	game.damage_enemy(e, 5.0)
	assert(game.enemies.size() == 11 and game.score > before)

	# 아이템
	game.collect({"kind": "P", "val": 1})
	assert(game.power == 2 + game.upgrade_level("power"))
	game.collect({"kind": "S", "val": 1})
	assert(game.shield)
	game.invincible = 0
	game.hit_player()
	assert(not game.shield and game.lives == 3 + game.upgrade_level("armor"), "보호막이 한 번 막아야 한다")
	game.invincible = 0
	game.hit_player()
	assert(game.lives == 2 + game.upgrade_level("armor"))
	game.hit_player()
	assert(game.lives == 2 + game.upgrade_level("armor"), "무적 시간 중 중복 피해 금지")
	var bombs_before = game.bombs
	game.dead_t = 0
	game.use_bomb()
	assert(game.bombs == bombs_before - 1 and game.bullets.is_empty())

	# 각 섹터를 무적 상태로 끝까지 진행: 웨이브 → 경고 → 보스 → 클리어
	for s in range(5):
		game.arcade = false
		game.sector = s
		game.start_game()
		var guard := 0
		while game.mode != "clear" and guard < 60 * 400:
			guard += 1
			game.invincible = 1.0
			# 플레이어 화력을 올려 빠르게 진행
			game.power = 5
			game.update_game(1.0 / 60.0)
			if game.boss != null and not game.boss.enter and guard % 30 == 0:
				game.damage_boss(game.boss.max * 0.02, game.boss.p)
		assert(game.mode == "clear", "섹터 %d 클리어 실패 (mode=%s wave=%d)" % [s, game.mode, game.wave_i])
		assert(game.bullets.size() < 450)
		print("sector %d cleared in %.0fs score %d" % [s, guard / 60.0, game.score])

	# 아케이드: 보스 주기 포함 무적 진행
	game.begin_arcade()
	var g2 := 0
	while game.arcade_wave < 7 and g2 < 60 * 400:
		g2 += 1
		game.invincible = 1.0
		game.power = 5
		game.update_game(1.0 / 60.0)
		if game.boss != null and not game.boss.enter and g2 % 30 == 0:
			game.damage_boss(game.boss.max * 0.03, game.boss.p)
	assert(game.arcade_wave >= 7, "아케이드 진행 실패: wave %d" % game.arcade_wave)

	# 무적 없이 게임오버까지
	game.begin_arcade()
	var g3 := 0
	while game.mode != "gameover" and g3 < 60 * 600:
		g3 += 1
		game.update_game(1.0 / 60.0)
	assert(game.mode == "gameover", "게임오버 미발생")
	print("PASS: waves, scoring, items, shield, bomb, 5 sectors + bosses, arcade, game over")
	quit()
