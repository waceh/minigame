extends Control
# 표지·시즌 화면(순위표)·대화·결과·엔딩 오버레이

const BASE_FONT = preload("res://font.ttf")
const Season = preload("res://scripts/season.gd")
const LIME := Color("c6f365")
const INK := Color("0c1828")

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
	return game != null and game.state in ["title", "hub", "dialog", "result", "ending", "records"]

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
	if game.state == "dialog": advance_dialog()
	elif game.state == "ending": game.go_title()

func on_key(k: int) -> void:
	match game.state:
		"dialog":
			if k == KEY_ESCAPE: skip_dialog()
			elif k in [KEY_SPACE, KEY_ENTER, KEY_D, KEY_KP_ENTER]: advance_dialog()
		"ending", "records":
			if k in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE]: game.go_title()
		"hub":
			if k == KEY_ESCAPE: game.go_title()
			elif k in [KEY_SPACE, KEY_ENTER]: game.play_next_match()
		"result":
			if k in [KEY_SPACE, KEY_ENTER]: game.after_result()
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

func title_items() -> Array:
	var items: Array = []
	if game.season_active():
		items.append(["시즌 이어하기 (%d라운드)" % (int(game.save.season.round) + 1), game.open_hub])
	items.append(["새 시즌 시작", game.new_season])
	items.append(["친선 경기", game.open_friendly])
	items.append(["기록", game.open_records])
	items.append(["배경음 %s" % ("켬" if game.save.music else "끔"), game.toggle_music])
	items.append(["효과음 %s" % ("켬" if game.save.sound else "끔"), game.toggle_sound])
	return items

# ───── 그리기 도구 ─────
func text(s: String, p: Vector2, size: int, col: Color, font: Font = null, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	draw_string(font if font else FONT, p, s, align, w, size, col)

func stext(s: String, p: Vector2, size: int, col: Color, font: Font = null, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	text(s, p + Vector2(2, 3), size, Color(0, 0, 0, 0.6), font, align, w)
	text(s, p, size, col, font, align, w)

func box(r: Rect2, col: Color, border := Color(0, 0, 0, 0), radius := 8) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	if border.a > 0:
		sb.border_color = border
		sb.set_border_width_all(2)
	draw_style_box(sb, r)

func button(r: Rect2, label: String, cb: Callable, selected := false, enabled := true, size := 20) -> void:
	var hover := r.has_point(get_local_mouse_position()) and enabled
	var bg := Color(0.06, 0.12, 0.2, 0.92)
	if selected or hover: bg = Color(0.16, 0.28, 0.4, 0.96)
	box(r, bg, LIME if selected or hover else Color(1, 1, 1, 0.12), 8)
	text(label, Vector2(r.position.x, r.get_center().y + size * 0.36), size, Color.WHITE if enabled else Color(1, 1, 1, 0.35), BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	buttons.append([r, cb, enabled])

func crest(c: Vector2, r: float, shirt: Color, shorts: Color) -> void:
	var pts := PackedVector2Array([c + Vector2(-r, -r), c + Vector2(r, -r), c + Vector2(r, r * 0.3), c + Vector2(0, r * 1.2), c + Vector2(-r, r * 0.3)])
	draw_colored_polygon(pts, shirt)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-r, r * 0.05), c + Vector2(r, r * 0.05), c + Vector2(r, r * 0.3), c + Vector2(0, r * 1.2), c + Vector2(-r, r * 0.3)]), shorts)
	pts.append(pts[0])
	draw_polyline(pts, Color(1, 1, 1, 0.8), 2)

func coach(c: Vector2, s: float) -> void:
	draw_circle(c + Vector2(0, 60) * s, 50 * s, Color("2a3a5a"))
	draw_circle(c, 34 * s, Color("e0b090"))
	draw_arc(c + Vector2(0, -6) * s, 34 * s, PI * 1.1, TAU - 0.1, 16, Color("3a3a3a"), 12 * s)
	draw_circle(c + Vector2(-12, 0) * s, 4 * s, Color.BLACK)
	draw_circle(c + Vector2(12, 0) * s, 4 * s, Color.BLACK)
	draw_line(c + Vector2(-10, 16) * s, c + Vector2(10, 16) * s, Color("7a3a3a"), 3 * s)

