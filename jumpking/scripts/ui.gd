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

func panel(r: Rect2, col := Color(0.06, 0.1, 0.18, 0.85), border := Color("f7d78c")) -> void:
	draw_rect(r, col)
	draw_rect(r, Color(border, 0.6), false, 2.0)

func _draw() -> void:
	if game == null:
		return
	var size := get_viewport_rect().size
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

func draw_hud(size: Vector2) -> void:
	var run: Dictionary = game.run
	var z: int = game.zone_of(game.player.position.y)
	var top := 12.0
	if not game.embedded_shell:
		shadow_text("%d m" % game.best_height, Vector2(20, 40), 26, Color("f7e8bb"), BOLD)
		top = 50.0
	shadow_text(game.Story.ZONES[z].name, Vector2(20, top + 18), 15, Color("c5e0e8"))
	shadow_text("★ %d/%d   시간 %s   점프 %d   낙하 %d" % [run.stars.size(), game.STARS.size(), fmt_time(float(run.time)), int(run.jumps), int(run.falls)], Vector2(20, top + 40), 14, Color("f7e8bb"))
	# 오른쪽 진행 막대
	var bar := Rect2(size.x - 26, 20, 8, size.y - 40)
	draw_rect(bar, Color(0, 0, 0, 0.35))
	var total: float = 500.0 - game.PLATFORMS[-1].position.y
	for k in range(1, game.COURSE_TIERS):
		var yy: float = bar.end.y - bar.size.y * (k * game.TIER_HEIGHT) / total
		draw_line(Vector2(bar.position.x - 4, yy), Vector2(bar.end.x + 4, yy), Color(1, 1, 1, 0.5), 1)
	var best_ratio: float = clampf(game.best_height * 10.0 / total, 0, 1)
	var now_ratio: float = clampf((500.0 - game.player.position.y) / total, 0, 1)
	draw_rect(Rect2(bar.position.x, bar.end.y - bar.size.y * best_ratio, bar.size.x, bar.size.y * best_ratio), Color(1, 0.84, 0.43, 0.35))
	draw_circle(Vector2(bar.get_center().x, bar.end.y - bar.size.y * now_ratio), 6, Color("ff9a4a"))
	draw_circle(Vector2(bar.get_center().x, bar.position.y), 5, Color("e0483a"))
	if game.mode == "journey" and int(run.camp) > 0 and game.state == "play":
		text("C 캠프로 돌아가기" if not game.embedded_shell else "", Vector2(20, size.y - 16), 12, Color(1, 1, 1, 0.5))
	if game.mode == "classic":
		shadow_text("클래식", Vector2(size.x - 90, size.y - 16), 13, Color("ffb070"))
	# 배너와 낙하 대사
	if game.banner_t > 0:
		var a := clampf(game.banner_t, 0, 1) * clampf((3.0 - game.banner_t) * 3, 0, 1)
		var r := Rect2(size.x / 2 - 220, 70, 440, 54)
		draw_rect(r, Color(0.05, 0.08, 0.15, 0.7 * a))
		text(game.banner, Vector2(r.position.x, r.position.y + 36), 24, Color(1, 0.9, 0.6, a), BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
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
	draw_sky(size)
	# 멀리 보이는 하늘 탑
	var cx := size.x * 0.72
	for k in 14:
		var y := size.y - 40 - k * 38
		var w := 90.0 - k * 4
		var off := sin(k * 1.7) * 60
		draw_rect(Rect2(cx + off - w / 2, y, w, 10), Color(0.25, 0.2, 0.35, 0.9 - k * 0.03))
		draw_rect(Rect2(cx + off - w / 2, y, w, 3), Color(1, 0.84, 0.5, 0.5))
	# 꼭대기에 걸린 목도리
	var top := Vector2(cx + sin(13 * 1.7) * 60, size.y - 40 - 13 * 38)
	var sway := sin(t * 2.2) * 8
	draw_polyline(PackedVector2Array([top + Vector2(0, -2), top + Vector2(20 + sway, -30), top + Vector2(50 + sway * 1.5, -24), top + Vector2(80 + sway * 2, -40)]), Color("e0483a"), 9)
	draw_circle(top + Vector2(0, -12), 30 + sin(t * 3) * 4, Color(1, 0.9, 0.5, 0.12))
	# 구름
	for i in 6:
		var x := fposmod(i * 230.0 + t * (12 + i * 3), size.x + 300) - 150
		var y := size.y * (0.55 + 0.07 * (i % 3))
		for k in 4:
			draw_circle(Vector2(x + k * 34, y + sin(k) * 8), 30, Color(1, 0.92, 0.88, 0.3))
	# 땅과 콩이
	draw_rect(Rect2(0, size.y - 40, size.x, 40), Color("2a3a2a"))
	var fox := Vector2(size.x * 0.72 - 140, size.y - 40)
	var hop := absf(sin(t * 2.5)) * 10
	draw_circle(fox + Vector2(-18, -14 - hop), 9, Color("d99052"))
	draw_circle(fox + Vector2(0, -16 - hop), 14, Color("d99052"))
	draw_circle(fox + Vector2(0, -36 - hop), 13, Color("d99052"))
	for side in [-1.0, 1.0]:
		draw_colored_polygon(PackedVector2Array([fox + Vector2(side * 4, -46 - hop), fox + Vector2(side * 10, -60 - hop), fox + Vector2(side * 13, -42 - hop)]), Color("70452e"))
	draw_circle(fox + Vector2(4, -32 - hop), 6, Color("fff0d6"))
	draw_circle(fox + Vector2(5, -39 - hop), 2, Color("211c1b"))
	# 제목
	var title_x := 60.0
	shadow_text("SKY STEPS", Vector2(title_x, 70), 16, Color("f7d78c"), BOLD)
	text("하늘 발판", Vector2(title_x + 4, 140 + 4), 64, Color(0, 0, 0, 0.4), BOLD)
	text("하늘 발판", Vector2(title_x, 140), 64, Color("fff3d6"), BOLD)
	shadow_text("콩이의 목도리", Vector2(title_x + 4, 180), 24, Color("ffb090"), BOLD)
	match title_page:
		"main": draw_title_menu(Vector2(title_x, 222))
		"records": draw_records(Vector2(title_x, 222))
		"help": draw_help(Vector2(title_x, 222))

func draw_title_menu(p: Vector2) -> void:
	var items := title_items()
	title_index = clampi(title_index, 0, items.size() - 1)
	for i in items.size():
		var r := Rect2(p.x, p.y + i * 38, 330, 32)
		var sel := i == title_index
		var it: Array = items[i]
		var locked: bool = it[1] == "locked"
		draw_rect(r, Color(0.35, 0.27, 0.15, 0.92) if sel else Color(0.07, 0.09, 0.17, 0.85))
		if sel:
			draw_rect(Rect2(r.position, Vector2(4, r.size.y)), Color("ffd56d"))
		text(("▶ " if sel else "   ") + String(it[0]), r.position + Vector2(12, 22), 17, Color(1, 1, 1, 0.4) if locked else (Color("fff3d6") if sel else Color("c8d4e4")), BOLD if sel else FONT)
		buttons.append([r, it[1], it[2], i])
	text("↑↓ 선택 · 스페이스 결정", Vector2(p.x, p.y + items.size() * 38 + 18), 12, Color(1, 1, 1, 0.5))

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
	draw_rect(back, Color(1, 0.84, 0.43, 0.25))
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
	draw_rect(back, Color(1, 0.84, 0.43, 0.25))
	text("◀ 돌아가기", back.position + Vector2(14, 22), 15, Color("fff3d6"), BOLD)
	buttons.append([back, "back", "", 0])

func draw_ending(size: Vector2) -> void:
	draw_sky(size)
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
