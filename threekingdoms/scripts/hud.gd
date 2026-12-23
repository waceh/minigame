extends Node2D
# 화면 UI: 타이틀, 상단 바, 하단 명령판, 창(훈련·점괘·도전·미션·도감), 결과, 알림
# 즉시 그리기 방식: 매 프레임 버튼 목록을 다시 만들고 입력은 직전 프레임의 버튼으로 판정한다.
const P := preload("res://scripts/pix.gd")
const R := preload("res://scripts/roster.gd")
const D := preload("res://scripts/data.gd")

const W := 1280.0
const H := 800.0
const TOP_H := 44.0
const BOT_Y := 604.0
const WIN := Rect2(288, 66, 704, 478)
const TABS := ["train", "gamble", "challenge", "mission", "bench", "book"]
const TAB_NAMES := ["훈련", "점괘", "도전", "미션", "윤회", "도감"]
const TAB_ICONS := ["up", "dice", "skull", "scroll", "people", "book"]
const TAB_KEYS := ["U", "G", "C", "M", "K", "B"]
const TRAIN_ICONS := ["sword", "sword2", "crown", "star"]
const DIM := Color("b8aec8")
const GREEN := Color("8cff9a")
const RED := Color("ff7a6a")

var game
var clock := 0.0
var mouse := Vector2(-100, -100)
var help_page := 0
var boon_paused := false   # 혼자 할 때 카드를 고르는 동안 멈춰 둔다
var boon_wait := 0.0
var pings: Array = []      # [{q, t}] 미니맵에서 깜빡일 신호
var store_pulse := 0.0     # 보관소에 장수가 들어왔을 때 탭 깜빡임
var altar_page := 0
var run_peek: Dictionary = {}   # 이어할 판 (타이틀에서 1초마다 확인)
var multi_peek: Dictionary = {}
var run_peek_t := -10.0
var hint_t := 0.0
var buttons: Array = []
var hover_tip := ""
var window := ""
var title_page := "main"
var title_diff := 1
var book_rank := 0
var book_id := 24
var toasts: Array = []
var banners: Array = []
var cards: Array = []
var flash_col := Color(1, 1, 1, 0)
var flash_t := 0.0
var gamble_fx := {}
var altar_fx := {}
var result_t := 0.0
var recipe_page := 0
var shown_recipes: Array = []
var tip_index := 0
var _book_cache := {}
var join_code := ""
var url_checked := false
var copied_t := 0.0

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if game:
		title_diff = game.diff
	tip_index = randi() % D.TIPS.size()

# ───────────── 게임이 부르는 알림 API ─────────────
func on_new_game() -> void:
	window = ""
	toasts.clear()
	banners.clear()
	cards.clear()
	shown_new.clear()
	recipe_page = 0
	gamble_fx = {}
	banners.append({"kind": "big", "title": "출진 준비", "sub": "Space로 장수를 소환하고 적이 오기 전에 진을 갖추세요", "col": P.GOLD, "t": 0.0, "life": 2.6})

func clear_notices() -> void:
	"""멀티에서 놓친 턴을 따라잡는 동안 쌓인 알림을 지운다"""
	toasts.clear()
	banners.clear()
	cards.clear()
	pings.clear()

func on_result() -> void:
	result_t = 0.0
	window = ""

func toast(text: String, col: Color = Color.WHITE, life: float = 2.8) -> void:
	for t in toasts:
		if t.text == text:
			t.t = 0.0
			return
	toasts.append({"text": text, "col": col, "t": 0.0, "life": life})
	if toasts.size() > 4:
		toasts.pop_front()

var shown_new := {}
func unit_banner(id: int, how: String) -> void:
	var fresh: bool = game.found_this_run.has(id) and not shown_new.has(id) and game.save.found.count(id) > 0
	shown_new[id] = true
	cards.append({"id": id, "how": how, "t": 0.0, "life": 2.4, "new": fresh})
	if cards.size() > 3:
		cards.pop_front()

func flash(col: Color) -> void:
	flash_col = col
	flash_t = 0.45

func big_banner(title: String, sub: String, col: Color) -> void:
	add_banner({"kind": "big", "title": title, "sub": sub, "col": col, "t": 0.0, "life": 2.4})

func chapter_banner(i: int) -> void:
	var ch: Dictionary = D.CHAPTERS[i]
	add_banner({"kind": "chapter", "title": ch.title, "sub": ch.line, "col": P.GOLD, "t": 0.0, "life": 3.0})

func boss_banner(name: String, time: float) -> void:
	add_banner({"kind": "big", "title": "적장 %s 출현!" % name, "sub": "%d초 안에 쓰러뜨리지 못하면 진영이 무너집니다" % int(time), "col": RED, "t": 0.0, "life": 2.6})

func wave_banner(w: int) -> void:
	var sub: String = D.chapter(w).grunt + " 진격"
	var tl := trait_line(w)
	if tl != "":
		sub += " · " + tl
	add_banner({"kind": "wave", "title": "제 %d 진" % w, "sub": sub, "col": P.CREAM, "t": 0.0, "life": 1.8})

static func trait_line(w: int) -> String:
	var parts: Array = []
	for t in D.wave_traits(w):
		parts.append("%s %d%%" % [D.TRAITS[t[0]].name, int(round(float(t[1]) * 100))])
	return " · ".join(parts)

func gamble_result(win: int) -> void:
	gamble_fx = {"win": win, "t": 0.0}
	if win <= 0:
		toast("꽝… 점괘가 흐립니다", Color("c8c8d8"))
	else:
		toast("군자금 점괘 · +%d금!" % win, P.GOLD)

func add_banner(b: Dictionary) -> void:
	# 같은 종류가 밀려 있으면 오래된 것을 버리고, 큰 알림이 작은 알림을 밀어낸다
	if banners.size() >= 3:
		banners.pop_front()
	if not banners.is_empty() and banners[0].kind == "wave" and b.kind != "wave":
		banners[0].t = maxf(banners[0].t, banners[0].life - 0.2)
	banners.append(b)

# ───────────── 입력 ─────────────
func handle_input(event: InputEvent) -> bool:
	if game == null:
		return false
	if event is InputEventMouseMotion:
		mouse = event.position
		return game.state != "play"
	if event is InputEventMouseButton:
		mouse = event.position
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var b := button_at(event.position)
			if not b.is_empty():
				activate(String(b.act), b.arg, bool(b.on))
				return true
		if game.state != "play":
			return true
		if game.paused:
			return true
		if event.pressed:
			if window != "" and WIN.has_point(event.position):
				return true
			if event.position.y < TOP_H or event.position.y >= BOT_Y:
				return true
		return false
	if event is InputEventKey and event.pressed and not event.echo:
		return on_key(event)
	return false

func button_at(p: Vector2) -> Dictionary:
	for i in range(buttons.size() - 1, -1, -1):
		if buttons[i].r.has_point(p):
			return buttons[i]
	return {}

func on_key(event: InputEventKey) -> bool:
	var k := event.physical_keycode
	match game.state:
		"title":
			if title_page == "multi":
				return multi_keys(event)
			if title_page != "main":
				if k == KEY_ESCAPE or k == KEY_BACKSPACE or (k == KEY_B and title_page == "book") or (k == KEY_H and title_page == "help"):
					title_page = "main"
					click()
				elif title_page == "book":
					book_keys(k)
				elif title_page == "help" and (k == KEY_LEFT or k == KEY_RIGHT or k == KEY_E):
					help_page = (help_page + (2 if k == KEY_LEFT else 1)) % 3
					click()
				return true
			match k:
				KEY_LEFT:
					title_diff = maxi(0, title_diff - 1)
					click()
				KEY_RIGHT:
					title_diff = mini(2, title_diff + 1)
					click()
				KEY_1, KEY_2, KEY_3:
					title_diff = k - KEY_1
					click()
				KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
					game.new_game(title_diff)
				KEY_W:
					activate("weekly", null, true)
				KEY_C:
					if not game.run_info().is_empty():
						activate("resume", null, true)
				KEY_B, KEY_TAB:
					title_page = "book"
					click()
				KEY_H:
					title_page = "help"
					click()
				KEY_M:
					open_multi()
			return true
		"result":
			if result_t < 0.6:
				return true
			match k:
				KEY_ENTER, KEY_KP_ENTER, KEY_R, KEY_SPACE:
					activate("retry", null, true)
				KEY_E:
					if not game.multi and game.result.get("won", false) and not game.result.get("endless", false):
						activate("endless", null, true)
				KEY_ESCAPE, KEY_T:
					go_title()
			return true
		"play":
			if rejoining():
				if k == KEY_ESCAPE and game.net.state == "back":
					go_title()
				return true
			if window == "boon":
				if k >= KEY_1 and k <= KEY_3:
					activate("boon", k - KEY_1, true)
				elif k == KEY_ESCAPE or k == KEY_T:
					close_boons()
				return true
			if game.paused:
				if k == KEY_P or k == KEY_ESCAPE:
					game.issue(["pause"])
				return true
			match k:
				KEY_ESCAPE:
					if game.pending_order != "":
						return false
					if window != "":
						window = ""
						return true
					return false
				KEY_U: toggle_window("train")
				KEY_G: toggle_window("gamble")
				KEY_C: toggle_window("challenge")
				KEY_M: toggle_window("mission")
				KEY_B: toggle_window("book")
				KEY_TAB:
					window = ""
					game.toggle_store_view()
				KEY_K: toggle_window("bench")
				KEY_T:
					if game.offers.is_empty():
						return false
					open_boons()
				KEY_V: game.store_or_deploy()
				KEY_R:
					if window == "bench":
						if event.shift_pressed:
							spin_altar_all()
						else:
							spin_altar()
					else:
						return false
				KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6:
					var slot := k - KEY_1
					if slot < shown_recipes.size():
						game.issue(["craft", shown_recipes[slot], game.selected])
					elif slot == 0 and int(game.any_unit(game.selected).get("rank", 0)) == 5:
						game.issue(["awaken", game.selected])
				KEY_E:
					recipe_page += 1
				KEY_Q:
					game.toggle_music()
				_:
					if window == "book":
						return book_keys(k)
					return false
			return true
	return false

func rejoining() -> bool:
	return game.multi and (game.net.state == "back" or game.catching)

func open_multi() -> void:
	title_page = "multi"
	click()

func multi_keys(event: InputEventKey) -> bool:
	var k := event.physical_keycode
	var net = game.net
	if k == KEY_ESCAPE:
		net.leave()
		title_page = "main"
		click()
		return true
	if net.state in ["idle", "closed"]:
		if k == KEY_BACKSPACE:
			join_code = join_code.substr(0, maxi(0, join_code.length() - 1))
		elif k == KEY_ENTER or k == KEY_KP_ENTER:
			if join_code.length() == 4:
				net.join_room(join_code)
		elif join_code.length() < 4:
			var ch := ""
			if k >= KEY_A and k <= KEY_Z:
				ch = char(k)
			elif k >= KEY_0 and k <= KEY_9:
				ch = char(k)
			if ch != "":
				join_code += ch
				click()
	elif net.state == "lobby":
		if k == KEY_ENTER or k == KEY_KP_ENTER:
			if net.is_host():
				net.start()
		elif k >= KEY_1 and k <= KEY_3 and net.is_host():
			net.set_diff(k - KEY_1)
	return true

func book_keys(k: int) -> bool:
	var ids := book_ids(book_rank)
	var i := ids.find(book_id)
	match k:
		KEY_LEFT: i -= 1
		KEY_RIGHT: i += 1
		KEY_UP: i -= 5
		KEY_DOWN: i += 5
		KEY_PAGEUP:
			book_rank = (book_rank + 5) % 6
			book_id = book_ids(book_rank)[0]
			return true
		KEY_PAGEDOWN:
			book_rank = (book_rank + 1) % 6
			book_id = book_ids(book_rank)[0]
			return true
		_:
			return false
	book_id = ids[clampi(i, 0, ids.size() - 1)]
	return true

func ping(q: int, text: String) -> void:
	toast("%dP %s · %s" % [q + 1, game.seat_names[q], text], SEAT_COLS[q])
	pings.append({"q": q, "t": 0.0})
	if game.sfx:
		var was: bool = game.sfx.quiet
		game.sfx.quiet = false
		game.sfx.play("ping")
		game.sfx.quiet = was

# 처음 한 번만 뜨는 안내 (저장에 남는다). 한 번에 하나씩
func hint(key: String, text: String) -> bool:
	var seen: Dictionary = game.save.get("hints", {})
	if seen.has(key):
		return false
	seen[key] = true
	game.save["hints"] = seen
	game.write_save()
	toast("도움말 · " + text, Color("8cd8ff"), 6.0)
	return true

func check_hints() -> void:
	"""지금 상황에 맞는 첫 안내 (0.5초마다, 앞의 안내가 사라진 뒤)"""
	if game.state != "play" or game.spectating() or game.paused or window != "":
		return
	for t in toasts:
		if String(t.text).begins_with("도움말"):
			return
	if not game.ready_map.is_empty() and hint("arrow", "머리 위 화살표를 누르면 바로 조합합니다"):
		return
	for t in D.wave_traits(game.wave):
		var td: Dictionary = D.TRAITS[t[0]]
		if hint("trait_" + String(t[0]), "%s: %s → %s" % [td.name, td.desc, td.tip]):
			return
	if game.synergy_tiers(game.synergy_counts()).max() > 0 and hint("synergy", "진영 결속 발동! 오른쪽 아래에서 단계를 확인하세요"):
		return
	if game.units.size() >= 45 and hint("full", "전장이 붐비면 V로 보관소에 보관하세요. Tab으로 보관소를 봅니다"):
		return
	if game.wave >= 6 and game.goal_id() < 0:
		hint("goal", "도감(B)에서 목표 장수를 정하면 필요한 재료를 따라갑니다")

func on_stored(u: Dictionary, field_full: bool) -> void:
	store_pulse = 1.0
	if field_full:
		toast("전장이 가득 차 %s은(는) 보관소로 갔습니다 (Tab)" % R.title(u.id), Color("8cffc0"))

func on_offer() -> void:
	toast("강화 카드가 도착했습니다 · T로 고르기", P.GOLD)
	if not game.multi and window == "" and not game.paused:
		open_boons()

func open_boons() -> void:
	if game.offers.is_empty():
		return
	window = "boon"
	if not game.multi and not game.paused:
		game.paused = true
		boon_paused = true
	click()

func close_boons() -> void:
	if window == "boon":
		window = ""
	if boon_paused:
		game.paused = false
		boon_paused = false

func toggle_window(w: String) -> void:
	window = "" if window == w else w
	click()

func click() -> void:
	if game and game.sfx:
		game.sfx.play("click")

func go_title() -> void:
	game.go_title()
	title_page = "main"
	window = ""

func activate(act: String, arg, on: bool) -> void:
	if not on:
		if game.sfx:
			game.sfx.play("deny")
		return
	match act:
		"start": game.new_game(title_diff)
		"diff":
			if title_diff == int(arg):
				game.new_game(title_diff)
			else:
				title_diff = int(arg)
				click()
		"title_page":
			title_page = String(arg)
			click()
		"summon": game.issue(["summon"])
		"sell": game.sell_selected()
		"stop": game.issue(["stop", game.selection.duplicate()])
		"hold": game.issue(["hold", game.selection.duplicate()])
		"attack": game.begin_attack_order()
		"next": game.issue(["next"])
		"window": toggle_window(String(arg))
		"close":
			window = ""
			if game.state == "title":
				title_page = "main"
			click()
		"train": game.issue(["train", int(arg)])
		"gamble": game.issue(["gamble", int(arg)])
		"challenge":
			if game.challenge_ready(int(arg)) and game.issue(["challenge", int(arg)]):
				window = ""
		"craft": game.issue(["craft", int(arg), game.selected])
		"boon":
			if boon_wait > 0 or game.offers.is_empty():
				return
			if game.issue(["boon", int(arg)]) or game.multi:
				boon_wait = 0.4
				if game.offers.size() <= (1 if game.multi else 0):
					close_boons()
		"boon_open": open_boons()
		"awaken": game.issue(["awaken", int(arg)])
		"coop":
			var kind: String = arg[0]
			if kind == "gift":
				if game.selected < 0:
					game.notify("보낼 장수를 먼저 고르세요", true)
				elif game.locked.has(game.selected):
					game.notify("잠근 장수는 보내지 않습니다", true)
				else:
					game.issue(["gift", game.selected])
			else:
				game.issue([kind, int(arg[1])])
			click()
		"boon_later": close_boons()
		"help_page":
			help_page = (help_page + 1) % 3
			click()
		"goal":
			game.set_goal(int(arg))
			click()
		"goal_open":
			var grc := R.recipe_for(int(arg))
			var gi: int = R.RECIPES.find(grc)
			if gi >= 0 and game.can_craft(grc) and game.goal_progress < 1.0:
				game.issue(["craft", gi, -1])
			else:
				book_rank = R.data(int(arg)).rank
				book_id = int(arg)
				window = "book"
				click()
		"lock":
			game.toggle_lock()
		"store": game.store_or_deploy()
		"store_rank": game.issue(["store_rank", int(arg)])
		"deploy": game.issue(["deploy", [int(arg)]])
		"auto_store": game.toggle_auto_store()
		"altar_page":
			altar_page += 1
			if altar_page * 40 >= game.store_groups(game.local_seat).filter(func(g): return int(g.rank) <= 2).size():
				altar_page = 0
			click()
		"store_page":
			game.store_turn_page(int(arg))
			click()
		"altar_group":
			if altar_busy():
				return
			var pick := -1
			for g in game.store_groups(game.local_seat):
				if int(g.id) == int(arg):
					for uid in g.uids:
						if not game.altar.has(uid) and not game.locked.has(uid):
							pick = uid
							break
			if pick < 0:
				game.notify("더 올릴 수 있는 장수가 없습니다 (잠근 장수는 올리지 않습니다)", true)
				return
			game.issue(["altar", pick])
			click()
		"store_view":
			window = ""
			game.view_seat(int(arg))
			click()
		"deploy_all": game.issue(["deploy_all"])
		"altar":
			if altar_busy():
				return
			if game.locked.has(int(arg)) and not game.altar.has(int(arg)):
				game.notify("잠근 장수는 윤회단에 올리지 않습니다 (필드에서 L로 해제)", true)
				return
			game.issue(["altar", int(arg)])
			click()
		"altar_auto":
			if not altar_busy():
				game.issue(["altar_auto", game.locked.keys()])
				click()
		"spin": spin_altar()
		"spin_all": spin_altar_all()
		"page":
			recipe_page += 1
			click()
		"pick":
			game.selected = int(arg)
			click()
		"book_rank":
			book_rank = int(arg)
			book_id = book_ids(book_rank)[0]
			click()
		"book_id":
			book_id = int(arg)
			click()
		"speed": game.issue(["speed"])
		"pause": game.issue(["pause"])
		"music": game.toggle_music()
		"retry":
			if game.multi:
				if game.net.is_host():
					game.net.start()
			else:
				game.new_game(game.diff)
		"title": go_title()
		"weekly": game.new_game(1, [], 0, true)
		"option":
			if arg == "music":
				game.toggle_music()
			else:
				game.save[arg] = not game.save.get(arg, true)
				game.write_save()
			click()
		"resume":
			game.resume_run()
			run_peek_t = -10.0
		"endless":
			game.continue_endless()
		"multi": open_multi()
		"mp_resume":
			var info: Dictionary = game.multi_info()
			if not info.is_empty():
				title_page = "multi"
				game.net.resume(info)
				click()
		"mp_create": game.net.create_room()
		"mp_code": ask_join_code()
		"mp_join":
			if join_code.length() == 4:
				game.net.join_room(join_code)
		"mp_leave":
			game.net.leave()
			click()
		"mp_back":
			game.net.leave()
			title_page = "main"
			click()
		"mp_diff": game.net.set_diff(int(arg))
		"mp_start": game.net.start()
		"mp_copy":
			if game.net.copy_link():
				copied_t = 2.0
				click()
		"zoom": game.toggle_zoom()
		"view":
			game.view_seat(int(arg))
			click()

