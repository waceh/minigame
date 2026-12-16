extends Control
# 표지·코스 선택·기록·대화·결과·엔딩 화면

const BASE_FONT = preload("res://font.ttf")
const Story = preload("res://scripts/story.gd")
const SHIBA = preload("res://assets/shiba_astronaut_celebrate.png")
const GOLD := Color("ffe281")
const SKY := Color("8be9ff")

var game
var FONT: FontVariation
var BOLD: FontVariation
var t := 0.0
var buttons: Array = []
var sel := 0
var dlg_lines: Array = []
var dlg_i := 0
var dlg_shown := 0.0
var dlg_after: Callable

func make_font(w: int) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = BASE_FONT
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): w}
	return f

func _init() -> void:
	FONT = make_font(500)
	BOLD = make_font(800)

func handles_mode() -> bool:
	return game != null and game.mode in ["title", "select", "records", "dialog", "ending", "clear", "complete"]

func _process(delta: float) -> void:
	t += delta
	dlg_shown += delta * 32.0
	mouse_filter = Control.MOUSE_FILTER_STOP if handles_mode() else Control.MOUSE_FILTER_IGNORE
	queue_redraw()

func show_dialog(lines: Array, after: Callable) -> void:
	dlg_lines = lines
	dlg_i = 0
	dlg_shown = 0.0
	dlg_after = after
	if lines.is_empty():
		after.call_deferred()

func advance_dialog() -> void:
	if dlg_i >= dlg_lines.size(): return
	var line: Array = dlg_lines[dlg_i]
	if dlg_shown < String(line[1]).length():
		dlg_shown = 9999.0
		return
	game.sfx.play("blip")
	dlg_i += 1
	dlg_shown = 0.0
	if dlg_i >= dlg_lines.size():
		dlg_after.call()

func skip_dialog() -> void:
	dlg_i = dlg_lines.size()
	dlg_after.call()

# ───── 입력 ─────
func _gui_input(event: InputEvent) -> void:
	var p := Vector2(-1, -1)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		p = event.position
	elif event is InputEventScreenTouch and event.pressed:
		p = event.position
	if p.x < 0: return
	accept_event()
	click(p)

func click(p: Vector2) -> void:
	for i in range(buttons.size() - 1, -1, -1):
		var b: Array = buttons[i]
		if Rect2(b[0]).has_point(p):
			if b[2]:
				game.sfx.play("select")
				var cb: Callable = b[1]
				cb.call()
			return
	if game.mode == "dialog": advance_dialog()
	elif game.mode == "ending": game.go_title()

func on_key(k: int) -> void:
	match game.mode:
		"dialog":
			if k == KEY_ESCAPE: skip_dialog()
			elif k in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]: advance_dialog()
		"ending":
			if k in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE]: game.go_title()
		"clear", "complete":
			if k in [KEY_SPACE, KEY_ENTER]: game.continue_after_result()
			elif k == KEY_R: game._start()
		"records", "select":
			if k == KEY_ESCAPE: back()
			elif game.mode == "select":
				var n: int = mini(game.track.level_count(), int(game.save.cleared) + 1)
				if k in [KEY_LEFT, KEY_UP, KEY_A, KEY_W]:
					sel = posmod(sel - 1, n)
					game.sfx.play("blip")
				elif k in [KEY_RIGHT, KEY_DOWN, KEY_D, KEY_S]:
					sel = posmod(sel + 1, n)
					game.sfx.play("blip")
				elif k in [KEY_SPACE, KEY_ENTER]:
					game.sfx.play("select")
					game.begin_course(sel, false)
		"title":
			var items := title_items()
			if k in [KEY_UP, KEY_W]:
				sel = posmod(sel - 1, items.size())
				game.sfx.play("blip")
			elif k in [KEY_DOWN, KEY_S]:
				sel = posmod(sel + 1, items.size())
				game.sfx.play("blip")
			elif k in [KEY_SPACE, KEY_ENTER]:
				game.sfx.play("select")
				var cb: Callable = items[clampi(sel, 0, items.size() - 1)][1]
				cb.call()

