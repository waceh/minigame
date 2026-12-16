extends Control
# 표지·HUD·정상 결과를 그리는 화면 위 층 (도트 스타일)

const GameFont = preload("res://fonts/NotoSansKR.ttf")
const LOGO = preload("res://art/logo.png")
const FOX = preload("res://art/fox.png")
const DIG = preload("res://art/digits.png")
const ICONS = preload("res://art/icons.png")
const DIG_ORDER := "0123456789m:./x+-! "
const INK := Color("2a1824")
const CREAM := Color("fff0d6")
const GOLD := Color("ffe04a")

var game
var FONT: FontVariation
var BOLD: FontVariation
var t := 0.0
var title_index := 0
var title_page := "main"  # main, records, help
var ending_t := 0.0
var buttons: Array = []  # [Rect2, kind, arg, index]
var shown_height := 0.0

func _init() -> void:
	FONT = make_font(600)
	BOLD = make_font(900)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func make_font(weight: int) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = GameFont
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	return f

func _process(delta: float) -> void:
	t += delta
	ending_t += delta
	if game:
		game.player.visible = game.state != "title"
		shown_height = lerpf(shown_height, float(game.height_m(game.player.position.y)), 1.0 - exp(-delta * 10.0))
	queue_redraw()

# ───────────── 메뉴 ─────────────
func title_items() -> Array:
	var items: Array = []
	for m in ["journey", "classic"]:
		if game.has_saved_run(m):
			items.append(["이어하기 · %s %dm" % [game.MODE_NAMES[m], game.height_m(float(game.data.runs[m].y))], "resume", m])
	items.append(["캐주얼 시작", "new", "journey"])
	items.append(["도전 모드 시작", "new", "classic"])
	items.append(["기록", "records", ""])
	items.append(["배경음 %s" % ("켬" if game.data.music else "끔"), "music", ""])
	items.append(["효과음 %s" % ("켬" if game.data.sound else "끔"), "sound", ""])
	return items

func item_desc(it: Array) -> String:
	match it[1]:
		"resume": return "멈췄던 곳에서 바로 이어서 올라가요."
		"new":
			return "점프 가이드 점선이 보이고, 깃발에서 다시 시작할 수 있어요 (C)." if it[2] == "journey" else "가이드도, 깃발 복귀도 없어요. 떨어지면 떨어진 곳에서!"
		"records": return "모드별 최고 높이와 완주 기록을 봐요."
	return ""

func activate(kind: String, arg: String) -> void:
	game.sfx.play("select")
	match kind:
		"resume": game.start_run(arg, true)
		"new": game.start_run(arg, false)
		"records": title_page = "records"
		"music": game.toggle_music()
		"sound": game.toggle_sound()
		"back": title_page = "main"
		"retry": game.start_run(game.mode, false)
		"title": game.go_title()

func on_action(action: String) -> void:
	match action:
		"move_left": on_key(KEY_UP)
		"move_right": on_key(KEY_DOWN)
		"jump": on_key(KEY_ENTER)

func on_key(key: int) -> void:
	match game.state:
		"title":
			if title_page != "main":
				if key in [KEY_ESCAPE, KEY_ENTER, KEY_SPACE, KEY_BACKSPACE]:
					activate("back", "")
				return
			var items := title_items()
			if key in [KEY_UP, KEY_W, KEY_A, KEY_LEFT]:
				title_index = posmod(title_index - 1, items.size())
				game.sfx.play("blip")
			elif key in [KEY_DOWN, KEY_S, KEY_D, KEY_RIGHT]:
				title_index = posmod(title_index + 1, items.size())
				game.sfx.play("blip")
			elif key in [KEY_ENTER, KEY_SPACE, KEY_KP_ENTER]:
				var it: Array = items[clampi(title_index, 0, items.size() - 1)]
				activate(it[1], it[2])
		"ending":
			if ending_t < 1.8:
				return
			if key in [KEY_ENTER, KEY_SPACE, KEY_KP_ENTER, KEY_R]:
				activate("retry", "")
			elif key == KEY_ESCAPE:
				activate("title", "")

