extends Control
# 카드 맞추기: 여섯 여관 순회 — 1인용 (컴퓨터 상대)

const Data = preload("res://scripts/data.gd")
const SFX = preload("res://scripts/sfx.gd")
const BASE_FONT = preload("res://fonts/NotoSansKR.ttf")
const SAVE_PATH := "user://cardduel_solo.json"
const RANKS := ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
const SUIT_NAMES := ["스페이드", "하트", "다이아", "클로버"]
const CARD_W := 66.0
const CARD_H := 94.0
const FELT := Color("16443e")
const GOLD := Color("f4cf86")
const INK := Color("203a45")
const RED := Color("c0414b")

var FONT: FontVariation
var BOLD: FontVariation
var sfx: Node
var t := 0.0
var screen := "title"   # title, map, dialog, match, rules, free, records
var save := {}
var buttons: Array = []     # [Rect2, Callable, bool enabled]
var title_sel := 0
var toast := ""
var toast_t := 0.0

# 대화
var dlg_lines: Array = []
var dlg_i := 0
var dlg_shown := 0.0
var dlg_after: Callable

# 대전 상태
var m := {}
var cpu_timer := 0.0
var sel := 0
var flyers: Array = []
var bubble := ""
var bubble_t := 0.0
var paused := false
var free_cfg := {"opp": 0, "rules": ["wild8", "draw2", "skipj"], "hand": 7}
var rng := RandomNumberGenerator.new()
var fast_ai := false   # 테스트용: 컴퓨터 지연 없음

func make_font(weight: int) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = BASE_FONT
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	return f

func _init() -> void:
	FONT = make_font(500)
	BOLD = make_font(800)

func _ready() -> void:
	rng.randomize()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	sfx = SFX.new()
	add_child(sfx)
	load_save()
	sfx.muted = not save.sound
	sfx.music_on = save.music
	go_title()

# ───────────────────────── 저장 ─────────────────────────
func load_save() -> void:
	save = {"beaten": 0, "stars": {}, "wins": 0, "losses": 0, "rounds": 0, "best_streak": 0, "streak": 0, "music": true, "sound": true, "seen_intro": false, "cleared": false}
	if FileAccess.file_exists(SAVE_PATH):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
		if parsed is Dictionary:
			for k in parsed: save[k] = parsed[k]

func write_save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(save))

# ───────────────────────── 화면 전환 ─────────────────────────
func go_title() -> void:
	screen = "title"
	paused = false
	sfx.music("title")

func go_map() -> void:
	screen = "map"
	paused = false
	sfx.music("map")

func start_journey() -> void:
	sfx.play("select")
	if not save.seen_intro:
		save.seen_intro = true
		write_save()
		show_dialog(Data.INTRO, go_map)
	else:
		go_map()

func show_dialog(lines: Array, after: Callable) -> void:
	dlg_lines = lines
	dlg_i = 0
	dlg_shown = 0.0
	dlg_after = after
	screen = "dialog"

func advance_dialog() -> void:
	var line: Array = dlg_lines[dlg_i]
	if dlg_shown < String(line[1]).length():
		dlg_shown = 9999.0
		return
	sfx.play("blip")
	dlg_i += 1
	dlg_shown = 0.0
	if dlg_i >= dlg_lines.size():
		dlg_after.call()

func skip_dialog() -> void:
	dlg_i = dlg_lines.size()
	dlg_after.call()

func challenge(idx: int) -> void:
	sfx.play("select")
	var opp: Dictionary = Data.OPPONENTS[idx]
	show_dialog(opp.intro, start_match.bind(idx, opp.rules, int(opp.hand), true))

func toggle_music() -> void:
	save.music = not save.music
	sfx.set_music_enabled(save.music)
	write_save()

func toggle_sound() -> void:
	save.sound = not save.sound
	sfx.muted = not save.sound
	write_save()

func open_online() -> void:
	get_tree().change_scene_to_file("res://online.tscn")

func go_home() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.parent.location.href = new URL('index.html', window.parent.location.href).href")
	else:
		get_tree().quit()

# ───────────────────────── 카드 규칙 ─────────────────────────
static func suit_of(c: int) -> int:
	return c / 13

static func rank_of(c: int) -> int:
	return c % 13

static func card_points(c: int) -> int:
	var r := rank_of(c)
	if r == 7: return 50
	if r == 0: return 1
	if r >= 9: return 10
	return r + 1

func has_rule(key: String) -> bool:
	return key in m.rules

func is_legal(c: int) -> bool:
	var top: int = m.discard[-1]
	if int(m.pending) > 0:
		return has_rule("stack") and rank_of(c) == 1
	if has_rule("wild8") and rank_of(c) == 7:
		return true
	return suit_of(c) == int(m.suit) or rank_of(c) == rank_of(top)

func legal_cards(side: int) -> Array:
	var out: Array = []
	for c in m.hands[side]:
		if is_legal(int(c)): out.append(int(c))
	return out

func start_match(idx: int, rules: Array, hand: int, story: bool) -> void:
	var opp: Dictionary = Data.OPPONENTS[idx]
	m = {"opp": idx, "level": int(opp.level), "rules": rules.duplicate(), "hand_size": hand, "story": story,
		"wins": [0, 0], "round": 0, "score": [0, 0], "first": 0, "history": []}
	screen = "match"
	paused = false
	sfx.music("boss" if idx == Data.OPPONENTS.size() - 1 else "match")
	start_round()

func start_round() -> void:
	var deck: Array = []
	for c in 52: deck.append(c)
	shuffle(deck)
	m.round = int(m.round) + 1
	m.deck = deck
	m.hands = [[], []]
	m.discard = []
	m.pending = 0
	m.chain = false
	m.peek = []
	m.drawn = -1
	m.phase = "turn"
	m.void_suits = []    # 플레이어가 못 내고 받은 무늬 (상위 AI가 기억)
	m.log = "%d라운드 시작!" % int(m.round)
	m.round_points = 0
	m.turns = 0
	for i in int(m.hand_size):
		m.hands[0].append(take_card())
		m.hands[1].append(take_card())
	# 첫 카드는 특수 효과가 없는 카드로
	var first := take_card()
	while rank_of(first) in [0, 1, 7, 10, 12]:
		m.deck.insert(0, first)
		first = take_card()
	m.discard.append(first)
	m.suit = suit_of(first)
	m.turn = int(m.first)
	sort_hand()
	sel = 0
	cpu_timer = 0.9
	flyers.clear()
	sfx.play("shuffle")

func shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = a[i]
		a[i] = a[j]
		a[j] = tmp

func take_card() -> int:
	if m.deck.is_empty():
		# 버린 더미를 섞어 다시 덱으로 (맨 위 카드는 남긴다)
		if m.discard.size() <= 1:
			return -1
		var top: int = m.discard.pop_back()
		m.deck = m.discard.duplicate()
		m.discard = [top]
		shuffle(m.deck)
		m.log = "버린 카드를 섞어 다시 덱을 만들었어요."
		sfx.play("shuffle")
	last_taken = int(m.deck.pop_back())
	return last_taken

func sort_hand() -> void:
	var h: Array = m.hands[0]
	h.sort_custom(func(a, b): return a < b)

func give_cards(side: int, n: int) -> int:
	var got := 0
	for i in n:
		var c := take_card()
		if c < 0: break
		m.hands[side].append(c)
		got += 1
		add_flyer(-1, deck_pos(), hand_anchor(side), i * 0.06)
	if side == 0: sort_hand()
	sfx.play("draw")
	return got

