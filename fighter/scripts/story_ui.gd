extends Control
# 표지·관문 지도·대화·결과·엔딩 오버레이

const BASE_FONT = preload("res://font.ttf")
const Story = preload("res://scripts/story.gd")
const ATLAS = preload("res://assets/fighters.png")
const GOLD := Color("f3d88f")
const LEAF := Color("b7e3c1")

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

func active() -> bool:
	return game != null and game.state in ["title", "ladder", "dialog", "story_result", "ending", "records"]

func _process(delta: float) -> void:
	t += delta
	dlg_shown += delta * 32.0
	visible = active()
	mouse_filter = Control.MOUSE_FILTER_STOP if visible else Control.MOUSE_FILTER_IGNORE
	queue_redraw()

func show_dialog(lines: Array, after: Callable) -> void:
	dlg_lines = lines
	dlg_i = 0
	dlg_shown = 0.0
	dlg_after = after
	game.state = "dialog"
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
	if dlg_i >= dlg_lines.size(): return
	dlg_i = dlg_lines.size()
	dlg_after.call()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		click(event.position)

func click(p: Vector2) -> void:
	for i in range(buttons.size() - 1, -1, -1):
		var b: Array = buttons[i]
		if Rect2(b[0]).has_point(p):
			if b[2]:
				game.sfx.play("select")
				var cb: Callable = b[1]
				cb.call()
			return
	if game.state == "dialog": advance_dialog()
	elif game.state == "ending": game.go_title()

func on_key(k: int) -> void:
	match game.state:
		"dialog":
			if k == KEY_ESCAPE: skip_dialog()
			elif k in [KEY_SPACE, KEY_ENTER, KEY_J, KEY_KP_ENTER]: advance_dialog()
		"ending":
			if k in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE]: game.go_title()
		"records":
			if k in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER]: game.go_title()
		"ladder":
			if k == KEY_ESCAPE: game.go_title()
			elif k in [KEY_SPACE, KEY_ENTER, KEY_J]: game.challenge(game.story_stage)
		"story_result":
			if k in [KEY_SPACE, KEY_ENTER, KEY_J]: game.after_story_match()
		"title":
			var items := title_items()
			if k in [KEY_UP, KEY_W]:
				sel = posmod(sel - 1, items.size())
				game.sfx.play("blip")
			elif k in [KEY_DOWN, KEY_S]:
				sel = posmod(sel + 1, items.size())
				game.sfx.play("blip")
			elif k in [KEY_SPACE, KEY_ENTER, KEY_J]:
				game.sfx.play("select")
				var cb: Callable = items[clampi(sel, 0, items.size() - 1)][1]
				cb.call()

func title_items() -> Array:
	var st: int = int(game.save.stage)
	var story_label := "고목의 시련 시작" if st == 0 else ("시련 이어하기 (%d관문)" % (st + 1) if st < Story.OPPONENTS.size() else "시련 다시 도전")
	return [
		[story_label, game.open_story],
		["자유 대전 (CPU · 2인)", game.open_free],
		["기록", game.open_records],
		["배경음 %s" % ("켬" if game.save.music else "끔"), game.toggle_music],
		["효과음 %s" % ("켬" if game.save.sound else "끔"), game.toggle_sound],
	]