func back() -> void:
	sel = 0
	game.mode = "title"

# ───── 메뉴 동작 ─────
func title_items() -> Array:
	var cleared: int = int(game.save.cleared)
	var story_label := "이야기 시작" if cleared == 0 else ("이야기 이어하기 (코스 %d)" % mini(cleared + 1, 6) if cleared < 6 else "이야기 처음부터")
	return [
		[story_label, start_story],
		["코스 선택", open_select],
		["기록", open_records],
		["배경음 %s" % ("켬" if game.save.music else "끔"), game.toggle_music],
		["효과음 %s" % ("켬" if game.save.sound else "끔"), game.toggle_sound],
	]

func start_story() -> void:
	var cleared: int = int(game.save.cleared)
	game.begin_course(cleared if cleared < game.track.level_count() else 0, true)

func open_select() -> void:
	sel = 0
	game.mode = "select"

func open_records() -> void:
	game.mode = "records"

# ───── 그리기 도구 ─────
func text(s: String, p: Vector2, size: int, col: Color, font: Font = null, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	draw_string(font if font else FONT, p, s, align, w, size, col)

func stext(s: String, p: Vector2, size: int, col: Color, font: Font = null, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	text(s, p + Vector2(2, 3), size, Color(0, 0, 0, 0.6), font, align, w)
	text(s, p, size, col, font, align, w)

func box(r: Rect2, col: Color, border := Color(0, 0, 0, 0), radius := 14) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	if border.a > 0:
		sb.border_color = border
		sb.set_border_width_all(2)
	draw_style_box(sb, r)

func button(r: Rect2, label: String, cb: Callable, selected := false, enabled := true, size := 22) -> void:
	var hover := r.has_point(get_local_mouse_position()) and enabled
	var bg := Color(0.08, 0.14, 0.32, 0.85)
	if selected or hover: bg = Color(0.18, 0.3, 0.6, 0.95)
	if not enabled: bg = Color(0.1, 0.1, 0.15, 0.7)
	box(r, bg, SKY if selected or hover else Color(1, 1, 1, 0.15), 14)
	text(label, Vector2(r.position.x, r.get_center().y + size * 0.36), size, Color.WHITE if enabled else Color(1, 1, 1, 0.35), BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	buttons.append([r, cb, enabled])

func stars_str(n: int) -> String:
	return "★".repeat(n) + "☆".repeat(3 - n)

func fmt(sec: float) -> String:
	return "%d:%04.1f" % [int(sec) / 60, fmod(sec, 60.0)]

# ───── 그리기 ─────
func _draw() -> void:
	buttons.clear()
	if game == null: return
	match game.mode:
		"title": draw_title()
		"select": draw_select()
		"records": draw_records()
		"dialog": draw_dialog()
		"clear", "complete": draw_result()
		"ending": draw_ending()

func shade(alpha := 0.45) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.04, 0.12, alpha))

func draw_title() -> void:
	var v := size
	draw_rect(Rect2(0, 0, v.x * 0.55, v.y), Color(0.02, 0.04, 0.12, 0.55))
	var x := 70.0
	stext("STAR ROAD COURIER", Vector2(x, 120), 22, SKY, BOLD)
	stext("별길 배달부", Vector2(x, 210), 84, Color.WHITE, BOLD)
	stext("시바 콩떡의 우주 택배", Vector2(x, 262), 30, GOLD, BOLD)
	var items := title_items()
	sel = clampi(sel, 0, items.size() - 1)
	for i in items.size():
		button(Rect2(x, 310 + i * 66, 420, 56), items[i][0], items[i][1], i == sel, true, 24 if i < 3 else 20)
	text("↑↓ 선택 · ENTER 결정 · 화면을 눌러도 돼요", Vector2(x, 310 + items.size() * 66 + 24), 16, Color(1, 1, 1, 0.55))
	# 오른쪽 아래 콩떡
	var tex_size := SHIBA.get_size()
	var h := v.y * 0.5
	var w := h * tex_size.x / tex_size.y
	var bob := sin(t * 2.5) * 8
	draw_texture_rect(SHIBA, Rect2(Vector2(v.x - w - 60, v.y - h - 40 + bob), Vector2(w, h)), false)

func draw_select() -> void:
	var v := size
	shade(0.6)
	stext("코스 선택", Vector2(0, 90), 44, Color.WHITE, BOLD, HORIZONTAL_ALIGNMENT_CENTER, v.x)
	button(Rect2(30, 30, 140, 50), "← 뒤로", back, false, true, 20)
	var n: int = game.track.level_count()
	var unlocked: int = mini(n, int(game.save.cleared) + 1)
	var cw := (v.x - 120) / 3.0
	for i in n:
		var r := Rect2(40 + (i % 3) * (cw + 20), 140 + (i / 3) * 250, cw, 230)
		var on := i < unlocked
		var rec: Dictionary = game.save.best.get(str(i), {})
		box(r, Color(0.18, 0.3, 0.6, 0.95) if i == sel and on else Color(0.06, 0.1, 0.25, 0.85), SKY if i == sel and on else Color(1, 1, 1, 0.15), 18)
		text("코스 %d" % (i + 1), r.position + Vector2(24, 44), 20, SKY, BOLD)
		text(game.track.NAMES[i] if on else "잠김", r.position + Vector2(24, 88), 30, Color.WHITE if on else Color(1, 1, 1, 0.35), BOLD)
		if on:
			text("중력 %.0f · 길이 %d" % [game.track.GRAVITY[i], game.track.length(i)], r.position + Vector2(24, 124), 17, Color(1, 1, 1, 0.6))
			text(stars_str(int(rec.get("stars", 0))), r.position + Vector2(24, 170), 30, GOLD, BOLD)
			if rec.has("time"):
				text("최단 %s · 소포 %d" % [fmt(float(rec.time)), int(rec.parcels)], r.position + Vector2(24, 206), 17, Color(1, 1, 1, 0.75))
			buttons.append([r, select_course.bind(i), true])

func select_course(i: int) -> void:
	if sel == i:
		game.begin_course(i, false)
	else:
		sel = i

func draw_records() -> void:
	var v := size
	shade(0.65)
	stext("배달 기록", Vector2(0, 90), 44, Color.WHITE, BOLD, HORIZONTAL_ALIGNMENT_CENTER, v.x)
	button(Rect2(30, 30, 140, 50), "← 뒤로", back, false, true, 20)
	var total_stars := 0
	for i in game.track.level_count():
		var rec: Dictionary = game.save.best.get(str(i), {})
		total_stars += int(rec.get("stars", 0))
		var y: float = 170.0 + i * 60.0
		text("%d. %s" % [i + 1, game.track.NAMES[i]], Vector2(200, y), 24, Color.WHITE, BOLD)
		text(stars_str(int(rec.get("stars", 0))), Vector2(620, y), 24, GOLD, BOLD)
		text(("%s · 소포 %d" % [fmt(float(rec.time)), int(rec.parcels)]) if rec.has("time") else "-", Vector2(780, y), 22, Color(1, 1, 1, 0.75))
	stext("모은 별 %d / %d" % [total_stars, game.track.level_count() * 3], Vector2(0, v.y - 60), 26, GOLD, BOLD, HORIZONTAL_ALIGNMENT_CENTER, v.x)

func portrait(who: String, c: Vector2, r: float) -> void:
	draw_circle(c, r + 4, SKY)
	draw_circle(c, r, Color(0.06, 0.1, 0.25))
	var info: Dictionary = Story.CHARACTERS.get(who, {"color": "888888", "kind": ""})
	var col := Color(info.color)
	var s := r / 60.0
	match String(info.kind):
		"shiba":
			var ts := SHIBA.get_size()
			var h := r * 1.8
			var w := h * ts.x / ts.y
			draw_texture_rect(SHIBA, Rect2(c - Vector2(w / 2, h * 0.55), Vector2(w, h)), false)
		"owl":
			draw_circle(c + Vector2(0, 10) * s, 42 * s, col)
			draw_circle(c + Vector2(-16, -4) * s, 14 * s, Color.WHITE)
			draw_circle(c + Vector2(16, -4) * s, 14 * s, Color.WHITE)
			draw_circle(c + Vector2(-16, -4) * s, 6 * s, Color.BLACK)
			draw_circle(c + Vector2(16, -4) * s, 6 * s, Color.BLACK)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-6, 8) * s, c + Vector2(6, 8) * s, c + Vector2(0, 18) * s]), Color("f0a030"))
			draw_rect(Rect2(c + Vector2(-26, -44) * s, Vector2(52, 10) * s), Color("2a2a4a"))
		"rabbit":
			draw_line(c + Vector2(-12, -20) * s, c + Vector2(-16, -58) * s, col, 12 * s)
			draw_line(c + Vector2(12, -20) * s, c + Vector2(16, -58) * s, col, 12 * s)
			draw_circle(c + Vector2(0, 8) * s, 36 * s, col)
			draw_circle(c + Vector2(-12, 2) * s, 4 * s, Color.BLACK)
			draw_circle(c + Vector2(12, 2) * s, 4 * s, Color.BLACK)
			draw_circle(c + Vector2(0, 14) * s, 4 * s, Color("e07090"))
		"mole":
			draw_circle(c + Vector2(0, 10) * s, 38 * s, col)
			draw_circle(c + Vector2(0, 16) * s, 10 * s, Color("f0a0a0"))
			draw_rect(Rect2(c + Vector2(-24, -18) * s, Vector2(48, 12) * s), Color("333333"))
			draw_circle(c + Vector2(0, -12) * s, 7 * s, Color("ffe281"))
		"whale":
			draw_circle(c + Vector2(0, 12) * s, 40 * s, col)
			draw_circle(c + Vector2(-14, 6) * s, 4 * s, Color.WHITE)
			draw_arc(c + Vector2(0, 24) * s, 16 * s, 0.2, PI - 0.2, 12, Color.WHITE, 3 * s)
			draw_line(c + Vector2(0, -28) * s, c + Vector2(-8, -46) * s, SKY, 4 * s)
			draw_line(c + Vector2(0, -28) * s, c + Vector2(8, -46) * s, SKY, 4 * s)
		"penguin":
			draw_circle(c + Vector2(0, 10) * s, 40 * s, col)
			draw_circle(c + Vector2(0, 18) * s, 28 * s, Color.WHITE)
			draw_circle(c + Vector2(-10, -6) * s, 4 * s, Color.BLACK)
			draw_circle(c + Vector2(10, -6) * s, 4 * s, Color.BLACK)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-6, 2) * s, c + Vector2(6, 2) * s, c + Vector2(0, 12) * s]), Color("f0a030"))
		"lizard":
			draw_circle(c + Vector2(0, 10) * s, 38 * s, col)
			draw_circle(c + Vector2(-14, -4) * s, 9 * s, Color("ffe281"))
			draw_circle(c + Vector2(14, -4) * s, 9 * s, Color("ffe281"))
			draw_line(c + Vector2(-14, -10) * s, c + Vector2(-14, 2) * s, Color.BLACK, 3 * s)
			draw_line(c + Vector2(14, -10) * s, c + Vector2(14, 2) * s, Color.BLACK, 3 * s)
			draw_line(c + Vector2(-18, 22) * s, c + Vector2(18, 22) * s, Color("5a1a1a"), 3 * s)
		_:
			draw_circle(c, r * 0.4, GOLD)