func player_face(c: Vector2, s: float, shirt: Color) -> void:
	draw_circle(c + Vector2(0, 60) * s, 50 * s, shirt)
	draw_circle(c, 32 * s, Color("dca17d"))
	draw_arc(c + Vector2(0, -8) * s, 30 * s, PI * 1.05, TAU - 0.05, 16, Color("2a1a10"), 14 * s)
	draw_circle(c + Vector2(-11, 2) * s, 4 * s, Color.BLACK)
	draw_circle(c + Vector2(11, 2) * s, 4 * s, Color.BLACK)
	draw_arc(c + Vector2(0, 12) * s, 9 * s, 0.3, PI - 0.3, 8, Color("7a3a3a"), 3 * s)

# ───── 그리기 ─────
func _draw() -> void:
	buttons.clear()
	if not active(): return
	match game.state:
		"title": draw_title()
		"hub": draw_hub()
		"dialog": draw_dialog()
		"result": draw_result()
		"ending": draw_ending()
		"records": draw_records()

func draw_title() -> void:
	var v := size
	draw_rect(Rect2(0, 0, v.x * 0.48, v.y), Color(0.02, 0.05, 0.1, 0.78))
	var x := 60.0
	stext("M A T C H D A Y", Vector2(x, 100), 16, LIME, BOLD)
	stext("숲마을 FC", Vector2(x, 180), 72, Color.WHITE, BOLD)
	stext("첫 시즌의 기적", Vector2(x, 228), 28, LIME, BOLD)
	var items := title_items()
	sel = clampi(sel, 0, items.size() - 1)
	for i in items.size():
		button(Rect2(x, 270 + i * 58, 400, 48), items[i][0], items[i][1], i == sel, true, 21 if i < 3 else 17)
	text("↑↓ 선택 · ENTER 결정", Vector2(x, 270 + items.size() * 58 + 20), 14, Color(1, 1, 1, 0.5))
	crest(Vector2(v.x * 0.75, v.y * 0.42), 90, Color(Season.HOME.shirt), Color(Season.HOME.shorts))
	draw_circle(Vector2(v.x * 0.75, v.y * 0.4), 26, Color.WHITE)
	draw_circle(Vector2(v.x * 0.75, v.y * 0.4), 10, Color("202b32"))

func table_rows() -> Array:
	var rows: Array = game.save.season.table.duplicate(true)
	rows.sort_custom(func(a, b): return a.pts > b.pts or (a.pts == b.pts and (a.gf - a.ga) > (b.gf - b.ga)))
	return rows

func draw_table(r: Rect2) -> void:
	box(r, Color(0.02, 0.05, 0.1, 0.9), Color(1, 1, 1, 0.12), 10)
	var cols := [["순위", 20], ["클럽", 80], ["경기", 290], ["승", 340], ["무", 380], ["패", 420], ["득실", 465], ["승점", 530]]
	for c in cols:
		text(c[0], r.position + Vector2(c[1], 32), 14, Color(1, 1, 1, 0.55), BOLD)
	var rows := table_rows()
	for i in rows.size():
		var row: Dictionary = rows[i]
		var y := r.position.y + 70.0 + i * 40.0
		var home: bool = row.name == Season.HOME.name
		if home:
			box(Rect2(r.position.x + 8, y - 26, r.size.x - 16, 36), Color(0.78, 0.95, 0.4, 0.15), Color(0, 0, 0, 0), 6)
		var col := LIME if home else Color.WHITE
		text(str(i + 1), Vector2(r.position.x + 28, y), 18, col, BOLD)
		crest(Vector2(r.position.x + 62, y - 8), 10, Color(row.shirt), Color(row.shorts))
		text(String(row.name), Vector2(r.position.x + 80, y), 18, col, BOLD)
		var vals := [row.p, row.w, row.d, row.l, row.gf - row.ga, row.pts]
		for k in vals.size():
			text(str(int(vals[k])), Vector2(r.position.x + float(cols[k + 2][1]), y), 18, col, BOLD if k == 5 else FONT)