func _input(event: InputEvent) -> void:
	if game == null or game.state == "play" or get_tree().paused:
		return
	var pos := Vector2(-1, -1)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pos = event.position
	elif event is InputEventScreenTouch and event.pressed:
		pos = event.position
	if pos.x < 0:
		return
	pos = get_global_transform_with_canvas().affine_inverse() * pos
	for b in buttons:
		if Rect2(b[0]).has_point(pos):
			get_viewport().set_input_as_handled()
			if game.state == "title" and title_page == "main":
				title_index = int(b[3])
			if game.state == "ending" and ending_t < 1.8:
				return
			activate(b[1], b[2])
			return
	if game.state == "title" and title_page != "main":
		activate("back", "")

# ───────────── 도트 그리기 도구 ─────────────
func text(s: String, p: Vector2, size: int, col: Color, font: Font = null, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0, outline := 0) -> void:
	var f: Font = font if font else FONT
	if outline > 0:
		draw_string_outline(f, p, s, align, w, size, outline, Color(INK, col.a))
	draw_string(f, p, s, align, w, size, col)

func pbox(r: Rect2, fill := Color("3a2a4a"), edge := INK, light := Color(1, 1, 1, 0.12)) -> void:
	# 모서리를 깎은 도트 상자: 2px 외곽선 + 위쪽 밝은 줄 + 아래 그림자
	r = Rect2(r.position.round(), r.size.round())
	draw_rect(Rect2(r.position + Vector2(4, r.size.y), Vector2(r.size.x - 4, 4)), Color(0, 0, 0, 0.25))
	draw_rect(Rect2(r.position.x + 2, r.position.y, r.size.x - 4, r.size.y), edge)
	draw_rect(Rect2(r.position.x, r.position.y + 2, r.size.x, r.size.y - 4), edge)
	draw_rect(r.grow(-2), fill)
	draw_rect(Rect2(r.position + Vector2(4, 2), Vector2(r.size.x - 8, 2)), light)
	draw_rect(Rect2(r.position.x + 2, r.end.y - 4, r.size.x - 4, 2), Color(0, 0, 0, 0.18))

func digits(s: String, p: Vector2, sc: float, col := Color.WHITE) -> float:
	var x := p.x
	for ch in s:
		var i := DIG_ORDER.find(ch)
		if i < 0:
			x += 4.0 * sc
			continue
		draw_texture_rect_region(DIG, Rect2(Vector2(x, p.y).round(), Vector2(7, 9) * sc), Rect2(i * 7, 0, 7, 9), col)
		x += 6.0 * sc
	return x - p.x

func digits_w(s: String, sc: float) -> float:
	return s.length() * 6.0 * sc + sc

func icon(i: int, p: Vector2, sc: float) -> void:
	draw_texture_rect_region(ICONS, Rect2(p.round(), Vector2(12, 12) * sc), Rect2(i * 12, 0, 12, 12))

func fox(frame: int, p: Vector2, sc: float, flip := false) -> void:
	var w := 20.0 * sc
	if flip:
		draw_set_transform(Vector2(p.x * 2.0 + w, 0), 0, Vector2(-1, 1))
	draw_texture_rect_region(FOX, Rect2(p.round(), Vector2(20, 18) * sc), Rect2(frame * 20, 0, 20, 18))
	draw_set_transform(Vector2.ZERO)

func button(r: Rect2, label: String, kind: String, arg := "", idx := -1, focused := false, desc := "") -> void:
	buttons.append([r, kind, arg, idx])
	var lift := -2.0 if focused else 0.0
	var rr := Rect2(r.position + Vector2(0, lift), r.size)
	pbox(rr, Color("ffcf4a") if focused else Color("4a3858"), INK, Color(1, 1, 1, 0.4 if focused else 0.1))
	var col := INK if focused else CREAM
	text(label, Vector2(rr.position.x, rr.get_center().y + 7), 19, col, BOLD, HORIZONTAL_ALIGNMENT_CENTER, rr.size.x)
	if focused:
		var bx := rr.position.x + 14 + (2.0 if fmod(t, 0.6) < 0.3 else 0.0)
		var by := rr.get_center().y
		for k in 4:
			draw_rect(Rect2(bx + k * 2, by - 6 + k * 2, 2, 12 - k * 4), INK)

