extends SceneTree

# 모든 상대·규칙 조합으로 대전을 끝까지 돌려 카드 수(52장)와 진행이 깨지지 않는지 확인한다.
var game

func _initialize() -> void:
	call_deferred("_run")

func total_cards() -> int:
	return game.m.deck.size() + game.m.discard.size() + game.m.hands[0].size() + game.m.hands[1].size()

func _run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.sfx.muted = true
	var results := {"won": 0, "lost": 0}
	for opp in 6:
		for rep in 8:
			var rules: Array = game.Data.OPPONENTS[opp].rules
			game.start_match(opp, rules, 7, false)
			var steps := 0
			while game.m.phase != "match_end":
				steps += 1
				if steps > 4000:
					_fail("Match %d did not finish (phase %s)" % [opp, game.m.phase])
					return
				if total_cards() != 52:
					_fail("Card count broke: %d in match %d" % [total_cards(), opp])
					return
				match String(game.m.phase):
					"round_end":
						game.start_round()
					"suit":
						game.choose_suit(randi() % 4)
					"turn":
						if game.m.turn == 1:
							game.cpu_turn()
						else:
							var legal: Array = game.legal_cards(0)
							if int(game.m.drawn) >= 0:
								legal = [int(game.m.drawn)] if game.is_legal(int(game.m.drawn)) else []
							if legal.is_empty() or (game.m.chain and randf() < 0.2):
								game.player_draw()
							else:
								game.player_play(legal[randi() % legal.size()])
			if int(game.m.wins[0]) >= 2: results.won += 1
			else: results.lost += 1
	# 기본 규칙 확인
	game.start_match(0, ["wild8", "draw2", "stack"], 7, false)
	game.m.discard = [13 + 4]   # 하트 5
	game.m.suit = 1
	game.m.pending = 0
	if not game.is_legal(13 + 9) or not game.is_legal(4) or game.is_legal(26 + 2):
		_fail("Suit/rank matching is wrong")
		return
	if not game.is_legal(7):
		_fail("8 must be wild")
		return
	game.m.pending = 2
	if game.is_legal(13 + 9) or not game.is_legal(26 + 1):
		_fail("While draw is pending only 2s may stack")
		return
	print("solo_test: PASS (48 matches, player bot %d wins / %d losses)" % [results.won, results.lost])
	quit()

func _fail(reason: String) -> void:
	push_error(reason)
	quit(1)
