extends Control
# 표지·코스 선택·기록·대화·결과·엔딩 화면

const BASE_FONT = preload("res://font.ttf")
const Story = preload("res://scripts/story.gd")
const Themes = preload("res://scripts/theme.gd")
const MEDAL_COLS := [Color("6a6a7a"), Color("d08a4a"), Color("d8e0f0"), Color("ffd24a")]
const MEDAL_NAMES := ["없음", "동", "은", "금"]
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
			elif k == KEY_R: game.restart_course()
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
	var bg := Color(0.06, 0.11, 0.27, 0.88)
	if selected or hover: bg = Color(0.14, 0.32, 0.62, 0.96)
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

func star_shape(c: Vector2, r: float, col: Color) -> void:
	if r < 0.5:   # 튀어나오기 직전의 별은 점처럼 작아 도형을 만들 수 없다
		return
	var pts := PackedVector2Array()
	for k in 10:
		pts.append(c + Vector2.from_angle(-PI / 2 + k * TAU / 10) * (r if k % 2 == 0 else r * 0.45))
	draw_colored_polygon(pts, col)

func star_row(c: Vector2, n: int, r: float, gap: float) -> void:
	for i in 3:
		var p := c + Vector2((i - 1) * gap, 0)
		star_shape(p, r + 1.5, Color(0, 0, 0, 0.35))
		star_shape(p, r, GOLD if i < n else Color(1, 1, 1, 0.14))

func medal(c: Vector2, kind: int, r: float) -> void:
	var col: Color = MEDAL_COLS[kind]
	if kind == 0:
		draw_arc(c, r, 0, TAU, 32, Color(1, 1, 1, 0.18), 2, true)
		return
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.7, -r * 0.6), c + Vector2(-r * 0.2, -r * 2.0), c + Vector2(r * 0.15, -r * 2.0), c + Vector2(-r * 0.25, -r * 0.6)]), Color("4a7ad0"))
	draw_colored_polygon(PackedVector2Array([c + Vector2(r * 0.7, -r * 0.6), c + Vector2(r * 0.2, -r * 2.0), c + Vector2(-r * 0.15, -r * 2.0), c + Vector2(r * 0.25, -r * 0.6)]), Color("d04a5a"))
	draw_circle(c, r + 2, col.darkened(0.45))
	draw_circle(c, r, col)
	draw_circle(c, r * 0.72, col.lightened(0.18))
	star_shape(c, r * 0.5, col.darkened(0.3))
	draw_arc(c + Vector2(-r * 0.2, -r * 0.2), r * 0.6, PI * 1.05, PI * 1.45, 8, Color(1, 1, 1, 0.5), 2, true)

func planet_icon(c: Vector2, r: float, lv: int, on: bool) -> void:
	var th: Dictionary = Themes.get_theme(lv)
	var pc: Color = th.planet if on else Color(0.3, 0.32, 0.4)
	draw_circle(c, r * 1.5, Color(pc, 0.12))
	if th.ring:
		draw_arc(c, r * 1.45, PI * 1.02, TAU - 0.02, 32, Color(pc, 0.5), 3, true)
	draw_circle(c, r, pc.darkened(0.35))
	draw_circle(c + Vector2(-r * 0.18, -r * 0.18), r * 0.82, pc)
	for k in 3:
		draw_arc(c, r * (0.35 + k * 0.2), PI * 0.15, PI * 0.85, 12, Color(pc.darkened(0.2), 0.6), 2, true)
	draw_circle(c + Vector2(-r * 0.4, -r * 0.4), r * 0.22, Color(1, 1, 1, 0.35))
	if th.ring:
		draw_arc(c, r * 1.45, 0.02, PI - 0.02, 32, Color(pc.lightened(0.2), 0.8), 3, true)