func fmt_time(sec: float) -> String:
	var s := int(sec)
	if s >= 3600:
		return "%d:%02d:%02d" % [s / 3600, (s / 60) % 60, s % 60]
	return "%d:%02d" % [s / 60, s % 60]

func _draw() -> void:
	if game == null:
		return
	var size := get_viewport_rect().size / scale.x
	buttons.clear()
	match game.state:
		"title": draw_title(size)
		"play": draw_hud(size)
		"ending":
			draw_hud(size)
			draw_ending(size)

# ───────────── 표지 ─────────────
func draw_title(size: Vector2) -> void:
	var portrait := size.y > size.x * 1.1
	var lx := 48.0 if not portrait else (size.x - 420.0) * 0.5
	var ly := 36.0
	var ls := minf(4.0 if size.y >= 520 else 3.0, floorf((size.x - 30.0) / LOGO.get_width()))
	var lw := LOGO.get_width() * ls
	var bob := roundf(sin(t * 2.0) * 1.5) * 2.0
	if portrait:
		lx = (size.x - lw) * 0.5
		ly = 60.0
	draw_texture_rect(LOGO, Rect2(Vector2(lx, ly + bob), LOGO.get_size() * ls), false)
	var sub := "꾹 모았다가, 톡 떼서, 하늘 끝까지!"
	var sub_y := ly + LOGO.get_height() * ls + 26
	text(sub, Vector2(lx + 4, sub_y), 17, CREAM, BOLD, HORIZONTAL_ALIGNMENT_LEFT if not portrait else HORIZONTAL_ALIGNMENT_CENTER, -1.0 if not portrait else lw, 5)
	if title_page == "records":
		draw_records(size)
		return
	var items := title_items()
	title_index = clampi(title_index, 0, items.size() - 1)
	var bw := 300.0
	var bx := lx if not portrait else (size.x - bw) * 0.5
	var by := sub_y + 22.0
	var bh := 40.0
	var gap := 8.0
	if size.y < 500:
		bh = 34.0
		gap = 5.0
	for i in items.size():
		var it: Array = items[i]
		button(Rect2(bx, by + i * (bh + gap), bw, bh), it[0], it[1], it[2], i, i == title_index)
	var desc := item_desc(items[title_index])
	var dy := by + items.size() * (bh + gap) + 18
	if desc != "":
		text(desc, Vector2(bx, dy), 14, Color(CREAM, 0.92), FONT, HORIZONTAL_ALIGNMENT_LEFT if not portrait else HORIZONTAL_ALIGNMENT_CENTER, -1.0 if not portrait else bw, 4)
	# 오른쪽: 큰 콩이 (통통 뛰기)
	var cyc := fmod(t, 1.6)
	var hop := 0.0
	var frame := 0
	if cyc < 0.35:
		frame = 4
	elif cyc < 0.95:
		var k := (cyc - 0.35) / 0.6
		hop = sin(k * PI) * 70.0
		frame = 6 if k < 0.5 else 7
	elif cyc < 1.1:
		frame = 8
	elif fmod(t, 3.2) > 3.0:
		frame = 1
	var fs := 9.0
	var fx := size.x * 0.72 - 10 * fs if not portrait else size.x * 0.5 - 10 * fs
	var fy := size.y - 150.0 - 18 * fs if not portrait else dy + 30.0
	if not portrait:
		fy = minf(fy, size.y * 0.5 - 40.0)
	var gy := fy + 18 * fs
	var sw := 70.0 - hop * 0.35
	draw_rect(Rect2(fx + 10 * fs - sw * 0.5, gy - 6, sw, 8), Color(0, 0, 0, 0.18))
	fox(frame, Vector2(fx, fy - roundf(hop / fs) * fs), fs)
	# 아래 안내
	var hint := "↑↓ 고르기 · 스페이스 결정"
	text(hint, Vector2(0, size.y - 18), 13, Color(1, 1, 1, 0.8), FONT, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 20, 4)
	var clears := int(game.data.clears)
	if clears > 0:
		text("정상 도착 %d번" % clears, Vector2(20, size.y - 18), 13, GOLD, BOLD, HORIZONTAL_ALIGNMENT_LEFT, -1, 4)

