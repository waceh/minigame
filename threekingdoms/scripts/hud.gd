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
const TABS := ["train", "gamble", "challenge", "mission", "book"]
const TAB_NAMES := ["훈련", "점괘", "도전", "미션", "도감"]
const TAB_ICONS := ["up", "dice", "skull", "scroll", "book"]
const TAB_KEYS := ["U", "G", "C", "M", "B"]
const TRAIN_ICONS := ["sword", "sword2", "crown", "star"]
const DIM := Color("b8aec8")
const GREEN := Color("8cff9a")
const RED := Color("ff7a6a")

var game
var clock := 0.0
var mouse := Vector2(-100, -100)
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
var result_t := 0.0
var recipe_page := 0
var shown_recipes: Array = []
var tip_index := 0
var _book_cache := {}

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

func on_result() -> void:
	result_t = 0.0
	window = ""

func toast(text: String, col: Color = Color.WHITE) -> void:
	for t in toasts:
		if t.text == text:
			t.t = 0.0
			return
	toasts.append({"text": text, "col": col, "t": 0.0, "life": 2.8})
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
	add_banner({"kind": "wave", "title": "제 %d 진" % w, "sub": D.chapter(w).grunt + " 진격", "col": P.CREAM, "t": 0.0, "life": 1.4})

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
			if title_page != "main":
				if k == KEY_ESCAPE or k == KEY_BACKSPACE or (k == KEY_B and title_page == "book") or (k == KEY_H and title_page == "help"):
					title_page = "main"
					click()
				elif title_page == "book":
					book_keys(k)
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
				KEY_B, KEY_TAB:
					title_page = "book"
					click()
				KEY_H:
					title_page = "help"
					click()
			return true
		"result":
			if result_t < 0.6:
				return true
			match k:
				KEY_ENTER, KEY_KP_ENTER, KEY_R, KEY_SPACE:
					game.new_game(game.diff)
				KEY_ESCAPE, KEY_T:
					go_title()
			return true
		"play":
			if game.paused:
				if k == KEY_P or k == KEY_ESCAPE:
					game.toggle_pause()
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
				KEY_B, KEY_TAB: toggle_window("book")
				KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6:
					var slot := k - KEY_1
					if slot < shown_recipes.size():
						game.craft(shown_recipes[slot])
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
		"summon": game.summon()
		"sell": game.sell_selected()
		"stop": game.command_stop()
		"hold": game.command_hold()
		"attack": game.begin_attack_order()
		"next": game.call_next_wave()
		"window": toggle_window(String(arg))
		"close":
			window = ""
			if game.state == "title":
				title_page = "main"
			click()
		"train": game.train(int(arg))
		"gamble": game.gamble(int(arg))
		"challenge":
			if game.challenge(int(arg)):
				window = ""
		"craft": game.craft(int(arg))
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
		"speed": game.toggle_speed()
		"pause": game.toggle_pause()
		"music": game.toggle_music()
		"retry": game.new_game(game.diff)
		"title": go_title()

