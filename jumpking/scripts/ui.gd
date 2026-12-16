extends Control
# 표지·메뉴·대화·HUD·엔딩을 그리는 오버레이

const GameFont = preload("res://fonts/NotoSansKR.ttf")

var game
var FONT: FontVariation
var BOLD: FontVariation
var t := 0.0
var title_index := 0
var title_page := "main"  # main, records, help
var ending_t := 0.0
var buttons: Array = []  # [Rect2, callable-name, arg]

func _init() -> void:
	FONT = make_font(500)
	BOLD = make_font(800)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func make_font(weight: int) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = GameFont
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	return f

func _process(delta: float) -> void:
	t += delta
	ending_t += delta
	queue_redraw()

# ───────────── 메뉴 항목 ─────────────
func title_items() -> Array:
	var items: Array = []
	if game.has_saved_run("journey"):
		items.append(["이어하기 · 여정", "resume", "journey"])
	items.append(["새 여정 시작", "new", "journey"])
	if int(game.data.clears) > 0 or game.has_saved_run("classic"):
		if game.has_saved_run("classic"):
			items.append(["이어하기 · 클래식", "resume", "classic"])
		items.append(["클래식 모드 (캠프 없음)", "new", "classic"])
	else:
		items.append(["클래식 모드 · 1회 완주 시 열림", "locked", ""])
	items.append(["기록", "records", ""])
	items.append(["조작 방법", "help", ""])
	items.append(["배경음  %s" % ("켜짐" if game.data.music else "꺼짐"), "music", ""])
	items.append(["효과음  %s" % ("켜짐" if game.data.sound else "꺼짐"), "sound", ""])
	return items

func activate(kind: String, arg: String) -> void:
	game.sfx.play("select")
	match kind:
		"resume": game.start_run(arg, true)
		"new": game.start_run(arg, false)
		"records": title_page = "records"
		"help": title_page = "help"
		"music": game.toggle_music()
		"sound": game.toggle_sound()
		"back": title_page = "main"
		"locked": game.sfx.play("bump")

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
		"dialog":
			if key == KEY_ESCAPE:
				game.dialog_i = game.dialog_lines.size()
				game.finish_dialog()
			elif key in [KEY_ENTER, KEY_SPACE, KEY_Z, KEY_KP_ENTER]:
				game.advance_dialog()
		"ending":
			if ending_t > 1.5 and key in [KEY_ENTER, KEY_SPACE, KEY_ESCAPE, KEY_KP_ENTER]:
				game.go_title()

func _input(event: InputEvent) -> void:
	if game == null or game.state == "play" or get_tree().paused:
		return
	var pos := Vector2(-1, -1)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pos = event.position
	if pos.x < 0:
		return
	pos = get_global_transform_with_canvas().affine_inverse() * pos
	get_viewport().set_input_as_handled()
	match game.state:
		"title":
			for b in buttons:
				if Rect2(b[0]).has_point(pos):
					if title_page == "main":
						title_index = int(b[3])
					activate(b[1], b[2])
					return
		"dialog":
			game.advance_dialog()
		"ending":
			if ending_t > 1.5:
				game.go_title()

# ───────────── 그리기 ─────────────
func text(s: String, p: Vector2, size: int, col: Color, font: Font = null, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	var f: Font = font if font else FONT
	draw_string(f, p, s, align, w, size, col)

func shadow_text(s: String, p: Vector2, size: int, col: Color, font: Font = null, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	text(s, p + Vector2(2, 2), size, Color(0, 0, 0, 0.5), font, align, w)
	text(s, p, size, col, font, align, w)

func rbox(r: Rect2, bg: Color, border := Color(0, 0, 0, 0), radius := 10, bw := 0, shadow := 0.0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	if bw > 0:
		sb.border_color = border
		sb.set_border_width_all(bw)
	if shadow > 0.0:
		sb.shadow_color = Color(0, 0, 0, shadow)
		sb.shadow_size = 10
		sb.shadow_offset = Vector2(0, 4)
	draw_style_box(sb, r)

func panel(r: Rect2, col := Color(0.06, 0.1, 0.18, 0.85), border := Color("f7d78c")) -> void:
	rbox(r, col, Color(border, 0.45), 14, 2, 0.35)
	# 안쪽 하이라이트 줄
	draw_line(r.position + Vector2(16, 3), Vector2(r.end.x - 16, r.position.y + 3), Color(1, 1, 1, 0.08), 1.5)
	# 모서리 장식
	for c in [r.position + Vector2(10, 10), Vector2(r.end.x - 10, r.position.y + 10), Vector2(r.position.x + 10, r.end.y - 10), r.end - Vector2(10, 10)]:
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -3), c + Vector2(3, 0), c + Vector2(0, 3), c + Vector2(-3, 0)]), Color(border, 0.6))