# side 0 = 플레이어, 1 = 컴퓨터
func play_card(side: int, c: int) -> void:
	var from := card_pos_in_hand(side, c)
	m.hands[side].erase(c)
	m.discard.append(c)
	m.suit = suit_of(c)
	m.drawn = -1
	m.turns = int(m.turns) + 1
	add_flyer(c, from, discard_pos(), 0.0)
	var who := "나" if side == 0 else String(Data.OPPONENTS[m.opp].name)
	var r := rank_of(c)
	var extra := false
	m.log = "%s: %s%s" % [who, SUIT_NAMES[suit_of(c)], RANKS[r]]
	if side == 0: m.peek = []
	if m.hands[side].is_empty():
		sfx.play("card")
		end_round(side)
		return
	if m.hands[side].size() == 1:
		sfx.play("last")
		if side == 1: say("마지막 한 장!")
	if r == 7 and has_rule("wild8"):
		sfx.play("wild")
		if side == 0:
			m.phase = "suit"
			return
		m.suit = cpu_pick_suit()
		m.log += " → %s(으)로!" % SUIT_NAMES[int(m.suit)]
		if rng.randf() < 0.5: say(taunt(1))
	elif r == 1 and has_rule("draw2"):
		m.pending = int(m.pending) + 2
		m.log += " · 받을 카드 %d장" % int(m.pending)
		sfx.play("special")
		if side == 1 and rng.randf() < 0.6: say(taunt(0))
	elif r == 10 and has_rule("skipj"):
		extra = true
		m.log += " · 상대 차례 건너뛰기!"
		sfx.play("special")
	elif r == 0 and has_rule("againa"):
		m.log += " · 한 장 더!"
		sfx.play("special")
		m.chain = true
		if legal_cards(side).is_empty():
			m.chain = false
		else:
			m.turn = side
			cpu_timer = 0.7
			return
	elif r == 12 and has_rule("k_peek"):
		sfx.play("special")
		if side == 0:
			var hand: Array = m.hands[1].duplicate()
			shuffle(hand)
			m.peek = hand.slice(0, 2)
			m.log += " · 상대 패 엿보기!"
		else:
			m.log += " · 내 패를 엿봤다!"
			say(taunt(0))
	else:
		sfx.play("card", rng.randf_range(0.9, 1.1))
	m.chain = false
	next_turn(side, extra)

func choose_suit(s: int) -> void:
	if m.phase != "suit": return
	m.suit = s
	m.log += " → %s(으)로!" % SUIT_NAMES[s]
	m.phase = "turn"
	sfx.play("select")
	next_turn(0, false)

func next_turn(side: int, extra: bool) -> void:
	m.chain = false
	m.drawn = -1
	m.turn = side if extra else 1 - side
	cpu_timer = 0.85
	if m.turn == 0:
		sel = clampi(sel, 0, maxi(0, m.hands[0].size() - 1))

func player_draw() -> void:
	if m.phase != "turn" or m.turn != 0 or paused: return
	if m.chain:
		# A 이후 끝내기
		m.chain = false
		next_turn(0, false)
		return
	if int(m.drawn) >= 0:
		# 받은 카드를 내지 않고 넘기기
		next_turn(0, false)
		return
	if int(m.pending) > 0:
		var n: int = m.pending
		m.pending = 0
		give_cards(0, n)
		m.log = "카드 %d장을 받았어요." % n
		next_turn(0, false)
		return
	if give_cards(0, 1) == 0:
		m.log = "덱이 비어 차례를 넘겨요."
		next_turn(0, false)
		return
	var drawn := last_taken
	if is_legal(drawn):
		m.drawn = drawn
		sel = m.hands[0].find(drawn)
		m.log = "받은 카드를 낼 수 있어요! 내거나 넘기세요."
	else:
		if not (int(m.suit) in m.void_suits): m.void_suits.append(int(m.suit))
		m.log = "낼 카드가 없어 1장 받고 넘겨요."
		next_turn(0, false)

var last_taken := -1

func player_play(c: int) -> void:
	if m.phase != "turn" or m.turn != 0 or paused: return
	if int(m.drawn) >= 0 and c != int(m.drawn):
		toast_msg("방금 받은 카드만 낼 수 있어요")
		sfx.play("bad")
		return
	if not is_legal(c):
		toast_msg("낼 수 없는 카드예요" if int(m.pending) == 0 else "2로 되받거나 카드를 받아야 해요")
		sfx.play("bad")
		return
	play_card(0, c)

# ───────────────────────── 컴퓨터 ─────────────────────────
func cpu_turn() -> void:
	var legal := legal_cards(1)
	if int(m.pending) > 0:
		if legal.is_empty():
			var n: int = m.pending
			m.pending = 0
			give_cards(1, n)
			m.log = "%s: 카드 %d장을 받았다." % [Data.OPPONENTS[m.opp].name, n]
			if rng.randf() < 0.4: say(taunt(3))
			next_turn(1, false)
		else:
			play_card(1, legal[0])
		return
	if m.chain and legal.is_empty():
		next_turn(1, false)
		return
	if legal.is_empty():
		if m.chain:
			next_turn(1, false)
			return
		if give_cards(1, 1) == 0:
			next_turn(1, false)
			return
		var c := last_taken
		if is_legal(c) and (int(m.level) > 0 or rng.randf() < 0.7):
			play_card(1, c)
		else:
			m.log = "%s: 1장 받고 넘김" % Data.OPPONENTS[m.opp].name
			next_turn(1, false)
		return
	play_card(1, cpu_choose(legal))

func cpu_choose(legal: Array) -> int:
	var level: int = m.level
	if level == 0:
		return legal[rng.randi() % legal.size()]
	var hand: Array = m.hands[1]
	var counts := [0, 0, 0, 0]
	for c in hand: counts[suit_of(int(c))] += 1
	var player_left: int = m.hands[0].size()
	var best := -1
	var best_score := -9999.0
	for c in legal:
		var r := rank_of(int(c))
		var s := float(counts[suit_of(int(c))]) * 2.0 + card_points(int(c)) * 0.15
		if r == 7 and has_rule("wild8"):
			s -= 12.0  # 8은 아껴 둔다
			if legal.size() == 1: s += 20.0
		if r == 1 and has_rule("draw2"):
			s += 6.0 if player_left <= 3 else 1.0
			if has_rule("stack") and level >= 2 and player_left > 3: s -= 4.0  # 방어용으로 아낌
		if r == 10 and has_rule("skipj"):
			s += 5.0 if player_left <= 3 else 2.0
		if r == 0 and has_rule("againa"):
			s += 3.0
		if r == 12 and has_rule("k_peek"):
			s += 1.0
		if level >= 3 and suit_of(int(c)) in m.void_suits:
			s += 4.0  # 플레이어가 없는 무늬로 몰아간다
		s += rng.randf() * (3.0 - level)
		if s > best_score:
			best_score = s
			best = int(c)
	return best

func cpu_pick_suit() -> int:
	var counts := [0, 0, 0, 0]
	for c in m.hands[1]:
		if rank_of(int(c)) != 7: counts[suit_of(int(c))] += 1
	if int(m.level) == 0:
		return rng.randi() % 4
	var best := 0
	var best_v := -99.0
	for s in 4:
		var v := float(counts[s])
		if int(m.level) >= 3 and s in m.void_suits: v += 1.5
		if v > best_v:
			best_v = v
			best = s
	return best

func taunt(i: int) -> String:
	var lines: Array = Data.OPPONENTS[m.opp].taunt
	return String(lines[clampi(i, 0, lines.size() - 1)])

func say(s: String) -> void:
	bubble = s
	bubble_t = 2.2

