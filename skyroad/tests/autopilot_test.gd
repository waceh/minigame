extends SceneTree

# 간단한 자동 조종으로 모든 코스를 실제 물리·연료·산소 조건에서 완주할 수 있는지 확인한다.
const Main = preload("res://main.tscn")
const Track = preload("res://scripts/track.gd")

func _initialize() -> void:
	call_deferred("run_test")

func safe(game, row: int, lane: int) -> bool:
	var t: int = game.track.tile_at(game.level, row, lane)
	return t != Track.Tile.GAP and t != Track.Tile.HAZARD

func run_test() -> void:
	var game = Main.instantiate()
	root.add_child(game)
	for level in game.track.level_count():
		game.level = level
		game._start()
		game.skip_story = true
		var frames := 0
		print("start course %d" % level)
		while game.mode == "playing" and frames < 60 * 400:
			frames += 1
			var row := int(floor(-game.player_z / 4.0))
			var lane := clampi(int(round(game.player_x / 4.0)) + 2, 0, 4)
			# 앞 6줄 안에서 가장 오래 안전한 차선을 고른다
			var best := lane
			var best_score := -999.0
			for cand in 5:
				var score := 0.0
				for ahead in range(1, 7):
					if safe(game, row + ahead, cand): score += 1.0
					else: break
				var pad: int = game.track.tile_at(level, row + 2, cand)
				if pad == Track.Tile.OXYGEN and game.oxygen < 80: score += 2.0
				if pad == Track.Tile.FUEL and game.fuel < 80: score += 2.0
				score -= absf(cand - lane) * 0.6
				# 지나가는 차선도 가까운 두 줄은 안전해야 한다
				var lo := mini(cand, lane)
				var hi := maxi(cand, lane)
				for mid in range(lo, hi + 1):
					for ahead in range(0, 3):
						if not safe(game, row + ahead, mid): score -= 5.0
				if score > best_score:
					best_score = score
					best = cand
			var target_x: float = (best - 2) * 4.0
			game.touch_steer = clampf((target_x - game.player_x) * 0.8, -1.0, 1.0)
			var next_row := int(floor((-game.player_z + game.speed * 0.1 + 1.5) / 4.0))
			var hz_row := int(floor((-game.player_z + game.speed * 0.2 + 1.0) / 4.0))
			var t_hz: int = game.track.tile_at(level, hz_row, lane)
			game.touch_jump = not safe(game, next_row, lane) or t_hz == Track.Tile.HAZARD
			for ahead in range(0, 6):
				if game.track.tile_at(level, row + ahead, lane) == Track.Tile.BOOST: game.touch_jump = false
			var clear_ahead := true
			for ahead in range(1, 9):
				if not safe(game, row + ahead, lane): clear_ahead = false
			game.touch_fast = game.speed < 26.0
			game.touch_brake = false
			game._physics_process(1.0 / 60.0)
		if game.mode != "clear" and game.mode != "complete":
			var lr := int(-game.player_z / 4.0)
			var dump := ""
			for rr in range(lr - 4, lr + 2):
				var line := ""
				for ln in 5: line += str(game.track.tile_at(level, rr, ln))
				dump += "%d:%s " % [rr, line]
			print("x=%.1f y=%.2f %s" % [game.player_x, game.player_y, dump])
			push_error("Course %d failed: %s at row %d (fuel %.0f, oxygen %.0f)" % [level, game.message, int(-game.player_z / 4.0), game.fuel, game.oxygen])
			quit(1)
			return
		print("course %d cleared in %.1fs, parcels %d/%d" % [level, game.elapsed, game.parcels_got.size(), game.parcels.size()])
	print("autopilot_test: PASS")
	quit()