func _draw() -> void:
	if game == null:
		return
	var size := get_viewport_rect().size / scale.x  # 세로 화면에서는 UI를 키워서 그린다
	buttons.clear()
	match game.state:
		"title": draw_title(size)
		"dialog":
			draw_hud(size)
			draw_dialog(size)
		"play": draw_hud(size)
		"ending": draw_ending(size)

func fmt_time(sec: float) -> String:
	var s := int(sec)
	return "%d:%02d:%02d" % [s / 3600, (s / 60) % 60, s % 60] if s >= 3600 else "%d:%02d" % [s / 60, s % 60]

func stat_icon(kind: String, c: Vector2, col: Color) -> void:
	match kind:
		"star":
			var pts := PackedVector2Array()
			for k in 10:
				pts.append(c + Vector2.from_angle(-PI / 2 + k * TAU / 10) * (6.0 if k % 2 == 0 else 2.6))
			draw_colored_polygon(pts, col)
		"clock":
			draw_arc(c, 5, 0, TAU, 16, col, 1.5)
			draw_line(c, c + Vector2(0, -3.5), col, 1.5)
			draw_line(c, c + Vector2(2.5, 0), col, 1.5)
		"up":
			draw_line(c + Vector2(0, 5), c + Vector2(0, -4), col, 2)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-4, -1), c + Vector2(0, -6), c + Vector2(4, -1)]), col)
		"down":
			draw_line(c + Vector2(0, -5), c + Vector2(0, 4), col, 2)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-4, 1), c + Vector2(0, 6), c + Vector2(4, 1)]), col)