func draw_title() -> void:
	var v := size
	var portrait_mode := v.y > v.x
	var sw := v.x * (0.62 if not portrait_mode else 1.0)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(sw, 0), Vector2(sw, v.y), Vector2(0, v.y)]),
		PackedColorArray([Color(0.01, 0.02, 0.08, 0.86), Color(0.01, 0.02, 0.08, 0.0), Color(0.01, 0.02, 0.08, 0.0), Color(0.01, 0.02, 0.08, 0.86)]))
	var x := 72.0
	var y0 := 96.0 if not portrait_mode else 120.0
	var gl := 0.5 + 0.5 * sin(t * 1.5)
	text("STAR ROAD COURIER", Vector2(x + 2, y0), 18, Color(SKY, 0.9), BOLD)
	draw_line(Vector2(x + 2, y0 + 10), Vector2(x + 220, y0 + 10), Color(SKY, 0.35), 1)
	for o in [Vector2(0, 6), Vector2(0, 3)]:
		text("별길 배달부", Vector2(x, y0 + 92) + o, 88, Color(0.05, 0.02, 0.2, 0.6), BOLD)
	text("별길 배달부", Vector2(x, y0 + 92), 88, Color.WHITE, BOLD)
	text("별길 배달부", Vector2(x, y0 + 92), 88, Color(0.55, 0.9, 1.0, 0.12 + gl * 0.12), BOLD)
	box(Rect2(x, y0 + 112, 300, 40), Color("ffcf5a"), Color(0, 0, 0, 0), 10)
	text("시바 콩떡의 우주 택배", Vector2(x + 18, y0 + 140), 24, Color("2a1a08"), BOLD)
	var items := title_items()
	sel = clampi(sel, 0, items.size() - 1)
	var by := y0 + 182
	for i in items.size():
		var r := Rect2(x, by + i * 60, 400, 50)
		var on := i == sel
		var hover := r.has_point(get_local_mouse_position())
		if on:
			box(r.grow(3), Color(SKY, 0.12 + gl * 0.1), Color(0, 0, 0, 0), 16)
			box(r, Color(0.14, 0.32, 0.62, 0.96), SKY, 14)
			draw_colored_polygon(PackedVector2Array([r.position + Vector2(18, 17), r.position + Vector2(28, 25), r.position + Vector2(18, 33)]), GOLD)
		else:
			box(r, Color(0.05, 0.09, 0.22, 0.78 if not hover else 0.92), Color(1, 1, 1, 0.14 if not hover else 0.3), 14)
		text(items[i][0], Vector2(r.position.x + 40, r.get_center().y + 8), 21 if i < 3 else 18, Color.WHITE if on else Color(0.85, 0.9, 1.0), BOLD if on else FONT)
		buttons.append([r, items[i][1], true])
	text("↑↓ 선택 · ENTER 결정 · 화면을 눌러도 돼요", Vector2(x + 2, by + items.size() * 60 + 20), 15, Color(1, 1, 1, 0.5))
	# 모은 별·메달 요약
	var total_stars := 0
	var golds := 0
	for i in game.track.level_count():
		var rec: Dictionary = game.save.best.get(str(i), {})
		total_stars += int(rec.get("stars", 0))
		if int(rec.get("medal", 0)) == 3: golds += 1
	if total_stars > 0:
		var sy := by + items.size() * 60 + 56
		star_shape(Vector2(x + 12, sy - 6), 9, GOLD)
		text("%d / %d" % [total_stars, game.track.level_count() * 3], Vector2(x + 28, sy), 17, GOLD, BOLD)
		medal(Vector2(x + 132, sy - 6), 3, 9)
		text("금메달 %d" % golds, Vector2(x + 148, sy), 17, Color(1, 1, 1, 0.8), BOLD)
	# 오른쪽 콩떡
	if not portrait_mode:
		var tex_size := SHIBA.get_size()
		var h := v.y * 0.62
		var w := h * tex_size.x / tex_size.y
		var bob := sin(t * 2.0) * 10
		var cpos := Vector2(v.x - w * 0.5 - 90, v.y * 0.52 + bob)
		draw_circle(cpos, h * 0.42, Color(0.5, 0.85, 1.0, 0.06 + gl * 0.04))
		draw_arc(cpos, h * 0.46, 0, TAU, 64, Color(0.5, 0.85, 1.0, 0.15), 2, true)
		draw_texture_rect(SHIBA, Rect2(cpos - Vector2(w, h) * 0.5, Vector2(w, h)), false)
	text("v3.0", Vector2(v.x - 70, v.y - 20), 13, Color(1, 1, 1, 0.3))