# ───────────── 갱신 ─────────────
func _process(dt: float) -> void:
	clock += dt
	result_t += dt
	copied_t = maxf(0.0, copied_t - dt)
	boon_wait = maxf(0.0, boon_wait - dt)
	store_pulse = maxf(0.0, store_pulse - dt)
	hint_t -= dt
	if hint_t <= 0:
		hint_t = 0.5
		check_hints()
	for pg in pings:
		pg.t += dt
	pings = pings.filter(func(pg): return pg.t < 3.0)
	if not url_checked and game and game.state == "title" and game.net:
		url_checked = true
		var code: String = game.net.url_room()
		# 멀티 도중 새로고침했으면 하던 자리로 바로 돌아간다
		var back: Dictionary = game.multi_info()
		var ticket: String = game.net.lobby_ticket()
		if not back.is_empty() and (String(back.room) == code or game.tab_seat() == int(back.seat)):
			activate("mp_resume", null, true)
		elif ticket != "" and (code == "" or ticket.begins_with(code + "|")) and game.net.resume_lobby(ticket):
			title_page = "multi"   # 대기실에서 새로고침됐다
		elif code.length() == 4:
			join_code = code
			title_page = "multi"
			game.net.join_room(code)
	flash_t = maxf(0.0, flash_t - dt)
	for t in toasts:
		t.t += dt
	toasts = toasts.filter(func(t): return t.t < t.life)
	if not banners.is_empty():
		banners[0].t += dt
		if banners[0].t >= banners[0].life:
			banners.pop_front()
	for c in cards:
		c.t += dt
	cards = cards.filter(func(c): return c.t < c.life)
	if not altar_fx.is_empty():
		altar_fx.t += dt
		if altar_fx.t >= 1.1 and not altar_fx.shown:
			altar_fx.shown = true
			if game.field:
				game.field.summon_fx(game.SUMMON_POINT, int(altar_fx.rank))
			if altar_fx.up:
				flash(R.RANK_COLORS[int(altar_fx.rank)])
				toast("윤회 대성공! %s %s" % [R.RANKS[int(altar_fx.rank)], R.data(int(altar_fx.id)).name], P.rank_color(int(altar_fx.rank)))
			if game.sfx:
				game.sfx.play("summon%d" % mini(int(altar_fx.rank), 5))
		if altar_fx.t > 3.0:
			altar_fx = {}
	if not gamble_fx.is_empty():
		gamble_fx.t += dt
		if gamble_fx.t > 1.8:
			gamble_fx = {}
	if int(clock / 9.0) != int((clock - dt) / 9.0):
		tip_index = (tip_index + 1) % D.TIPS.size()
	queue_redraw()