func draw_hud(size: Vector2) -> void:
	var run: Dictionary = game.run
	var z: int = game.zone_of(game.player.position.y)
	rbox(Rect2(12, 12, 268, 104), Color(0.04, 0.06, 0.12, 0.45), Color(1, 1, 1, 0.10), 12, 1)
	shadow_text("%d" % game.best_height, Vector2(26, 50), 30, Color("fff3d6"), BOLD)
	var mw := BOLD.get_string_size("%d" % game.best_height, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	text("m", Vector2(30 + mw, 50), 16, Color("f7d78c"), BOLD)
	var top := 54.0
	var zc := Color(game.Story.ZONES[z].edge)
	draw_circle(Vector2(30, top + 13), 4, zc)
	shadow_text(game.Story.ZONES[z].name, Vector2(40, top + 18), 14, Color("dfeaf2"), BOLD)
	# 통계 줄 (작은 아이콘)
	var sx := 26.0
	var sy := top + 42
	var stats := [["star", "%d/%d" % [run.stars.size(), game.STARS.size()], Color("ffe27a")], ["clock", fmt_time(float(run.time)), Color("a8d8ff")], ["up", str(int(run.jumps)), Color("b8f0b0")], ["down", str(int(run.falls)), Color("ffa090")]]
	for st in stats:
		stat_icon(st[0], Vector2(sx + 5, sy - 5), st[2])
		text(st[1], Vector2(sx + 15, sy), 13, Color("eef2f8"), FONT)
		sx += 20 + FONT.get_string_size(st[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 14
	# 오른쪽 진행 막대 (구역별 색)
	var bar_top := 74.0 if game.embedded_shell else 24.0
	var bar := Rect2(size.x - 24, bar_top, 6, size.y - bar_top - 24)
	rbox(bar.grow(3), Color(0, 0, 0, 0.35), Color(0, 0, 0, 0), 6)
	var total: float = 500.0 - game.PLATFORMS[-1].position.y
	for k in game.COURSE_TIERS:
		var r0: float = clampf(k * game.TIER_HEIGHT / total, 0, 1)
		var r1: float = clampf((k + 1) * game.TIER_HEIGHT / total, 0, 1)
		if k == game.COURSE_TIERS - 1:
			r1 = 1.0
		var seg := Rect2(bar.position.x, bar.end.y - bar.size.y * r1, bar.size.x, bar.size.y * (r1 - r0) - 2)
		draw_rect(seg, Color(game.Story.ZONES[k].edge, 0.28))
	var best_ratio: float = clampf(game.best_height * 10.0 / total, 0, 1)
	var now_ratio: float = clampf((500.0 - game.player.position.y) / total, 0, 1)
	draw_rect(Rect2(bar.position.x, bar.end.y - bar.size.y * best_ratio, bar.size.x, bar.size.y * best_ratio), Color(1, 0.84, 0.43, 0.55))
	var by := bar.end.y - bar.size.y * best_ratio
	draw_line(Vector2(bar.position.x - 5, by), Vector2(bar.end.x + 5, by), Color("ffd56d"), 2)
	var np := Vector2(bar.get_center().x, bar.end.y - bar.size.y * now_ratio)
	draw_circle(np, 9, Color(1, 0.6, 0.3, 0.25))
	draw_circle(np, 6, Color("ff9a4a"))
	draw_circle(np, 2.5, Color("fff3d6"))
	# 꼭대기 목도리 표시
	var tp := Vector2(bar.get_center().x, bar.position.y - 2)
	draw_circle(tp, 7, Color("e0483a"))
	draw_line(tp + Vector2(-3, 0), tp + Vector2(3, 0), Color("fff3e0"), 2)
	if game.mode == "journey" and int(run.camp) > 0 and game.state == "play":
		text("C 캠프로 돌아가기" if not game.embedded_shell else "", Vector2(20, size.y - 16), 12, Color(1, 1, 1, 0.5))
	if game.mode == "classic":
		shadow_text("클래식", Vector2(size.x - 90, size.y - 16), 13, Color("ffb070"))
	# 배너와 낙하 대사
	if game.banner_t > 0:
		var a := clampf(game.banner_t, 0, 1) * clampf((3.0 - game.banner_t) * 3, 0, 1)
		var slide := (1.0 - clampf((3.0 - game.banner_t) * 3, 0, 1)) * -12.0
		var banner_y := 74.0 if size.x > 760 else 128.0
		var r := Rect2(size.x / 2 - 230, banner_y + slide, 460, 58)
		var mid := r.get_center()
		draw_polygon(PackedVector2Array([Vector2(r.position.x, r.position.y), Vector2(mid.x, r.position.y), Vector2(mid.x, r.end.y), Vector2(r.position.x, r.end.y)]),
			PackedColorArray([Color(0.04, 0.06, 0.12, 0), Color(0.04, 0.06, 0.12, 0.72 * a), Color(0.04, 0.06, 0.12, 0.72 * a), Color(0.04, 0.06, 0.12, 0)]))
		draw_polygon(PackedVector2Array([Vector2(mid.x, r.position.y), Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y), Vector2(mid.x, r.end.y)]),
			PackedColorArray([Color(0.04, 0.06, 0.12, 0.72 * a), Color(0.04, 0.06, 0.12, 0), Color(0.04, 0.06, 0.12, 0), Color(0.04, 0.06, 0.12, 0.72 * a)]))
		var lw := 170.0
		draw_line(Vector2(mid.x - lw, r.position.y + 6), Vector2(mid.x + lw, r.position.y + 6), Color(1, 0.84, 0.5, 0.5 * a), 1)
		draw_line(Vector2(mid.x - lw, r.end.y - 6), Vector2(mid.x + lw, r.end.y - 6), Color(1, 0.84, 0.5, 0.5 * a), 1)
		for sx2 in [-1.0, 1.0]:
			var d := Vector2(mid.x + sx2 * (lw + 8), r.position.y + 6)
			draw_colored_polygon(PackedVector2Array([d + Vector2(0, -3), d + Vector2(3, 0), d + Vector2(0, 3), d + Vector2(-3, 0)]), Color(1, 0.84, 0.5, 0.7 * a))
		text(game.banner, Vector2(r.position.x, r.position.y + 38), 25, Color(1, 0.93, 0.72, a), BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if game.fall_t > 0:
		var a2 := clampf(game.fall_t, 0, 1)
		text(game.fall_text, Vector2(0, size.y * 0.32 + 2), 22, Color(0, 0, 0, 0.5 * a2), BOLD, HORIZONTAL_ALIGNMENT_CENTER, size.x)
		text(game.fall_text, Vector2(0, size.y * 0.32), 22, Color(1, 0.6, 0.5, a2), BOLD, HORIZONTAL_ALIGNMENT_CENTER, size.x)

func portrait(who: String, c: Vector2) -> void:
	draw_circle(c, 40, Color(0.1, 0.14, 0.24))
	draw_arc(c, 40, 0, TAU, 40, Color("f7d78c"), 2)
	match who:
		"콩이":
			for side in [-1.0, 1.0]:
				draw_colored_polygon(PackedVector2Array([c + Vector2(side * 8, -14), c + Vector2(side * 20, -36), c + Vector2(side * 26, -10)]), Color("d99052"))
			draw_circle(c + Vector2(0, 2), 22, Color("d99052"))
			draw_circle(c + Vector2(0, 12), 13, Color("fff0d6"))
			draw_circle(c + Vector2(-8, -2), 3, Color("211c1b"))
			draw_circle(c + Vector2(8, -2), 3, Color("211c1b"))
			draw_circle(c + Vector2(0, 8), 3, Color("211c1b"))
		"할머니":
			draw_circle(c + Vector2(0, 4), 22, Color("e0b896"))
			draw_circle(c + Vector2(0, -18), 14, Color("e8e8e8"))
			draw_arc(c + Vector2(-8, 0), 4, PI, TAU, 8, Color("444"), 2)
			draw_arc(c + Vector2(8, 0), 4, PI, TAU, 8, Color("444"), 2)
			draw_arc(c + Vector2(0, 10), 6, 0.3, PI - 0.3, 8, Color("a05050"), 2)
		"까망":
			draw_circle(c + Vector2(0, 4), 24, Color("222233"))
			draw_colored_polygon(PackedVector2Array([c + Vector2(10, 0), c + Vector2(34, 6), c + Vector2(10, 12)]), Color("ffb347"))
			draw_circle(c + Vector2(6, -6), 4, Color.WHITE)
			draw_circle(c + Vector2(7, -6), 2, Color.BLACK)
		"몽실":
			for k in 8:
				draw_circle(c + Vector2.from_angle(k * TAU / 8) * 16, 12, Color.WHITE)
			draw_circle(c + Vector2(0, 4), 14, Color("444"))
			draw_circle(c + Vector2(-5, 0), 2.5, Color.WHITE)
			draw_circle(c + Vector2(5, 0), 2.5, Color.WHITE)
		"설이":
			draw_circle(c + Vector2(0, 6), 22, Color("f4f8ff"))
			draw_line(c + Vector2(-8, -12), c + Vector2(-12, -36), Color("f4f8ff"), 7)
			draw_line(c + Vector2(8, -12), c + Vector2(12, -36), Color("f4f8ff"), 7)
			draw_circle(c + Vector2(-7, 2), 3, Color("e05a7a"))
			draw_circle(c + Vector2(7, 2), 3, Color("e05a7a"))
		"루미":
			draw_circle(c + Vector2(0, 6), 20, Color("ffe9d0"))
			draw_circle(c + Vector2(0, -10), 18, Color("6a4a9a"))
			draw_circle(c + Vector2(0, -8), 6, Color("ffe27a"))
			draw_circle(c + Vector2(-7, 8), 2.5, Color("333"))
			draw_circle(c + Vector2(7, 8), 2.5, Color("333"))
		_:
			draw_circle(c, 18, Color(1, 0.9, 0.6, 0.3))
			draw_circle(c, 9, Color("ffe27a"))

func draw_dialog(size: Vector2) -> void:
	if game.dialog_i >= game.dialog_lines.size():
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.25))
	var line: Array = game.dialog_lines[game.dialog_i]
	var who: String = line[0]
	var msg: String = line[1]
	var r := Rect2(40, size.y - 170, size.x - 80, 140)
	panel(r)
	var tx := r.position.x + 24.0
	if who != "해설":
		portrait(who, r.position + Vector2(66, 70))
		tx = r.position.x + 130.0
		text(who, Vector2(tx, r.position.y + 34), 20, Color("ffd56d"), BOLD)
	var shown := msg.substr(0, int(game.dialog_shown))
	var col := Color("e8eef8") if who != "해설" else Color("c8d8f0")
	text(shown, Vector2(tx, r.position.y + (72 if who != "해설" else 60)), 19, col, FONT, HORIZONTAL_ALIGNMENT_LEFT, r.end.x - tx - 24)
	if int(game.dialog_shown) >= msg.length():
		var bob := sin(t * 6) * 3
		text("▼", Vector2(r.end.x - 34, r.end.y - 14 + bob), 16, Color("ffd56d"))
	text("%d/%d  ·  ESC 건너뛰기" % [game.dialog_i + 1, game.dialog_lines.size()], Vector2(r.position.x, r.position.y - 8), 12, Color(1, 1, 1, 0.6), FONT, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x)

func draw_sky(size: Vector2) -> void:
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), size, Vector2(0, size.y)]),
		PackedColorArray([Color("1a1640"), Color("1a1640"), Color("f0a070"), Color("f0a070")]))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 90:
		var p := Vector2(rng.randf() * size.x, rng.randf() * size.y * 0.6)
		draw_circle(p, rng.randf_range(0.6, 1.8), Color(1, 1, 0.9, 0.3 + 0.5 * absf(sin(t * rng.randf_range(0.5, 2) + i))))