# ───────────────────────── 라운드·대전 종료 ─────────────────────────
func end_round(winner: int) -> void:
	var loser := 1 - winner
	var pts := 0
	for c in m.hands[loser]: pts += card_points(int(c))
	m.round_points = pts
	m.score[winner] = int(m.score[winner]) + pts
	m.wins[winner] = int(m.wins[winner]) + 1
	m.round_winner = winner
	m.first = loser
	m.history.append(winner)
	save.rounds = int(save.rounds) + 1
	if int(m.wins[winner]) >= 2:
		m.phase = "match_end"
		finish_match(winner == 0)
	else:
		m.phase = "round_end"
		sfx.play("win" if winner == 0 else "lose")
		if winner == 1: say(taunt(2))
		else: say(taunt(3))

func finish_match(won: bool) -> void:
	var idx: int = m.opp
	if won:
		sfx.play("win")
		save.wins = int(save.wins) + 1
		save.streak = int(save.streak) + 1
		save.best_streak = maxi(int(save.best_streak), int(save.streak))
		var stars := 3 if int(m.wins[1]) == 0 else 2
		if int(m.score[0]) < int(m.score[1]): stars = 1
		m.stars = stars
		if m.story:
			var key := str(idx)
			save.stars[key] = maxi(int(save.stars.get(key, 0)), stars)
			if idx >= int(save.beaten):
				save.beaten = idx + 1
	else:
		sfx.play("lose")
		save.losses = int(save.losses) + 1
		save.streak = 0
		m.stars = 0
	write_save()

func after_match() -> void:
	var idx: int = m.opp
	var won: bool = int(m.wins[0]) >= 2
	if not m.story:
		screen = "free"
		sfx.music("map")
		return
	var opp: Dictionary = Data.OPPONENTS[idx]
	if won:
		if idx == Data.OPPONENTS.size() - 1 and not save.cleared:
			save.cleared = true
			write_save()
			show_dialog(opp.win + Data.ENDING, go_ending)
		else:
			show_dialog(opp.win, go_map)
	else:
		show_dialog(opp.lose, go_map)
	if screen == "dialog":
		sfx.music("map")

func go_ending() -> void:
	screen = "ending"
	sfx.music("ending")

func forfeit() -> void:
	paused = false
	if m.phase in ["match_end"]:
		after_match()
		return
	save.losses = int(save.losses) + 1
	save.streak = 0
	write_save()
	if m.story: go_map()
	else:
		screen = "free"
		sfx.music("map")

# ───────────────────────── 루프 ─────────────────────────
func _process(delta: float) -> void:
	t += delta
	toast_t = maxf(0.0, toast_t - delta)
	bubble_t = maxf(0.0, bubble_t - delta)
	if screen == "dialog":
		dlg_shown += delta * 32.0
	for i in range(flyers.size() - 1, -1, -1):
		var f: Dictionary = flyers[i]
		f.t += delta / 0.28
		if f.t >= 1.0: flyers.remove_at(i)
	if screen == "match" and not paused and m.phase == "turn" and m.turn == 1:
		cpu_timer -= delta * (20.0 if fast_ai else 1.0)
		if cpu_timer <= 0.0:
			cpu_timer = 0.8
			cpu_turn()
	queue_redraw()

func toast_msg(s: String) -> void:
	toast = s
	toast_t = 1.6

func add_flyer(c: int, from: Vector2, to: Vector2, delay: float) -> void:
	flyers.append({"c": c, "from": from, "to": to, "t": -delay / 0.28})

# ───────────────────────── 입력 ─────────────────────────
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		click(event.position)
		accept_event()

func click(p: Vector2) -> void:
	if screen == "dialog":
		advance_dialog()
		return
	if screen == "ending":
		if t > 0.5: go_title()
		return
	for i in range(buttons.size() - 1, -1, -1):
		var b: Array = buttons[i]
		if Rect2(b[0]).has_point(p):
			if b[2]:
				var cb: Callable = b[1]
				cb.call()
			return
	if screen == "match" and not paused and m.phase == "turn" and m.turn == 0:
		var hit := hand_hit(p)
		if hit >= 0:
			if sel == hit:
				player_play(int(m.hands[0][hit]))
			else:
				sel = hit
				sfx.play("blip")
				if is_legal(int(m.hands[0][hit])) and (int(m.drawn) < 0 or int(m.hands[0][hit]) == int(m.drawn)):
					player_play(int(m.hands[0][hit]))

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	var k: int = event.physical_keycode
	match screen:
		"dialog":
			if k == KEY_ESCAPE: skip_dialog()
			elif k in [KEY_SPACE, KEY_ENTER, KEY_Z, KEY_KP_ENTER]: advance_dialog()
		"ending":
			if k in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE]: go_title()
		"title", "map", "free", "records", "rules":
			if k == KEY_ESCAPE and screen != "title":
				go_title()
		"match":
			if k == KEY_ESCAPE:
				paused = not paused
				return
			if paused: return
			if m.phase == "suit":
				if k >= KEY_1 and k <= KEY_4: choose_suit(k - KEY_1)
				return
			if m.phase == "round_end":
				if k in [KEY_SPACE, KEY_ENTER]: start_round()
				return
			if m.phase == "match_end":
				if k in [KEY_SPACE, KEY_ENTER]: after_match()
				return
			if m.turn != 0: return
			var n: int = m.hands[0].size()
			if k in [KEY_LEFT, KEY_A]:
				sel = posmod(sel - 1, maxi(1, n))
				sfx.play("blip")
			elif k in [KEY_RIGHT, KEY_D]:
				sel = posmod(sel + 1, maxi(1, n))
				sfx.play("blip")
			elif k in [KEY_SPACE, KEY_ENTER, KEY_UP, KEY_W] and n > 0: player_play(int(m.hands[0][clampi(sel, 0, n - 1)]))
			elif k in [KEY_S, KEY_DOWN, KEY_X]: player_draw()

# ───────────────────────── 배치 ─────────────────────────
func view() -> Vector2:
	return get_viewport_rect().size

func deck_pos() -> Vector2:
	return Vector2(view().x / 2 - 70, view().y * 0.43)

func discard_pos() -> Vector2:
	return Vector2(view().x / 2 + 40, view().y * 0.43)

func hand_anchor(side: int) -> Vector2:
	return Vector2(view().x / 2, view().y - 130) if side == 0 else Vector2(view().x / 2, 150)

func hand_layout() -> Array:
	var n: int = m.hands[0].size()
	var w := view().x - 30.0
	var step := minf(CARD_W + 6.0, (w - CARD_W) / maxf(1.0, n - 1.0))
	var total := step * (n - 1) + CARD_W
	var x0 := view().x / 2 - total / 2
	var y := view().y - 150.0
	var out: Array = []
	for i in n:
		var lift := 0.0
		if m.turn == 0 and m.phase == "turn":
			if i == sel: lift = 18.0
			elif is_legal(int(m.hands[0][i])) and (int(m.drawn) < 0 or int(m.hands[0][i]) == int(m.drawn)): lift = 8.0
		out.append(Rect2(x0 + i * step, y - lift, CARD_W, CARD_H))
	return out

func hand_hit(p: Vector2) -> int:
	var rects := hand_layout()
	for i in range(rects.size() - 1, -1, -1):
		if Rect2(rects[i]).has_point(p): return i
	return -1

func card_pos_in_hand(side: int, c: int) -> Vector2:
	if side == 0:
		var i: int = m.hands[0].find(c)
		var rects := hand_layout()
		if i >= 0 and i < rects.size(): return Rect2(rects[i]).position
	return hand_anchor(side) - Vector2(CARD_W / 2, 0)