func draw_select() -> void:
	var v := size
	shade(0.66)
	stext("코스 선택", Vector2(0, 84), 42, Color.WHITE, BOLD, HORIZONTAL_ALIGNMENT_CENTER, v.x)
	text("별 = 소포 수집 · 메달 = 완주 시간", Vector2(0, 114), 16, Color(1, 1, 1, 0.5), FONT, HORIZONTAL_ALIGNMENT_CENTER, v.x)
	button(Rect2(30, 30, 140, 50), "← 뒤로", back, false, true, 20)
	var n: int = game.track.level_count()
	var unlocked: int = mini(n, int(game.save.cleared) + 1)
	var cols := 3 if v.x > v.y else 2
	var cw := (v.x - 80 - (cols - 1) * 20) / float(cols)
	var ch := 230.0
	for i in n:
		var r := Rect2(40 + (i % cols) * (cw + 20), 140 + (i / cols) * (ch + 18), cw, ch)
		var on := i < unlocked
		var rec: Dictionary = game.save.best.get(str(i), {})
		var th: Dictionary = Themes.get_theme(i)
		var chosen := i == sel and on
		var hover := r.has_point(get_local_mouse_position()) and on
		box(r, Color(0.04, 0.07, 0.18, 0.92), Color(th.edge, 0.9) if chosen else Color(1, 1, 1, 0.14 if not hover else 0.3), 18)
		if chosen:
			box(r.grow(4), Color(Color(th.edge), 0.08 + 0.06 * sin(t * 4)), Color(0, 0, 0, 0), 22)
		# 테마 띠
		draw_rect(Rect2(r.position + Vector2(18, 0), Vector2(r.size.x - 36, 3)), Color(th.edge, 0.8 if on else 0.2))
		planet_icon(r.position + Vector2(r.size.x - 62, 62), 30, i, on)
		text("코스 %d" % (i + 1), r.position + Vector2(24, 40), 17, Color(th.edge) if on else Color(1, 1, 1, 0.35), BOLD)
		text(game.track.NAMES[i] if on else "잠김", r.position + Vector2(24, 78), 27, Color.WHITE if on else Color(1, 1, 1, 0.35), BOLD)
		if on:
			text("중력 %.0f · 거리 %.1f km" % [game.track.GRAVITY[i], game.track.length(i) * 4 / 1000.0], r.position + Vector2(24, 108), 15, Color(1, 1, 1, 0.6))
			star_row(r.position + Vector2(52, 150), int(rec.get("stars", 0)), 13, 30)
			medal(r.position + Vector2(r.size.x - 50, 160), int(rec.get("medal", 0)), 15)
			if rec.has("time"):
				text("최고 %s  ·  소포 %d" % [fmt(float(rec.time)), int(rec.parcels)], r.position + Vector2(24, 206), 16, Color(1, 1, 1, 0.8), BOLD)
			else:
				var mt: Array = game.medal_times(i)
				text("금메달 목표 %s" % fmt(float(mt[0])), r.position + Vector2(24, 206), 15, Color(1, 1, 1, 0.5))
			buttons.append([r, select_course.bind(i), true])
		else:
			# 자물쇠
			var lc := r.position + Vector2(r.size.x * 0.5, 160)
			draw_arc(lc + Vector2(0, -8), 10, PI, TAU, 16, Color(1, 1, 1, 0.3), 3, true)
			box(Rect2(lc + Vector2(-14, -8), Vector2(28, 22)), Color(1, 1, 1, 0.25), Color(0, 0, 0, 0), 4)
			text("이전 코스를 완주하면 열려요", Vector2(r.position.x, r.position.y + 206), 14, Color(1, 1, 1, 0.4), FONT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

func select_course(i: int) -> void:
	if sel == i:
		game.begin_course(i, false)
	else:
		sel = i

func draw_records() -> void:
	var v := size
	shade(0.7)
	stext("배달 기록", Vector2(0, 90), 42, Color.WHITE, BOLD, HORIZONTAL_ALIGNMENT_CENTER, v.x)
	button(Rect2(30, 30, 140, 50), "← 뒤로", back, false, true, 20)
	var total_stars := 0
	var w := minf(v.x - 80, 900.0)
	var x0 := (v.x - w) * 0.5
	text("코스", Vector2(x0 + 80, 150), 15, Color(1, 1, 1, 0.45), BOLD)
	text("별", Vector2(x0 + w * 0.52, 150), 15, Color(1, 1, 1, 0.45), BOLD)
	text("메달", Vector2(x0 + w * 0.68, 150), 15, Color(1, 1, 1, 0.45), BOLD)
	text("최고 기록", Vector2(x0 + w - 20, 150), 15, Color(1, 1, 1, 0.45), BOLD, HORIZONTAL_ALIGNMENT_RIGHT, -1)
	for i in game.track.level_count():
		var rec: Dictionary = game.save.best.get(str(i), {})
		total_stars += int(rec.get("stars", 0))
		var r := Rect2(x0, 166 + i * 64, w, 56)
		box(r, Color(0.05, 0.09, 0.22, 0.8), Color(1, 1, 1, 0.1), 12)
		planet_icon(r.position + Vector2(40, 28), 14, i, rec.has("time") or i <= int(game.save.cleared))
		text(game.track.NAMES[i], r.position + Vector2(80, 36), 21, Color.WHITE, BOLD)
		star_row(Vector2(x0 + w * 0.52 + 30, r.position.y + 28), int(rec.get("stars", 0)), 10, 24)
		medal(Vector2(x0 + w * 0.68 + 18, r.position.y + 32), int(rec.get("medal", 0)), 11)
		text(("%s · 소포 %d" % [fmt(float(rec.time)), int(rec.parcels)]) if rec.has("time") else "-", Vector2(r.end.x - 20, r.position.y + 36), 18, Color(1, 1, 1, 0.8), BOLD, HORIZONTAL_ALIGNMENT_RIGHT, -1)
	stext("모은 별 %d / %d" % [total_stars, game.track.level_count() * 3], Vector2(0, v.y - 50), 24, GOLD, BOLD, HORIZONTAL_ALIGNMENT_CENTER, v.x)

func oc(c: Vector2, r: float, fill: Color, line := Color("1a1428"), lw := 3.0) -> void:
	draw_circle(c, r + lw, line)
	draw_circle(c, r, fill)

func eye(c: Vector2, r: float, look := Vector2(1, 0)) -> void:
	draw_circle(c, r, Color.WHITE)
	draw_circle(c + look * r * 0.3, r * 0.62, Color("1a1428"))
	draw_circle(c + look * r * 0.3 + Vector2(-r * 0.25, -r * 0.3), r * 0.22, Color.WHITE)

func portrait(who: String, c: Vector2, r: float) -> void:
	var info: Dictionary = Story.CHARACTERS.get(who, {"color": "888888", "kind": ""})
	var col := Color(info.color)
	draw_circle(c, r + 8, Color(SKY, 0.18))
	draw_circle(c, r + 4, SKY)
	draw_circle(c, r, Color(0.06, 0.1, 0.25))
	draw_circle(c + Vector2(0, r * 0.35), r * 0.75, Color(col, 0.18))
	var s := r / 60.0
	var bob := sin(t * 3.0) * 1.5 * s
	var p := c + Vector2(0, bob)
	var blink := fmod(t, 3.3) < 0.12
	match String(info.kind):
		"shiba":
			var ts := SHIBA.get_size()
			var h := r * 1.8
			var w := h * ts.x / ts.y
			draw_texture_rect(SHIBA, Rect2(c - Vector2(w / 2, h * 0.55), Vector2(w, h)), false)
		"owl":
			oc(p + Vector2(0, 14) * s, 40 * s, col)
			draw_circle(p + Vector2(0, 26) * s, 26 * s, Color("d8c0a0"))
			for k in 3:
				draw_arc(p + Vector2(0, 20 + k * 9) * s, 10 * s, 0.4, PI - 0.4, 8, Color("a08060"), 2 * s)
			for side in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([p + Vector2(side * 22, -20) * s, p + Vector2(side * 34, -42) * s, p + Vector2(side * 36, -14) * s]), col.darkened(0.25))
				draw_circle(p + Vector2(side * 16, -2) * s, 15 * s, Color("f4ead8"))
				if blink:
					draw_line(p + Vector2(side * 16 - 8, -2) * s, p + Vector2(side * 16 + 8, -2) * s, Color("1a1428"), 3 * s)
				else:
					eye(p + Vector2(side * 16, -2) * s, 9 * s, Vector2(0.4, 0.2))
				draw_arc(p + Vector2(side * 16, -2) * s, 15 * s, 0, TAU, 20, Color("c8a040"), 2.5 * s)
			draw_line(p + Vector2(-1, -2) * s, p + Vector2(1, -2) * s, Color("c8a040"), 2.5 * s)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-6, 8) * s, p + Vector2(6, 8) * s, p + Vector2(0, 20) * s]), Color("f0a030"))
			# 우체국장 모자
			draw_rect(Rect2(p + Vector2(-26, -46) * s, Vector2(52, 16) * s), Color("2a3a7a"))
			draw_rect(Rect2(p + Vector2(-32, -32) * s, Vector2(64, 6) * s), Color("1a2450"))
			draw_circle(p + Vector2(0, -38) * s, 5 * s, GOLD)
		"rabbit":
			for side in [-1.0, 1.0]:
				var e0 := p + Vector2(side * 12, -22) * s
				var e1 := p + Vector2(side * 20, -64) * s
				draw_line(e0, e1, Color("1a1428"), 17 * s)
				draw_line(e0, e1, col, 13 * s)
				draw_line(e0 + Vector2(0, -4) * s, e1 + Vector2(-side * 1, 8) * s, Color("f0b0c8"), 5 * s)
			oc(p + Vector2(0, 10) * s, 36 * s, col)
			draw_circle(p + Vector2(0, 22) * s, 14 * s, Color.WHITE)
			for side in [-1.0, 1.0]:
				if blink: draw_line(p + Vector2(side * 13 - 4, 4) * s, p + Vector2(side * 13 + 4, 4) * s, Color("1a1428"), 2.5 * s)
				else: eye(p + Vector2(side * 13, 4) * s, 5 * s, Vector2(0, 0.3))
				draw_circle(p + Vector2(side * 22, 16) * s, 5 * s, Color(1, 0.6, 0.7, 0.5))
			draw_circle(p + Vector2(0, 15) * s, 3.5 * s, Color("e07090"))
			draw_arc(p + Vector2(-4, 20) * s, 4 * s, 0.2, PI - 0.4, 6, Color("1a1428"), 1.5 * s)
			draw_arc(p + Vector2(4, 20) * s, 4 * s, 0.4, PI - 0.2, 6, Color("1a1428"), 1.5 * s)
			# 숄과 안경
			for k in 5:
				draw_circle(p + Vector2(22, -18) * s + Vector2.from_angle(k * TAU / 5) * 5 * s, 4 * s, Color("ff9ab0"))
			draw_circle(p + Vector2(22, -18) * s, 3 * s, GOLD)
			draw_arc(p + Vector2(-13, 4) * s, 8 * s, 0, TAU, 16, Color("c8a040"), 2 * s)
			draw_arc(p + Vector2(13, 4) * s, 8 * s, 0, TAU, 16, Color("c8a040"), 2 * s)
		"mole":
			oc(p + Vector2(0, 12) * s, 38 * s, col)
			draw_circle(p + Vector2(0, 24) * s, 20 * s, col.lightened(0.15))
			oc(p + Vector2(0, 18) * s, 10 * s, Color("f0a0a0"), Color("1a1428"), 2.0)
			for side in [-1.0, 1.0]:
				draw_line(p + Vector2(side * 8, 4) * s, p + Vector2(side * 14, 4) * s, Color("1a1428"), 3 * s)
				for k in 3:
					draw_line(p + Vector2(side * 12, 18 + k * 4) * s, p + Vector2(side * 30, 14 + k * 6) * s, Color(1, 1, 1, 0.5), 1.2 * s)
			draw_arc(p + Vector2(0, 30) * s, 6 * s, 0.3, PI - 0.3, 8, Color("1a1428"), 2 * s)
			draw_rect(Rect2(p + Vector2(4, 30) * s, Vector2(5, 6) * s), Color.WHITE)
			# 광부 헬멧
			draw_arc(p + Vector2(0, -6) * s, 34 * s, PI, TAU, 24, Color("e0b030"), 18 * s)
			draw_rect(Rect2(p + Vector2(-40, -10) * s, Vector2(80, 7) * s), Color("b08020"))
			oc(p + Vector2(0, -30) * s, 8 * s, Color("fff3a0"), Color("806020"), 2.0)
			draw_circle(p + Vector2(0, -30) * s, 16 * s, Color(1, 0.95, 0.6, 0.25 + 0.1 * sin(t * 6)))
		"whale":
			oc(p + Vector2(0, 14) * s, 42 * s, col)
			draw_circle(p + Vector2(0, 34) * s, 26 * s, Color("c8e4ff"))
			for k in 4:
				draw_line(p + Vector2(-18 + k * 12, 18) * s, p + Vector2(-18 + k * 12, 48) * s, Color("90b8e0"), 2 * s)
			if blink: draw_line(p + Vector2(-22, 4) * s, p + Vector2(-12, 4) * s, Color("1a1428"), 3 * s)
			else: eye(p + Vector2(-16, 4) * s, 6 * s, Vector2(0.2, 0))
			if blink: draw_line(p + Vector2(12, 4) * s, p + Vector2(22, 4) * s, Color("1a1428"), 3 * s)
			else: eye(p + Vector2(16, 4) * s, 6 * s, Vector2(0.2, 0))
			draw_arc(p + Vector2(0, 20) * s, 14 * s, 0.3, PI - 0.3, 12, Color("1a1428"), 2.5 * s)
			# 물줄기 (노래)
			for k in 5:
				var ph := fmod(t * 1.5 + k * 0.2, 1.0)
				draw_circle(p + Vector2(sin(k * 2.0) * 14 * ph, -30 - ph * 30) * s, (5 - ph * 3) * s, Color(SKY, 1.0 - ph))
			draw_line(p + Vector2(0, -28) * s, p + Vector2(-8, -44) * s, SKY, 4 * s)
			draw_line(p + Vector2(0, -28) * s, p + Vector2(8, -44) * s, SKY, 4 * s)
		"penguin":
			oc(p + Vector2(0, 12) * s, 40 * s, col)
			draw_circle(p + Vector2(0, 22) * s, 28 * s, Color.WHITE)
			draw_circle(p + Vector2(0, 2) * s, 20 * s, Color.WHITE)
			for side in [-1.0, 1.0]:
				if blink: draw_line(p + Vector2(side * 10 - 4, -4) * s, p + Vector2(side * 10 + 4, -4) * s, Color("1a1428"), 2.5 * s)
				else: eye(p + Vector2(side * 10, -4) * s, 5 * s, Vector2(0, 0.2))
				draw_circle(p + Vector2(side * 18, 6) * s, 4 * s, Color(1, 0.55, 0.6, 0.55))
			draw_colored_polygon(PackedVector2Array([p + Vector2(-7, 4) * s, p + Vector2(7, 4) * s, p + Vector2(0, 14) * s]), Color("f0a030"))
			# 털모자와 목도리
			draw_arc(p + Vector2(0, -12) * s, 30 * s, PI * 1.05, PI * 1.95, 20, Color("e04a5a"), 14 * s)
			draw_circle(p + Vector2(0, -46) * s, 7 * s, Color.WHITE)
			draw_rect(Rect2(p + Vector2(-30, 26) * s, Vector2(60, 9) * s), Color("4aa0e8"))
			draw_rect(Rect2(p + Vector2(14, 30) * s, Vector2(9, 22) * s), Color("4aa0e8"))
		"lizard":
			# 불꽃 볏
			for k in 5:
				var fx := -20 + k * 10
				var fh := 18 + sin(t * 8 + k) * 4
				draw_colored_polygon(PackedVector2Array([p + Vector2(fx - 6, -24) * s, p + Vector2(fx, -24 - fh) * s, p + Vector2(fx + 6, -24) * s]), Color("ffb03a"))
			oc(p + Vector2(0, 10) * s, 38 * s, col)
			draw_circle(p + Vector2(0, 30) * s, 22 * s, Color("f0d0a0"))
			for side in [-1.0, 1.0]:
				oc(p + Vector2(side * 16, -2) * s, 10 * s, Color("ffe281"), Color("1a1428"), 2.0)
				if not blink:
					draw_line(p + Vector2(side * 16, -10) * s, p + Vector2(side * 16, 6) * s, Color("1a1428"), 3.5 * s)
				else:
					draw_line(p + Vector2(side * 16 - 9, -2) * s, p + Vector2(side * 16 + 9, -2) * s, Color("1a1428"), 3 * s)
				draw_line(p + Vector2(side * 6, -12) * s, p + Vector2(side * 26, -16) * s, Color("1a1428"), 3 * s)
			draw_arc(p + Vector2(0, 24) * s, 16 * s, 0.2, PI - 0.2, 14, Color("5a1a1a"), 3 * s)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-8, 30) * s, p + Vector2(-4, 36) * s, p + Vector2(0, 30) * s]), Color.WHITE)
			draw_colored_polygon(PackedVector2Array([p + Vector2(8, 30) * s, p + Vector2(4, 36) * s, p + Vector2(0, 30) * s]), Color.WHITE)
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
	shade(0.45)
	var lv := int(res.level)
	var th: Dictionary = Themes.get_theme(lv)
	var extra := int(int(res.get("near", 0)) > 0) + int(int(res.get("checkpoint", -1)) >= 0)
	var ph := 480.0 + extra * 42.0
	var r := Rect2(v.x / 2 - 340, v.y * 0.5 - ph * 0.5, 680, ph)
	box(r, Color(0.03, 0.06, 0.18, 0.95), Color(GOLD, 0.6), 24)
	var a := clampf(t * 2.0, 0, 1)
	stext("배달 완료!", Vector2(r.position.x, r.position.y + 74), 50, Color(GOLD, a), BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	text("코스 %d · %s" % [lv + 1, game.track.NAMES[lv]], Vector2(r.position.x, r.position.y + 110), 20, Color(th.edge), BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	# 별 (하나씩 튀어나옴)
	for i in 3:
		var appear := clampf(t * 3.0 - 0.6 - i * 0.45, 0, 1)
		var c := Vector2(r.get_center().x + (i - 1) * 70, r.position.y + 180 - (8 if i == 1 else 0))
		var sc := (1.0 + (1.0 - appear) * 0.8) * appear
		star_shape(c, 30 * maxf(sc, 0.001) + 2, Color(0, 0, 0, 0.35))
		star_shape(c, 30 * maxf(sc, 0.001), GOLD if i < int(res.stars) else Color(1, 1, 1, 0.12))
		if i < int(res.stars) and appear < 1.0 and appear > 0.0:
			draw_circle(c, 48 * appear, Color(1, 0.9, 0.5, 0.25 * (1.0 - appear)))
	# 표
	var mt: Array = game.medal_times(lv)
	var rows := [
		["걸린 시간", fmt(float(res.time)) + ("   신기록!" if res.new_time else "")],
		["모은 소포", "%d / %d" % [int(res.got), int(res.total)]],
		["메달 기준", "금 %s · 은 %s · 동 %s" % [fmt(float(mt[0])), fmt(float(mt[1])), fmt(float(mt[2]))]],
	]
	if int(res.get("near", 0)) > 0:
		rows.append(["아슬아슬", "%d번" % int(res.near)])
	if int(res.get("checkpoint", -1)) >= 0:
		rows.append(["체크포인트", "사용함 (+3초씩)"])
	for i in rows.size():
		var yy := r.position.y + 262 + i * 42
		var ra := clampf(t * 3.0 - 1.8 - i * 0.2, 0, 1)
		text(rows[i][0], Vector2(r.position.x + 64, yy), 20, Color(1, 1, 1, 0.6 * ra))
		text(rows[i][1], Vector2(r.position.x + 64, yy), 20, Color(1, 1, 1, ra) if i != 0 or not res.new_time else Color(GOLD, ra), BOLD, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 128)
	# 메달
	var ma := clampf(t * 3.0 - 2.6, 0, 1)
	if ma > 0.0:
		var mc := Vector2(r.end.x - 96, r.position.y + 168)
		medal(mc, int(res.get("medal", 0)), 24 * (1.0 + (1.0 - ma) * 0.6))
		text(MEDAL_NAMES[int(res.get("medal", 0))] + ("메달" if int(res.get("medal", 0)) > 0 else ""), Vector2(mc.x - 50, mc.y + 46), 15, Color(1, 1, 1, 0.75 * ma), BOLD, HORIZONTAL_ALIGNMENT_CENTER, 100)
	button(Rect2(r.position.x + 60, r.end.y - 92, 260, 62), "다시 달리기 (R)", game.restart_course, false, true, 20)
	button(Rect2(r.end.x - 320, r.end.y - 92, 260, 62), "계속 (ENTER)", game.continue_after_result, true, true, 22)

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