func draw_title(size: Vector2) -> void:
	# 배경은 실제 게임 세계(카메라가 천천히 탑을 오르내림). 왼쪽만 어둡게 깔아 글씨를 읽기 쉽게.
	var scrim_w := minf(size.x, 560.0)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(scrim_w, 0), Vector2(scrim_w, size.y), Vector2(0, size.y)]),
		PackedColorArray([Color(0.03, 0.04, 0.1, 0.78), Color(0.03, 0.04, 0.1, 0.0), Color(0.03, 0.04, 0.1, 0.0), Color(0.03, 0.04, 0.1, 0.78)]))
	draw_polygon(PackedVector2Array([Vector2(0, size.y - 120), Vector2(size.x, size.y - 120), size, Vector2(0, size.y)]),
		PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.35), Color(0, 0, 0, 0.35)]))
	# 제목 로고
	var title_x := 56.0
	var y0 := 64.0
	var glow := 0.5 + 0.5 * sin(t * 1.6)
	text("SKY STEPS", Vector2(title_x + 20, y0), 14, Color(1, 0.86, 0.55, 0.85), BOLD)
	var sw := BOLD.get_string_size("SKY STEPS", HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	for dx in [title_x + 8, title_x + 32 + sw]:
		var d := Vector2(dx, y0 - 5)
		draw_colored_polygon(PackedVector2Array([d + Vector2(0, -5), d + Vector2(2, -1), d + Vector2(5, 0), d + Vector2(2, 1), d + Vector2(0, 5), d + Vector2(-2, 1), d + Vector2(-5, 0), d + Vector2(-2, -1)]), Color(1, 0.86, 0.55, 0.85))
	for o in [Vector2(0, 5), Vector2(0, 3)]:
		text("하늘 발판", Vector2(title_x, y0 + 66) + o, 68, Color(0.12, 0.06, 0.2, 0.55), BOLD)
	for d in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2)]:
		text("하늘 발판", Vector2(title_x, y0 + 66) + d, 68, Color("5a2e4a"), BOLD)
	text("하늘 발판", Vector2(title_x, y0 + 66), 68, Color("fff6e0"), BOLD)
	text("하늘 발판", Vector2(title_x, y0 + 66), 68, Color(1, 0.85, 0.55, 0.15 + glow * 0.12), BOLD)
	# 부제 리본
	var rib := Rect2(title_x, y0 + 84, 176, 30)
	draw_colored_polygon(PackedVector2Array([rib.position + Vector2(-8, 4), rib.position, Vector2(rib.end.x, rib.position.y), Vector2(rib.end.x + 10, rib.position.y + 15), Vector2(rib.end.x, rib.end.y), rib.position + Vector2(0, 30)]), Color("c0483a"))
	draw_line(rib.position + Vector2(0, 3), Vector2(rib.end.x, rib.position.y + 3), Color(1, 1, 1, 0.25), 1)
	text("콩이의 목도리", rib.position + Vector2(14, 22), 17, Color("fff3e0"), BOLD)
	# 펄럭이는 목도리 장식
	var sp := Vector2(rib.end.x + 22, rib.position.y + 15)
	var pts := PackedVector2Array()
	for k in 12:
		pts.append(sp + Vector2(k * 6, sin(t * 3.0 + k * 0.6) * (1.0 + k * 0.5)))
	draw_polyline(pts, Color("e0483a"), 6, true)
	for k in [3, 7]:
		draw_line(pts[k] + Vector2(0, -3), pts[k] + Vector2(0, 3), Color("fff3e0"), 2)
	match title_page:
		"main": draw_title_menu(Vector2(title_x, y0 + 140))
		"records": draw_records(Vector2(title_x, y0 + 140))
		"help": draw_help(Vector2(title_x, y0 + 140))
	# 현재 보이는 구역 이름 (카메라 위치)
	var cam: Camera2D = game.get_viewport().get_camera_2d()
	if cam:
		var z: int = game.zone_of(cam.get_screen_center_position().y)
		var zname: String = game.Story.ZONES[z].name
		text(zname, Vector2(0, size.y - 22), 13, Color(1, 1, 1, 0.55), FONT, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 24)