# ───────────────────────── 그리기 도구 ─────────────────────────
func text(s: String, p: Vector2, size: int, col: Color, font: Font = null, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	draw_string(font if font else FONT, p, s, align, w, size, col)

func ctext(s: String, y: float, size: int, col: Color, font: Font = null) -> void:
	text(s, Vector2(0, y), size, col, font, HORIZONTAL_ALIGNMENT_CENTER, view().x)

func wrap_text(s: String, p: Vector2, width: float, size: int, col: Color, line_h: float, font: Font = null) -> float:
	var f: Font = font if font else FONT
	var line := ""
	var y := p.y
	for word in s.split(" "):
		var candidate := word if line == "" else line + " " + word
		if f.get_string_size(candidate, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= width:
			line = candidate
			continue
		if line != "":
			text(line, Vector2(p.x, y), size, col, f)
			y += line_h
		line = word
		# 한 단어가 너무 길면 글자 단위로 자른다
		while f.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width and line.length() > 1:
			var cut := line.length() - 1
			while cut > 1 and f.get_string_size(line.substr(0, cut), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
				cut -= 1
			text(line.substr(0, cut), Vector2(p.x, y), size, col, f)
			y += line_h
			line = line.substr(cut)
	if line != "": text(line, Vector2(p.x, y), size, col, f)
	return y + line_h

func rrect(r: Rect2, col: Color, radius := 10.0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(radius))
	draw_style_box(sb, r)

func rrect_border(r: Rect2, col: Color, border: Color, radius := 10.0, bw := 2) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(int(radius))
	draw_style_box(sb, r)

func button(r: Rect2, label: String, cb: Callable, primary := false, enabled := true, size := 17) -> void:
	var hover := Rect2(r).has_point(get_local_mouse_position()) and enabled
	var bg := Color("e9c57f") if primary else Color("1c393e")
	if hover: bg = bg.lightened(0.12)
	if not enabled: bg = Color("263c3e")
	rrect_border(r, bg, GOLD if (primary or hover) and enabled else Color("416761"), 12.0, 1)
	text(label, Vector2(r.position.x, r.get_center().y + size * 0.36), size, Color("183238") if primary and enabled else (Color("e8efe8") if enabled else Color(1, 1, 1, 0.35)), BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	buttons.append([r, cb, enabled])

func draw_suit(c: Vector2, size: float, s: int, col: Color) -> void:
	match s:
		0:  # 스페이드
			draw_circle(c + Vector2(-size * 0.26, size * 0.08), size * 0.3, col)
			draw_circle(c + Vector2(size * 0.26, size * 0.08), size * 0.3, col)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-size * 0.55, size * 0.02), c + Vector2(0, -size * 0.62), c + Vector2(size * 0.55, size * 0.02)]), col)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, size * 0.1), c + Vector2(size * 0.22, size * 0.6), c + Vector2(-size * 0.22, size * 0.6)]), col)
		1:  # 하트
			draw_circle(c + Vector2(-size * 0.26, -size * 0.18), size * 0.3, col)
			draw_circle(c + Vector2(size * 0.26, -size * 0.18), size * 0.3, col)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-size * 0.55, -size * 0.08), c + Vector2(size * 0.55, -size * 0.08), c + Vector2(0, size * 0.6)]), col)
		2:  # 다이아
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -size * 0.62), c + Vector2(size * 0.42, 0), c + Vector2(0, size * 0.62), c + Vector2(-size * 0.42, 0)]), col)
		3:  # 클로버
			draw_circle(c + Vector2(0, -size * 0.3), size * 0.26, col)
			draw_circle(c + Vector2(-size * 0.3, size * 0.06), size * 0.26, col)
			draw_circle(c + Vector2(size * 0.3, size * 0.06), size * 0.26, col)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -size * 0.05), c + Vector2(size * 0.2, size * 0.6), c + Vector2(-size * 0.2, size * 0.6)]), col)

func suit_color(s: int) -> Color:
	return RED if s == 1 or s == 2 else INK

func draw_card(pos: Vector2, c: int, highlight := false, dim := false, scale := 1.0) -> void:
	var r := Rect2(pos, Vector2(CARD_W, CARD_H) * scale)
	rrect(Rect2(r.position + Vector2(2, 3), r.size), Color(0, 0, 0, 0.3), 8.0 * scale)
	if c < 0:
		rrect_border(r, Color("7a2e3a"), Color("f1eddf"), 8.0 * scale, 2)
		var inner := r.grow(-6 * scale)
		rrect_border(inner, Color("8e3a48"), Color(1, 0.85, 0.6, 0.5), 5.0 * scale, 1)
		draw_suit(r.get_center(), 16 * scale, 2, Color(1, 0.85, 0.6, 0.45))
		return
	rrect_border(r, Color("fbf7ea") if not dim else Color("c8c8bc"), GOLD if highlight else Color("9aaaa5"), 8.0 * scale, 3 if highlight else 1)
	var s := suit_of(c)
	var col := suit_color(s)
	if dim: col = col.lerp(Color.GRAY, 0.4)
	text(RANKS[rank_of(c)], r.position + Vector2(6, 20) * scale, int(18 * scale), col, BOLD)
	draw_suit(r.position + Vector2(13, 32) * scale, 9 * scale, s, col)
	draw_suit(r.get_center() + Vector2(0, 10) * scale, 22 * scale, s, col)
	var rk := rank_of(c)
	var mark := ""
	if rk == 7 and has_rule_safe("wild8"): mark = "무늬"
	elif rk == 1 and has_rule_safe("draw2"): mark = "+2"
	elif rk == 10 and has_rule_safe("skipj"): mark = "건너"
	elif rk == 0 and has_rule_safe("againa"): mark = "한번더"
	elif rk == 12 and has_rule_safe("k_peek"): mark = "엿보기"
	if mark != "":
		rrect(Rect2(r.position + Vector2(4, r.size.y - 18 * scale), Vector2(r.size.x - 8, 14 * scale)), Color(0.95, 0.8, 0.4, 0.9), 4)
		text(mark, Vector2(r.position.x, r.end.y - 7 * scale), int(10 * scale), Color("3a2a10"), BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

func has_rule_safe(key: String) -> bool:
	return m.has("rules") and key in m.rules

func portrait(c: Vector2, idx: int, radius := 30.0) -> void:
	var o: Dictionary = Data.OPPONENTS[idx]
	draw_circle(c, radius + 3, GOLD)
	draw_circle(c, radius, Color(o.color).darkened(0.35))
	var s := radius / 30.0
	clipped_circle(c + Vector2(0, 26) * s, 20 * s, c, radius, Color(o.color))
	draw_circle(c + Vector2(0, -2) * s, 15 * s, Color(o.skin))
	draw_arc(c + Vector2(0, -6) * s, 16 * s, PI * 1.05, TAU - 0.05, 16, Color(o.hair), 9 * s)
	draw_circle(c + Vector2(-5, -2) * s, 2 * s, Color("2a2030"))
	draw_circle(c + Vector2(5, -2) * s, 2 * s, Color("2a2030"))
	draw_arc(c + Vector2(0, 4) * s, 4 * s, 0.3, PI - 0.3, 8, Color("a04a4a"), 1.5 * s)
	match String(o.id):
		"gomdol":
			draw_circle(c + Vector2(-13, -16) * s, 6 * s, Color(o.hair))
			draw_circle(c + Vector2(13, -16) * s, 6 * s, Color(o.hair))
		"lulu":
			draw_line(c + Vector2(-6, -16) * s, c + Vector2(-10, -34) * s, Color(o.skin), 5 * s)
			draw_line(c + Vector2(6, -16) * s, c + Vector2(10, -34) * s, Color(o.skin), 5 * s)
		"miro":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-14, -10) * s, c + Vector2(-12, -30) * s, c + Vector2(-4, -15) * s]), Color(o.hair))
			draw_colored_polygon(PackedVector2Array([c + Vector2(14, -10) * s, c + Vector2(12, -30) * s, c + Vector2(4, -15) * s]), Color(o.hair))
		"silver":
			draw_arc(c + Vector2(0, -4) * s, 18 * s, PI, TAU, 16, Color("8898b0"), 4 * s)
		"queen":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-12, -18) * s, c + Vector2(-12, -30) * s, c + Vector2(-6, -23) * s, c + Vector2(0, -32) * s, c + Vector2(6, -23) * s, c + Vector2(12, -30) * s, c + Vector2(12, -18) * s]), GOLD)