func draw_dialog() -> void:
	var v := size
	shade(0.35)
	if dlg_i >= dlg_lines.size(): return
	var line: Array = dlg_lines[dlg_i]
	var who: String = line[0]
	var msg: String = line[1]
	var r := Rect2(60, v.y - 230, v.x - 120, 190)
	box(r, Color(0.03, 0.06, 0.18, 0.94), SKY, 18)
	var tx := r.position.x + 36
	if who != "해설":
		portrait(who, Vector2(r.position.x + 110, r.position.y - 20), 70)
		tx = r.position.x + 210
		text(who, Vector2(tx, r.position.y + 48), 26, GOLD, BOLD)
	var shown := msg.substr(0, int(dlg_shown))
	var y: float = r.position.y + (96.0 if who != "해설" else 70.0)
	var line_s := ""
	for word in shown.split(" "):
		var cand := word if line_s == "" else line_s + " " + word
		if FONT.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x > r.end.x - tx - 30:
			text(line_s, Vector2(tx, y), 24, Color.WHITE)
			y += 36
			line_s = word
		else:
			line_s = cand
	text(line_s, Vector2(tx, y), 24, Color.WHITE if who != "해설" else Color("c8dcff"))
	text("%d/%d · 클릭/SPACE 다음 · ESC 건너뛰기" % [dlg_i + 1, dlg_lines.size()], Vector2(r.position.x, r.end.y + 28), 15, Color(1, 1, 1, 0.5), FONT, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x)
	if int(dlg_shown) >= msg.length():
		text("▼", Vector2(r.end.x - 40, r.end.y - 18 + sin(t * 6) * 3), 20, GOLD)