func draw_title_menu(p: Vector2) -> void:
	var items := title_items()
	title_index = clampi(title_index, 0, items.size() - 1)
	for i in items.size():
		var r := Rect2(p.x, p.y + i * 42, 300, 36)
		var sel := i == title_index
		var it: Array = items[i]
		var locked: bool = it[1] == "locked"
		if sel:
			var pulse := 0.5 + 0.5 * sin(t * 4)
			rbox(r.grow(2), Color(1, 0.84, 0.43, 0.10 + pulse * 0.08), Color(0, 0, 0, 0), 12)
			rbox(r, Color(0.98, 0.84, 0.52, 0.96), Color("fff3d6"), 10, 2, 0.35)
			draw_colored_polygon(PackedVector2Array([r.position + Vector2(14, 12), r.position + Vector2(22, 18), r.position + Vector2(14, 24)]), Color("5a2e4a"))
			text(String(it[0]), r.position + Vector2(32, 24), 17, Color("3a1e30"), BOLD)
		else:
			rbox(r, Color(0.06, 0.08, 0.16, 0.72), Color(1, 1, 1, 0.12), 10, 1)
			text(String(it[0]), r.position + Vector2(18, 24), 16, Color(1, 1, 1, 0.38) if locked else Color("dfe6f2"), FONT)
		buttons.append([r, it[1], it[2], i])
	text("↑↓ 선택   ·   스페이스 / 클릭 결정", Vector2(p.x + 2, p.y + items.size() * 42 + 16), 12, Color(1, 1, 1, 0.5))