func clipped_circle(center: Vector2, r: float, clip_c: Vector2, clip_r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 40:
		var p := center + Vector2.from_angle(k * TAU / 40) * r
		if p.distance_to(clip_c) > clip_r:
			p = clip_c + (p - clip_c).normalized() * clip_r
		pts.append(p)
	draw_colored_polygon(pts, col)

func me_portrait(c: Vector2, radius := 30.0) -> void:
	var s := radius / 30.0
	draw_circle(c, radius + 3, Color("8fd1c0"))
	draw_circle(c, radius, Color("234a50"))
	clipped_circle(c + Vector2(0, 26) * s, 20 * s, c, radius, Color("3a7a8a"))
	draw_circle(c + Vector2(0, -2) * s, 15 * s, Color("f3d6c0"))
	draw_rect(Rect2(c + Vector2(-17, -20) * s, Vector2(34, 8) * s), Color("8a5a3a"))
	draw_rect(Rect2(c + Vector2(-11, -30) * s, Vector2(22, 12) * s), Color("8a5a3a"))
	draw_circle(c + Vector2(-5, -2) * s, 2 * s, Color("2a2030"))
	draw_circle(c + Vector2(5, -2) * s, 2 * s, Color("2a2030"))

func felt_bg() -> void:
	var v := view()
	draw_rect(Rect2(Vector2.ZERO, v), Color("0c2a2a"))
	draw_circle(v * Vector2(0.5, 0.45), v.y * 0.55, Color(FELT, 0.9))
	draw_circle(v * Vector2(0.5, 0.45), v.y * 0.42, FELT.lightened(0.05))

# ───────────────────────── 그리기 ─────────────────────────
func _draw() -> void:
	buttons.clear()
	match screen:
		"title": draw_title()
		"map": draw_map()
		"dialog": draw_dialog()
		"match": draw_match()
		"rules", "rules_from_match": draw_rules()
		"free": draw_free()
		"records": draw_records()
		"ending": draw_ending()
	if toast_t > 0:
		var a := clampf(toast_t * 3, 0, 1)
		var r := Rect2(view().x / 2 - 150, view().y * 0.56, 300, 36)
		rrect(r, Color(0, 0, 0, 0.75 * a), 18)
		text(toast, Vector2(r.position.x, r.position.y + 24), 15, Color(1, 0.9, 0.7, a), BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

func draw_title() -> void:
	var v := view()
	felt_bg()
	# 흩날리는 카드
	for i in 9:
		var ph := t * 0.25 + i * 0.7
		var p := Vector2(fposmod(i * 97.0 + t * 18.0, v.x + 120) - 60, fposmod(i * 151.0 + t * 30.0 * (1 + i % 3), v.y + 160) - 120)
		draw_set_transform(p, sin(ph) * 0.6, Vector2.ONE * 0.8)
		draw_card(Vector2(-CARD_W / 2, -CARD_H / 2), (i * 11 + 3) % 52 if i % 3 != 0 else -1)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	draw_rect(Rect2(Vector2.ZERO, v), Color(0.03, 0.1, 0.1, 0.55))
	# 펼친 카드 네 장
	for i in 4:
		var a := (i - 1.5) * 0.22 + sin(t * 1.2) * 0.02
		draw_set_transform(Vector2(v.x / 2, 250), a, Vector2.ONE * 1.25)
		draw_card(Vector2(-CARD_W / 2, -CARD_H - 10), [0, 13 + 11, 26 + 7, 39 + 12][i])
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	ctext("CARD MATCH", 290, 14, GOLD, BOLD)
	ctext("카드 맞추기", 342, 46, Color("fff3d6"), BOLD)
	ctext("여섯 여관 순회", 376, 20, Color("8fd1c0"), BOLD)
	var y := 410.0
	var bw := 260.0
	var x := v.x / 2 - bw / 2
	var label := "여정 이어가기 (%d/6)" % int(save.beaten) if int(save.beaten) > 0 else "여정 시작"
	if save.cleared: label = "여정 지도 (완주!)"
	button(Rect2(x, y, bw, 48), label, start_journey, true)
	button(Rect2(x, y + 58, bw, 44), "자유 대전", open_free)
	button(Rect2(x, y + 110, bw / 2 - 4, 40), "규칙 안내", open_rules, false, true, 15)
	button(Rect2(x + bw / 2 + 4, y + 110, bw / 2 - 4, 40), "기록", open_records, false, true, 15)
	button(Rect2(x, y + 158, bw / 2 - 4, 36), "배경음 %s" % ("켬" if save.music else "끔"), toggle_music, false, true, 14)
	button(Rect2(x + bw / 2 + 4, y + 158, bw / 2 - 4, 36), "효과음 %s" % ("켬" if save.sound else "끔"), toggle_sound, false, true, 14)
	button(Rect2(x, y + 204, bw / 2 - 4, 36), "친구와 온라인", open_online, false, true, 14)
	button(Rect2(x + bw / 2 + 4, y + 204, bw / 2 - 4, 36), "← 게임 목록", go_home, false, true, 14)

func open_free() -> void:
	sfx.play("select")
	free_cfg.opp = clampi(int(free_cfg.opp), 0, maxi(0, unlocked_free() - 1))
	screen = "free"

func open_rules() -> void:
	sfx.play("select")
	screen = "rules"

func open_records() -> void:
	sfx.play("select")
	screen = "records"

func unlocked_free() -> int:
	return clampi(int(save.beaten) + 1, 1, Data.OPPONENTS.size())

func back_button() -> void:
	button(Rect2(14, 14, 92, 38), "← 뒤로", go_title, false, true, 15)

func draw_map() -> void:
	var v := view()
	draw_rect(Rect2(Vector2.ZERO, v), Color("1e3a2a"))
	# 들판과 길
	var rngm := RandomNumberGenerator.new()
	rngm.seed = 9
	for i in 60:
		draw_circle(Vector2(rngm.randf() * v.x, rngm.randf() * v.y), rngm.randf_range(10, 40), Color(0.2, 0.35, 0.22, 0.5))
	var n: int = Data.OPPONENTS.size()
	var pts := PackedVector2Array()
	for i in n:
		var y := v.y - 110 - i * (v.y - 230) / (n - 1)
		var x := v.x / 2 + sin(i * 1.4) * v.x * 0.25
		pts.append(Vector2(x, y))
	for i in n - 1:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var done := i < int(save.beaten)
		for k in 12:
			var p := a.lerp(b, k / 12.0)
			draw_circle(p, 4, Color(1, 0.9, 0.6, 0.9) if done else Color(1, 1, 1, 0.25))
	ctext("여섯 여관 순회", 44, 24, GOLD, BOLD)
	ctext("여관을 눌러 도전하세요", 68, 14, Color(1, 1, 1, 0.6))
	back_button()
	for i in n:
		var o: Dictionary = Data.OPPONENTS[i]
		var p: Vector2 = pts[i]
		var unlocked := i <= int(save.beaten)
		var current := i == int(save.beaten)
		if current:
			draw_circle(p, 44 + sin(t * 4) * 3, Color(1, 0.85, 0.5, 0.25))
		# 여관 건물
		var house := Rect2(p - Vector2(30, 18), Vector2(60, 36))
		draw_rect(house, Color(o.color).darkened(0.2) if unlocked else Color(0.3, 0.3, 0.3))
		draw_colored_polygon(PackedVector2Array([p + Vector2(-38, -18), p + Vector2(0, -44), p + Vector2(38, -18)]), Color("7a3a2a") if unlocked else Color(0.25, 0.25, 0.25))
		draw_rect(Rect2(p + Vector2(-7, -2), Vector2(14, 20)), Color("3a2a1a"))
		draw_rect(Rect2(p + Vector2(12, -10), Vector2(10, 9)), Color("ffe9a8") if unlocked else Color(0.4, 0.4, 0.4))
		var side := 1.0 if p.x < v.x / 2 else -1.0
		var lx := p.x + side * 50.0
		var lw := 170.0
		var lrect := Rect2(lx if side > 0 else lx - lw, p.y - 26, lw, 52)
		rrect(lrect, Color(0, 0, 0, 0.55), 10)
		text("%d. %s" % [i + 1, o.inn], lrect.position + Vector2(10, 21), 15, Color("fff3d6") if unlocked else Color(1, 1, 1, 0.4), BOLD)
		var stars := int(save.stars.get(str(i), 0))
		var sub: String = String(o.name) + "  " + "★".repeat(stars) + "☆".repeat(3 - stars) if unlocked else "잠김"
		text(sub, lrect.position + Vector2(10, 42), 13, GOLD if stars > 0 else Color(1, 1, 1, 0.55))
		if unlocked:
			buttons.append([Rect2(p - Vector2(44, 48), Vector2(88, 72)).merge(lrect), challenge.bind(i), true])
		if current:
			var bob := sin(t * 5) * 4
			draw_colored_polygon(PackedVector2Array([p + Vector2(-8, -62 + bob), p + Vector2(8, -62 + bob), p + Vector2(0, -50 + bob)]), GOLD)

func draw_dialog() -> void:
	var v := view()
	felt_bg()
	draw_rect(Rect2(Vector2.ZERO, v), Color(0, 0, 0, 0.35))
	if dlg_i >= dlg_lines.size(): return
	var line: Array = dlg_lines[dlg_i]
	var who: String = line[0]
	var msg: String = line[1]
	var idx := -1
	for i in Data.OPPONENTS.size():
		if String(Data.OPPONENTS[i].name) == who or (who == "세레나" and Data.OPPONENTS[i].id == "queen"):
			idx = i
	if idx >= 0:
		portrait(Vector2(v.x / 2, v.y * 0.32), idx, 80)
		ctext(String(Data.OPPONENTS[idx].title), v.y * 0.32 + 120, 15, Color(1, 1, 1, 0.6))
	elif who == "나":
		me_portrait(Vector2(v.x / 2, v.y * 0.32), 80)
	else:
		for i in 5:
			draw_set_transform(Vector2(v.x / 2, v.y * 0.36), (i - 2) * 0.2, Vector2.ONE * 1.3)
			draw_card(Vector2(-CARD_W / 2, -CARD_H), [12, 25, 38, 51, 7][i])
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	var r := Rect2(16, v.y - 230, v.x - 32, 190)
	rrect_border(r, Color(0.04, 0.12, 0.13, 0.94), GOLD, 16, 2)
	var ty := r.position.y + 34
	if who != "해설":
		text(who, Vector2(r.position.x + 20, ty), 19, GOLD, BOLD)
		ty += 34
	var shown := msg.substr(0, int(dlg_shown))
	wrap_text(shown, Vector2(r.position.x + 20, ty), r.size.x - 40, 18, Color("eef4ee") if who != "해설" else Color("b8d0cc"), 28)
	text("%d/%d · 화면을 누르면 다음 · ESC 건너뛰기" % [dlg_i + 1, dlg_lines.size()], Vector2(r.position.x, r.end.y + 22), 12, Color(1, 1, 1, 0.5), FONT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if int(dlg_shown) >= msg.length():
		text("▼", Vector2(r.end.x - 30, r.end.y - 14 + sin(t * 6) * 3), 15, GOLD)

func draw_match() -> void:
	var v := view()
	felt_bg()
	var opp: Dictionary = Data.OPPONENTS[m.opp]
	# 상단: 상대
	portrait(Vector2(50, 60), m.opp, 30)
	text(String(opp.name), Vector2(92, 52), 17, Color("fff3d6"), BOLD)
	text("손패 %d장" % m.hands[1].size(), Vector2(92, 74), 13, Color(1, 1, 1, 0.7))
	# 점수(라운드 승)
	var wins_txt := "●".repeat(int(m.wins[1])) + "○".repeat(2 - int(m.wins[1]))
	text(wins_txt, Vector2(92, 94), 13, GOLD)
	button(Rect2(v.x - 58, 14, 44, 38), "Ⅱ", pause_game, false, true, 18)
	# 상대 손패 (뒷면)
	var n1: int = m.hands[1].size()
	var step := minf(26.0, (v.x - 200.0) / maxf(1.0, n1))
	var x0 := v.x / 2 - (step * (n1 - 1) + CARD_W * 0.7) / 2 + 40
	for i in n1:
		var c: int = m.hands[1][i]
		var show: bool = c in m.peek
		draw_card(Vector2(x0 + i * step, 112), c if show else -1, show, false, 0.7)
	if m.turn == 1 and m.phase == "turn":
		draw_arc(Vector2(50, 60), 36 + sin(t * 6) * 2, 0, TAU, 32, GOLD, 3)
	if bubble_t > 0:
		var a := clampf(bubble_t * 2, 0, 1)
		var bw: float = minf(v.x - 140, FONT.get_string_size(bubble, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 28)
		var br := Rect2(Vector2(v.x - bw - 70, 58), Vector2(bw, 30))
		rrect(br, Color(1, 1, 1, 0.92 * a), 14)
		text(bubble, br.position + Vector2(14, 21), 15, Color(0.1, 0.15, 0.2, a), BOLD)
	# 중앙: 덱과 버린 더미
	var dp := deck_pos()
	var dc: int = m.deck.size()
	for k in mini(4, int(ceil(dc / 10.0))):
		draw_card(dp + Vector2(-k * 1.5, -k * 1.5), -1)
	if dc == 0:
		rrect_border(Rect2(dp, Vector2(CARD_W, CARD_H)), Color(0, 0, 0, 0.2), Color(1, 1, 1, 0.3), 8)
	text("덱 %d" % dc, Vector2(dp.x, dp.y + CARD_H + 18), 13, Color(1, 1, 1, 0.6), FONT, HORIZONTAL_ALIGNMENT_CENTER, CARD_W)
	var pp := discard_pos()
	var visible_top: int = m.discard.size() - 1
	var flying_to_discard := 0
	for f in flyers:
		if int(f.c) >= 0 and f.t < 1.0: flying_to_discard += 1
	visible_top = maxi(0, visible_top - flying_to_discard)
	if visible_top >= 1:
		draw_set_transform(pp + Vector2(CARD_W / 2, CARD_H / 2), 0.12, Vector2.ONE)
		draw_card(Vector2(-CARD_W / 2, -CARD_H / 2), int(m.discard[visible_top - 1]))
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	draw_card(pp, int(m.discard[visible_top]))
	# 현재 무늬 표시
	var sc := pp + Vector2(CARD_W + 30, CARD_H / 2)
	draw_circle(sc, 22, Color(1, 1, 1, 0.9))
	draw_suit(sc, 16, int(m.suit), suit_color(int(m.suit)))
	text("현재 무늬", Vector2(sc.x - 40, sc.y + 40), 11, Color(1, 1, 1, 0.6), FONT, HORIZONTAL_ALIGNMENT_CENTER, 80)
	if int(m.pending) > 0:
		var pr := Rect2(dp.x - 6, dp.y - 34, CARD_W + 12, 26)
		rrect(pr, Color("c0414b"), 13)
		text("+%d 받기" % int(m.pending), Vector2(pr.position.x, pr.position.y + 19), 14, Color.WHITE, BOLD, HORIZONTAL_ALIGNMENT_CENTER, pr.size.x)
	# 규칙 칩
	var cx := 12.0
	var cy := v.y * 0.43 + CARD_H + 44
	for key in m.rules:
		var nm: String = Data.RULE_NAMES[key][0]
		var w := FONT.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 14
		if cx + w > v.x - 12:
			cx = 12.0
			cy += 22
		rrect(Rect2(cx, cy - 14, w, 19), Color(0, 0, 0, 0.3), 9)
		text(nm, Vector2(cx + 7, cy), 11, Color(1, 0.9, 0.7, 0.85))
		cx += w + 5
	# 기록 줄
	text(String(m.log), Vector2(0, v.y * 0.43 - 48), 14, Color("e8efe8"), FONT, HORIZONTAL_ALIGNMENT_CENTER, v.x)
	# 하단: 내 손패
	var my_turn: bool = m.turn == 0 and m.phase == "turn"
	var rects := hand_layout()
	for i in rects.size():
		var c: int = m.hands[0][i]
		var legal := my_turn and is_legal(c) and (int(m.drawn) < 0 or c == int(m.drawn))
		draw_card(Rect2(rects[i]).position, c, legal and i == sel, my_turn and not legal)
	me_portrait(Vector2(36, v.y - 36), 22)
	text("나 · %d장" % m.hands[0].size(), Vector2(66, v.y - 40), 15, Color("fff3d6"), BOLD)
	text("●".repeat(int(m.wins[0])) + "○".repeat(2 - int(m.wins[0])), Vector2(66, v.y - 20), 13, GOLD)
	# 행동 버튼
	var bx := v.x - 150
	var by := v.y - 58
	if my_turn:
		var label := "카드 받기"
		if m.chain: label = "여기서 끝내기"
		elif int(m.drawn) >= 0: label = "넘기기"
		elif int(m.pending) > 0: label = "%d장 받기" % int(m.pending)
		button(Rect2(bx, by, 136, 44), label, player_draw, legal_cards(0).is_empty() or m.chain or int(m.drawn) >= 0, true, 16)
		text("내 차례!", Vector2(0, v.y - 180), 15, GOLD, BOLD, HORIZONTAL_ALIGNMENT_CENTER, v.x)
	elif m.phase == "turn":
		text("%s 차례…" % opp.name, Vector2(bx, by + 28), 14, Color(1, 1, 1, 0.6), FONT, HORIZONTAL_ALIGNMENT_CENTER, 136)
	# 날아가는 카드
	for f in flyers:
		if f.t < 0: continue
		var k: float = ease(clampf(f.t, 0, 1), -2.0)
		var p: Vector2 = Vector2(f.from).lerp(Vector2(f.to), k) + Vector2(0, -sin(k * PI) * 30)
		draw_card(p, int(f.c) if int(f.c) >= 0 else -1, false, false, 1.0)
	# 무늬 고르기
	if m.phase == "suit":
		draw_rect(Rect2(Vector2.ZERO, v), Color(0, 0, 0, 0.55))
		ctext("다음 무늬를 고르세요", v.y * 0.36, 22, GOLD, BOLD)
		for s in 4:
			var r := Rect2(v.x / 2 - 170 + s * 86, v.y * 0.4, 80, 90)
			rrect_border(r, Color("fbf7ea"), GOLD, 12, 2)
			draw_suit(r.get_center() - Vector2(0, 8), 26, s, suit_color(s))
			text(SUIT_NAMES[s], Vector2(r.position.x, r.end.y - 8), 12, INK, BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			buttons.append([r, choose_suit.bind(s), true])
		ctext("키보드 1~4", v.y * 0.4 + 116, 12, Color(1, 1, 1, 0.5))
	if m.phase == "round_end" or m.phase == "match_end":
		draw_round_end()
	if paused:
		draw_rect(Rect2(Vector2.ZERO, v), Color(0, 0, 0, 0.7))
		ctext("잠시 멈춤", v.y * 0.32, 28, GOLD, BOLD)
		var x := v.x / 2 - 120
		button(Rect2(x, v.y * 0.38, 240, 46), "계속하기", resume_game, true)
		button(Rect2(x, v.y * 0.38 + 56, 240, 42), "기권하고 나가기", forfeit)
		button(Rect2(x, v.y * 0.38 + 108, 240, 42), "규칙 다시 보기", rules_from_match)

func draw_round_end() -> void:
	var v := view()
	draw_rect(Rect2(Vector2.ZERO, v), Color(0, 0, 0, 0.6))
	var won: bool = int(m.round_winner) == 0
	var r := Rect2(30, v.y * 0.22, v.x - 60, 330)
	rrect_border(r, Color(0.05, 0.14, 0.15, 0.96), GOLD, 18, 2)
	var opp: Dictionary = Data.OPPONENTS[m.opp]
	if m.phase == "match_end":
		var mw: bool = int(m.wins[0]) >= 2
		text("대전 승리!" if mw else "대전 패배…", Vector2(r.position.x, r.position.y + 50), 32, GOLD if mw else Color("e8a0a0"), BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		if mw:
			text("★".repeat(int(m.stars)) + "☆".repeat(3 - int(m.stars)), Vector2(r.position.x, r.position.y + 92), 30, GOLD, BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		else:
			text("%s에게 졌어요. 다시 도전해 보세요!" % opp.name, Vector2(r.position.x, r.position.y + 88), 15, Color(1, 1, 1, 0.8), FONT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	else:
		text("라운드 승리!" if won else "라운드 패배", Vector2(r.position.x, r.position.y + 50), 30, GOLD if won else Color("e8a0a0"), BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		text("두 라운드를 먼저 이기면 대전 승리", Vector2(r.position.x, r.position.y + 84), 13, Color(1, 1, 1, 0.6), FONT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var rows := [
		["라운드 점수", "+%d (%s 남은 카드)" % [int(m.round_points), "상대" if won else "내"]],
		["라운드 승", "나 %d : %d %s" % [int(m.wins[0]), int(m.wins[1]), opp.name]],
		["누적 점수", "나 %d : %d 상대" % [int(m.score[0]), int(m.score[1])]],
	]
	for i in rows.size():
		var y := r.position.y + 140 + i * 34
		text(rows[i][0], Vector2(r.position.x + 24, y), 15, Color(1, 1, 1, 0.7))
		text(rows[i][1], Vector2(r.position.x + 24, y), 15, Color("fff3d6"), BOLD, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 48)
	var b := Rect2(r.position.x + 40, r.end.y - 70, r.size.x - 80, 48)
	if m.phase == "match_end":
		button(b, "계속", after_match, true)
	else:
		button(b, "다음 라운드", start_round, true)

func draw_rules() -> void:
	var v := view()
	felt_bg()
	draw_rect(Rect2(Vector2.ZERO, v), Color(0, 0, 0, 0.4))
	ctext("규칙 안내", 44, 24, GOLD, BOLD)
	if screen == "rules":
		back_button()
	var y := 90.0
	y = wrap_text("기본 규칙: 버린 더미 맨 위 카드와 같은 무늬 또는 같은 숫자의 카드를 한 장 내세요. 낼 카드가 없으면 덱에서 1장 받고, 받은 카드가 맞으면 바로 낼 수 있어요. 손패를 먼저 비우면 라운드 승리! 두 라운드를 먼저 이기면 대전 승리입니다.", Vector2(24, y), v.x - 48, 15, Color("e8efe8"), 24)
	y += 6
	y = wrap_text("점수: 이긴 사람은 상대가 남긴 카드의 점수를 얻어요. (8=50, 그림=10, A=1, 나머지=숫자)", Vector2(24, y), v.x - 48, 14, Color(1, 1, 1, 0.7), 22)
	y += 10
	text("여관별 특수 규칙", Vector2(24, y), 17, GOLD, BOLD)
	y += 30
	for key in Data.RULE_NAMES:
		var info: Array = Data.RULE_NAMES[key]
		text(info[0], Vector2(24, y), 15, Color("fff3d6"), BOLD)
		y = wrap_text(info[1], Vector2(24, y + 22), v.x - 48, 14, Color(1, 1, 1, 0.75), 21) + 6
	y += 4
	wrap_text("조작: 카드를 눌러 내기 · 키보드 ← → 선택, 스페이스 내기, ↓ 카드 받기, ESC 멈춤", Vector2(24, y), v.x - 48, 13, Color(1, 1, 1, 0.55), 20)

func _input(event: InputEvent) -> void:
	# 대전 중 규칙 보기에서 돌아오기
	if screen == "rules_from_match" and ((event is InputEventMouseButton and event.pressed) or (event is InputEventKey and event.pressed)):
		screen = "match"
		get_viewport().set_input_as_handled()

func draw_free() -> void:
	var v := view()
	felt_bg()
	draw_rect(Rect2(Vector2.ZERO, v), Color(0, 0, 0, 0.35))
	ctext("자유 대전", 44, 24, GOLD, BOLD)
	back_button()
	var n := unlocked_free()
	text("상대 (여정에서 만난 상대만)", Vector2(24, 100), 15, Color(1, 1, 1, 0.7))
	for i in Data.OPPONENTS.size():
		var col := i % 3
		var row := i / 3
		var r := Rect2(24 + col * ((v.x - 48) / 3), 112 + row * 96, (v.x - 48) / 3 - 8, 88)
		var on := i < n
		var chosen := int(free_cfg.opp) == i
		rrect_border(r, Color(0, 0, 0, 0.35) if not chosen else Color(0.3, 0.25, 0.1, 0.6), GOLD if chosen else Color(1, 1, 1, 0.15), 12, 2 if chosen else 1)
		if on:
			portrait(r.position + Vector2(r.size.x / 2, 34), i, 22)
			text(String(Data.OPPONENTS[i].name), Vector2(r.position.x, r.end.y - 10), 13, Color("fff3d6"), BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			buttons.append([r, pick_free_opp.bind(i), true])
		else:
			text("?", Vector2(r.position.x, r.get_center().y + 10), 28, Color(1, 1, 1, 0.3), BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var y := 320.0
	text("규칙 (눌러서 켜고 끄기)", Vector2(24, y), 15, Color(1, 1, 1, 0.7))
	y += 12
	var i2 := 0
	for key in Data.RULE_NAMES:
		var r := Rect2(24 + (i2 % 2) * ((v.x - 48) / 2), y + (i2 / 2) * 44, (v.x - 48) / 2 - 8, 38)
		var on: bool = key in free_cfg.rules
		rrect_border(r, Color(0.3, 0.25, 0.1, 0.7) if on else Color(0, 0, 0, 0.35), GOLD if on else Color(1, 1, 1, 0.15), 10, 1)
		text(("● " if on else "○ ") + String(Data.RULE_NAMES[key][0]), r.position + Vector2(12, 25), 14, Color("fff3d6") if on else Color(1, 1, 1, 0.5), BOLD)
		buttons.append([r, toggle_rule.bind(key), true])
		i2 += 1
	y += 3 * 44 + 18
	text("처음 손패", Vector2(24, y + 22), 15, Color(1, 1, 1, 0.7))
	for k in 3:
		var hs: int = [5, 7, 9][k]
		var r := Rect2(130 + k * 70, y, 62, 34)
		var on := int(free_cfg.hand) == hs
		rrect_border(r, Color(0.3, 0.25, 0.1, 0.7) if on else Color(0, 0, 0, 0.35), GOLD if on else Color(1, 1, 1, 0.15), 10, 1)
		text("%d장" % hs, Vector2(r.position.x, r.position.y + 23), 14, Color("fff3d6"), BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		buttons.append([r, pick_free_hand.bind(hs), true])
	button(Rect2(v.x / 2 - 120, v.y - 90, 240, 52), "대전 시작", start_free, true)

func pick_free_opp(i: int) -> void:
	free_cfg.opp = i
	sfx.play("blip")

func pick_free_hand(n: int) -> void:
	free_cfg.hand = n
	sfx.play("blip")

func pause_game() -> void:
	paused = true

func resume_game() -> void:
	paused = false

func rules_from_match() -> void:
	paused = false
	screen = "rules_from_match"

func toggle_rule(key: String) -> void:
	sfx.play("blip")
	if key in free_cfg.rules: free_cfg.rules.erase(key)
	else: free_cfg.rules.append(key)
	if key == "stack" and key in free_cfg.rules and not ("draw2" in free_cfg.rules):
		free_cfg.rules.append("draw2")
	if key == "draw2" and not ("draw2" in free_cfg.rules):
		free_cfg.rules.erase("stack")

func start_free() -> void:
	sfx.play("select")
	start_match(int(free_cfg.opp), free_cfg.rules, int(free_cfg.hand), false)

func draw_records() -> void:
	var v := view()
	felt_bg()
	draw_rect(Rect2(Vector2.ZERO, v), Color(0, 0, 0, 0.4))
	ctext("기록", 44, 24, GOLD, BOLD)
	back_button()
	var rows := [
		["대전 승리", str(int(save.wins))],
		["대전 패배", str(int(save.losses))],
		["치른 라운드", str(int(save.rounds))],
		["최고 연승", str(int(save.best_streak))],
		["여관 정복", "%d / %d" % [int(save.beaten), Data.OPPONENTS.size()]],
	]
	for i in rows.size():
		var y := 110 + i * 40
		text(rows[i][0], Vector2(40, y), 17, Color(1, 1, 1, 0.75))
		text(rows[i][1], Vector2(40, y), 17, Color("fff3d6"), BOLD, HORIZONTAL_ALIGNMENT_RIGHT, v.x - 80)
	var y2 := 330.0
	text("여관별 별", Vector2(40, y2), 17, GOLD, BOLD)
	for i in Data.OPPONENTS.size():
		var st := int(save.stars.get(str(i), 0))
		text(String(Data.OPPONENTS[i].inn), Vector2(40, y2 + 34 + i * 30), 15, Color(1, 1, 1, 0.75))
		text("★".repeat(st) + "☆".repeat(3 - st), Vector2(40, y2 + 34 + i * 30), 15, GOLD, BOLD, HORIZONTAL_ALIGNMENT_RIGHT, v.x - 80)
	if save.cleared:
		ctext("황금 카드 보유자", v.y - 50, 18, GOLD, BOLD)

func draw_ending() -> void:
	var v := view()
	felt_bg()
	for i in 24:
		var p := Vector2(fposmod(i * 53.0 + t * 20, v.x), fposmod(i * 131.0 + t * (40 + i * 3), v.y))
		draw_circle(p, 2 + (i % 3), Color(1, 0.85, 0.4, 0.6))
	draw_set_transform(Vector2(v.x / 2, v.y * 0.36), sin(t) * 0.08, Vector2.ONE * 2.0)
	var r := Rect2(-CARD_W / 2, -CARD_H / 2, CARD_W, CARD_H)
	rrect_border(r, Color("e8b84a"), Color("fff3c8"), 8, 2)
	draw_suit(Vector2.ZERO, 22, 1, Color("fff3c8"))
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	ctext("황금 카드 획득!", v.y * 0.62, 32, GOLD, BOLD)
	ctext("여섯 여관 순회를 마쳤어요", v.y * 0.62 + 36, 16, Color(1, 1, 1, 0.8))
	ctext("화면을 누르면 표지로", v.y - 40, 13, Color(1, 1, 1, 0.4 + 0.3 * sin(t * 4)))