# ───────────── 갱신 ─────────────
func _process(dt: float) -> void:
	clock += dt
	result_t += dt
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
	if not gamble_fx.is_empty():
		gamble_fx.t += dt
		if gamble_fx.t > 1.8:
			gamble_fx = {}
	if int(clock / 9.0) != int((clock - dt) / 9.0):
		tip_index = (tip_index + 1) % D.TIPS.size()
	queue_redraw()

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
	var found_n: int = game.save.found.size()
	label_button(Rect2(370, 610, 170, 48), "도감 %d/%d" % [found_n, R.DATA.size()], "lacquer", "title_page", "book", "장수와 조합법 (B)", true, 20)
	label_button(Rect2(555, 610, 170, 48), "도움말", "lacquer", "title_page", "help", "규칙과 조작 (H)", true, 20)
	label_button(Rect2(740, 610, 170, 48), "음악 " + ("켜짐" if game.save.get("music", true) else "꺼짐"), "lacquer", "music", null, "배경 음악 켜고 끄기", true, 20)
	P.text_plain(self, Vector2(640, 680), "판 %d회  ·  누적 처치 %s  ·  ← → 난이도  ·  Enter 출진" % [int(game.save.games), fmt_num(float(game.save.kills))], 20, DIM, 1)
	P.text(self, Vector2(640, 740), D.TIPS[tip_index], 20, Color("e8dcc0"), 1)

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
	var lines := [
		["규칙", "적은 진영 둘레의 길을 끝없이 돕니다. 살아 있는 적이 한도(입문 100 · 보통 80 · 난세 70)에 닿으면 패배. 5진마다 적장이 나오고, 제한 시간 안에 쓰러뜨려야 합니다. 30진의 동탁을 잡으면 천하 평정."],
		["소환", "Space 또는 소환 버튼 · 20금. 흔함 80% · 안흔함 17% · 희귀 3%. 훈련의 '소환 운'으로 확률이 오릅니다."],
		["조합", "장수를 고르면 오른쪽 아래에 그 장수로 만드는 조합이 뜹니다. 아무도 안 고르면 지금 가능한 조합이 모두 보입니다. 숫자키 1~6으로 바로 조합."],
		["등급", "흔함 → 안흔함 → 희귀 → 전설 → 히든 → 초월. 희귀 이상은 기력이 차면 고유 기술을 씁니다."],
		["자원", "금화: 처치·진 보상·판매. 보옥: 적장·도전 보스·미션 보상. 보옥으로 점괘를 쳐 높은 등급을 부릅니다."],
		["명령", "좌클릭 선택 · 드래그 범위 선택 · 더블클릭 같은 장수 모두 · 우클릭 이동/집중 공격 · A 공격 이동 · H 사수 · S 정지 · Del 판매"],
		["창", "U 훈련 · G 점괘 · C 도전 · M 미션 · B 도감 · N 다음 진 조기 호출 · F 배속 · P 일시정지 · Q 음악"],
	]
	for l in lines:
		P.text_plain(self, Vector2(r.position.x + 40, y), l[0], 24, Color("8a2a1a"))
		var h := P.wrap(self, Vector2(r.position.x + 130, y + 2), l[1], r.size.x - 180, 20, ink, 26)
		y += maxf(h, 28) + 12
	label_button(Rect2(540, r.end.y - 74, 200, 52), "돌아가기", "lacquer", "close", null, "Esc", true, 24)

# ───────────── 전투 화면 ─────────────
func draw_play() -> void:
	draw_danger()
	draw_field_overlays()
	draw_top()
	draw_bottom()
	draw_cards()
	draw_toasts()
	if window != "":
		draw_window()
	draw_banner()
	if game.paused:
		draw_pause()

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

func draw_field_overlays() -> void:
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
	if game.wave == 0:
		var s := "적 출현까지 %d초" % int(ceil(game.wave_time))
		P.text(self, Vector2(640, 120), s, 36, P.GOLD, 1)
		P.text(self, Vector2(640, 166), "Space · 소환   /   드래그로 부대 선택   /   우클릭 이동", 20, P.CREAM, 1)
	if game.pending_order == "attack":
		P.text(self, Vector2(640, 540), "공격할 곳이나 적을 클릭하세요  ·  Esc 취소", 24, Color("ffb0a0"), 1)
	var cap: int = game.enemy_cap()
	var n: int = game.alive_count()
	if n >= cap * 0.8 and int(clock * 3) % 2 == 0:
		P.text(self, Vector2(640, 110 if boss.is_empty() else 112), "위험! 적 %d / %d" % [n, cap], 36, RED, 1)