func draw_records(size: Vector2) -> void:
	var w := minf(560.0, size.x - 40.0)
	var r := Rect2((size.x - w) * 0.5, size.y * 0.5 - 110, w, 250)
	if size.y > size.x:
		r.position.y = size.y * 0.42
	pbox(r, Color("3a2a4a"))
	text("기록", Vector2(r.position.x, r.position.y + 38), 24, GOLD, BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 5)
	var col_x := [r.position.x + 30, r.position.x + w * 0.42, r.position.x + w * 0.72]
	var y := r.position.y + 78
	text("캐주얼", Vector2(col_x[1], y), 16, CREAM, BOLD)
	text("도전", Vector2(col_x[2], y), 16, CREAM, BOLD)
	var rows := [["최고 높이", "h"], ["가장 빠른 완주", "time"], ["모은 별 조각", "stars"], ["완주 횟수", "clears"]]
	for i in rows.size():
		var yy := y + 34 + i * 30
		draw_rect(Rect2(r.position.x + 20, yy - 22, w - 40, 2), Color(1, 1, 1, 0.08))
		text(rows[i][0], Vector2(col_x[0], yy), 15, Color(CREAM, 0.85), FONT)
		for m in 2:
			var key: String = ["journey", "classic"][m]
			var rec: Dictionary = game.data.records.get(key, {})
			var v := "—"
			match rows[i][1]:
				"h":
					var by := float(game.data.best_y.get(key, 999.0))
					if by < 400.0: v = "%dm" % game.height_m(by)
				"time": if rec.has("time"): v = fmt_time(float(rec.time))
				"stars": if rec.has("stars"): v = "%d / %d" % [int(rec.stars), game.STARS.size()]
				"clears": if rec.has("clears"): v = "%d번" % int(rec.clears)
			text(v, Vector2(col_x[m + 1], yy), 16, Color.WHITE, BOLD)
	text("아무 키나 누르면 돌아가요", Vector2(r.position.x, r.end.y + 26), 13, Color(1, 1, 1, 0.75), FONT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 4)