func ask_join_code() -> void:
	"""폰에는 키보드가 없으니 브라우저 입력창으로 방 코드를 받는다"""
	if not OS.has_feature("web"):
		return
	var v = JavaScriptBridge.eval("(function(){var s=prompt('방 코드 4자리를 입력하세요','');return s==null?'':s;})()", true)
	var code := ""
	for ch in String(v if v != null else "").to_upper():
		if (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9"):
			code += ch
	if code == "":
		return
	join_code = code.substr(0, 4)
	click()
	if join_code.length() == 4:
		game.net.join_room(join_code)

# ───────────── 그리기 도구 ─────────────
func btn(r: Rect2, act: String, arg = null, tip: String = "", on: bool = true) -> bool:
	buttons.append({"r": r, "act": act, "arg": arg, "tip": tip, "on": on})
	var hot := r.has_point(mouse)
	if hot and tip != "":
		hover_tip = tip
	return hot

func button_box(r: Rect2, style: String, act: String, arg = null, tip: String = "", on: bool = true) -> bool:
	var hot := btn(r, act, arg, tip, on)
	P.panel(self, r, style if on else "gray", 1.0, r.size.y >= 40)
	if hot and on:
		draw_rect(r.grow(-2), Color(1, 1, 1, 0.1))
	return hot

func label_button(r: Rect2, text: String, style: String, act: String, arg = null, tip: String = "", on: bool = true, size: int = 24) -> void:
	button_box(r, style, act, arg, tip, on)
	var col := P.CREAM if on else Color("8a8498")
	if style == "gold" and on:
		col = Color("3a2208")
	var th := 26.0 if size <= 24 else size * 1.1
	P.text(self, Vector2(r.get_center().x, r.get_center().y - th * 0.5), text, size, col, 1, P.INK if not (style == "gold" and on) else Color(0, 0, 0, 0))

func key_hint(p: Vector2, s: String) -> void:
	var w := P.width(s, 20) + 8
	draw_rect(Rect2(p - Vector2(w, 0), Vector2(w, 20)), Color(0.06, 0.04, 0.1, 0.8))
	P.text_plain(self, p + Vector2(-w + 4, 0), s, 20, Color("d8d0e8"))

func dim_screen(a: float) -> void:
	draw_rect(Rect2(0, 0, W, H), Color(0.04, 0.02, 0.07, a))

func unit_frame_box(r: Rect2, id: int, rank: int, mod: Color = Color.WHITE) -> void:
	draw_rect(r, P.INK)
	draw_rect(r.grow(-2), P.rank_color(rank).darkened(0.55))
	draw_rect(Rect2(r.position + Vector2(2, 2), Vector2(r.size.x - 4, 2)), P.rank_color(rank))
	draw_rect(Rect2(r.position.x + 2, r.end.y - 4, r.size.x - 4, 2), P.rank_color(rank).darkened(0.2))
	P.portrait(self, id, r.grow(-4), "idle0", mod)

static func fmt_num(v: float) -> String:
	if v >= 1000000:
		return "%.1fM" % (v / 1000000.0)
	if v >= 10000:
		return "%.1fK" % (v / 1000.0)
	return str(int(v))

static func pct(v: float) -> String:
	return ("%d%%" % int(round(v))) if absf(v - round(v)) < 0.05 else ("%.1f%%" % v)

static func fmt_time(sec: float) -> String:
	return "%d:%02d" % [int(sec) / 60, int(sec) % 60]

func book_ids(rank: int) -> Array:
	if _book_cache.has(rank):
		return _book_cache[rank]
	var ids: Array = []
	for id in R.DATA:
		if int(R.DATA[id].rank) == rank:
			ids.append(int(id))
	ids.sort_custom(func(a, b):
		var fa: int = R.DATA[a].faction
		var fb: int = R.DATA[b].faction
		return a < b if fa == fb else fa < fb)
	_book_cache[rank] = ids
	return ids

func found(id: int) -> bool:
	return game.save.found.has(id)

# ───────────── 그리기 ─────────────
func _draw() -> void:
	buttons.clear()
	hover_tip = ""
	if game == null:
		return
	match game.state:
		"title": draw_title()
		"play": draw_play()
		"result": draw_result()
	if flash_t > 0:
		draw_rect(Rect2(0, 0, W, H), Color(flash_col.r, flash_col.g, flash_col.b, flash_t / 0.45 * 0.45))
	if hover_tip != "":
		draw_tooltip(hover_tip)

func draw_tooltip(s: String) -> void:
	var lines := s.split("\n")
	var w := 0.0
	for l in lines:
		w = maxf(w, P.width(l, 20))
	w = minf(w, 380) + 24
	var h := lines.size() * 24 + 16
	var p := mouse + Vector2(18, 18)
	if p.x + w > W - 4:
		p.x = mouse.x - w - 10
	if p.y + h > H - 4:
		p.y = mouse.y - h - 10
	P.panel(self, Rect2(p, Vector2(w, h)), "night", 0.96, false)
	var y := p.y + 8
	for i in range(lines.size()):
		P.text_plain(self, Vector2(p.x + 12, y), lines[i], 20, P.GOLD if i == 0 else P.CREAM)
		y += 24

# ───────────── 타이틀 ─────────────
func draw_title() -> void:
	draw_bottom_bg()
	dim_screen(0.5)
	if title_page == "book":
		draw_window_frame(false)
		draw_book(content_rect())
		return
	if title_page == "help":
		draw_help()
		return
	if title_page == "multi":
		draw_multi()
		return
	# 깃발 띠
	for i in range(18):
		var x := 20 + i * 72
		var wave := sin(clock * 2.0 + i * 0.7) * 3
		draw_rect(Rect2(x, 0, 4, 40 + wave), Color("4a2e1a"))
		draw_rect(Rect2(x + 4, 4 + wave, 22, 14), [Color("2e8a5a"), Color("3a5ab0"), Color("b8402e")][i % 3])
	var bob: float = round(sin(clock * 1.6) * 3) * 2
	var lw := 158.0 * 4
	draw_texture_rect(P.LOGO, Rect2(640 - lw * 0.5, 54 + bob, lw, 33 * 4), false)
	P.text(self, Vector2(640, 196), "원랜디식 삼국지 랜덤 디펜스  ·  30진을 버티고 천하를 평정하라", 24, P.CREAM, 1)
	draw_parade(Vector2(0, 300))
	for i in range(3):
		var d: Dictionary = D.DIFFS[i]
		var r := Rect2(170 + i * 320, 330, 300, 178)
		var sel := i == title_diff
		var hot := btn(r, "diff", i, "", true)
		P.panel(self, r, "gold" if sel else "night", 1.0)
		if hot and not sel:
			draw_rect(r.grow(-2), Color(1, 1, 1, 0.07))
		var ink := Color("3a2208") if sel else P.CREAM
		P.text(self, Vector2(r.get_center().x, r.position.y + 16), d.name, 36, d.color if not sel else Color("3a1a08"), 1, P.INK if not sel else Color(0, 0, 0, 0))
		P.wrap(self, r.position + Vector2(20, 66), d.desc, r.size.x - 40, 20, ink, 24)
		var best: int = int(game.save.best[i])
		var clears: int = int(game.save.clears[i])
		var rec := "최고 %d진" % best if clears == 0 else "평정 %d회" % clears
		P.text_plain(self, Vector2(r.get_center().x, r.end.y - 34), rec, 20, ink if sel else DIM, 1)
		key_hint(Vector2(r.end.x - 10, r.position.y + 10), str(i + 1))
	label_button(Rect2(490, 528, 300, 64), "출 진", "gold", "start", null, "선택한 난이도로 시작 (Enter)", true, 36)
	# 주간 도전 (왼쪽) · 이어하기 (오른쪽)
	var wk: int = game.current_week()
	var wm: Dictionary = D.WEEKLY[wk % D.WEEKLY.size()]
	var wrec: Dictionary = game.save.get("weekly", {})
	var wbest := int(wrec.get("best", 0)) if int(wrec.get("week", -1)) == wk else 0
	var wtip := "주간 도전 (W) · %s\n%s\n보통 난이도 · 이번 주 모두 같은 규칙과 시작\n이번 주 기록: %s" % [wm.name, wm.desc, ("평정!" if wrec.get("won", false) and int(wrec.get("week", -1)) == wk else ("%d진" % wbest if wbest > 0 else "없음"))]
	var wr := Rect2(170, 528, 300, 64)
	button_box(wr, "jade", "weekly", null, wtip)
	P.text(self, Vector2(wr.get_center().x, wr.position.y + 4), "주간 도전", 24, P.CREAM, 1)
	P.text_plain(self, Vector2(wr.get_center().x, wr.position.y + 34), wm.name + (" · %d진" % wbest if wbest > 0 else ""), 20, Color("8cffc0"), 1)
	peek_runs()
	if not run_peek.is_empty():
		var rr := Rect2(810, 528, 300, 64)
		var rname: String = D.DIFFS[int(run_peek.diff)].name if int(run_peek.get("week_mod", -1)) < 0 else "주간"
		button_box(rr, "lacquer", "resume", null, "그만둔 판을 이어 합니다 (C)\n%s · 제%d진 · 부대 %d" % [rname, int(run_peek.wave), (run_peek.get("s_units", []) as Array).size()])
		P.text(self, Vector2(rr.get_center().x, rr.position.y + 4), "이어하기", 24, P.CREAM, 1)
		P.text_plain(self, Vector2(rr.get_center().x, rr.position.y + 34), "%s · 제%d진%s" % [rname, int(run_peek.wave), " · 무한" if run_peek.get("endless", false) else ""], 20, P.GOLD, 1)
	var found_n: int = game.save.found.size()
	label_button(Rect2(277, 610, 170, 48), "멀티 · 2인" if multi_peek.is_empty() else "멀티 · 하던 판", "jade" if multi_peek.is_empty() else "gold", "multi", null, "친구와 함께 (M)\n두 사람이 나란히 붙은 진영을 함께 지킵니다", true, 20)
	label_button(Rect2(462, 610, 170, 48), "도감 %d/%d" % [found_n, R.DATA.size()], "lacquer", "title_page", "book", "장수와 조합법 (B)", true, 20)
	label_button(Rect2(647, 610, 170, 48), "도움말", "lacquer", "title_page", "help", "규칙과 조작 (H)", true, 20)
	label_button(Rect2(832, 610, 170, 48), "음악 " + ("켜짐" if game.save.get("music", true) else "꺼짐"), "lacquer", "music", null, "배경 음악 켜고 끄기", true, 20)
	P.text_plain(self, Vector2(640, 680), "판 %d회  ·  누적 처치 %s  ·  ← → 난이도  ·  Enter 출진" % [int(game.save.games), fmt_num(float(game.save.kills))], 20, DIM, 1)
	P.text(self, Vector2(640, 740), D.TIPS[tip_index], 20, Color("e8dcc0"), 1)

func peek_runs() -> void:
	"""이어할 수 있는 판이 있는지 1초마다 본다"""
	if clock - run_peek_t > 1.0:
		run_peek_t = clock
		run_peek = game.run_info()
		multi_peek = game.multi_info()

func draw_multi() -> void:
	var net = game.net
	var r := Rect2(240, 60, 800, 660)
	P.panel(self, r, "lacquer")
	P.text(self, Vector2(640, r.position.y + 20), "함께 지키기 · 2인", 36, P.GOLD, 1)
	P.text_plain(self, Vector2(640, r.position.y + 74), "두 진영이 나란히 붙어 있고, 내 칸을 한 바퀴 돈 적은 옆 사람 칸으로 넘어갑니다.", 20, P.CREAM, 1)
	P.text_plain(self, Vector2(640, r.position.y + 98), "적 한도와 적장 시간은 모두가 함께 짊어집니다. 적장 보상은 모두에게.", 20, DIM, 1)
	var c := Rect2(r.position.x + 40, r.position.y + 140, r.size.x - 80, 420)
	match String(net.state):
		"idle", "closed":
			P.text(self, Vector2(640, c.position.y + 10), "내 이름 · " + net.my_name, 24, P.CREAM, 1)
			label_button(Rect2(c.position.x + 40, c.position.y + 70, 300, 120), "방 만들기", "gold", "mp_create", null, "새 방을 만들고 코드를 친구에게 알려 주세요", true, 36)
			var jr := Rect2(c.end.x - 340, c.position.y + 70, 300, 120)
			btn(jr, "mp_code", null, "눌러서 코드를 입력하세요 (키보드로도 됩니다)")
			P.panel(self, jr, "night", 1.0)
			P.text_plain(self, Vector2(jr.get_center().x, jr.position.y + 10), "방 코드 입력 · 눌러서 입력", 20, DIM, 1)
			for i in range(4):
				var cr := Rect2(jr.position.x + 34 + i * 60, jr.position.y + 40, 50, 60)
				draw_rect(cr, Color("1a1424"))
				draw_rect(cr, P.GOLD if i == join_code.length() and int(clock * 2) % 2 == 0 else Color("4a4068"), false, 2.0)
				if i < join_code.length():
					P.text(self, Vector2(cr.get_center().x, cr.position.y + 8), join_code[i], 36, P.CREAM, 1)
			label_button(Rect2(jr.position.x, jr.end.y + 12, jr.size.x, 52), "참가하기 (Enter)", "jade", "mp_join", null, "코드 4자리를 키보드로 입력하세요", join_code.length() == 4, 24)
			peek_runs()
			if not multi_peek.is_empty():
				label_button(Rect2(c.position.x + 40, jr.end.y + 12, 300, 52), "하던 판으로 돌아가기", "gold", "mp_resume", null, "방 %s · 제%d진\n상대가 아직 하고 있으면 놓친 만큼 빠르게 따라잡습니다" % [multi_peek.room, int(multi_peek.r_wave)], true, 24)
			if net.error != "":
				P.text(self, Vector2(640, c.position.y + 290), net.error, 24, RED, 1)
				if net.server_url() == "":
					P.text_plain(self, Vector2(640, c.position.y + 326), "중계 서버를 배포한 뒤 web/index.html의 TK_SERVER에 주소를 넣어 주세요", 20, DIM, 1)
			P.text_plain(self, Vector2(640, c.end.y - 24), "친구가 보낸 링크로 들어오면 코드가 자동으로 들어갑니다", 20, DIM, 1)
		"connecting", "back":
			P.text(self, Vector2(640, c.position.y + 150), ("연결 중" if net.state != "back" else ("방으로 돌아가는 중" if net.in_lobby() else "하던 판으로 돌아가는 중")) + ".".repeat(int(clock * 3) % 4), 36, P.CREAM, 1)
			label_button(Rect2(540, c.position.y + 240, 200, 52), "취소", "dark", "mp_leave", null, "", true, 24)
		"lobby", "game":
			P.text_plain(self, Vector2(c.position.x, c.position.y), "방 코드", 20, DIM)
			P.text(self, Vector2(c.position.x, c.position.y + 20), net.room, 48, P.GOLD)
			label_button(Rect2(c.position.x + 170, c.position.y + 26, 180, 44), "링크 복사됨!" if copied_t > 0 else "초대 링크 복사", "dark", "mp_copy", null, "이 링크로 들어오면 바로 이 방에 참가합니다", true, 20)
			# 두 자리
			for q in range(game.MAX_SEATS):
				var sr := Rect2(c.position.x + (q % 2) * 362, c.position.y + 120, 356, 140)
				var who: Dictionary = {}
				for pl in net.players:
					if int(pl.seat) == q:
						who = pl
				if who.is_empty():
					draw_rect(sr, Color("1a1424"))
					draw_rect(sr, Color("3a3050"), false, 2.0)
					P.text_plain(self, sr.get_center() - Vector2(0, 12), "빈 자리", 20, Color("6a6480"), 1)
					continue
				var mine: bool = q == net.seat
				P.panel(self, sr, "jade" if mine else "night", 1.0, false)
				var ids := [0, 3, 6, 9]
				unit_frame_box(Rect2(sr.position + Vector2(12, 30), Vector2(80, 80)), ids[q], 3)
				P.text(self, sr.position + Vector2(108, 34), "%dP  %s" % [q + 1, String(who.name)], 24, P.CREAM)
				var tag := ""
				if bool(who.get("host", false)):
					tag = "방장"
				if mine:
					tag += (" · " if tag != "" else "") + "나"
				if bool(who.get("away", false)):
					tag = "연결 끊김 · 기다리는 중"
				P.text_plain(self, sr.position + Vector2(108, 72), tag, 20, P.GOLD)
			# 난이도
			var host: bool = net.is_host()
			var away: bool = net.anyone_away()
			P.text_plain(self, Vector2(c.position.x, c.position.y + 334), "난이도", 20, DIM)
			for i in range(3):
				var dr := Rect2(c.position.x + 76 + i * 128, c.position.y + 324, 120, 44)
				var on: bool = i == net.diff
				button_box(dr, "gold" if on else "dark", "mp_diff", i, "방장만 바꿀 수 있습니다 (%d)" % (i + 1), host)
				P.text(self, Vector2(dr.get_center().x, dr.position.y + 9), D.DIFFS[i].name, 20, Color("3a1a08") if on else P.CREAM, 1, Color(0, 0, 0, 0) if on else P.INK)
			label_button(Rect2(c.end.x - 220, c.position.y + 316, 220, 60), ("친구 기다리는 중" if away else "출진 (Enter)") if host else "방장 대기 중", "gold" if host and not away else "gray", "mp_start", null, "연결이 끊긴 친구가 돌아오면 시작할 수 있습니다\n자리는 5분 동안 남아 있습니다" if away else "모두 모이면 시작하세요", host and not away, 24)
			if net.error != "":
				P.text(self, Vector2(640, c.end.y - 30), net.error, 20, RED, 1)
	label_button(Rect2(540, r.end.y - 70, 200, 50), "돌아가기", "lacquer", "mp_back", null, "Esc", true, 24)

func draw_parade(base: Vector2) -> void:
	# 타이틀 위를 지나가는 장수 행렬
	var ids := [201, 9, 15, 0, 1, 2, 3, 10, 18, 6, 11, 7, 208, 202]
	var span := 1480.0
	for i in range(ids.size()):
		var x := fmod(clock * 46.0 + i * span / ids.size(), span) - 100
		var frame := "walk0" if int(clock * 6 + i) % 2 == 0 else "walk1"
		var feet := Vector2(round(x / 2) * 2, base.y)
		draw_rect(Rect2(feet + Vector2(-10, -2), Vector2(20, 4)), Color(0, 0, 0, 0.3))
		P.unit(self, ids[i], feet, frame, 2, false, Color(1, 1, 1, 1) if found(ids[i]) else Color(0.05, 0.03, 0.1, 0.9))

func draw_help() -> void:
	var r := Rect2(190, 50, 900, 700)
	P.panel(self, r, "paper")
	P.text(self, Vector2(640, r.position.y + 20), "난세의 수호자 · 전투 교본", 36, Color("5a2a12"), 1, Color("fff0c8"))
	var ink := Color("3a2a1e")
	var y := r.position.y + 84
	var lines1 := [
		["규칙", "적은 진영 둘레의 길을 끝없이 돕니다. 살아 있는 적이 한도(입문 100 · 보통 80 · 난세 70)에 닿으면 패배. 5진마다 적장이 나오고, 제한 시간 안에 쓰러뜨려야 합니다. 30진의 동탁을 잡으면 천하 평정."],
		["소환", "Space 또는 소환 버튼 · 20금. 흔함 80% · 안흔함 17% · 희귀 3%. 훈련의 '소환 운'으로 확률이 오릅니다."],
		["조합", "장수를 고르면 오른쪽 아래에 그 장수로 만드는 조합이 뜹니다. 아무도 안 고르면 지금 가능한 조합이 모두 보입니다. 숫자키 1~6으로 바로 조합."],
		["등급", "흔함 → 안흔함 → 희귀 → 전설 → 히든 → 초월. 희귀 이상은 기력이 차면 고유 기술을 씁니다."],
		["자원", "금화: 처치·진 보상·판매. 보옥: 적장·도전 보스·미션 보상. 보옥으로 점괘를 쳐 높은 등급을 부릅니다."],
		["명령", "좌클릭 선택 · 드래그 범위 선택 · 더블클릭 같은 장수 모두 · 우클릭 이동/집중 공격 · A 공격 이동 · H 사수 · S 정지 · Del 판매"],
	]
	var lines2 := [
		["창", "U 훈련 · G 점괘 · C 도전 · M 미션 · K 윤회단 · B 도감 · V 보관/출전 · Tab 보관소 · T 강화 카드 · L 잠금 · N 다음 진 · F 배속 · P 일시정지 · Q 음악"],
		["병종", "방패병은 원거리 피해 절반, 기병은 빠르고 둔화가 안 들음, 주술사는 주변 적 회복(먼저 잡기), 거한은 매우 단단하고 기절하지 않음. 화면 위쪽에 다음 진 구성이 미리 뜹니다."],
		["결속", "필드의 희귀 이상, 서로 다른 같은 진영 장수 3·5·7명이면 그 진영 장수가 강해집니다. 촉 공격 속도 · 위 적장·정예 피해 · 오 치명타."],
		["보관소", "전장 아래 칸에 한도 없이 모아 둡니다(Tab). 같은 장수는 한 칸에 ×개수로. 클릭 한 명 · Shift 한 명 더 · 더블클릭 모두. V로 전장 ↔ 보관소, Z로 한 화면에 보고 우클릭으로 옮기기. '흔함 자동 보관'을 켜면 소환한 흔함이 곧장 보관소로."],
		["편의", "조합 가능한 장수 머리 위 화살표를 누르면 바로 조합. 도감에서 '목표'를 정하면 필요한 재료가 왼쪽 위에 보입니다. L 잠금 · 귀한 장수는 두 번 눌러야 팝니다."],
	]
	var lines3 := [
		["카드", "3·8·13·18·23·28진이 시작될 때 강화 카드 셋 중 하나를 고릅니다(T). 공격력, 소환 비용, 치명타, 적 한도, 진영 깃발 같은 18종. 혼자 할 때는 고르는 동안 멈춥니다."],
		["각성", "초월 장수를 고르면 오른쪽 아래에 각성이 뜹니다. 같은 진영 전설 1명 + 보옥 15로 공격력 ×1.6 · 기력 충전 +30%. 한 번만."],
		["모드", "이어하기: 혼자 하던 판은 진마다 저장되어 타이틀에서 이어 합니다(C). 무한 진격: 평정 뒤 E로 31진부터 끝없이. 주간 도전(W): 주마다 바뀌는 규칙."],
		["멀티", "두 사람이 나란히 붙은 진영을 지킵니다. 내 칸을 한 바퀴 돈 적은 옆 사람 칸으로 넘어갑니다. 미니맵·F1/F2로 상대 진영 보기, Z 네 칸 보기(아래는 보관소). 미니맵 아래에서 금화·장수 보내기와 신호, 도전 창에 연합 보스."],
	]
	var pages := [lines1, lines2, lines3]
	var lines: Array = pages[help_page % pages.size()]
	for l in lines:
		P.text_plain(self, Vector2(r.position.x + 40, y), l[0], 24, Color("8a2a1a"))
		var h := P.wrap(self, Vector2(r.position.x + 130, y + 2), l[1], r.size.x - 180, 20, ink, 26)
		y += maxf(h, 28) + 12
	label_button(Rect2(430, r.end.y - 74, 200, 52), "돌아가기", "lacquer", "close", null, "Esc", true, 24)
	label_button(Rect2(650, r.end.y - 74, 200, 52), "%d / 3 쪽 ▶" % (help_page + 1), "dark", "help_page", null, "다음 쪽 (← →)", true, 24)

# ───────────── 전투 화면 ─────────────
func draw_play() -> void:
	draw_danger()
	draw_field_overlays()
	draw_goal()
	draw_next_wave()
	draw_synergy()
	draw_top()
	draw_bottom()
	draw_cards()
	draw_offer_button()
	draw_toasts()
	if window == "boon":
		draw_boons()
	elif window != "":
		draw_window()
	draw_banner()
	if rejoining():
		draw_rejoin()
	elif game.paused and window != "boon":
		draw_pause()

func draw_rejoin() -> void:
	buttons.clear()
	hover_tip = ""
	dim_screen(0.6)
	var r := Rect2(390, 260, 500, 250)
	P.panel(self, r, "lacquer")
	var back: bool = game.net.state == "back"
	P.text(self, Vector2(640, r.position.y + 28), ("다시 연결하는 중" if back else "따라잡는 중") + ".".repeat(int(clock * 3) % 4), 36, P.GOLD, 1)
	P.text_plain(self, Vector2(640, r.position.y + 92), "자리는 그대로 남아 있습니다. 잠시만 기다려 주세요" if back else "놓친 %d초를 빠르게 돌리고 있습니다" % ceili(game.turn_queue.size() / 10.0), 20, P.CREAM, 1)
	if back:
		label_button(Rect2(520, r.end.y - 84, 240, 52), "타이틀로 (Esc)", "dark", "title", null, "", true, 24)

func draw_danger() -> void:
	var cap: int = game.enemy_cap()
	var k: float = float(game.alive_count()) / cap
	if k < 0.7:
		return
	var a := (k - 0.7) / 0.3 * (0.35 + 0.2 * sin(clock * 8))
	var c := Color(1, 0.1, 0.1, a)
	var fy: float = game.FIELD_Y
	for i in range(3):
		var cc := Color(c.r, c.g, c.b, c.a * (1.0 - i * 0.3))
		draw_rect(Rect2(i * 6, fy, 6, 560), cc)
		draw_rect(Rect2(W - 6 - i * 6, fy, 6, 560), cc)
		draw_rect(Rect2(0, fy + i * 6, W, 6), cc)
		draw_rect(Rect2(0, BOT_Y - 6 - i * 6, W, 6), cc)

const SEAT_COLS := [Color("8cff9a"), Color("7ab8ff"), Color("ffb86a"), Color("e08aff")]

func draw_quadrants() -> void:
	if game.zoom:
		if game.multi:
			draw_minimap()
		if not game.spectating():
			draw_store_tabs()
		return
	# 작게 보기: 위는 전장, 아래는 보관소
	var fy: float = game.FIELD_Y
	if not game.multi:
		for x in [0.0, 960.0]:
			draw_rect(Rect2(x, fy, 320, 560), Color("17121f"))
		P.text_plain(self, Vector2(160, fy + 120), "전장", 24, DIM, 1)
		P.text_plain(self, Vector2(160, fy + 400), "보관소", 24, DIM, 1)
		P.wrap(self, Vector2(990, fy + 90), "보관소 장수를 고르고 전장에 우클릭하면 그쪽으로 출전합니다.\n\n전장 장수를 고르고 보관소에 우클릭하면 보관합니다.\n\nZ · 크게 보기\nTab · 전장 ↔ 보관소", 260, 20, DIM, 24)
	for q in range(4):
		var r: Rect2 = game.quad_rect(q)
		if r.size.x <= 0:
			continue
		var sq: int = game.quad_seat(q)
		var store: bool = q >= 2
		if not game.quad_used(q):
			draw_rect(r, Color("120e18"))
			P.text_plain(self, r.get_center() - Vector2(0, 12), "빈 자리", 20, Color("4a4460"), 1)
			continue
		var mine: bool = sq == game.local_seat
		if not mine:
			btn(r, "view", q, "%dP %s %s 크게 보기" % [sq + 1, game.seat_names[sq], "보관소" if store else "진영"])
		var col: Color = SEAT_COLS[sq] if mine else Color("4a4068")
		draw_rect(r.grow(-1), Color(col.r, col.g, col.b, 0.9 if mine else 0.6), false, 2.0)
		var label := "%dP %s" % [sq + 1, game.seat_names[sq]] if game.multi else ("전장" if not store else "")
		var info := ""
		if store:
			label = ("%dP 보관소" % (sq + 1)) if game.multi else "보관소"
			info = "  %d명 · %d종" % [game.seat_bench(sq).size(), game.store_groups(sq).size()]
		else:
			info = "  병력 %d" % game.seat_units(sq).size()
		var lw := P.width(label, 20) + P.width(info, 20) + 16
		draw_rect(Rect2(r.position + Vector2(2, 2), Vector2(lw, 24)), Color(0.06, 0.04, 0.1, 0.8))
		P.text_plain(self, r.position + Vector2(8, 1), label, 20, SEAT_COLS[sq] if not store else Color("8cffc0"))
		P.text_plain(self, r.position + Vector2(8 + P.width(label, 20), 1), info, 20, DIM)
		if store:
			if mine:
				auto_store_box(Vector2(r.position.x + lw + 8, r.position.y + 2), 24)
			continue
		var n := quad_enemies(sq)
		var es := "적 %d" % n
		draw_rect(Rect2(r.end.x - P.width(es, 20) - 14, r.position.y + 2, P.width(es, 20) + 12, 24), Color(0.06, 0.04, 0.1, 0.8))
		P.text_plain(self, Vector2(r.end.x - 8, r.position.y + 1), es, 20, Color("ff9a8a") if n > 30 else DIM, 2)
		if mine:
			label_button(Rect2(r.end.x - 120, r.end.y - 36, 112, 30), "확대 Z", "dark", "zoom", null, "내 진영만 크게 보기 (Z)", true, 20)

func auto_store_box(o: Vector2, h: float = 32) -> float:
	"""체크 상자: 소환한 흔함을 보관소로. 너비를 돌려준다"""
	var on: bool = game.auto_store
	var text := "흔함 자동 보관"
	var w := P.width(text, 20) + 40
	var r := Rect2(o, Vector2(w, h))
	var hot := button_box(r, "dark", "auto_store", null, "켜면 소환한 흔함 장수가 곧장 보관소로 갑니다\n(전장이 가득 차면 등급과 상관없이 보관소로)")
	var bx := Rect2(r.position + Vector2(10, (h - 18) * 0.5), Vector2(18, 18))
	draw_rect(bx, Color("120e18"))
	draw_rect(bx, Color("8cffc0") if on or hot else Color("6a6480"), false, 2.0)
	if on:
		draw_rect(Rect2(bx.position + Vector2(4, 8), Vector2(4, 4)), Color("8cffc0"))
		draw_rect(Rect2(bx.position + Vector2(8, 10), Vector2(2, 2)), Color("8cffc0"))
		draw_rect(Rect2(bx.position + Vector2(10, 4), Vector2(4, 6)), Color("8cffc0"))
		draw_rect(Rect2(bx.position + Vector2(8, 10), Vector2(4, 4)), Color("8cffc0"))
	P.text_plain(self, Vector2(bx.end.x + 8, r.position.y + (h - 26) * 0.5), text, 20, P.CREAM if on else DIM)
	return w

func draw_store_tabs() -> void:
	"""전장 아래: [전장] [보관소 n/40] [흔함 자동 보관]"""
	var y := BOT_Y - 40
	var x := 300.0
	var vstore: bool = game.viewing_store()
	var tabs := [
		["전장", game.local_seat, not vstore, "내 전장 보기 (Tab)"],
		["보관소 %d" % game.bench.size(), game.store_q(game.local_seat), vstore, "보관소 보기 (Tab)\n싸우지 않고 대기 · 조합 재료로는 쓰입니다\n한도 없음 · 같은 장수는 한 칸에"],
	]
	for t in tabs:
		var w := P.width(t[0], 20) + 28
		var r := Rect2(x, y, w, 32)
		var style := "jade" if t[2] else "dark"
		button_box(r, style, "store_view", t[1], t[3])
		var col := Color("3a1a08") if t[2] else P.CREAM
		if not t[2] and int(t[1]) >= 2 and store_pulse > 0 and int(store_pulse * 8) % 2 == 0:
			draw_rect(r.grow(-2), Color(0.55, 1, 0.75, 0.35))
		P.text_plain(self, Vector2(r.get_center().x, y + 3), t[0], 20, col if t[2] else P.CREAM, 1)
		x += w + 4
	key_hint(Vector2(x + 40, y + 6), "Tab")
	x += 48
	x += auto_store_box(Vector2(x, y)) + 6
	# 장수 종류가 많으면 쪽 넘기기
	if vstore and game.store_pages(game.local_seat) > 1:
		label_button(Rect2(x, y, 40, 32), "◀", "dark", "store_page", -1, "앞 쪽 (마우스 휠)", true, 20)
		label_button(Rect2(x + 44, y, 40, 32), "▶", "dark", "store_page", 1, "다음 쪽 (마우스 휠)", true, 20)

func quad_enemies(q: int) -> int:
	var n := 0
	for e in game.enemies:
		if e.get("q", 0) == q and not e.dead:
			n += 1
	return n

func draw_minimap() -> void:
	"""오른쪽 위 미니맵: 네 진영의 장수(자리 색)와 적(빨강). 누르면 그 진영을 크게 본다"""
	var mm := Rect2(W - 306, TOP_H + 6, 298, 140)
	draw_rect(mm, Color(0.06, 0.04, 0.1, 0.88))
	draw_rect(mm, Color("4a4068"), false, 2.0)
	var qs := Vector2(143, 64)
	var per_cap: float = float(game.enemy_cap()) / maxf(1.0, game.active.size())
	var incoming := 0
	var ring_prev := -1
	for q in game.active:
		if game.next_seat(q) == game.local_seat and q != game.local_seat:
			ring_prev = q
	for q2 in range(2, 4):
		# 아래 줄: 보관소
		var sr := Rect2(mm.position + Vector2(4 + (q2 % 2) * (qs.x + 4), 4 + qs.y + 4), qs)
		var s2: int = game.quad_seat(q2)
		if not game.active.has(s2):
			draw_rect(sr, Color("120e18"))
			continue
		btn(sr, "view", q2, "%dP %s 보관소 보기%s" % [s2 + 1, game.seat_names[s2], "" if s2 != game.local_seat else " (Tab)"])
		draw_rect(sr, Color("3b3226"))
		var bl: Array = game.store_groups(s2)
		for i in range(mini(bl.size(), game.STORE_PER_PAGE)):
			var sp: Vector2 = game.store_slot(i) * Vector2(qs.x / 1280.0, qs.y / 560.0)
			var us2 := 3.0 if int(bl[i].rank) < 3 else 5.0
			draw_rect(Rect2((sr.position + sp).round() - Vector2(us2, us2) * 0.5, Vector2(us2, us2)), P.rank_color(int(bl[i].rank)))
		if q2 == game.view_q:
			draw_rect(sr.grow(1), Color.WHITE, false, 2.0)
		var tag2 := "보관 %d" % game.seat_bench(s2).size()
		draw_rect(Rect2(sr.end - Vector2(P.width(tag2, 20) + 6, 22), Vector2(P.width(tag2, 20) + 6, 22)), Color(0.06, 0.04, 0.1, 0.75))
		P.text_plain(self, Vector2(sr.end.x - 3, sr.end.y - 24), tag2, 20, Color("8cffc0"), 2)
	for q in range(game.MAX_SEATS):
		var qr := Rect2(mm.position + Vector2(4 + (q % 2) * (qs.x + 4), 4), qs)
		if not game.active.has(q):
			draw_rect(qr, Color("120e18"))
			continue
		btn(qr, "view", q, "%dP %s 진영 보기 (F%d)%s" % [q + 1, game.seat_names[q], q + 1, "" if q != game.local_seat else "\n내 진영"])
		draw_rect(qr, Color("2e4a26"))
		var k := Vector2(qs.x / 1280.0, qs.y / 560.0)
		var path := Rect2(qr.position + Vector2(game.PL, game.PT) * k, Vector2(game.PR - game.PL, game.PB - game.PT) * k)
		draw_rect(path, Color("a8885a"), false, 2.0)
		for u in game.seat_units(q):
			var up: Vector2 = qr.position + u.pos * k
			var us := 3.0 if u.rank < 3 else 5.0
			draw_rect(Rect2(up.round() - Vector2(us, us) * 0.5, Vector2(us, us)), SEAT_COLS[q])
		var n := 0
		for e in game.enemies:
			if e.dead or e.get("q", 0) != q:
				continue
			n += 1
			var ep: Vector2 = (qr.position + e.pos * k).round()
			var near: bool = e.kind != "side" and e.d > game.ENTRY + game.LOOP - 260
			if near and q == ring_prev:
				incoming += 1
			if e.kind == "boss":
				var c := Color("ffd23a") if int(clock * 6) % 2 == 0 else Color("ff5a4a")
				draw_rect(Rect2(ep - Vector2(3, 3), Vector2(7, 7)), c)
			elif e.kind == "side":
				draw_rect(Rect2(ep - Vector2(2, 2), Vector2(5, 5)), Color("ffb84a"))
			else:
				var ec := Color("ff4a3a")
				if near and int(clock * 6) % 2 == 0:
					ec = Color("ffe066")
				draw_rect(Rect2(ep - Vector2(1, 1), Vector2(3, 3)), ec)
		# 적이 많이 쌓인 진영은 빨갛게
		if n >= per_cap * 0.6 and int(clock * 3) % 2 == 0:
			draw_rect(qr, Color(1, 0.2, 0.15, 0.25))
			draw_rect(qr, Color("ff5a4a"), false, 2.0)
		for pg in pings:
			if int(pg.q) == q and int(pg.t * 4) % 2 == 0:
				draw_rect(qr.grow(3), SEAT_COLS[q], false, 3.0)
		if q == game.view_q:
			draw_rect(qr.grow(1), Color.WHITE, false, 2.0)
		elif q == game.local_seat:
			draw_rect(qr.grow(1), SEAT_COLS[q], false, 1.0)
		var tag := "%dP" % (q + 1)
		draw_rect(Rect2(qr.end - Vector2(P.width(tag, 20) + 6, 22), Vector2(P.width(tag, 20) + 6, 22)), Color(0.06, 0.04, 0.1, 0.75))
		P.text_plain(self, Vector2(qr.end.x - 3, qr.end.y - 24), tag, 20, SEAT_COLS[q], 2)
	# 아래 줄: 넘어올 적 경고와 네 칸 보기
	var y := mm.end.y + 4
	label_button(Rect2(mm.end.x - 104, y, 104, 30), "네 칸 Z", "dark", "zoom", null, "두 진영과 보관소를 한 화면에 (Z)", true, 20)
	if incoming > 0:
		var txt := "곧 넘어옴 %d" % incoming
		var tw := P.width(txt, 20) + 12
		var bx := mm.end.x - 110 - tw
		draw_rect(Rect2(bx, y, tw, 30), Color(0.3, 0.08, 0.05, 0.85) if int(clock * 4) % 2 == 0 else Color(0.06, 0.04, 0.1, 0.85))
		P.text_plain(self, Vector2(bx + 6, y + 3), txt, 20, Color("ffb06a"))
	# 함께하기: 금화 · 장수 보내기와 신호
	if game.active.size() > 1:
		var y2 := y + 34
		var pq: int = game.partner()
		var row := [
			["give", 50, "gold", "50", "%s에게 금화 50을 보냅니다" % game.seat_names[pq]],
			["gift", null, "gift", "장수", "고른 장수를 %s의 보관소로 보냅니다" % game.seat_names[pq]],
			["ping", 0, "", "도와줘", "신호: 도와줘!"],
			["ping", 1, "", "좋아!", "신호: 좋아!"],
		]
		for i in range(row.size()):
			var it: Array = row[i]
			var br := Rect2(mm.position.x + i * 75, y2, 72, 30)
			button_box(br, "dark", "coop", [it[0], it[1]], it[4])
			var tw: float = P.width(it[3], 20) + (16 if it[2] != "" else 0)
			var tx: float = round(br.get_center().x - tw * 0.5)
			if it[2] != "":
				P.icon(self, it[2], Vector2(tx, br.position.y + 9), 1)
				tx += 16
			P.text_plain(self, Vector2(tx, br.position.y + 3), it[3], 20, P.CREAM)
	# 지금 보는 진영 이름 / 구경 중 안내
	var vq: int = game.quad_seat(game.view_q)
	if game.view_q < 2:
		var label := "%dP %s" % [vq + 1, game.seat_names[vq]]
		draw_rect(Rect2(6, TOP_H + 6, P.width(label, 20) + 12, 26), Color(0.06, 0.04, 0.1, 0.8))
		P.text_plain(self, Vector2(12, TOP_H + 7), label, 20, SEAT_COLS[vq])
	if game.spectating():
		var msg := "%s의 %s을 보는 중 · 내 진영은 F%d · Esc · 미니맵" % [game.seat_names[vq], "보관소" if game.view_q >= 2 else "진영", game.local_seat + 1]
		var mw := P.width(msg, 20) + 24
		var br := Rect2(640 - mw * 0.5, BOT_Y - 44, mw, 34)
		btn(br, "view", game.local_seat, "내 진영으로")
		P.panel(self, br, "night", 0.92, false)
		P.text_plain(self, Vector2(640, br.position.y + 5), msg, 20, P.GOLD, 1)

func draw_field_overlays() -> void:
	draw_quadrants()
	# 적장 체력
	var boss: Dictionary = game.enemy_by_uid(game.boss_uid)
	if not boss.is_empty():
		var r := Rect2(380, 52, 520, 52)
		P.panel(self, r, "red", 0.94, false)
		P.icon(self, "crown", r.position + Vector2(10, 10), 3)
		P.text(self, r.position + Vector2(52, 4), "적장 " + D.chapter(game.wave).boss, 20, P.CREAM)
		var t: float = game.boss_time
		var tc := P.CREAM if t > 15 else (RED if int(clock * 4) % 2 == 0 else Color.WHITE)
		P.icon(self, "clock", Vector2(r.end.x - 86, r.position.y + 6), 2, tc)
		P.text(self, Vector2(r.end.x - 12, r.position.y + 4), "%d초" % int(ceil(t)), 20, tc, 2)
		P.bar(self, Rect2(r.position.x + 52, r.position.y + 28, r.size.x - 64, 16), boss.hp / boss.max, Color("ff5a4a"))
		P.text_plain(self, Vector2(r.get_center().x + 26, r.position.y + 26), "%s / %s" % [fmt_num(maxf(boss.hp, 0)), fmt_num(boss.max)], 20, Color.WHITE, 1)
	# 준비 시간
	if game.wave == 0 and not game.viewing_store():
		var s := "적 출현까지 %d초" % int(ceil(game.wave_time))
		P.text(self, Vector2(640, 120), s, 36, P.GOLD, 1)
		P.text(self, Vector2(640, 166), "Space · 소환   /   드래그로 부대 선택   /   우클릭 이동", 20, P.CREAM, 1)
	if game.pending_order == "attack":
		P.text(self, Vector2(640, 540), "공격할 곳이나 적을 클릭하세요  ·  Esc 취소", 24, Color("ffb0a0"), 1)
	var cap: int = game.enemy_cap()
	var n: int = game.alive_count()
	if n >= cap * 0.8 and int(clock * 3) % 2 == 0:
		P.text(self, Vector2(640, 110 if boss.is_empty() else 112), "위험! 적 %d / %d" % [n, cap], 36, RED, 1)

# 목표 장수: 필요한 재료와 진행도 (왼쪽 위, 마우스를 올리면 자세히)
func draw_goal() -> void:
	var g: int = game.goal_id()
	if g < 0 or not R.DATA.has(g) or game.spectating() or not game.zoom or game.viewing_store():
		return
	var rank: int = R.data(g).rank
	var rows: Array = game.goal_rows
	var mains: Array = rows.filter(func(rw): return int(rw[1]) == 1)
	var done: bool = game.goal_progress >= 1.0
	var rc := R.recipe_for(g)
	var idx: int = R.RECIPES.find(rc)
	var can: bool = not done and idx >= 0 and game.can_craft(rc)
	var y: float = TOP_H + 6 + (34 if game.multi else 0)
	var r := Rect2(6, y, 236, 56)
	var tip := "" if not done else "목표 %s 보유 중" % R.title(g)
	var hot := btn(r, "goal_open", g, tip)
	draw_rect(r, Color(0.07, 0.05, 0.11, 0.8))
	var rc_col := P.rank_color(rank)
	var edge := P.GOLD if can else Color(rc_col.r, rc_col.g, rc_col.b, 0.55)
	if can:
		edge.a = 0.55 + 0.45 * sin(clock * 6)
	draw_rect(r, edge, false, 2.0)
	unit_frame_box(Rect2(r.position + Vector2(6, 6), Vector2(40, 40)), g, rank)
	P.icon(self, "pin", r.position + Vector2(36, 2), 1)
	P.text(self, r.position + Vector2(54, 0), R.data(g).name, 20, rc_col)
	btn(Rect2(r.end.x - 24, r.position.y + 2, 22, 22), "goal", g, "목표 해제")
	P.text_plain(self, Vector2(r.end.x - 13, r.position.y - 1), "×", 20, DIM, 1)
	var status := "보유 중" if done else ("조합!" if can else "%d%%" % int(game.goal_progress * 100))
	P.text_plain(self, Vector2(r.end.x - 28, r.position.y + 1), status, 20, GREEN if done or can else P.CREAM, 2)
	# 재료 아이콘 한 줄
	var mx := r.position.x + 54
	for rw in mains:
		var ok: bool = int(rw[2]) >= int(rw[3])
		var mr := Rect2(mx, r.position.y + 28, 22, 22)
		unit_frame_box(mr, rw[0], R.data(rw[0]).rank, Color.WHITE if ok or done else Color(0.4, 0.37, 0.46))
		if ok or done:
			draw_rect(Rect2(mr.end.x - 7, mr.end.y - 7, 7, 7), P.INK)
			draw_rect(Rect2(mr.end.x - 6, mr.end.y - 6, 5, 5), GREEN)
		if int(rw[3]) > 1:
			P.text_plain(self, Vector2(mr.end.x + 2, mr.position.y), "%d/%d" % [rw[2], rw[3]], 20, GREEN if ok else Color("ff8a7a"))
			mx += P.width("%d/%d" % [rw[2], rw[3]], 20) + 4
		mx += 26
	if not done:
		draw_rect(Rect2(r.position.x + 2, r.end.y - 4, r.size.x - 4, 2), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(r.position.x + 2, r.end.y - 4, round((r.size.x - 4) * game.goal_progress), 2), GREEN if can else P.GOLD)
	if not hot or done:
		return
	# 자세히: 재료마다 줄, 없는 재료는 그 재료의 재료까지
	var d := Rect2(r.position.x, r.end.y + 2, 300, 30 + mains.size() * 26)
	P.panel(self, d, "night", 0.96, false)
	P.text_plain(self, d.position + Vector2(10, 2), "클릭: %s" % ("지금 조합" if can else "도감에서 보기"), 20, GREEN if can else DIM)
	var ry := d.position.y + 28
	var i := 0
	while i < rows.size():
		var rw: Array = rows[i]
		i += 1
		if int(rw[1]) != 1:
			continue
		var mid: int = rw[0]
		var ok2: bool = int(rw[2]) >= int(rw[3])
		var mrank: int = R.data(mid).rank
		unit_frame_box(Rect2(d.position.x + 8, ry, 22, 22), mid, mrank, Color.WHITE if ok2 else Color(0.45, 0.42, 0.5))
		P.text_plain(self, Vector2(d.position.x + 36, ry - 1), R.title(mid), 20, P.rank_color(mrank) if ok2 else Color("8a8498"))
		P.text_plain(self, Vector2(d.end.x - 8, ry - 1), "%d/%d" % [rw[2], rw[3]], 20, GREEN if ok2 else Color("ff8a7a"), 2)
		var subs: Array = []
		while i < rows.size() and int(rows[i][1]) == 2:
			subs.append(rows[i])
			i += 1
		var sx := d.end.x - 44 - subs.size() * 20
		for sb in subs:
			var sok: bool = int(sb[2]) >= int(sb[3])
			unit_frame_box(Rect2(sx, ry + 3, 18, 18), sb[0], R.data(sb[0]).rank, Color.WHITE if sok else Color(0.3, 0.28, 0.36))
			sx += 20
		ry += 26

# 강화 카드
func draw_offer_button() -> void:
	if game.offers.is_empty() or window == "boon" or game.spectating():
		return
	var r := Rect2(640 - 130, BOT_Y - 46, 260, 40)
	var pulse := 0.5 + 0.5 * sin(clock * 5)
	button_box(r, "gold", "boon_open", null, "강화 카드 셋 중 하나를 고릅니다 (T)")
	draw_rect(r.grow(2), Color(1, 0.9, 0.5, 0.3 + 0.5 * pulse), false, 2.0)
	P.icon(self, "card", r.position + Vector2(12, 8), 2)
	P.text(self, r.position + Vector2(r.size.x * 0.5 + 12, 6), "강화 카드 고르기" + (" ×%d" % game.offers.size() if game.offers.size() > 1 else ""), 20, Color("3a1a08"), 1, Color(0, 0, 0, 0))
	key_hint(Vector2(r.end.x - 4, r.position.y + 4), "T")

func draw_boons() -> void:
	if game.offers.is_empty():
		close_boons()
		return
	draw_rect(Rect2(0, 0, W, H), Color(0.04, 0.03, 0.07, 0.8))
	btn(Rect2(0, 0, W, H), "noop", null, "")
	P.text(self, Vector2(640, 92), "강화 카드", 36, P.GOLD, 1)
	var sub := "하나를 고르세요 · 이번 판 내내 유지됩니다" + ("" if game.multi else " (고르는 동안 멈춤)")
	if game.offers.size() > 1:
		sub += " · 남은 묶음 %d" % (game.offers.size() - 1)
	P.text_plain(self, Vector2(640, 138), sub, 20, P.CREAM, 1)
	var hand: Array = game.offers[0]
	for i in range(hand.size()):
		var id: String = hand[i]
		var b: Dictionary = D.BOONS[id]
		var r := Rect2(640 - 405 + i * 280, 176, 250, 330)
		var hot := btn(r, "boon", i, "")
		var lift := -6.0 if hot else 0.0
		r.position.y += lift
		P.panel(self, r, "paper", 1.0)
		if hot:
			draw_rect(r.grow(3), P.GOLD, false, 3.0)
		var ic := Rect2(r.get_center().x - 40, r.position.y + 30, 80, 80)
		draw_rect(ic, Color("3a2a1e"))
		draw_rect(ic.grow(-4), Color("5a3a2a"))
		P.icon(self, b.icon, ic.position + Vector2(10, 10), 5)
		P.text(self, Vector2(r.get_center().x, r.position.y + 128), b.name, 24, Color("5a2a12"), 1, Color("fff0c8"))
		P.wrap(self, Vector2(r.position.x + 22, r.position.y + 172), b.desc, r.size.x - 44, 20, Color("3a2a1e"), 26)
		var have: int = game.boon(id)
		var mx: int = b.max
		var foot := ("보유 %d / %d" % [have, mx]) if mx < 9 else ("이번 판 %d회" % have if have > 0 else "즉시 효과")
		P.text_plain(self, Vector2(r.get_center().x, r.end.y - 44), foot, 20, Color("8a5a3a"), 1)
		key_hint(Vector2(r.end.x - 8, r.position.y + 8), str(i + 1))
	label_button(Rect2(640 - 110, 522, 220, 46), "나중에 고르기", "dark", "boon_later", null, "Esc · 아래 버튼으로 다시 열 수 있습니다", true, 20)
	# 이미 고른 카드
	if not game.boons.is_empty():
		var x: float = 640.0 - game.boons.size() * 22 + 2
		P.text_plain(self, Vector2(x - 12, 588), "가진 강화", 20, DIM, 2)
		for bid in game.boons:
			var br := Rect2(x, 580, 40, 40)
			btn(br, "noop", null, "%s ×%d\n%s" % [D.BOONS[bid].name, game.boons[bid], D.BOONS[bid].desc])
			draw_rect(br, Color(0.07, 0.05, 0.11, 0.9))
			P.icon(self, D.BOONS[bid].icon, br.position + Vector2(8, 8), 2)
			if int(game.boons[bid]) > 1:
				P.text_plain(self, br.end - Vector2(4, 22), str(game.boons[bid]), 20, P.GOLD, 2)
			x += 44

# 다음 진 미리 보기: 어떤 병종이 섞여 오는지 (준비할 시간을 준다)
func draw_next_wave() -> void:
	var nw: int = game.wave + 1
	if nw > game.WAVES or game.boss_alive() or game.spectating():
		return
	if game.wave > 0 and game.wave_time > 15:
		return
	var traits: Array = D.wave_traits(nw)
	var boss: bool = nw % 5 == 0
	if traits.is_empty() and not boss:
		return
	var w := 120.0
	for t in traits:
		w += 34 + P.width("%s %d%%" % [D.TRAITS[t[0]].name, int(round(float(t[1]) * 100))], 20)
	if boss:
		w += 40 + P.width("적장 " + D.chapter(nw).boss, 20)
	var r := Rect2(round(640 - w * 0.5), TOP_H + 4, round(w), 30)
	var tip := "제%d진 구성" % nw
	for t in traits:
		var td: Dictionary = D.TRAITS[t[0]]
		tip += "\n%s %d%% · %s → %s" % [td.name, int(round(float(t[1]) * 100)), td.desc, td.tip]
	if boss:
		tip += "\n적장 %s · 제한 시간 안에 쓰러뜨려야 합니다" % D.chapter(nw).boss
	btn(r, "noop", null, tip)
	draw_rect(r, Color(0.07, 0.05, 0.11, 0.82))
	draw_rect(r, Color(1, 1, 1, 0.15), false, 2.0)
	var x := r.position.x + 10
	x += P.text_plain(self, Vector2(x, r.position.y + 3), "다음 %d진" % nw, 20, DIM) + 12
	for t in traits:
		var td2: Dictionary = D.TRAITS[t[0]]
		P.icon(self, td2.icon, Vector2(x, r.position.y + 3), 2)
		x += 28
		x += P.text_plain(self, Vector2(x, r.position.y + 3), "%s %d%%" % [td2.name, int(round(float(t[1]) * 100))], 20, td2.color) + 6
	if boss:
		P.icon(self, "crown", Vector2(x, r.position.y + 3), 2)
		x += 28
		P.text_plain(self, Vector2(x, r.position.y + 3), "적장 " + D.chapter(nw).boss, 20, Color("ff8a7a"))

# 진영 결속 표시 (오른쪽 아래)
func draw_synergy() -> void:
	if game.spectating():
		return
	var counts: Array = game.synergy_counts()
	var tiers: Array = game.synergy_tiers(counts)
	for f in range(3):
		var r := Rect2(W - 6 - (3 - f) * 154, BOT_Y - 34, 150, 28)
		var sd: Dictionary = D.SYNERGY[f]
		var col: Color = R.COLORS[f]
		var tier: int = tiers[f]
		var nxt: int = D.SYN_STEPS[tier] if tier < 3 else -1
		var vals := ""
		for i in range(3):
			vals += ("" if i == 0 else " / ") + (sd.fmt % int(round(float(sd.vals[i]) * 100)))
		var tip := "%s 결속 「%s」\n필드의 희귀 이상, 서로 다른 %s 장수 %d명 (3 / 5 / 7명)\n%s %s" % [R.FACTIONS[f], sd.name, R.FACTIONS[f], counts[f], sd.desc, vals]
		if nxt > 0:
			tip += "\n다음 단계까지 %d명" % (nxt - counts[f])
		btn(r, "noop", null, tip)
		draw_rect(r, Color(0.07, 0.05, 0.11, 0.82 if tier > 0 else 0.6))
		draw_rect(Rect2(r.position, Vector2(4, r.size.y)), col if tier > 0 else col.darkened(0.5))
		if tier > 0:
			draw_rect(r, Color(col.r, col.g, col.b, 0.6), false, 2.0)
		P.text_plain(self, r.position + Vector2(12, 2), "%s %s" % [R.FACTIONS[f], sd.name], 20, col if tier > 0 else Color("8a8498"))
		P.text_plain(self, Vector2(r.end.x - 44, r.position.y + 2), str(counts[f]), 20, P.CREAM if tier > 0 else DIM, 2)
		for i in range(3):
			var pr := Rect2(r.end.x - 38 + i * 12, r.position.y + 9, 9, 10)
			draw_rect(pr, P.INK)
			draw_rect(pr.grow(-1), col if i < tier else Color(0.25, 0.22, 0.3))

func draw_top() -> void:
	draw_rect(Rect2(0, 0, W, TOP_H), Color("17121f"))
	draw_rect(Rect2(0, TOP_H - 4, W, 2), Color("6e2a2e"))
	draw_rect(Rect2(0, TOP_H - 2, W, 2), P.INK)
	var ch := D.chapter(maxi(game.wave, 1))
	P.icon(self, "flag", Vector2(10, 9), 2)
	if game.endless:
		P.text(self, Vector2(42, 8), "무한 %d진" % game.wave, 24, Color("ff8a6a"))
	else:
		P.text(self, Vector2(42, 8), "%d/%d진" % [game.wave, game.WAVES], 24, P.GOLD)
	P.text(self, Vector2(152 + (20 if game.endless else 0), 12), ("주간 · " if game.week_mod >= 0 else "") + String(ch.title), 20, Color("8cffc0") if game.week_mod >= 0 else P.CREAM)
	# 다음 진까지
	var tx := 404.0
	P.icon(self, "clock", Vector2(tx, 9), 2)
	var t: float = maxf(game.wave_time, 0.0)
	var boss_up: bool = game.boss_alive()
	P.text(self, Vector2(tx + 32, 10), ("%d" % int(ceil(t))) if not boss_up else "적장", 24, P.CREAM if t > 5 or boss_up else P.GOLD)
	var can_next: bool = game.wave > 0 and game.wave < game.WAVES and game.spawn_left == 0 and not boss_up
	var nr := Rect2(tx + 84, 6, 96, 32)
	button_box(nr, "lacquer" if can_next else "gray", "next", null, "다음 진을 지금 부릅니다 (N)\n남은 시간만큼 금화 보너스", can_next)
	P.text(self, nr.position + Vector2(48, 4), "진격" + (" +%d" % int(t) if can_next else ""), 20, P.CREAM if can_next else Color("8a8498"), 1)
	# 적 수 게이지
	var cap: int = game.enemy_cap()
	var n: int = game.alive_count()
	var k := float(n) / cap
	var gx := 606.0
	P.icon(self, "skull", Vector2(gx, 9), 2, Color.WHITE if k < 0.75 else RED)
	var gc := Color("7ad38a") if k < 0.5 else (Color("f4c542") if k < 0.75 else Color("ff5a4a"))
	P.bar(self, Rect2(gx + 32, 10, 220, 24), k, gc)
	P.text_plain(self, Vector2(gx + 142, 12), "%d / %d" % [n, cap], 20, Color.WHITE, 1)
	btn(Rect2(gx, 4, 252, 36), "noop", null, "살아 있는 적의 수\n한도에 닿으면 패배합니다")
	# 자원
	P.icon(self, "gold", Vector2(878, 9), 2)
	P.text(self, Vector2(908, 8), fmt_num(game.gold), 24, P.GOLD)
	btn(Rect2(874, 4, 100, 36), "noop", null, "금화\n처치·진 보상·판매로 얻습니다")
	P.icon(self, "jade", Vector2(984, 9), 2)
	P.text(self, Vector2(1014, 8), str(game.jade), 24, Color("8cffc0"))
	btn(Rect2(980, 4, 70, 36), "noop", null, "보옥\n적장·도전·미션 보상. 점괘에 씁니다")
	var sr := Rect2(1066, 5, 64, 34)
	button_box(sr, "night", "speed", null, "배속 (F)")
	P.icon(self, "speed", sr.position + Vector2(6, 5), 2)
	P.text(self, sr.position + Vector2(36, 4), "%d" % game.speed, 20, P.GOLD if game.speed > 1 else P.CREAM)
	var pr := Rect2(1136, 5, 40, 34)
	button_box(pr, "night", "pause", null, "일시정지 (P)")
	P.icon(self, "pause", pr.position + Vector2(8, 5), 2)
	var mr := Rect2(1182, 5, 40, 34)
	var on: bool = game.save.get("music", true)
	button_box(mr, "night", "music", null, "음악 켜고 끄기 (Q)")
	P.icon(self, "sound" if on else "mute", mr.position + Vector2(8, 5), 2)
	var hr := Rect2(1228, 5, 46, 34)
	button_box(hr, "night", "title", null, "포기하고 타이틀로")
	P.icon(self, "gate", hr.position + Vector2(11, 5), 2)

# ───────────── 하단 명령판 ─────────────
func draw_bottom_bg() -> void:
	draw_rect(Rect2(0, BOT_Y, W, H - BOT_Y), Color("2a1a22"))
	draw_rect(Rect2(0, BOT_Y, W, 2), P.INK)
	draw_rect(Rect2(0, BOT_Y + 2, W, 2), Color("f4c542"))
	draw_rect(Rect2(0, BOT_Y + 4, W, 2), Color("8e3a36"))
	draw_rect(Rect2(0, 0, W, TOP_H), Color("17121f"))

func draw_bottom() -> void:
	var r := Rect2(0, BOT_Y, W, H - BOT_Y)
	draw_rect(r, Color("2a1a22"))
	draw_rect(Rect2(0, BOT_Y, W, 2), P.INK)
	draw_rect(Rect2(0, BOT_Y + 2, W, 2), Color("f4c542"))
	draw_rect(Rect2(0, BOT_Y + 4, W, 2), Color("8e3a36"))
	# 무늬
	for x in range(0, int(W), 32):
		draw_rect(Rect2(x + 14, BOT_Y + 8, 4, 2), Color("4a1c22"))
	btn(r, "noop", null, "")
	draw_info(Rect2(8, 614, 288, 178))
	draw_summon(Rect2(302, 614, 152, 178))
	draw_commands(Vector2(460, 614))
	draw_recipes(Rect2(756, 614, 516, 178))

func draw_info(r: Rect2) -> void:
	P.panel(self, r, "dark", 1.0, false)
	var sel: Dictionary = game.any_unit(game.selected)
	if sel.is_empty():
		P.text(self, r.position + Vector2(14, 10), "전장 %d / %d" % [game.units.size(), game.MAX_UNITS], 24, P.CREAM)
		P.text_plain(self, Vector2(r.end.x - 12, r.position.y + 14), "보관 %d" % game.bench.size(), 20, GREEN if not game.bench.is_empty() else Color("6a6480"), 2)
		var counts := [0, 0, 0, 0, 0, 0]
		for u in game.units:
			counts[u.rank] += 1
		for i in range(6):
			var x := r.position.x + 14 + (i % 3) * 90
			var y := r.position.y + 46 + (i / 3) * 26
			P.text_plain(self, Vector2(x, y), "%s %d" % [R.RANKS[i], counts[i]], 20, P.rank_color(i) if counts[i] > 0 else Color("6a6480"))
		P.wrap(self, r.position + Vector2(14, 104), D.TIPS[tip_index], r.size.x - 28, 20, DIM, 22)
		return
	var id: int = sel.id
	var d := R.data(id)
	var rank: int = sel.rank
	unit_frame_box(Rect2(r.position + Vector2(10, 10), Vector2(84, 84)), id, rank)
	var tx := r.position.x + 100
	P.text(self, Vector2(tx, r.position.y + 6), d.name, 24, P.rank_color(rank))
	var awk: bool = sel.get("awk", false)
	P.text_plain(self, Vector2(tx + P.width(d.name, 24) + 8, r.position.y + 10), "각성" if awk else R.RANKS[rank], 20, Color("ffe9a0") if awk else P.rank_color(rank).darkened(0.1))
	P.text_plain(self, Vector2(tx, r.position.y + 34), "%s · %s" % [R.FACTIONS[d.faction], d.role], 20, R.COLORS[d.faction])
	var dmg: float = float(d.damage) * game.damage_mult(sel, game.aura_units())
	var sx := tx
	sx += P.text_plain(self, Vector2(sx, r.position.y + 56), "공", 20, Color("ff9a8a")) + 2
	sx += P.text_plain(self, Vector2(sx, r.position.y + 56), fmt_num(dmg), 20, P.CREAM) + 4
	sx += P.text_plain(self, Vector2(sx, r.position.y + 56), "속", 20, Color("8ad0ff")) + 2
	sx += P.text_plain(self, Vector2(sx, r.position.y + 56), "%.1f" % float(d.rate), 20, P.CREAM) + 4
	sx += P.text_plain(self, Vector2(sx, r.position.y + 56), "사", 20, Color("a8ff9a")) + 2
	P.text_plain(self, Vector2(sx, r.position.y + 56), "%d" % int(game.reach(sel)), 20, P.CREAM)
	btn(Rect2(Vector2(tx - 4, r.position.y + 52), Vector2(r.end.x - tx - 4, 26)), "noop", null, "공격력 · 공격 간격(초) · 사거리\n훈련과 군주 버프가 반영된 값")
	if rank >= 2:
		P.bar(self, Rect2(tx, r.position.y + 82, 64, 10), sel.mana / 100.0, Color("6ac8ff"))
		btn(Rect2(tx, r.position.y + 78, 64, 18), "noop", null, "기력: 가득 차면 고유 기술을 씁니다")
	P.text_plain(self, Vector2(r.end.x - 12, r.position.y + 76), "피해 " + fmt_num(sel.dmg), 20, DIM, 2)
	var lr := Rect2(r.end.x - 30, r.position.y + 6, 24, 24)
	var is_locked: bool = game.locked.has(sel.uid)
	btn(lr, "lock", null, "잠금 해제 (L)" if is_locked else "잠그기 (L)\n잠근 장수는 팔거나 윤회단에 올리지 않습니다")
	P.icon(self, "lock", lr.position, 2, Color.WHITE if is_locked else Color(1, 1, 1, 0.25))
	P.text_plain(self, r.position + Vector2(12, 100), R.skill_name(id), 20, P.GOLD)
	P.wrap(self, r.position + Vector2(12 + P.width(R.skill_name(id), 20) + 10, 100), R.skill_desc(id), r.size.x - 40 - P.width(R.skill_name(id), 20), 20, P.CREAM, 22)
	var list: Array = game.selected_units()
	if list.size() > 1:
		var n := mini(list.size(), 10)
		for i in range(n):
			var u: Dictionary = list[i]
			var cr := Rect2(r.position.x + 10 + i * 27, r.position.y + 146, 26, 26)
			btn(cr, "pick", u.uid, R.title(u.id))
			unit_frame_box(cr, u.id, u.rank)
			if u.uid == game.selected:
				draw_rect(cr, Color.WHITE, false, 2.0)
		if list.size() > n:
			P.text_plain(self, Vector2(r.end.x - 8, r.position.y + 150), "+%d" % (list.size() - n), 20, P.CREAM, 2)
	else:
		var order_names := {"guard": "경계", "hold": "사수", "move": "이동", "amove": "공격 이동", "attack": "집중 공격"}
		var where := "보관소 · V 출전" if game.bench_index(sel.uid) >= 0 else "명령 · " + String(order_names.get(sel.order, "경계"))
		P.text_plain(self, r.position + Vector2(12, 148), where, 20, Color("8cffc0") if game.bench_index(sel.uid) >= 0 else DIM)
		P.text_plain(self, r.position + Vector2(r.size.x - 12, 148), "판매 %d금" % game.sell_value(sel), 20, Color("ffe066"), 2)

func draw_summon(r: Rect2) -> void:
	var can: bool = game.gold >= game.summon_cost()
	var tip := "장수 소환 (Space)\n%d금으로 무작위 장수를 부릅니다" % game.summon_cost()
	if game.auto_store:
		tip += "\n흔함은 보관소로 (흔함 자동 보관)"
	var hot := button_box(r, "gold" if can else "gray", "summon", null, tip, true)
	var ink := Color("3a1a08") if can else Color("8a8498")
	var pulse := 0.0
	if can:
		pulse = 2.0 if int(clock * 2.5) % 2 == 0 else 0.0
	P.text(self, Vector2(r.get_center().x, r.position.y + 12 - pulse), "소환", 36, ink, 1, Color(0, 0, 0, 0) if can else P.INK)
	P.icon(self, "gold", Vector2(r.position.x + 14, r.position.y + 62), 2)
	P.text(self, Vector2(r.position.x + 44, r.position.y + 60), "%d" % game.summon_cost(), 24, ink, 0, Color(0, 0, 0, 0) if can else P.INK)
	var odds := R.summon_odds(game.luck_level())
	for i in range(3):
		var y := r.position.y + 96 + i * 22
		draw_rect(Rect2(r.position.x + 14, y + 4, 8, 8), P.rank_color(i))
		P.text_plain(self, Vector2(r.position.x + 28, y - 2), R.RANKS[i], 20, ink)
		P.text_plain(self, Vector2(r.end.x - 12, y - 2), pct(odds[i] / 100.0), 20, ink, 2)
	key_hint(Vector2(r.end.x - 8, r.position.y + 64), "Space")
	if hot and can:
		draw_rect(r.grow(-4), Color(1, 1, 1, 0.08))

func draw_commands(o: Vector2) -> void:
	var has_sel: bool = not game.selection.is_empty()
	var sel: Dictionary = game.any_unit(game.selected)
	var in_store: bool = game.selection_in_store()
	var field_sel: bool = has_sel and not in_store
	var items := [
		["sell", "gold", "판매", "Del", has_sel, "판매 (Del)\n" + ("%s · %d금" % [R.title(sel.id), game.sell_value(sel)] if not sel.is_empty() else "장수를 먼저 고르세요")],
		["stop", "stop", "정지", "S", field_sel, "정지 (S)\n제자리에서 다시 경계"],
		["hold", "shield", "사수", "H", field_sel, "위치 사수 (H)\n움직이지 않고 사거리 안의 적만 공격"],
		["attack", "target", "공격", "A", field_sel, "공격 이동 (A)\n클릭한 곳으로 가며 만나는 적을 공격"],
		["next", "flag", "진격", "N", game.wave > 0 and game.wave < game.WAVES and game.spawn_left == 0 and not game.boss_alive(), "다음 진 조기 호출 (N)\n남은 시간만큼 금화를 더 받습니다"],
		["window", "up", "훈련", "U", true, "훈련 (U)\n등급별 공격력·소환 운 강화", "train"],
		["window", "dice", "점괘", "G", true, "점괘 (G)\n보옥으로 높은 등급 장수 뽑기", "gamble"],
		["window", "skull", "도전", "C", true, "도전 (C)\n보상 보스를 불러냅니다", "challenge"],
		["window", "scroll", "미션", "M", true, "미션 (M)\n달성하면 금화·보옥", "mission"],
		["window", "book", "도감", "B", true, "도감 (B)\n모든 장수와 조합법", "book"],
		["store", "up" if in_store else "gate", "출전" if in_store else "보관", "V", (in_store and game.units.size() < game.MAX_UNITS) or field_sel,
			"전장으로 출전 (V)\n고른 장수를 보관소에서 전장으로\n전장에 우클릭하면 그쪽으로" if in_store else "보관소에 보관 (V)\n고른 장수를 전장 아래 보관소로\n보관소 장수도 조합 재료로 쓰입니다"],
		["window", "people", "윤회", "K", true, "윤회단 (K)\n보관소의 같은 등급 셋을 돌려 하나로", "bench"],
	]
	# 한 줄에 여섯: 앞 다섯은 원래 자리, 여섯째 열이 보관/병영
	var order := [0, 1, 2, 3, 4, 10, 5, 6, 7, 8, 9, 11]
	var sorted_items: Array = []
	for k in order:
		sorted_items.append(items[k])
	items = sorted_items
	for i in range(items.size()):
		var it: Array = items[i]
		var r := Rect2(o.x + (i % 6) * 49, o.y + (i / 6) * 90, 47, 88)
		var arg = it[6] if it.size() > 6 else null
		var active: bool = arg != null and window == arg
		var style := "jade" if active else "lacquer"
		if it[0] == "attack" and game.pending_order == "attack":
			style = "red"
		button_box(r, style, it[0], arg, it[5], it[4])
		var col := P.CREAM if it[4] else Color("8a8498")
		P.icon(self, it[1], Vector2(r.get_center().x - 12, r.position.y + 8), 2, Color.WHITE if it[4] else Color(0.6, 0.6, 0.6))
		P.text(self, Vector2(r.get_center().x, r.position.y + 34), it[2], 20, col, 1)
		P.text_plain(self, Vector2(r.get_center().x, r.position.y + 58), it[3], 20, Color("c8a0a0") if it[4] else Color("6a6480"), 1)
		if arg == "challenge":
			var ready := false
			for c in range(3):
				if game.challenge_ready(c):
					ready = true
			if ready and int(clock * 2) % 2 == 0:
				draw_rect(Rect2(r.end.x - 12, r.position.y + 6, 6, 6), Color("ffb84a"))
		if arg == "bench" and not game.bench.is_empty():
			var bn := str(game.bench.size())
			var bw := P.width(bn, 20) + 6
			draw_rect(Rect2(r.end.x - bw - 2, r.position.y + 2, bw, 20), Color("1e3a2a"))
			P.text_plain(self, Vector2(r.end.x - bw + 1, r.position.y + 1), bn, 20, GREEN)
		if arg == "gamble" and game.jade >= 1 and int(clock * 2) % 2 == 0:
			draw_rect(Rect2(r.end.x - 12, r.position.y + 6, 6, 6), Color("8cffc0"))

func recipe_list() -> Array:
	var sel: Dictionary = game.any_unit(game.selected)
	var out: Array = []
	if not sel.is_empty():
		out = game.recipes_from_base(sel.id)
		out.sort_custom(func(a, b):
			var ca: bool = game.can_craft(R.RECIPES[a])
			var cb: bool = game.can_craft(R.RECIPES[b])
			return ca and not cb if ca != cb else a < b)
		return out
	for i in range(R.RECIPES.size()):
		if game.can_craft(R.RECIPES[i]):
			out.append(i)
	out.sort_custom(func(a, b): return R.data(R.RECIPES[a].result).rank > R.data(R.RECIPES[b].result).rank)
	return out

func draw_recipes(r: Rect2) -> void:
	P.panel(self, r, "dark", 1.0, false)
	var sel: Dictionary = game.any_unit(game.selected)
	var list := recipe_list()
	var pages := maxi(1, int(ceil(list.size() / 6.0)))
	recipe_page = recipe_page % pages
	if list.is_empty() and not sel.is_empty() and int(sel.rank) == 5:
		shown_recipes = []
		draw_awaken(r, sel)
		return
	var head := "조합 · %s 기준" % R.title(sel.id) if not sel.is_empty() else "조합 · 지금 가능한 것"
	P.text(self, r.position + Vector2(12, 6), head, 20, P.GOLD)
	if pages > 1:
		var pr := Rect2(r.end.x - 92, r.position.y + 4, 84, 26)
		button_box(pr, "night", "page", null, "다음 쪽 (E)")
		P.text_plain(self, pr.position + Vector2(42, 2), "%d/%d ▶" % [recipe_page + 1, pages], 20, P.CREAM, 1)
	shown_recipes = list.slice(recipe_page * 6, recipe_page * 6 + 6)
	if shown_recipes.is_empty():
		var msg := ""
		if sel.is_empty():
			msg = "지금 만들 수 있는 조합이 없습니다.\n장수를 고르면 그 장수로 만드는 조합과 필요한 재료가 보입니다."
		else:
			msg = "%s은(는) 최고 단계입니다.\n다른 조합의 재료로 쓰입니다. 도감(B)에서 확인하세요." % R.title(sel.id)
			if sel.rank == 5:
				msg = "초월 %s! 더 오를 곳이 없는 최종 장수입니다." % R.data(sel.id).name
		P.wrap(self, r.position + Vector2(14, 44), msg, r.size.x - 28, 20, DIM, 24)
		return
	for i in range(shown_recipes.size()):
		var cr := Rect2(r.position.x + 6 + (i % 3) * 170, r.position.y + 34 + (i / 3) * 72, 166, 70)
		recipe_card(cr, shown_recipes[i], i)

func draw_awaken(r: Rect2, sel: Dictionary) -> void:
	"""초월 장수를 골랐을 때: 각성 안내"""
	var d := R.data(sel.id)
	var col := Color("ffe9a0")
	if sel.get("awk", false):
		P.text(self, r.position + Vector2(12, 6), "각성 완료", 20, col)
		unit_frame_box(Rect2(r.position + Vector2(14, 40), Vector2(72, 72)), sel.id, 5)
		P.wrap(self, r.position + Vector2(100, 44), "각성한 %s · 공격력 ×%.1f · 기력 충전 +30%%\n더 오를 곳이 없는 최강의 장수입니다." % [d.name, game.AWAKEN_DMG], r.size.x - 116, 20, P.CREAM, 24)
		return
	P.text(self, r.position + Vector2(12, 6), "각성 · %s" % d.name, 20, col)
	var cr := Rect2(r.position + Vector2(6, 34), Vector2(r.size.x - 12, 136))
	var can: bool = game.can_awaken(sel)
	P.panel(self, cr, "gold" if can else "night", 1.0, false)
	var ink := Color("3a1a08") if can else P.CREAM
	unit_frame_box(Rect2(cr.position + Vector2(10, 10), Vector2(64, 64)), sel.id, 5)
	P.text_plain(self, cr.position + Vector2(86, 6), "공격력 ×%.1f · 기력 충전 +30%%" % game.AWAKEN_DMG, 20, ink)
	P.text_plain(self, cr.position + Vector2(86, 30), "금빛 기운을 두른 최종 단계", 20, Color("6e4826") if can else DIM)
	# 재료: 같은 진영 전설 1 + 보옥
	var m: Dictionary = game.awaken_material(sel)
	var mx := cr.position.x + 86
	var my := cr.position.y + 60
	var mr := Rect2(mx, my, 30, 30)
	draw_rect(mr.grow(2), GREEN if not m.is_empty() else Color("5a2a34"))
	if m.is_empty():
		draw_rect(mr, Color("1d1526"))
		P.text_plain(self, mr.get_center() - Vector2(0, 11), "?", 20, DIM, 1)
	else:
		unit_frame_box(mr, m.id, 3)
	P.text_plain(self, Vector2(mx + 38, my + 4), "%s 전설 1명" % R.FACTIONS[d.faction] + ("" if m.is_empty() else " (%s)" % R.data(m.id).name), 20, ink if not m.is_empty() else RED)
	P.icon(self, "jade", Vector2(mx, my + 40), 2)
	var jok: bool = game.jade >= game.AWAKEN_JADE
	P.text_plain(self, Vector2(mx + 30, my + 38), "보옥 %d / %d" % [game.jade, game.AWAKEN_JADE], 20, ink if jok else RED)
	var br := Rect2(cr.end.x - 104, cr.end.y - 54, 94, 44)
	label_button(br, "각성", "red" if can else "gray", "awaken", sel.uid, "각성 (1)\n같은 진영 전설 1명과 보옥 %d을 바칩니다" % game.AWAKEN_JADE, can, 24)
	key_hint(Vector2(br.end.x - 4, br.position.y + 4), "1")

func recipe_card(r: Rect2, idx: int, slot: int) -> void:
	var recipe: Dictionary = R.RECIPES[idx]
	var res: int = recipe.result
	var rank: int = R.data(res).rank
	var can: bool = game.can_craft(recipe)
	var tip := "%s = %s\n%s" % [R.title(res), game.recipe_text(recipe), R.data(res).skill]
	var hot := btn(r, "craft", idx, tip, can)
	P.panel(self, r, "jade" if can else "night", 1.0, false)
	if can:
		var pulse := 0.5 + 0.5 * sin(clock * 5)
		draw_rect(r, Color(P.GOLD.r, P.GOLD.g, P.GOLD.b, 0.5 + 0.5 * pulse), false, 2.0)
	if hot:
		draw_rect(r.grow(-2), Color(1, 1, 1, 0.08))
	unit_frame_box(Rect2(r.position + Vector2(6, 6), Vector2(36, 36)), res, rank, Color.WHITE if found(res) else Color(0.15, 0.12, 0.2))
	var nw := P.text(self, r.position + Vector2(48, 4), R.data(res).name, 20, P.rank_color(rank))
	if 52 + nw + P.width(R.RANKS[rank], 20) < r.size.x - 22:
		P.text_plain(self, r.position + Vector2(52 + nw, 6), R.RANKS[rank], 20, Color(1, 1, 1, 0.55))
	key_hint(Vector2(r.end.x - 4, r.position.y + 4), str(slot + 1))
	var x := r.position.x + 48
	for m in recipe.materials:
		var have: int = game.owned_count(m[0])
		var need: int = m[1]
		var ok := have >= need
		var mr := Rect2(x, r.position.y + 36, 26, 26)
		draw_rect(mr.grow(2), GREEN if ok else Color("5a2a34"))
		unit_frame_box(mr, m[0], R.data(m[0]).rank)
		var label := "%d/%d" % [mini(have, need), need]
		if need > 1:
			P.text_plain(self, Vector2(x + 30, r.position.y + 40), label, 20, GREEN if ok else RED)
		x += 32 + (P.width(label, 20) + 4 if need > 1 else 0)

# ───────────── 창 ─────────────
func content_rect() -> Rect2:
	return Rect2(WIN.position + Vector2(16, 62), WIN.size - Vector2(32, 78))

func draw_window_frame(tabs: bool) -> void:
	btn(WIN, "noop", null, "")
	P.panel(self, WIN, "lacquer")
	if tabs:
		for i in range(TABS.size()):
			var tr := Rect2(WIN.position.x + 16 + i * 104, WIN.position.y + 12, 100, 42)
			var act: bool = window == TABS[i]
			button_box(tr, "gold" if act else "dark", "window", TABS[i], "%s (%s)" % [TAB_NAMES[i], TAB_KEYS[i]])
			P.icon(self, TAB_ICONS[i], tr.position + Vector2(10, 9), 2)
			P.text(self, tr.position + Vector2(40, 8), TAB_NAMES[i], 20, Color("3a1a08") if act else P.CREAM, 0, Color(0, 0, 0, 0) if act else P.INK)
			P.text_plain(self, tr.position + Vector2(tr.size.x - 10, 10), TAB_KEYS[i], 20, Color("8a5a1a") if act else Color("8a7aa0"), 2)
	else:
		P.text(self, WIN.position + Vector2(24, 14), "장수 도감", 24, P.GOLD)
	var cr := Rect2(WIN.end.x - 52, WIN.position.y + 12, 40, 40)
	button_box(cr, "red", "close", null, "닫기 (Esc)")
	P.text(self, cr.position + Vector2(20, 7), "X", 24, P.CREAM, 1)

func draw_window() -> void:
	draw_window_frame(true)
	var c := content_rect()
	match window:
		"train": draw_train(c)
		"gamble": draw_gamble(c)
		"challenge": draw_challenge(c)
		"mission": draw_missions(c)
		"book": draw_book(c)
		"bench": draw_bench(c)

func altar_busy() -> bool:
	return not altar_fx.is_empty() and altar_fx.t < 1.1

func spin_altar() -> void:
	if altar_busy():
		return
	game.issue(["spin"])

func spin_altar_all() -> void:
	if altar_busy():
		return
	game.issue(["spin_all", game.locked.keys()])

func altar_result(res: Dictionary) -> void:
	altar_fx = res.duplicate()
	altar_fx.t = 0.0
	altar_fx.shown = false

func altar_batch(results: Array) -> void:
	"""모두 돌리기 결과: 가장 좋은 결과를 윤회단에 보여 주고, 몇 번 돌렸는지 알린다"""
	var best: Dictionary = results[0]
	var ups := 0
	for r in results:
		if r.up:
			ups += 1
		if int(r.rank) > int(best.rank):
			best = r
	altar_result(best)
	var msg := "윤회 %d번 · %d명이 %d명으로" % [results.size(), results.size() * 3, results.size()]
	if ups > 0:
		msg += " · 대성공 %d" % ups
	toast(msg, P.GOLD)

func draw_bench(c: Rect2) -> void:
	# 왼쪽: 보관소 (같은 장수는 한 칸, 희귀 이하만 윤회단에)
	var left := Rect2(c.position, Vector2(424, c.size.y))
	P.text(self, left.position + Vector2(2, -2), "보관소 %d명" % game.bench.size(), 24, P.CREAM)
	var groups: Array = game.store_groups(game.local_seat).filter(func(g): return int(g.rank) <= 2)
	if groups.size() <= 40:
		P.text_plain(self, Vector2(left.end.x - 2, left.position.y + 2), "칸 클릭: 한 명 올리기", 20, DIM, 2)
	altar_page = clampi(altar_page, 0, maxi(0, int(ceil(groups.size() / 40.0)) - 1))
	for i in range(40):
		var gi := altar_page * 40 + i
		var cr := Rect2(left.position.x + (i % 8) * 53, left.position.y + 32 + (i / 8) * 58, 50, 55)
		if gi >= groups.size():
			draw_rect(cr, Color("1a1424"))
			draw_rect(cr, Color("2e2640"), false, 2.0)
			continue
		var g: Dictionary = groups[gi]
		var on := 0
		for uid in g.uids:
			if game.altar.has(uid):
				on += 1
		var rk: int = g.rank
		var d := R.data(int(g.id))
		var can_altar: bool = on < g.uids.size() and game.altar.size() < 3 and (game.altar.is_empty() or rk == game.altar_rank())
		var hot := btn(cr, "altar_group", g.id, "%s %s ×%d\n%s\n클릭: 윤회단에 한 명 올리기" % [R.RANKS[rk], d.name, g.uids.size(), d.skill], true)
		P.panel(self, cr, "jade" if on > 0 else "night", 1.0, false)
		unit_frame_box(Rect2(cr.position + Vector2(5, 4), Vector2(40, 40)), int(g.id), rk, Color.WHITE if (can_altar or on > 0) else Color(0.55, 0.5, 0.6))
		draw_rect(Rect2(cr.position.x + 5, cr.end.y - 8, 40, 4), P.rank_color(rk))
		var cnt := "%d" % g.uids.size() if on == 0 else "%d/%d" % [on, g.uids.size()]
		var cw := P.width(cnt, 20) + 6
		draw_rect(Rect2(cr.end.x - cw - 1, cr.position.y + 1, cw, 20), Color(0.06, 0.04, 0.1, 0.85))
		P.text_plain(self, Vector2(cr.end.x - 4, cr.position.y - 1), cnt, 20, P.GOLD if on > 0 else P.CREAM, 2)
		if hot:
			draw_rect(cr.grow(-2), Color(1, 1, 1, 0.1))
		if on > 0:
			draw_rect(cr, P.GOLD, false, 2.0)
	if groups.size() > 40:
		label_button(Rect2(left.end.x - 120, left.position.y - 2, 120, 30), "%d/%d쪽 ▶" % [altar_page + 1, int(ceil(groups.size() / 40.0))], "dark", "altar_page", null, "다음 쪽", true, 20)
	var by := left.position.y + 326
	label_button(Rect2(left.position.x, by, 136, 44), "흔함 보관", "dark", "store_rank", 0, "전장의 흔함 장수를 모두 보관소로", true, 20)
	label_button(Rect2(left.position.x + 142, by, 136, 44), "보관소 Tab", "dark", "store_view", game.store_q(game.local_seat), "보관소 칸 보기 (Tab)", true, 20)
	label_button(Rect2(left.position.x + 284, by, 136, 44), "모두 출전", "dark", "deploy_all", null, "보관소 장수를 모두 전장으로", not game.bench.is_empty(), 20)
	# 오른쪽: 윤회단
	var ar := Rect2(c.position.x + 434, c.position.y, c.size.x - 434, c.size.y)
	P.panel(self, ar, "wood", 1.0)
	P.text(self, Vector2(ar.get_center().x, ar.position.y + 10), "윤회단", 24, P.GOLD, 1)
	var center := Vector2(ar.get_center().x, ar.position.y + 138)
	# 바닥 문양
	var spin := clock * (6.0 if altar_busy() else 0.6)
	for k in range(12):
		var a := spin + TAU * k / 12.0
		draw_rect(Rect2(center + Vector2(cos(a), sin(a)) * 70 - Vector2(3, 3), Vector2(6, 6)), Color("ffd23a") if k % 3 == 0 else Color("8e5e34"))
	draw_arc(center, 58, 0, TAU, 40, Color("4a2e1a"), 4.0)
	var slot_pos := [center + Vector2(0, -78), center + Vector2(-70, 34), center + Vector2(70, 34)]
	if altar_busy():
		# 셋이 가운데로 빨려들며 얼굴이 빠르게 바뀐다
		var k: float = altar_fx.t / 1.1
		for j in range(3):
			var pp: Vector2 = slot_pos[j].lerp(center, k)
			var sz := 52.0 * (1.0 - k * 0.6)
			unit_frame_box(Rect2(pp - Vector2(sz, sz) * 0.5, Vector2(sz, sz)), int(altar_fx.from[j]), int(R.data(int(altar_fx.from[j])).rank), Color(1, 1, 1, 1.0 - k * 0.7))
		var pool: Array = game.altar_pool(int(altar_fx.rank))
		var rid: int = pool[int(clock * 14) % pool.size()]
		draw_rect(Rect2(center - Vector2(40, 40), Vector2(80, 80)), Color(1, 0.9, 0.5, 0.25 * k))
		if k > 0.4:
			unit_frame_box(Rect2(center - Vector2(32, 32), Vector2(64, 64)), rid, R.data(rid).rank, Color(1, 1, 1, (k - 0.4) / 0.6))
	elif not altar_fx.is_empty():
		var k2: float = clampf((altar_fx.t - 1.1) / 0.3, 0.0, 1.0)
		var rk: int = altar_fx.rank
		var glow: Color = R.RANK_COLORS[rk]
		draw_circle(center, 44 + 6 * sin(clock * 8), Color(glow.r, glow.g, glow.b, 0.35))
		var sz2 := 64.0 + 16.0 * (1.0 - k2)
		unit_frame_box(Rect2(center - Vector2(sz2, sz2) * 0.5, Vector2(sz2, sz2)), int(altar_fx.id), rk)
		var nm := "%s %s" % [R.RANKS[rk], R.data(int(altar_fx.id)).name]
		P.text(self, Vector2(center.x, center.y + 46), nm, 20, P.rank_color(rk), 1)
		if altar_fx.up:
			P.text(self, Vector2(center.x, center.y - 86), "대성공!", 24, P.GOLD, 1)
	else:
		for j in range(3):
			var sr := Rect2(slot_pos[j] - Vector2(28, 28), Vector2(56, 56))
			if j < game.altar.size():
				var au: Dictionary = game.any_unit(game.altar[j])
				btn(sr, "altar", au.uid, "%s 내리기" % R.data(au.id).name)
				unit_frame_box(sr, au.id, au.rank)
			else:
				draw_rect(sr, Color("2a1a12"))
				draw_rect(sr, Color("8e5e34"), false, 2.0)
				P.text(self, sr.get_center() - Vector2(0, 13), "+", 24, Color("8e5e34"), 1)
	# 확률
	var rnk: int = game.altar_rank()
	var line1 := "같은 등급 셋 → 하나"
	var line2 := "한 단계 위 12 · 8 · 4%"
	if rnk >= 0:
		line1 = "%s 셋 → %s 하나" % [R.RANKS[rnk], R.RANKS[rnk]]
		line2 = "%s 나올 확률 %d%%" % [R.RANKS[rnk + 1], int(round(game.ALTAR_UP[rnk] * 100))]
	P.text_plain(self, Vector2(ar.get_center().x, ar.position.y + 222), line1, 20, P.CREAM, 1)
	P.text_plain(self, Vector2(ar.get_center().x, ar.position.y + 246), line2, 20, P.GOLD if rnk >= 0 else DIM, 1)
	var full: bool = game.altar.size() >= 3 and not altar_busy()
	var half := (ar.size.x - 30) / 2.0
	label_button(Rect2(ar.position.x + 12, ar.end.y - 108, half, 44), "채우기", "dark", "altar_auto", null, "보관소에서 같은 등급 셋을 골라 올립니다", game.altar.size() < 3 and not altar_busy(), 20)
	var all_rank := altar_all_rank()
	var all_n := altar_all_count(all_rank)
	label_button(Rect2(ar.position.x + 18 + half, ar.end.y - 108, half, 44), "모두 ×%d" % all_n if all_n > 0 else "모두", "jade", "spin_all", null,
		("%s 장수를 셋씩 묶어 %d번 한꺼번에 돌립니다 (Shift+R)\n잠근 장수는 빼고, 새로 나온 장수는 다시 쓰지 않습니다" % [R.RANKS[all_rank], all_n]) if all_n > 0 else "같은 등급(희귀 이하) 장수가 셋 이상 있어야 합니다",
		all_n > 0 and not altar_busy(), 20)
	label_button(Rect2(ar.position.x + 12, ar.end.y - 58, ar.size.x - 24, 46), "돌리기  R", "gold", "spin", null, "셋을 바쳐 무작위 장수 하나 (R)\n결과는 보관소로 들어옵니다", full, 24)

func altar_all_rank() -> int:
	"""모두 돌리기가 쓸 등급: 윤회단에 올린 등급, 비었으면 셋 이상 있는 가장 낮은 등급"""
	var rk: int = game.altar_rank()
	if rk >= 0:
		return rk
	for r in range(3):
		if game.bench.filter(func(u): return int(u.rank) == r and not game.locked.has(u.uid)).size() >= 3:
			return r
	return -1

func altar_all_count(rk: int) -> int:
	if rk < 0:
		return 0
	return game.bench.filter(func(u): return int(u.rank) == rk and not game.locked.has(u.uid)).size() / 3

func draw_train(c: Rect2) -> void:
	for i in range(4):
		var r := Rect2(c.position.x, c.position.y + i * 100, c.size.x, 94)
		P.panel(self, r, "dark", 1.0, false)
		P.icon(self, TRAIN_ICONS[i], r.position + Vector2(14, 22), 4)
		var lv: int = game.upgrades[i]
		var mx: int = D.UPGRADE_MAX[i]
		P.text(self, r.position + Vector2(78, 10), D.UPGRADE_NAMES[i], 24, P.CREAM)
		P.text_plain(self, r.position + Vector2(78 + P.width(D.UPGRADE_NAMES[i], 24) + 12, 14), "Lv %d / %d" % [lv, mx], 20, P.GOLD)
		var desc: String = D.UPGRADE_DESCS[i]
		if i < 3:
			var n := 0
			for u in game.units:
				if R.upgrade_track(u.id) == i:
					n += 1
			desc += "  ·  지금 +%d%%  ·  해당 장수 %d명" % [lv * 10, n]
		else:
			var o := R.summon_odds(lv)
			desc = "흔함 %s · 안흔함 %s · 희귀 %s" % [pct(o[0] / 100.0), pct(o[1] / 100.0), pct(o[2] / 100.0)]
		P.text_plain(self, r.position + Vector2(78, 42), desc, 20, DIM)
		for p in range(mx):
			var pw := (r.size.x - 260.0) / mx
			draw_rect(Rect2(r.position.x + 78 + p * pw, r.position.y + 70, pw - 2, 10), Color("ffd23a") if p < lv else Color("3a3046"))
		var br := Rect2(r.end.x - 156, r.position.y + 20, 142, 54)
		if lv >= mx:
			P.panel(self, br, "gray", 1.0, false)
			P.text(self, br.get_center() - Vector2(0, 13), "최대", 24, Color("a8a0b8"), 1)
		else:
			var cost: int = game.upgrade_cost(i)
			var can: bool = game.gold >= cost
			button_box(br, "gold" if can else "gray", "train", i, "%s Lv %d → %d" % [D.UPGRADE_NAMES[i], lv, lv + 1], true)
			P.icon(self, "gold", br.position + Vector2(18, 15), 2)
			P.text(self, br.position + Vector2(50, 12), str(cost), 24, Color("3a1a08") if can else Color("8a8498"), 0, Color(0, 0, 0, 0) if can else P.INK)

func draw_gamble(c: Rect2) -> void:
	for i in range(4):
		var g: Dictionary = D.GAMBLES[i]
		var r := Rect2(c.position.x + (i % 2) * (c.size.x * 0.5 + 4), c.position.y + (i / 2) * 202, c.size.x * 0.5 - 4, 196)
		P.panel(self, r, "night" if i < 3 else "wood", 1.0)
		P.text(self, r.position + Vector2(18, 14), g.name, 24, [P.rank_color(1), P.rank_color(2), P.rank_color(3), P.GOLD][i])
		P.wrap(self, r.position + Vector2(18, 48), g.desc, r.size.x - 36, 20, DIM, 22)
		if i < 3:
			var pool: Array = R.SUMMON_POOLS[1] if i == 0 else (R.SUMMON_POOLS[2] if i == 1 else R.LEGENDS)
			for k in range(mini(5, pool.size())):
				var id: int = pool[(int(clock * 6) + k * 3 + i) % pool.size()]
				unit_frame_box(Rect2(r.position.x + 18 + k * 44, r.position.y + 96, 40, 40), id, R.data(id).rank)
		else:
			var odds := [["꽝", "50%"], ["30금", "25%"], ["60금", "15%"], ["120금", "10%"]]
			for k in range(4):
				P.text_plain(self, r.position + Vector2(18 + k * 78, 84), odds[k][0], 20, P.CREAM)
				P.text_plain(self, r.position + Vector2(18 + k * 78, 106), odds[k][1], 20, DIM)
		var cost_jade: int = g.cost_jade
		var cost_gold: int = g.cost_gold
		var can: bool = game.jade >= cost_jade and game.gold >= cost_gold
		var br := Rect2(r.end.x - 160, r.end.y - 58, 144, 46)
		button_box(br, "gold" if can else "gray", "gamble", i, "%s 치기" % g.name, true)
		P.icon(self, "jade" if cost_jade > 0 else "gold", br.position + Vector2(14, 11), 2)
		P.text(self, br.position + Vector2(44, 9), str(cost_jade if cost_jade > 0 else cost_gold), 24, Color("3a1a08") if can else Color("8a8498"), 0, Color(0, 0, 0, 0) if can else P.INK)
		P.text_plain(self, br.position + Vector2(br.size.x - 12, 12), "뽑기", 20, Color("3a1a08") if can else Color("8a8498"), 2)
		P.icon(self, "jade", Vector2(r.position.x + 18, r.end.y - 44), 2)
		P.text_plain(self, Vector2(r.position.x + 46, r.end.y - 44), "보유 %d" % game.jade if i < 3 else "", 20, Color("8cffc0"))
		if i == 3:
			P.icon(self, "gold", Vector2(r.position.x + 18, r.end.y - 44), 2)
			P.text_plain(self, Vector2(r.position.x + 46, r.end.y - 44), "보유 %d" % game.gold, 20, P.GOLD)
	if not gamble_fx.is_empty():
		var k: float = gamble_fx.t
		var win: int = gamble_fx.win
		var s := "꽝…" if win <= 0 else "+%d금!" % win
		var col := Color("c8c8d8") if win <= 0 else P.GOLD
		var size := 48 if k > 0.1 else 36
		P.text(self, Vector2(c.position.x + c.size.x * 0.75, c.position.y + 230 - k * 20), s, size, col, 1)

func draw_challenge(c: Rect2) -> void:
	var n := D.CHALLENGES.size() if game.multi else 3
	var rh := 124.0 if n == 3 else 94.0
	for i in range(n):
		var ch: Dictionary = D.CHALLENGES[i]
		var r := Rect2(c.position.x, c.position.y + i * rh, c.size.x, rh - 4)
		P.panel(self, r, "jade" if ch.get("coop", false) else "dark", 1.0, false)
		var f := int(clock * 3) % 2
		var row: int = ch.sprite
		var ps := rh - 24
		draw_rect(Rect2(r.position + Vector2(10, 10), Vector2(ps, ps)), Color("1a1424"))
		draw_texture_rect_region(P.BOSSES, Rect2(r.position + Vector2(12, 10), Vector2(ps - 4, ps - 4)), Rect2(f * 96, row * 96, 96, 96))
		var tx := r.position.x + ps + 32
		var limit := int(ch.get("time", D.CHALLENGE_TIME))
		var rew := ""
		if int(ch.gold) > 0:
			rew += "금 %d  " % int(ch.gold)
		if int(ch.jade) > 0:
			rew += "보옥 %d" % int(ch.jade)
		if n == 3:
			P.text(self, Vector2(tx, r.position.y + 10), ch.name, 24, Color("ffb84a"))
			P.text_plain(self, Vector2(tx, r.position.y + 42), ch.desc, 20, DIM)
			P.text_plain(self, Vector2(tx, r.position.y + 66), "체력 일반병의 %d배 · %d초 제한" % [int(ch.hp), limit], 20, P.CREAM)
			P.text_plain(self, Vector2(tx, r.position.y + 90), "보상 · " + rew, 20, P.GOLD)
		else:
			P.text(self, Vector2(tx, r.position.y + 2), ch.name, 24, Color("ffb84a") if not ch.get("coop", false) else Color("8cffc0"))
			P.text_plain(self, Vector2(tx, r.position.y + 32), ch.desc, 20, DIM)
			P.text_plain(self, Vector2(tx, r.position.y + 56), "체력 %d배 · %d초 · %s" % [int(ch.hp), limit, rew], 20, P.GOLD)
		var br := Rect2(r.end.x - 150, r.position.y + (r.size.y - 52) * 0.5, 138, 52)
		var unlock: int = ch.unlock
		var active := false
		for e in game.enemies:
			if e.kind == "side" and e.side == i and (e.q == game.local_seat or ch.get("coop", false)):
				active = true
		if game.wave < unlock:
			P.panel(self, br, "gray", 1.0, false)
			P.text_plain(self, br.get_center() - Vector2(0, 11), "제%d진부터" % unlock, 20, Color("a8a0b8"), 1)
		elif active:
			P.panel(self, br, "red", 1.0, false)
			P.text_plain(self, br.get_center() - Vector2(0, 11), "토벌 중!", 20, P.CREAM, 1)
		elif game.challenge_cd[i] > 0:
			P.panel(self, br, "gray", 1.0, false)
			P.text_plain(self, br.get_center() - Vector2(0, 11), "재정비 %d초" % int(ceil(game.challenge_cd[i])), 20, Color("a8a0b8"), 1)
		else:
			label_button(br, "도전", "red", "challenge", i, "%s 불러내기\n%d초 안에 잡아야 보상" % [ch.name, limit], true, 24)
	P.text_plain(self, Vector2(c.position.x + 4, c.position.y + 376), "도전 보스는 길을 돌지만 적 수에 포함됩니다. 여유 있을 때 부르세요.", 20, DIM)

func draw_missions(c: Rect2) -> void:
	var done := 0
	for m in D.MISSIONS:
		if game.missions_done.has(m.id):
			done += 1
	var per := 9
	for i in range(D.MISSIONS.size()):
		var m: Dictionary = D.MISSIONS[i]
		var col_i := i / per
		var row := i % per
		var r := Rect2(c.position.x + col_i * (c.size.x * 0.5 + 4), c.position.y + row * 44, c.size.x * 0.5 - 4, 42)
		var ok: bool = game.missions_done.has(m.id)
		var prog: Array = game.mission_progress(m)
		var rew := ("금 %d " % int(m.gold) if int(m.gold) > 0 else "") + ("보옥 %d" % int(m.jade) if int(m.jade) > 0 else "")
		btn(r, "noop", null, "%s\n%s\n보상 · %s" % [m.name, m.desc, rew])
		draw_rect(r, Color("1e3a2a") if ok else Color("221c30"))
		draw_rect(Rect2(r.position, Vector2(4, r.size.y)), GREEN if ok else Color("4a4068"))
		P.text_plain(self, r.position + Vector2(12, 0), m.name, 20, GREEN if ok else P.CREAM)
		P.text_plain(self, r.position + Vector2(12, 20), m.desc, 20, Color("7a7090") if not ok else Color("6aa87a"))
		if ok:
			P.icon(self, "star", Vector2(r.end.x - 30, r.position.y + 8), 2)
		else:
			P.text_plain(self, Vector2(r.end.x - 10, r.position.y), "%d/%d" % [mini(int(prog[0]), int(prog[1])), int(prog[1])], 20, P.GOLD, 2)
			P.icon(self, "jade" if int(m.jade) > 0 else "gold", Vector2(r.end.x - 24, r.position.y + 24), 1)
	P.text_plain(self, Vector2(c.end.x - 8, c.position.y + 376), "달성 %d / %d" % [done, D.MISSIONS.size()], 20, P.GOLD, 2)

func draw_book(c: Rect2) -> void:
	for i in range(6):
		var tr := Rect2(c.position.x + i * 70, c.position.y, 66, 34)
		var act := i == book_rank
		button_box(tr, "gold" if act else "dark", "book_rank", i, "%s 등급 (PgUp/PgDn)" % R.RANKS[i])
		P.text(self, tr.position + Vector2(33, 6), R.RANKS[i], 20, Color("3a1a08") if act else P.rank_color(i), 1, Color(0, 0, 0, 0) if act else P.INK)
	var ids := book_ids(book_rank)
	if not ids.has(book_id):
		book_id = ids[0]
	var n_found := 0
	for id in R.DATA:
		if found(int(id)):
			n_found += 1
	P.text_plain(self, Vector2(c.end.x, c.position.y + 6), "발견 %d / %d" % [n_found, R.DATA.size()], 20, P.GOLD, 2)
	for i in range(ids.size()):
		var id: int = ids[i]
		var r := Rect2(c.position.x + (i % 5) * 84, c.position.y + 44 + (i / 5) * 84, 80, 80)
		var known := found(id)
		var sel := id == book_id
		btn(r, "book_id", id, R.title(id) if known else "아직 만나지 못한 장수")
		draw_rect(r, Color("3a3046") if not sel else Color("6e4826"))
		if sel:
			draw_rect(r, P.GOLD, false, 2.0)
		unit_frame_box(Rect2(r.position + Vector2(14, 4), Vector2(52, 52)), id, book_rank, Color.WHITE if known else Color(0.08, 0.06, 0.12))
		P.text_plain(self, Vector2(r.get_center().x, r.position.y + 58), R.data(id).name if known else "???", 20, R.COLORS[R.data(id).faction] if known else Color("6a6480"), 1)
		if game.state == "play":
			var have: int = game.owned_count(id)
			if have > 0:
				P.text(self, r.position + Vector2(76, 2), "×%d" % have, 20, GREEN, 2)
		if id == game.goal_id():
			P.icon(self, "pin", r.position + Vector2(2, 2), 2)
	# 상세
	var dr := Rect2(c.position.x + 428, c.position.y + 44, c.size.x - 428, c.size.y - 44)
	P.panel(self, dr, "paper", 1.0, false)
	var d := R.data(book_id)
	var known2 := found(book_id)
	var ink := Color("3a2a1e")
	unit_frame_box(Rect2(dr.position + Vector2(12, 12), Vector2(72, 72)), book_id, d.rank, Color.WHITE if known2 else Color(0.08, 0.06, 0.12))
	P.text(self, dr.position + Vector2(94, 12), d.name, 24, P.rank_color(d.rank).darkened(0.3), 0, Color("fff0c8"))
	P.text_plain(self, dr.position + Vector2(94, 42), "%s · %s" % [R.RANKS[d.rank], R.FACTIONS[d.faction]], 20, ink)
	P.text_plain(self, dr.position + Vector2(94, 62), d.role, 20, Color("6e4826"))
	P.text_plain(self, dr.position + Vector2(12, 92), "공격 %s · 간격 %.2f초" % [fmt_num(d.damage), float(d.rate)], 20, ink)
	P.text_plain(self, dr.position + Vector2(12, 114), "사거리 %d · %s" % [int(d.range), "근접" if R.is_melee(book_id) else "원거리"], 20, ink)
	P.text_plain(self, dr.position + Vector2(12, 140), R.skill_name(book_id), 20, Color("8a2a1a"))
	var y := dr.position.y + 162 + P.wrap(self, dr.position + Vector2(12, 162), R.skill_desc(book_id), dr.size.x - 24, 20, ink, 22) + 6
	P.text_plain(self, Vector2(dr.position.x + 12, y), "조합법", 20, Color("8a2a1a"))
	y += 24
	var recipe := R.recipe_for(book_id)
	if recipe.is_empty():
		P.text_plain(self, Vector2(dr.position.x + 12, y), "소환으로 등장 · %d금" % game.summon_cost(), 20, ink)
		y += 26
	else:
		for m in recipe.materials:
			var mid: int = m[0]
			unit_frame_box(Rect2(dr.position.x + 12, y, 22, 22), mid, R.data(mid).rank)
			var have: int = game.owned_count(mid) if game.state == "play" else 0
			var col := Color("2a7a4a") if game.state == "play" and have >= int(m[1]) else ink
			P.text_plain(self, Vector2(dr.position.x + 40, y), R.title(mid) + (" ×%d" % m[1] if m[1] > 1 else ""), 20, col)
			btn(Rect2(dr.position.x + 10, y, dr.size.x - 20, 24), "book_id", mid, "%s 보기" % R.title(mid))
			y += 26
	var uses: Array = []
	for rc in R.RECIPES:
		for m in rc.materials:
			if m[0] == book_id:
				uses.append(rc.result)
				break
	if not uses.is_empty() and y < dr.end.y - 40:
		P.text_plain(self, Vector2(dr.position.x + 12, y + 4), "재료로 쓰임", 20, Color("8a2a1a"))
		y += 28
		var x := dr.position.x + 12
		for res in uses:
			if x + 26 > dr.end.x - 100:
				break
			var rr := Rect2(x, y, 24, 24)
			btn(rr, "book_id", res, R.title(res))
			unit_frame_box(rr, res, R.data(res).rank, Color.WHITE if found(res) else Color(0.08, 0.06, 0.12))
			x += 28
	if game.state == "play" and not recipe.is_empty():
		var idx: int = R.RECIPES.find(recipe)
		var can: bool = game.can_craft(recipe)
		if can:
			label_button(Rect2(dr.end.x - 96, dr.end.y - 50, 86, 40), "조합", "gold", "craft", idx, "지금 조합하기", true, 20)
	if not recipe.is_empty():
		var is_goal: bool = book_id == game.goal_id()
		var gr := Rect2(dr.end.x - 92, dr.position.y + 10, 82, 34)
		button_box(gr, "red" if is_goal else "dark", "goal", book_id, "목표 해제" if is_goal else "목표로 정하기\n필요한 재료를 전투 화면 왼쪽 위에 계속 보여 줍니다")
		P.icon(self, "pin", gr.position + Vector2(8, 9), 1)
		P.text_plain(self, gr.position + Vector2(48, 4), "해제" if is_goal else "목표", 20, P.CREAM, 1)

# ───────────── 알림 그리기 ─────────────
func draw_toasts() -> void:
	var y := 112.0 if game.boss_alive() else 56.0
	for t in toasts:
		var k: float = t.t / t.life
		var a := 1.0 if k < 0.8 else (1.0 - k) / 0.2
		var w := P.width(t.text, 20) + 28
		var slide: float = 0.0 if t.t > 0.12 else (1.0 - t.t / 0.12) * -16
		var r := Rect2(640 - w * 0.5, y + slide, w, 32)
		P.panel(self, r, "night", 0.9 * a, false)
		var col: Color = t.col
		P.text(self, Vector2(640, y + 5 + slide), t.text, 20, Color(col.r, col.g, col.b, a), 1, Color(P.INK.r, P.INK.g, P.INK.b, a))
		y += 36

func draw_cards() -> void:
	var y := BOT_Y - 70.0
	for i in range(cards.size() - 1, -1, -1):
		var c: Dictionary = cards[i]
		var k: float = c.t
		var x := 10.0
		if k < 0.18:
			x = -280 + 290 * (k / 0.18)
		elif k > c.life - 0.3:
			x = 10 - 290 * ((k - (c.life - 0.3)) / 0.3)
		var rank: int = R.data(c.id).rank
		var r := Rect2(round(x / 2) * 2, y, 270, 60)
		P.panel(self, r, "night", 0.95, false)
		draw_rect(Rect2(r.position, Vector2(4, r.size.y)), P.rank_color(rank))
		unit_frame_box(Rect2(r.position + Vector2(10, 6), Vector2(48, 48)), c.id, rank)
		P.text_plain(self, r.position + Vector2(68, 6), "%s · %s" % [c.how, R.RANKS[rank]], 20, P.rank_color(rank).darkened(0.1))
		P.text(self, r.position + Vector2(68, 28), R.data(c.id).name + "  " + R.data(c.id).role, 20, P.CREAM)
		if c.get("new", false):
			var nr := Rect2(r.end.x - 54, r.position.y + 6, 46, 22)
			draw_rect(nr, Color("ff5a4a") if int(clock * 6) % 2 == 0 else Color("ff8a5a"))
			P.text_plain(self, nr.position + Vector2(23, 0), "NEW", 20, Color.WHITE, 1)
		if rank >= 3:
			for s in range(4):
				var sx := r.position.x + 220 + sin(clock * 5 + s * 1.7) * 30
				var sy := r.position.y + 10 + fmod(clock * 30 + s * 13, 40)
				draw_rect(Rect2(round(sx), round(sy), 2, 2), P.rank_color(rank))
		y -= 66

func draw_banner() -> void:
	if banners.is_empty():
		return
	var b: Dictionary = banners[0]
	var k: float = b.t
	var life: float = b.life
	var a := 1.0
	var off := 0.0
	if k < 0.2:
		off = (1.0 - k / 0.2) * 60
		a = k / 0.2
	elif k > life - 0.35:
		a = (life - k) / 0.35
		off = -(1.0 - a) * 40
	var col: Color = b.col
	match String(b.kind):
		"chapter":
			var r := Rect2(340 + off, 190, 600, 132)
			P.panel(self, r, "paper", a)
			P.text(self, Vector2(640 + off, 210), b.title, 36, Color(0.35, 0.12, 0.06, a), 1, Color(1, 0.95, 0.8, a))
			P.text(self, Vector2(640 + off, 266), b.sub, 24, Color(0.23, 0.16, 0.12, a), 1, Color(0, 0, 0, 0))
		"wave":
			var wr := Rect2(500 + off, 120, 280, 76)
			P.panel(self, wr, "night", 0.85 * a, false)
			P.text(self, Vector2(640 + off, 124), b.title, 36, Color(col.r, col.g, col.b, a), 1, Color(P.INK.r, P.INK.g, P.INK.b, a))
			P.text_plain(self, Vector2(640 + off, 168), b.sub, 20, Color(0.85, 0.8, 0.9, a), 1)
		_:
			draw_rect(Rect2(0, 200, W, 124), Color(0.04, 0.02, 0.07, 0.6 * a))
			draw_rect(Rect2(0, 200, W, 2), Color(col.r, col.g, col.b, a * 0.8))
			draw_rect(Rect2(0, 322, W, 2), Color(col.r, col.g, col.b, a * 0.8))
			P.text(self, Vector2(640 + off, 214), b.title, 48, Color(col.r, col.g, col.b, a), 1, Color(P.INK.r, P.INK.g, P.INK.b, a))
			P.text(self, Vector2(640 - off, 280), b.sub, 24, Color(1, 0.96, 0.86, a), 1, Color(P.INK.r, P.INK.g, P.INK.b, a))

func draw_pause() -> void:
	dim_screen(0.55)
	var r := Rect2(440, 190, 400, 400)
	P.panel(self, r, "lacquer")
	P.text(self, Vector2(640, 218), "일시정지", 48, P.GOLD, 1)
	P.text_plain(self, Vector2(640, 286), "%s · %d진 · %s" % [D.DIFFS[game.diff].name, game.wave, fmt_time(game.elapsed)], 20, P.CREAM, 1)
	label_button(Rect2(470, 326, 340, 52), "계속하기 (P)", "gold", "pause", null, "모두의 게임이 멈춰 있습니다" if game.multi else "", true, 24)
	var quit_tip := "이번 판을 포기합니다" if game.multi else "타이틀에서 '이어하기'로 돌아올 수 있습니다"
	label_button(Rect2(470, 390, 340, 52), "방 나가기" if game.multi else "타이틀로 (저장)", "dark", "title", null, quit_tip, true, 24)
	# 설정
	var opts := [["shake", "흔들림"], ["numbers", "피해 숫자"], ["music", "음악"]]
	for i in range(opts.size()):
		var key: String = opts[i][0]
		var on: bool = game.save.get(key, true)
		var orr := Rect2(470 + i * 116, 456, 108, 54)
		button_box(orr, "jade" if on else "gray", "option", key, "%s %s" % [opts[i][1], "끄기" if on else "켜기"])
		P.text_plain(self, Vector2(orr.get_center().x, orr.position.y + 4), opts[i][1], 20, P.CREAM if on else Color("a8a0b8"), 1)
		P.text_plain(self, Vector2(orr.get_center().x, orr.position.y + 27), "켜짐" if on else "꺼짐", 20, GREEN if on else DIM, 1)
	P.text_plain(self, Vector2(640, 532), "L 잠금 · T 강화 카드 · Q 음악", 20, DIM, 1)

# ───────────── 결과 ─────────────
func draw_result() -> void:
	var res: Dictionary = game.result
	if res.is_empty():
		return
	var won: bool = res.won
	draw_bottom_bg()
	dim_screen(minf(0.7, result_t * 1.4))
	var k := minf(1.0, result_t / 0.4)
	var r := Rect2(300, 40 + (1.0 - k) * 40, 680, 720)
	P.panel(self, r, "gold" if won else "lacquer", k)
	if k < 1.0:
		return
	var ink := Color("3a1a08") if won else P.CREAM
	var outline := Color(0, 0, 0, 0) if won else P.INK
	if won:
		for i in range(20):
			var t := fmod(clock * 0.7 + i * 0.13, 1.0)
			draw_rect(Rect2(r.position.x + fmod(i * 97.0, r.size.x), r.position.y + t * r.size.y, 4, 4), [Color("ff6a5a"), Color("8cff9a"), Color("6ac8ff"), Color.WHITE][i % 4])
	P.text(self, Vector2(640, r.position.y + 22), "천하 평정!" if won else "진영 함락", 48, Color("8a1a0a") if won else RED, 1, outline)
	var reason: String = res.reason if not won else "%s 난이도로 30진을 모두 막아냈습니다." % D.DIFFS[game.diff].name
	if res.get("endless", false):
		reason = "무한 진격 제%d진까지 버텼습니다 · 최고 %d진" % [int(res.wave), int(game.save.endless[game.diff])]
	P.text_plain(self, Vector2(640, r.position.y + 86), reason, 20, ink, 1)
	var stats := [["도달", "%d진" % int(res.wave)], ["처치", fmt_num(float(res.kills))], ["시간", fmt_time(res.time)],
		["소환", str(res.summons)], ["조합", str(res.merges)], ["최고 기록", "%d진" % int(res.best)]]
	for i in range(stats.size()):
		var sr := Rect2(r.position.x + 30 + (i % 3) * 210, r.position.y + 122 + (i / 3) * 62, 200, 56)
		P.panel(self, sr, "dark", 1.0, false)
		P.text_plain(self, sr.position + Vector2(12, 6), stats[i][0], 20, DIM)
		P.text(self, Vector2(sr.end.x - 12, sr.position.y + 22), stats[i][1], 24, P.GOLD, 2)
	var y := r.position.y + 260
	P.text(self, Vector2(r.position.x + 30, y), "활약한 장수", 24, ink, 0, outline)
	y += 36
	var top: Array = res.top
	var best_dmg := 1.0
	for u in top:
		best_dmg = maxf(best_dmg, u.dmg)
	for u in top:
		var rank: int = u.rank
		unit_frame_box(Rect2(r.position.x + 30, y, 40, 40), u.id, rank)
		P.text(self, Vector2(r.position.x + 82, y + 2), R.title(u.id), 20, P.rank_color(rank))
		P.bar(self, Rect2(r.position.x + 280, y + 10, 260, 18), u.dmg / best_dmg, P.rank_color(rank))
		P.text_plain(self, Vector2(r.end.x - 30, y + 8), fmt_num(u.dmg), 20, ink, 2)
		y += 46
	if top.is_empty():
		P.text_plain(self, Vector2(r.position.x + 30, y), "남은 장수가 없습니다.", 20, ink)
		y += 30
	var fnd: Array = res.found
	y = r.position.y + 548
	P.text(self, Vector2(r.position.x + 30, y), "새로 만난 장수 %d" % fnd.size(), 24, ink, 0, outline)
	for i in range(mini(fnd.size(), 14)):
		var id: int = fnd[i]
		var fr := Rect2(r.position.x + 30 + i * 44, y + 34, 40, 40)
		btn(fr, "noop", null, R.title(id))
		unit_frame_box(fr, id, R.data(id).rank)
	if result_t > 0.6:
		if game.multi:
			var host: bool = game.net.is_host() and game.net.state == "game"
			label_button(Rect2(r.position.x + 30, r.end.y - 74, 300, 56), "다시 출진 (Enter)" if host else "방장이 다시 시작", "red" if won else "gold", "retry", null, "같은 방 그대로 다시 시작", host, 24)
			label_button(Rect2(r.end.x - 330, r.end.y - 74, 300, 56), "방 나가기 (Esc)", "dark", "title", null, "", true, 24)
		elif won and not res.get("endless", false):
			label_button(Rect2(r.position.x + 30, r.end.y - 74, 200, 56), "다시 (Enter)", "red", "retry", null, "", true, 24)
			label_button(Rect2(r.position.x + 240, r.end.y - 74, 200, 56), "무한 진격 (E)", "lacquer", "endless", null, "이 부대 그대로 31진부터 끝없이\n어디까지 버티는지 기록합니다", true, 24)
			label_button(Rect2(r.end.x - 230, r.end.y - 74, 200, 56), "타이틀 (Esc)", "dark", "title", null, "", true, 24)
		else:
			label_button(Rect2(r.position.x + 30, r.end.y - 74, 300, 56), "다시 출진 (Enter)", "red" if won else "gold", "retry", null, "", true, 24)
			label_button(Rect2(r.end.x - 330, r.end.y - 74, 300, 56), "타이틀 (Esc)", "dark", "title", null, "", true, 24)