func draw_top() -> void:
	draw_rect(Rect2(0, 0, W, TOP_H), Color("17121f"))
	draw_rect(Rect2(0, TOP_H - 4, W, 2), Color("6e2a2e"))
	draw_rect(Rect2(0, TOP_H - 2, W, 2), P.INK)
	var ch := D.chapter(maxi(game.wave, 1))
	P.icon(self, "flag", Vector2(10, 9), 2)
	P.text(self, Vector2(42, 8), "%d/%d진" % [game.wave, game.WAVES], 24, P.GOLD)
	P.text(self, Vector2(152, 12), ch.title, 20, P.CREAM)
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
	var sel: Dictionary = game.unit_by_uid(game.selected)
	if sel.is_empty():
		P.text(self, r.position + Vector2(14, 10), "부대 %d / %d" % [game.units.size(), game.MAX_UNITS], 24, P.CREAM)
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
	P.text_plain(self, Vector2(tx + P.width(d.name, 24) + 8, r.position.y + 10), R.RANKS[rank], 20, P.rank_color(rank).darkened(0.1))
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
		P.text_plain(self, r.position + Vector2(12, 148), "명령 · " + String(order_names.get(sel.order, "경계")), 20, DIM)
		P.text_plain(self, r.position + Vector2(r.size.x - 12, 148), "판매 %d금" % game.sell_value(sel), 20, Color("ffe066"), 2)

func draw_summon(r: Rect2) -> void:
	var can: bool = game.gold >= R.SUMMON_COST and game.units.size() < game.MAX_UNITS
	var tip := "장수 소환 (Space)\n%d금으로 무작위 장수를 부릅니다" % R.SUMMON_COST
	var hot := button_box(r, "gold" if can else "gray", "summon", null, tip, true)
	var ink := Color("3a1a08") if can else Color("8a8498")
	var pulse := 0.0
	if can:
		pulse = 2.0 if int(clock * 2.5) % 2 == 0 else 0.0
	P.text(self, Vector2(r.get_center().x, r.position.y + 12 - pulse), "소환", 36, ink, 1, Color(0, 0, 0, 0) if can else P.INK)
	P.icon(self, "gold", Vector2(r.position.x + 14, r.position.y + 62), 2)
	P.text(self, Vector2(r.position.x + 44, r.position.y + 60), "%d" % R.SUMMON_COST, 24, ink, 0, Color(0, 0, 0, 0) if can else P.INK)
	var odds := R.summon_odds(game.upgrades[3])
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
	var sel: Dictionary = game.unit_by_uid(game.selected)
	var items := [
		["sell", "gold", "판매", "Del", has_sel, "판매 (Del)\n" + ("%s · %d금" % [R.title(sel.id), game.sell_value(sel)] if not sel.is_empty() else "장수를 먼저 고르세요")],
		["stop", "stop", "정지", "S", has_sel, "정지 (S)\n제자리에서 다시 경계"],
		["hold", "shield", "사수", "H", has_sel, "위치 사수 (H)\n움직이지 않고 사거리 안의 적만 공격"],
		["attack", "target", "공격", "A", has_sel, "공격 이동 (A)\n클릭한 곳으로 가며 만나는 적을 공격"],
		["next", "flag", "진격", "N", game.wave > 0 and game.wave < game.WAVES and game.spawn_left == 0 and not game.boss_alive(), "다음 진 조기 호출 (N)\n남은 시간만큼 금화를 더 받습니다"],
		["window", "up", "훈련", "U", true, "훈련 (U)\n등급별 공격력·소환 운 강화", "train"],
		["window", "dice", "점괘", "G", true, "점괘 (G)\n보옥으로 높은 등급 장수 뽑기", "gamble"],
		["window", "skull", "도전", "C", true, "도전 (C)\n보상 보스를 불러냅니다", "challenge"],
		["window", "scroll", "미션", "M", true, "미션 (M)\n달성하면 금화·보옥", "mission"],
		["window", "book", "도감", "B", true, "도감 (B)\n모든 장수와 조합법", "book"],
	]
	for i in range(items.size()):
		var it: Array = items[i]
		var r := Rect2(o.x + (i % 5) * 58, o.y + (i / 5) * 90, 56, 88)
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
		if arg == "gamble" and game.jade >= 1 and int(clock * 2) % 2 == 0:
			draw_rect(Rect2(r.end.x - 12, r.position.y + 6, 6, 6), Color("8cffc0"))