func draw_hub() -> void:
	var v := size
	draw_rect(Rect2(Vector2.ZERO, v), Color(0.02, 0.05, 0.1, 0.72))
	stext("숲마을 FC · 첫 시즌", Vector2(0, 70), 38, Color.WHITE, BOLD, HORIZONTAL_ALIGNMENT_CENTER, v.x)
	button(Rect2(30, 24, 130, 44), "← 표지로", game.go_title, false, true, 18)
	draw_table(Rect2(40, 110, 600, 320))
	var rd: int = int(game.save.season.round)
	var r := Rect2(680, 110, v.x - 720, 320)
	box(r, Color(0.02, 0.05, 0.1, 0.9), LIME, 10)
	if rd < Season.CLUBS.size():
		var club: Dictionary = Season.CLUBS[rd]
		text("다음 경기 · %d라운드" % (rd + 1), r.position + Vector2(24, 40), 18, LIME, BOLD)
		crest(r.position + Vector2(r.size.x * 0.28, 130), 42, Color(Season.HOME.shirt), Color(Season.HOME.shorts))
		text("VS", Vector2(r.position.x, r.position.y + 142), 30, Color.WHITE, BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		crest(r.position + Vector2(r.size.x * 0.72, 130), 42, Color(club.shirt), Color(club.shorts))
		text(String(club.name), Vector2(r.position.x, r.position.y + 220), 22, Color.WHITE, BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		text("전력 " + "★".repeat(int(club.ai) + 1) + "☆".repeat(2 - int(club.ai)), Vector2(r.position.x, r.position.y + 252), 16, Color(1, 1, 1, 0.65), FONT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
		button(Rect2(r.position.x + 30, r.end.y - 62, r.size.x - 60, 48), "경기 시작 (ENTER)", game.play_next_match, true, true, 20)
	# 지난 결과
	var res: Array = game.save.season.results
	text("지난 경기", Vector2(40, 470), 18, LIME, BOLD)
	for i in res.size():
		var it: Dictionary = res[i]
		text("%d R  숲마을 %d : %d %s" % [i + 1, int(it.gf), int(it.ga), String(Season.CLUBS[i].code)], Vector2(40 + (i % 3) * 300, 505 + (i / 3) * 30), 16, Color.WHITE)

func draw_dialog() -> void:
	var v := size
	draw_rect(Rect2(Vector2.ZERO, v), Color(0, 0, 0, 0.4))
	if dlg_i >= dlg_lines.size(): return
	var line: Array = dlg_lines[dlg_i]
	var who: String = line[0]
	var msg: String = line[1]
	if who == "박 감독":
		coach(Vector2(v.x * 0.2, v.y - 360), 2.2)
	elif who == "주장 하늘":
		player_face(Vector2(v.x * 0.2, v.y - 360), 2.2, Color(Season.HOME.shirt))
	elif who == "황금성 주장":
		player_face(Vector2(v.x * 0.8, v.y - 360), 2.2, Color(Season.CLUBS[4].shirt))
	var r := Rect2(50, v.y - 220, v.x - 100, 180)
	box(r, Color(0.02, 0.05, 0.1, 0.95), LIME, 12)
	var tx := r.position.x + 36
	var y: float = r.position.y + 50.0
	if who != "해설":
		text(who, Vector2(tx, y), 26, LIME, BOLD)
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
	text(line_s, Vector2(tx, y), 24, Color.WHITE if who != "해설" else Color("c8d8e8"))
	text("%d/%d · 클릭/SPACE 다음 · ESC 건너뛰기" % [dlg_i + 1, dlg_lines.size()], Vector2(r.position.x, r.end.y + 26), 14, Color(1, 1, 1, 0.5), FONT, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x)
	if int(dlg_shown) >= msg.length():
		text("▼", Vector2(r.end.x - 40, r.end.y - 18 + sin(t * 6) * 3), 20, LIME)

func draw_result() -> void:
	var v := size
	draw_rect(Rect2(Vector2.ZERO, v), Color(0.02, 0.05, 0.1, 0.75))
	var s: Array = game.score
	var outcome := "승리!" if s[0] > s[1] else ("무승부" if s[0] == s[1] else "패배")
	stext("경기 종료 · " + outcome, Vector2(0, 90), 46, LIME if s[0] > s[1] else Color.WHITE, BOLD, HORIZONTAL_ALIGNMENT_CENTER, v.x)
	text("%s  %d : %d  %s" % [game.home_code(), int(s[0]), int(s[1]), game.away_code()], Vector2(0, 140), 28, Color.WHITE, BOLD, HORIZONTAL_ALIGNMENT_CENTER, v.x)
	if game.season_match:
		draw_table(Rect2(v.x / 2 - 300, 170, 600, 320))
	button(Rect2(v.x / 2 - 150, v.y - 110, 300, 56), "계속 (ENTER)", game.after_result, true, true, 20)

func draw_records() -> void:
	var v := size
	draw_rect(Rect2(Vector2.ZERO, v), Color(0.02, 0.05, 0.1, 0.88))
	stext("기록", Vector2(0, 90), 44, Color.WHITE, BOLD, HORIZONTAL_ALIGNMENT_CENTER, v.x)
	button(Rect2(30, 24, 130, 44), "← 뒤로", game.go_title, false, true, 18)
	var rec: Dictionary = game.save.records
	var rows := [
		["치른 경기", "%d" % int(rec.played)],
		["승 / 무 / 패", "%d / %d / %d" % [int(rec.w), int(rec.d), int(rec.l)]],
		["넣은 골", "%d" % int(rec.goals)],
		["한 경기 최다 골", "%d" % int(rec.best_goals)],
		["시즌 우승", "%d회" % int(rec.titles)],
		["최고 시즌 승점", "%d" % int(rec.best_points)],
	]
	for i in rows.size():
		var y: float = 180.0 + i * 56.0
		text(rows[i][0], Vector2(v.x / 2 - 260, y), 24, Color(1, 1, 1, 0.75))
		text(rows[i][1], Vector2(v.x / 2 - 260, y), 24, Color.WHITE, BOLD, HORIZONTAL_ALIGNMENT_RIGHT, 520)

func draw_ending() -> void:
	var v := size
	draw_rect(Rect2(Vector2.ZERO, v), Color(0.02, 0.05, 0.1, 0.6))
	var champ: bool = game.last_champion
	for i in 50:
		var p := Vector2(fposmod(i * 83.0 + sin(t + i) * 30, v.x), fposmod(i * 47.0 + t * (60 + i % 5 * 10), v.y))
		var cols := [LIME, Color("147ed0"), Color.WHITE, Color("f0d040")]
		draw_rect(Rect2(p, Vector2(8, 5)), cols[i % 4] if champ else Color(1, 1, 1, 0.2))
	stext("리그 우승!" if champ else "시즌 종료", Vector2(0, 200), 64, LIME if champ else Color.WHITE, BOLD, HORIZONTAL_ALIGNMENT_CENTER, v.x)
	var rank: int = game.final_rank
	text("최종 순위 %d위 · 승점 %d" % [rank, game.final_points], Vector2(0, 260), 26, Color.WHITE, BOLD, HORIZONTAL_ALIGNMENT_CENTER, v.x)
	if champ:
		var c := Vector2(v.x / 2, 420 + sin(t * 2) * 6)
		draw_rect(Rect2(c + Vector2(-50, -80), Vector2(100, 90)), Color("f0c040"))
		draw_arc(c + Vector2(-50, -50), 24, PI / 2, PI * 1.5, 12, Color("f0c040"), 8)
		draw_arc(c + Vector2(50, -50), 24, -PI / 2, PI / 2, 12, Color("f0c040"), 8)
		draw_rect(Rect2(c + Vector2(-15, 10), Vector2(30, 40)), Color("d0a020"))
		draw_rect(Rect2(c + Vector2(-50, 50), Vector2(100, 20)), Color("8a6020"))
	text("화면을 누르면 표지로", Vector2(0, v.y - 30), 18, Color(1, 1, 1, 0.5 + 0.3 * sin(t * 4)), FONT, HORIZONTAL_ALIGNMENT_CENTER, v.x)