# ───────────── 플레이 HUD ─────────────
func draw_hud(size: Vector2) -> void:
	var run: Dictionary = game.run
	# 왼쪽 위: 지금 높이 (큰 도트 숫자)
	var hs := "%dm" % roundi(shown_height)
	var sc := 4.0
	var w := digits_w(hs, sc)
	var star_s := "%d/%d" % [run.stars.size(), game.STARS.size()]
	var box_w := maxf(w, 120.0) + 28
	pbox(Rect2(14, 12, box_w, 82), Color(0.16, 0.1, 0.2, 0.82))
	digits(hs, Vector2(26, 22), sc)
	var by: float = game.best_record_y()
	var best_txt := "최고 %dm" % game.height_m(by) if by < 400.0 else "첫 등반!"
	text(best_txt, Vector2(28, 84), 14, GOLD, BOLD, HORIZONTAL_ALIGNMENT_LEFT, -1, 0)
	# 별 조각
	pbox(Rect2(14 + box_w + 8, 12, digits_w(star_s, 3.0) + 54, 44), Color(0.16, 0.1, 0.2, 0.82))
	icon(0, Vector2(14 + box_w + 18, 18), 2.5)
	digits(star_s, Vector2(14 + box_w + 50, 21), 3.0, Color("ffe98a"))
	# 오른쪽 위: 시간, 떨어진 횟수
	var top := 12.0 if not game.embedded_shell else 62.0
	var ts := fmt_time(float(run.time))
	var fs := "x%d" % int(run.falls)
	var rw := maxf(digits_w(ts, 3.0), digits_w(fs, 3.0)) + 60
	pbox(Rect2(size.x - rw - 14, top, rw, 74), Color(0.16, 0.1, 0.2, 0.82))
	icon(1, Vector2(size.x - rw - 4, top + 8), 2.0)
	digits(ts, Vector2(size.x - rw + 28, top + 9), 3.0)
	icon(2, Vector2(size.x - rw - 4, top + 40), 2.0)
	digits(fs, Vector2(size.x - rw + 28, top + 41), 3.0, Color("ffb0b0"))
	draw_altitude_bar(size)
	draw_world_text(size)
	# 구역 이름 띠
	if game.banner_t > 0.0:
		var k := clampf((3.0 - game.banner_t) * 4.0, 0.0, 1.0) * clampf(game.banner_t * 2.5, 0.0, 1.0)
		var bw := BOLD.get_string_size(game.banner, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x + 80
		var r := Rect2((size.x - bw) * 0.5, 104 - (1.0 - k) * 30.0, bw, 50)
		var z: int = game.zone_of(game.player.position.y)
		pbox(r, Color(Color(game.Story.ZONES[z].color).darkened(0.35), k), Color(INK, k), Color(1, 1, 1, 0.2 * k))
		text("%d구역" % (z + 1), Vector2(r.position.x, r.position.y - 6), 13, Color(GOLD, k), BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 4)
		text(game.banner, Vector2(r.position.x, r.position.y + 35), 26, Color(1, 1, 1, k), BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 5)
	# 처음 조작 안내
	if game.state == "play" and int(run.jumps) < 2 and float(run.time) < 25.0:
		var touch := DisplayServer.is_touchscreen_available()
		var hint := "점프 버튼을 꾹 눌렀다 떼세요 · 조이스틱으로 방향" if touch else "스페이스를 꾹 눌렀다 떼면 점프!   ← → 방향   ↑ 위 보기"
		var hw := FONT.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 36
		var hr := Rect2((size.x - hw) * 0.5, 166, hw, 38)
		pbox(hr, Color(0.16, 0.1, 0.2, 0.78))
		text(hint, Vector2(hr.position.x, hr.position.y + 25), 16, CREAM, BOLD, HORIZONTAL_ALIGNMENT_CENTER, hr.size.x)
	elif game.state == "play" and game.mode == "journey" and game.player.stun > 0.0 and int(run.camp) > 0:
		text("C: 깃발로 돌아가기", Vector2(0, size.y - 22), 14, Color(1, 1, 1, 0.85), BOLD, HORIZONTAL_ALIGNMENT_CENTER, size.x, 4)

func to_screen(p: Vector2) -> Vector2:
	return (get_viewport().get_canvas_transform() * p) / scale.x

func draw_world_text(size: Vector2) -> void:
	# 세계 위치에 붙는 글자는 화면 층에서 또렷하게 그린다
	var by: float = game.record_line_y
	if by < 400.0:
		var sp := to_screen(Vector2(0, roundf(by / 2.0) * 2.0))
		if sp.y > 100 and sp.y < size.y - 10:
			var lw := 84.0
			pbox(Rect2(size.x - lw - 12, sp.y - 26, lw, 24), Color(0.16, 0.1, 0.2, 0.8))
			text("최고 기록", Vector2(size.x - lw - 12, sp.y - 8), 13, GOLD, BOLD, HORIZONTAL_ALIGNMENT_CENTER, lw)
	for p in game.fx.popups:
		var k: float = p.t
		var a := clampf(1.6 - k, 0.0, 1.0) * clampf(k * 6.0, 0.0, 1.0)
		var fsz := 24 if p.big else 17
		var rise := (1.0 - pow(1.0 - minf(k, 0.6) / 0.6, 3.0)) * 34.0
		var pop := 1.0 + 0.25 * clampf(1.0 - k * 6.0, 0.0, 1.0)
		var sp := to_screen(Vector2(p.p)) - Vector2(0, rise)
		var col: Color = p.col
		col.a = a
		text(p.text, Vector2(sp.x - 300, sp.y), int(fsz * pop), col, BOLD, HORIZONTAL_ALIGNMENT_CENTER, 600, 7)

func draw_altitude_bar(size: Vector2) -> void:
	# 왼쪽 세로 막대: 구역 색 · 깃발 · 최고 기록 · 콩이 위치
	var top := 112.0
	var bot := size.y - 40.0
	if bot - top < 120.0:
		return
	var x := 18.0
	var total: float = 485.0 - game.PLATFORMS[-1].position.y
	draw_rect(Rect2(x - 2, top - 2, 14, bot - top + 4), INK)
	for z in 5:
		var y0 := bot - (bot - top) * clampf(z * game.TIER_HEIGHT / total, 0, 1)
		var y1 := bot - (bot - top) * clampf((z + 1) * game.TIER_HEIGHT / total, 0, 1)
		draw_rect(Rect2(x, y1, 10, y0 - y1), Color(game.Story.ZONES[z].color))
		draw_rect(Rect2(x, y1, 2, y0 - y1), Color(1, 1, 1, 0.25))
		if z > 0:
			draw_rect(Rect2(x, y0 - 1, 10, 2), INK)
			var reached: bool = int(game.run.get("camp", 0)) >= z
			draw_rect(Rect2(x + 12, y0 - 7, 2, 8), INK)
			draw_rect(Rect2(x + 14, y0 - 7, 6, 4), Color("ff5a5a") if reached else Color("8890a0"))
	draw_texture_rect_region(ICONS, Rect2(x - 2, top - 22, 18, 18), Rect2(48, 0, 12, 12))
	var by: float = game.best_record_y()
	if by < 400.0:
		var fy := bot - (bot - top) * clampf((485.0 - by) / total, 0, 1)
		draw_rect(Rect2(x - 4, roundf(fy) - 1, 18, 2), GOLD)
	var py := bot - (bot - top) * clampf((485.0 - game.player.position.y) / total, 0, 1)
	icon(2, Vector2(x - 7, roundf(py) - 12), 2.0)

# ───────────── 정상 결과 ─────────────
func rank_name(falls: int) -> String:
	if falls == 0: return "전설의 여우"
	if falls < 5: return "날쌘 여우"
	if falls < 15: return "씩씩한 여우"
	if falls < 40: return "끈기의 여우"
	return "포기를 모르는 여우"

func draw_ending(size: Vector2) -> void:
	var k := clampf(ending_t / 0.6, 0.0, 1.0)
	if ending_t < 1.2:
		var a := clampf((1.2 - ending_t) * 2.0, 0.0, 1.0) * 0.0
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, a))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.05, 0.15, 0.45 * k))
	var run: Dictionary = game.run
	var w := minf(460.0, size.x - 40.0)
	var h := 330.0
	var r := Rect2((size.x - w) * 0.5, (size.y - h) * 0.5 + (1.0 - ease(k, 0.4)) * 60.0, w, h)
	pbox(r, Color("3a2a4a"))
	pbox(Rect2(r.position.x + 30, r.position.y - 26, w - 60, 52), Color("ffcf4a"), INK, Color(1, 1, 1, 0.5))
	text("정상 도착!", Vector2(r.position.x, r.position.y + 13), 30, INK, BOLD, HORIZONTAL_ALIGNMENT_CENTER, w)
	fox(10 if fmod(t, 0.5) < 0.3 else 6, Vector2(r.get_center().x - 40, r.position.y + 34), 4.0)
	text(rank_name(int(run.falls)), Vector2(r.position.x, r.position.y + 118), 20, GOLD, BOLD, HORIZONTAL_ALIGNMENT_CENTER, w, 4)
	var rows := [[1, "걸린 시간", fmt_time(float(run.time)) + ("  신기록!" if run.get("new_best", false) else "")], [4, "점프", "%d번" % int(run.jumps)], [2, "떨어짐", "%d번" % int(run.falls)], [0, "별 조각", "%d / %d" % [run.stars.size(), game.STARS.size()]]]
	for i in rows.size():
		var ra := clampf((ending_t - 0.5 - i * 0.18) * 4.0, 0.0, 1.0)
		var yy := r.position.y + 150 + i * 30
		icon(int(rows[i][0]), Vector2(r.position.x + 40, yy - 2), 1.75)
		text(rows[i][1], Vector2(r.position.x + 70, yy + 15), 16, Color(CREAM, ra), FONT)
		var vcol := Color(GOLD, ra) if i == 0 and run.get("new_best", false) else Color(1, 1, 1, ra)
		text(rows[i][2], Vector2(r.position.x + 70, yy + 15), 17, vcol, BOLD, HORIZONTAL_ALIGNMENT_RIGHT, w - 110)
	if ending_t > 1.8:
		var bw := (w - 70) * 0.5
		button(Rect2(r.position.x + 25, r.end.y - 58, bw, 40), "다시 오르기", "retry", "", 0, true)
		button(Rect2(r.end.x - 25 - bw, r.end.y - 58, bw, 40), "표지로", "title", "", 1, false)