func recipe_list() -> Array:
	var sel: Dictionary = game.unit_by_uid(game.selected)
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
	var sel: Dictionary = game.unit_by_uid(game.selected)
	var list := recipe_list()
	var pages := maxi(1, int(ceil(list.size() / 6.0)))
	recipe_page = recipe_page % pages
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
			var tr := Rect2(WIN.position.x + 16 + i * 112, WIN.position.y + 12, 108, 42)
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
			var pool: Array = R.SUMMON_POOLS[1] if i == 0 else (R.SUMMON_POOLS[2] if i == 1 else [9, 10, 11])
			for k in range(mini(5, pool.size())):
				var id: int = pool[(int(clock * 6) + k * 3 + i) % pool.size()] if i < 2 else pool[k % pool.size()]
				if i == 2 and k >= 3:
					break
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
	for i in range(3):
		var ch: Dictionary = D.CHALLENGES[i]
		var r := Rect2(c.position.x, c.position.y + i * 124, c.size.x, 120)
		P.panel(self, r, "dark", 1.0, false)
		var f := int(clock * 3) % 2
		var row: int = ch.sprite
		draw_rect(Rect2(r.position + Vector2(10, 10), Vector2(100, 100)), Color("1a1424"))
		draw_texture_rect_region(P.BOSSES, Rect2(r.position + Vector2(12, 10), Vector2(96, 96)), Rect2(f * 96, row * 96, 96, 96))
		P.text(self, r.position + Vector2(132, 10), ch.name, 24, Color("ffb84a"))
		P.text_plain(self, r.position + Vector2(132, 42), ch.desc, 20, DIM)
		var rew := ""
		if int(ch.gold) > 0:
			rew += "금 %d  " % int(ch.gold)
		if int(ch.jade) > 0:
			rew += "보옥 %d" % int(ch.jade)
		P.text_plain(self, r.position + Vector2(132, 66), "체력 일반병의 %d배 · %d초 제한" % [int(ch.hp), int(D.CHALLENGE_TIME)], 20, P.CREAM)
		P.text_plain(self, r.position + Vector2(132, 90), "보상 · " + rew, 20, P.GOLD)
		var br := Rect2(r.end.x - 156, r.position.y + 32, 142, 56)
		var unlock: int = ch.unlock
		var active := false
		for e in game.enemies:
			if e.kind == "side" and e.side == i:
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
			label_button(br, "도전", "red", "challenge", i, "%s 불러내기\n%d초 안에 잡아야 보상" % [ch.name, int(D.CHALLENGE_TIME)], true, 24)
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
		P.text_plain(self, Vector2(dr.position.x + 12, y), "소환으로 등장 · %d금" % R.SUMMON_COST, 20, ink)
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
	var r := Rect2(440, 220, 400, 280)
	P.panel(self, r, "lacquer")
	P.text(self, Vector2(640, 248), "일시정지", 48, P.GOLD, 1)
	P.text_plain(self, Vector2(640, 316), "%s · %d진 · %s" % [D.DIFFS[game.diff].name, game.wave, fmt_time(game.elapsed)], 20, P.CREAM, 1)
	label_button(Rect2(470, 360, 340, 52), "계속하기 (P)", "gold", "pause", null, "", true, 24)
	label_button(Rect2(470, 424, 340, 52), "타이틀로", "dark", "title", null, "이번 판을 포기합니다", true, 24)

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
		label_button(Rect2(r.position.x + 30, r.end.y - 74, 300, 56), "다시 출진 (Enter)", "red" if won else "gold", "retry", null, "", true, 24)
		label_button(Rect2(r.end.x - 330, r.end.y - 74, 300, 56), "타이틀 (Esc)", "dark", "title", null, "", true, 24)