# ───── 그리기 도구 ─────
func text(s: String, p: Vector2, size: int, col: Color, font: Font = null, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	draw_string(font if font else FONT, p, s, align, w, size, col)

func stext(s: String, p: Vector2, size: int, col: Color, font: Font = null, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	text(s, p + Vector2(2, 3), size, Color(0, 0, 0, 0.6), font, align, w)
	text(s, p, size, col, font, align, w)

func box(r: Rect2, col: Color, border := Color(0, 0, 0, 0), radius := 10) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	if border.a > 0:
		sb.border_color = border
		sb.set_border_width_all(2)
	draw_style_box(sb, r)

func button(r: Rect2, label: String, cb: Callable, selected := false, enabled := true, size := 20) -> void:
	var hover := r.has_point(get_local_mouse_position()) and enabled
	var bg := Color(0.1, 0.18, 0.15, 0.9)
	if selected or hover: bg = Color(0.25, 0.4, 0.3, 0.95)
	if not enabled: bg = Color(0.1, 0.1, 0.1, 0.7)
	box(r, bg, GOLD if selected or hover else Color(1, 1, 1, 0.12), 10)
	text(label, Vector2(r.position.x, r.get_center().y + size * 0.36), size, Color.WHITE if enabled else Color(1, 1, 1, 0.35), BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	buttons.append([r, cb, enabled])

func portrait(row: int, tint: Color, r: Rect2, flip := false) -> void:
	var cell := ATLAS.get_width() / 4.0
	var src := Rect2(cell * 0.29, cell * 2 * row + cell * 0.015, cell * 0.49, cell * 0.49)
	if flip:
		draw_set_transform(r.position + Vector2(r.size.x, 0), 0, Vector2(-1, 1))
		draw_texture_rect_region(ATLAS, Rect2(Vector2.ZERO, r.size), src, tint)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	else:
		draw_texture_rect_region(ATLAS, r, src, tint)

func full_body(row: int, tint: Color, foot: Vector2, h: float, flip := false) -> void:
	var cell := ATLAS.get_width() / 4.0
	var src := Rect2(0, cell * 2 * row, cell, cell)
	var w := h
	if flip:
		draw_set_transform(foot + Vector2(w / 2, -h), 0, Vector2(-1, 1))
	else:
		draw_set_transform(foot + Vector2(-w / 2, -h), 0, Vector2.ONE)
	draw_texture_rect_region(ATLAS, Rect2(Vector2.ZERO, Vector2(w, h)), src, tint)
	draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)

func who_visual(who: String) -> Array:
	if who == Story.HERO: return [0, Color.WHITE]
	for o in Story.OPPONENTS:
		if o.name == who: return [int(o.row), Color(o.tint)]
	return []

# ───── 그리기 ─────
func _draw() -> void:
	buttons.clear()
	if not active(): return
	match game.state:
		"title": draw_title()
		"ladder": draw_ladder()
		"dialog": draw_dialog()
		"story_result": draw_result()
		"ending": draw_ending()
		"records": draw_records()

func draw_title() -> void:
	var v := size
	draw_rect(Rect2(0, 0, v.x * 0.5, v.y), Color(0.03, 0.08, 0.06, 0.72))
	var x := 64.0
	stext("W O O D L A N D   D U E L", Vector2(x, 110), 16, GOLD, BOLD)
	stext("숲속 무투장", Vector2(x, 190), 72, Color.WHITE, BOLD)
	stext("고목의 시련", Vector2(x, 240), 30, LEAF, BOLD)
	var items := title_items()
	sel = clampi(sel, 0, items.size() - 1)
	for i in items.size():
		button(Rect2(x, 290 + i * 62, 400, 52), items[i][0], items[i][1], i == sel, true, 22 if i < 3 else 18)
	text("↑↓ 선택 · ENTER/J 결정", Vector2(x, 290 + items.size() * 62 + 22), 15, Color(1, 1, 1, 0.5))
	full_body(0, Color.WHITE, Vector2(v.x * 0.66, v.y - 60 + sin(t * 2) * 4), 380)
	full_body(1, Color.WHITE, Vector2(v.x * 0.86, v.y - 60 + cos(t * 2) * 4), 380, true)

func draw_ladder() -> void:
	var v := size
	draw_rect(Rect2(Vector2.ZERO, v), Color(0.03, 0.08, 0.06, 0.78))
	stext("고목의 시련 · 다섯 관문", Vector2(0, 80), 40, Color.WHITE, BOLD, HORIZONTAL_ALIGNMENT_CENTER, v.x)
	button(Rect2(30, 24, 130, 44), "← 뒤로", game.go_title, false, true, 18)
	var n := Story.OPPONENTS.size()
	var cw := (v.x - 100) / n
	for i in n:
		var o: Dictionary = Story.OPPONENTS[i]
		var r := Rect2(50 + i * cw, 130, cw - 16, 420)
		var cleared: bool = i < int(game.save.stage)
		var current: bool = i == game.story_stage
		var locked: bool = i > int(game.save.stage)
		box(r, Color(0.2, 0.32, 0.24, 0.95) if current else Color(0.06, 0.12, 0.1, 0.9), GOLD if current else Color(1, 1, 1, 0.12), 14)
		text("%d관문" % (i + 1), r.position + Vector2(0, 36), 18, GOLD, BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		if locked:
			text("?", r.position + Vector2(0, 220), 80, Color(1, 1, 1, 0.2), BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		else:
			portrait(int(o.row), Color(o.tint), Rect2(r.position + Vector2(r.size.x / 2 - 80, 56), Vector2(160, 160)), true)
			text(String(o.name), r.position + Vector2(0, 256), 28, Color.WHITE, BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			text(String(o.title), r.position + Vector2(0, 288), 14, Color(1, 1, 1, 0.65), FONT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			text("체력 %d · 힘 %.0f%% · 속도 %.0f%%" % [int(o.hp), float(o.power) * 100, float(o.speed) * 100], r.position + Vector2(0, 322), 13, Color(1, 1, 1, 0.55), FONT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
			if cleared:
				text("돌파!", r.position + Vector2(0, 370), 22, LEAF, BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		if not locked:
			buttons.append([r, game.challenge.bind(i), true])
	text("관문을 눌러 도전 · ENTER로 현재 관문 도전", Vector2(0, v.y - 60), 16, Color(1, 1, 1, 0.55), FONT, HORIZONTAL_ALIGNMENT_CENTER, v.x)

func draw_dialog() -> void:
	var v := size
	draw_rect(Rect2(Vector2.ZERO, v), Color(0, 0, 0, 0.35))
	if dlg_i >= dlg_lines.size(): return
	var line: Array = dlg_lines[dlg_i]
	var who: String = line[0]
	var msg: String = line[1]
	var vis := who_visual(who)
	if not vis.is_empty():
		var left := who == Story.HERO
		full_body(int(vis[0]), vis[1], Vector2(v.x * (0.22 if left else 0.78), v.y - 200), 420, not left)
	var r := Rect2(50, v.y - 220, v.x - 100, 180)
	box(r, Color(0.04, 0.1, 0.08, 0.95), GOLD, 14)
	var tx := r.position.x + 36
	var y: float = r.position.y + 50.0
	if who != "해설":
		text(who, Vector2(tx, y), 26, GOLD, BOLD)
		y += 46.0
	var shown := msg.substr(0, int(dlg_shown))
	var line_s := ""
	for word in shown.split(" "):
		var cand := word if line_s == "" else line_s + " " + word
		if FONT.get_string_size(cand, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x > r.size.x - 72:
			text(line_s, Vector2(tx, y), 24, Color.WHITE)
			y += 36.0
			line_s = word
		else:
			line_s = cand
	text(line_s, Vector2(tx, y), 24, Color.WHITE if who != "해설" else Color("cfe3d4"))
	text("%d/%d · 클릭/SPACE 다음 · ESC 건너뛰기" % [dlg_i + 1, dlg_lines.size()], Vector2(r.position.x, r.end.y + 26), 14, Color(1, 1, 1, 0.5), FONT, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x)
	if int(dlg_shown) >= msg.length():
		text("▼", Vector2(r.end.x - 40, r.end.y - 18 + sin(t * 6) * 3), 20, GOLD)

func draw_result() -> void:
	var v := size
	draw_rect(Rect2(Vector2.ZERO, v), Color(0, 0, 0, 0.55))
	var won: bool = game.fighters[0].wins >= 2
	var o: Dictionary = Story.OPPONENTS[game.story_stage]
	var r := Rect2(v.x / 2 - 300, 120, 600, 440)
	box(r, Color(0.04, 0.1, 0.08, 0.95), GOLD, 18)
	stext("승리!" if won else "패배…", Vector2(r.position.x, r.position.y + 90), 64, GOLD if won else Color("f1aa79"), BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	text("%s  %d : %d  %s" % [Story.HERO, game.fighters[0].wins, game.fighters[1].wins, o.name], Vector2(r.position.x, r.position.y + 150), 26, Color.WHITE, BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	text("최대 콤보 %d · 필살기 적중 %d" % [game.stats.max_combo, game.stats.specials], Vector2(r.position.x, r.position.y + 200), 18, Color(1, 1, 1, 0.7), FONT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if won:
		button(Rect2(r.position.x + 150, r.end.y - 110, 300, 60), "계속 (ENTER)", game.after_story_match, true, true, 22)
	else:
		button(Rect2(r.position.x + 40, r.end.y - 110, 250, 60), "다시 도전 (ENTER)", game.after_story_match, true, true, 20)
		button(Rect2(r.end.x - 290, r.end.y - 110, 250, 60), "관문 지도로", game.open_story, false, true, 20)

func draw_records() -> void:
	var v := size
	draw_rect(Rect2(Vector2.ZERO, v), Color(0.03, 0.08, 0.06, 0.85))
	stext("기록", Vector2(0, 90), 44, Color.WHITE, BOLD, HORIZONTAL_ALIGNMENT_CENTER, v.x)
	button(Rect2(30, 24, 130, 44), "← 뒤로", game.go_title, false, true, 18)
	var rows := [
		["돌파한 관문", "%d / %d" % [mini(int(game.save.stage), Story.OPPONENTS.size()), Story.OPPONENTS.size()]],
		["시련 완주", "%d회" % int(game.save.clears)],
		["대전 승리", "%d회" % int(game.save.wins)],
		["대전 패배", "%d회" % int(game.save.losses)],
		["최대 콤보", "%d HIT" % int(game.save.max_combo)],
		["필살기 적중", "%d회" % int(game.save.specials)],
	]
	for i in rows.size():
		var y: float = 180.0 + i * 56.0
		text(rows[i][0], Vector2(v.x / 2 - 260, y), 24, Color(1, 1, 1, 0.75))
		text(rows[i][1], Vector2(v.x / 2 - 260, y), 24, Color.WHITE, BOLD, HORIZONTAL_ALIGNMENT_RIGHT, 520)

func draw_ending() -> void:
	var v := size
	draw_rect(Rect2(Vector2.ZERO, v), Color(0.03, 0.08, 0.06, 0.6))
	for i in 40:
		var p := Vector2(fposmod(i * 83.0 + sin(t + i) * 40, v.x), fposmod(i * 47.0 + t * (30 + i % 5 * 8), v.y))
		draw_circle(p, 3 + i % 3, Color(0.6, 1.0, 0.6, 0.7))
	stext("숲이 다시 푸르러졌습니다", Vector2(0, 200), 56, LEAF, BOLD, HORIZONTAL_ALIGNMENT_CENTER, v.x)
	stext("새 수호자 청린", Vector2(0, 260), 30, GOLD, BOLD, HORIZONTAL_ALIGNMENT_CENTER, v.x)
	full_body(0, Color.WHITE, Vector2(v.x / 2, v.y - 80 - absf(sin(t * 3)) * 20), 360)
	text("화면을 누르면 표지로", Vector2(0, v.y - 30), 18, Color(1, 1, 1, 0.5 + 0.3 * sin(t * 4)), FONT, HORIZONTAL_ALIGNMENT_CENTER, v.x)