func draw_records(p: Vector2) -> void:
	var r := Rect2(p.x, p.y, 420, 250)
	panel(r)
	text("기록", r.position + Vector2(20, 34), 22, Color("ffd56d"), BOLD)
	var y := r.position.y + 70
	for m in [["journey", "여정 모드"], ["classic", "클래식 모드"]]:
		var rec: Dictionary = game.data.records.get(m[0], {})
		text(m[1], Vector2(r.position.x + 20, y), 17, Color("fff3d6"), BOLD)
		if rec.has("time"):
			text("최단 %s · ★ 최고 %d/%d · 최소 낙하 %d · 완주 %d회" % [fmt_time(float(rec.time)), int(rec.stars), game.STARS.size(), int(rec.best_falls), int(rec.clears)], Vector2(r.position.x + 20, y + 26), 14, Color("c8d4e4"))
		else:
			text("아직 완주 기록이 없어요", Vector2(r.position.x + 20, y + 26), 14, Color(1, 1, 1, 0.5))
		y += 70
	text("총 완주  %d회" % int(game.data.clears), Vector2(r.position.x + 20, y + 4), 14, Color("ffb090"))
	var back := Rect2(r.position.x, r.end.y + 10, 120, 32)
	rbox(back, Color(1, 0.84, 0.43, 0.25), Color(1, 0.84, 0.43, 0.6), 10, 1)
	text("◀ 돌아가기", back.position + Vector2(14, 22), 15, Color("fff3d6"), BOLD)
	buttons.append([back, "back", "", 0])