func draw_result() -> void:
	var v := size
	var res: Dictionary = game.last_result
	if res.is_empty(): return
	var r := Rect2(v.x / 2 - 330, 90, 660, 520)
	box(r, Color(0.03, 0.06, 0.18, 0.9), GOLD, 22)
	stext("배달 완료!", Vector2(r.position.x, r.position.y + 76), 52, GOLD, BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	text(game.track.NAMES[int(res.level)], Vector2(r.position.x, r.position.y + 116), 22, SKY, BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var shown_stars := mini(int(res.stars), int(t * 3.0) + 1)
	text(stars_str(shown_stars), Vector2(r.position.x, r.position.y + 190), 56, GOLD, BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var rows := [
		["걸린 시간", fmt(float(res.time)) + ("  신기록!" if res.new_time else "")],
		["모은 소포", "%d / %d" % [int(res.got), int(res.total)]],
		["별 기준", "60% 이상 ★★ · 90% 이상 ★★★"],
	]
	for i in rows.size():
		var y := r.position.y + 260 + i * 44
		text(rows[i][0], Vector2(r.position.x + 60, y), 22, Color(1, 1, 1, 0.7))
		text(rows[i][1], Vector2(r.position.x + 60, y), 22, Color.WHITE, BOLD, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 120)
	button(Rect2(r.position.x + 60, r.end.y - 96, 260, 62), "다시 달리기 (R)", game._start, false, true, 20)
	button(Rect2(r.end.x - 320, r.end.y - 96, 260, 62), "계속 (ENTER)", game.continue_after_result, true, true, 22)

func draw_ending() -> void:
	var v := size
	shade(0.5)
	for i in 30:
		var p := Vector2(fposmod(i * 97.0 + t * 40, v.x), fposmod(i * 61.0 + t * 25 * (1 + i % 3), v.y))
		draw_circle(p, 2 + i % 3, Color(1, 0.9, 0.5, 0.7))
	stext("은하의 별길이 다시 밝아졌어요!", Vector2(0, 200), 52, GOLD, BOLD, HORIZONTAL_ALIGNMENT_CENTER, v.x)
	stext("콩떡의 첫 장거리 배달 성공", Vector2(0, 260), 28, Color.WHITE, BOLD, HORIZONTAL_ALIGNMENT_CENTER, v.x)
	var ts := SHIBA.get_size()
	var h := 300.0
	var w := h * ts.x / ts.y
	draw_texture_rect(SHIBA, Rect2(Vector2(v.x / 2 - w / 2, 300 + absf(sin(t * 4)) * -20), Vector2(w, h)), false)
	text("화면을 누르면 표지로", Vector2(0, v.y - 40), 18, Color(1, 1, 1, 0.5 + 0.3 * sin(t * 4)), FONT, HORIZONTAL_ALIGNMENT_CENTER, v.x)