func draw_help(p: Vector2) -> void:
	var r := Rect2(p.x, p.y, 470, 270)
	panel(r)
	text("조작 방법", r.position + Vector2(20, 34), 22, Color("ffd56d"), BOLD)
	var lines := [
		"A/D 또는 ← → : 걷기 · 점프 방향 정하기",
		"스페이스 꾹 누르기 : 점프 힘 모으기 (떼면 점프)",
		"공중에서는 방향을 바꿀 수 없어요. 신중하게!",
		"벽에 부딪히면 튕겨 나와요.",
		"★ 별 조각 15개를 모아 보세요 (점프 궤적 위)",
		"금빛 발판 = 지름길 · 모닥불 = 캠프 (C로 복귀)",
		"R 처음부터 · ESC 메뉴",
	]
	for i in lines.size():
		text(lines[i], r.position + Vector2(20, 70 + i * 28), 15, Color("dfe8f4"))
	var back := Rect2(r.position.x, r.end.y + 10, 120, 32)
	rbox(back, Color(1, 0.84, 0.43, 0.25), Color(1, 0.84, 0.43, 0.6), 10, 1)
	text("◀ 돌아가기", back.position + Vector2(14, 22), 15, Color("fff3d6"), BOLD)
	buttons.append([back, "back", "", 0])

func draw_ending(size: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.02, 0.08, 0.55))
	var a := clampf(ending_t, 0, 1)
	text("정상 도착!", Vector2(0, 90), 48, Color(1, 0.95, 0.8, a), BOLD, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	text("콩이는 할머니의 목도리를 되찾았어요", Vector2(0, 128), 18, Color(1, 0.8, 0.7, a), FONT, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	var run: Dictionary = game.run
	var r := Rect2(size.x / 2 - 200, 160, 400, 230)
	panel(r, Color(0.05, 0.08, 0.15, 0.8 * a))
	var rows := [
		["모드", "여정" if game.mode == "journey" else "클래식"],
		["걸린 시간", fmt_time(float(run.time)) + ("  · 신기록!" if run.get("new_best", false) else "")],
		["별 조각", "%d / %d" % [run.stars.size(), game.STARS.size()]],
		["점프 횟수", str(int(run.jumps))],
		["크게 떨어진 횟수", str(int(run.falls))],
		["떨어진 거리", "%d m" % int(float(run.drop) / 10.0)],
	]
	for i in rows.size():
		text(rows[i][0], r.position + Vector2(28, 40 + i * 32), 17, Color("c8d4e4"))
		text(rows[i][1], r.position + Vector2(28, 40 + i * 32), 17, Color("ffd56d"), BOLD, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 56)
	# 별똥별
	var k := fmod(ending_t * 0.4, 1.0)
	var sp := Vector2(size.x * (0.9 - k * 0.7), size.y * (0.1 + k * 0.5))
	draw_line(sp, sp + Vector2(60, -40), Color(1, 0.95, 0.7, 0.6), 3)
	draw_circle(sp, 6, Color("fff3c8"))
	var rank := "★★★" if run.stars.size() >= 15 and int(run.falls) <= 3 else ("★★" if run.stars.size() >= 8 or int(run.falls) <= 10 else "★")
	text(rank, Vector2(0, r.end.y + 40), 30, Color("ffe27a"), BOLD, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	if ending_t > 1.5:
		text("스페이스 / 터치로 표지로", Vector2(0, size.y - 24), 14, Color(1, 1, 1, 0.5 + 0.3 * sin(t * 4)), FONT, HORIZONTAL_ALIGNMENT_CENTER, size.x)
