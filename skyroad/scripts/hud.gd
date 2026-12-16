extends Control
# 플레이 중 화면 정보: 진행 막대, 속도계, 연료·산소, 시간·소포, 카운트다운, 알림, 일시정지·실패 패널

const BASE_FONT = preload("res://font.ttf")
const Track = preload("res://scripts/track.gd")
const Themes = preload("res://scripts/theme.gd")
const GOLD := Color("ffe281")
const SKY := Color("8be9ff")
const FUEL := Color("37bfff")
const OXY := Color("54ecae")

var game
var FONT: FontVariation
var BOLD: FontVariation
var t := 0.0
var buttons: Array = []

func make_font(w: int) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = BASE_FONT
	f.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): w}
	return f

func _init() -> void:
	FONT = make_font(500)
	BOLD = make_font(800)

func _process(delta: float) -> void:
	t += delta
	var panel_mode: bool = game != null and game.mode in ["paused", "failed"]
	mouse_filter = Control.MOUSE_FILTER_STOP if panel_mode else Control.MOUSE_FILTER_IGNORE
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	var p := Vector2(-1, -1)
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		p = event.position
	elif event is InputEventScreenTouch and event.pressed:
		p = event.position
	if p.x < 0:
		return
	for b in buttons:
		if Rect2(b[0]).has_point(p):
			accept_event()
			if game.sfx: game.sfx.play("select")
			(b[1] as Callable).call()
			return

# ───── 도구 ─────
func text(s: String, p: Vector2, size: int, col: Color, font: Font = null, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	draw_string(font if font else FONT, p, s, align, w, size, col)

func stext(s: String, p: Vector2, size: int, col: Color, font: Font = null, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	draw_string(font if font else FONT, p + Vector2(0, 2), s, align, w, size, Color(0, 0, 0, 0.55))
	draw_string(font if font else FONT, p, s, align, w, size, col)

func box(r: Rect2, col: Color, border := Color(0, 0, 0, 0), radius := 12, bw := 1) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	if border.a > 0:
		sb.border_color = border
		sb.set_border_width_all(bw)
	draw_style_box(sb, r)

func button(r: Rect2, label: String, hint: String, cb: Callable, primary := false) -> void:
	var hover := r.has_point(get_local_mouse_position())
	if primary:
		box(r, Color("ffd86a") if not hover else Color("ffe48e"), Color("fff3c8"), 14, 2)
		text(label, Vector2(r.position.x, r.get_center().y + 8), 22, Color("2a1a08"), BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	else:
		box(r, Color(0.1, 0.16, 0.34, 0.92) if not hover else Color(0.16, 0.26, 0.5, 0.95), Color(1, 1, 1, 0.2), 14, 1)
		text(label, Vector2(r.position.x, r.get_center().y + 8), 21, Color.WHITE, BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	if hint != "":
		text(hint, Vector2(r.position.x, r.get_center().y + 6), 12, Color(0, 0, 0, 0.45) if primary else Color(1, 1, 1, 0.4), BOLD, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - 18)
	buttons.append([r, cb])

func fmt(sec: float) -> String:
	return "%d:%04.1f" % [int(sec) / 60, fmod(sec, 60.0)]

func icon_fuel(c: Vector2, col: Color) -> void:
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -8), c + Vector2(6, 2), c + Vector2(0, 8), c + Vector2(-6, 2)]), col)
	draw_circle(c + Vector2(0, 2), 4.5, col)

func icon_oxy(c: Vector2, col: Color) -> void:
	draw_arc(c, 7, 0, TAU, 20, col, 2.2, true)
	draw_circle(c + Vector2(-2, -2), 2, col)
	text("O", c + Vector2(-4, 4), 10, col, BOLD)

# ───── 그리기 ─────
func _draw() -> void:
	buttons.clear()
	if game == null or not (game.mode in ["playing", "paused", "failed"]):
		return
	var v := size
	var portrait := v.y > v.x
	var th: Dictionary = Themes.get_theme(game.level)
	draw_progress(v, th, portrait)
	draw_resources(v, portrait)
	draw_speed(v, portrait)
	draw_right(v, portrait)
	draw_popups(v)
	# 경고 테두리
	if game.mode == "playing" and (game.fuel < 25.0 or game.oxygen < 25.0):
		var a := (0.5 + 0.5 * sin(t * 8.0)) * 0.35
		for i in 6:
			draw_rect(Rect2(Vector2(i * 3, i * 3), v - Vector2(i * 6, i * 6)), Color(1, 0.2, 0.25, a * (1.0 - i / 6.0)), false, 3.0)
	if game.mode == "playing" and game.countdown > 0.0:
		draw_countdown(v)
	if game.mode == "playing" and game.boost_time > 0.0 and game.player_y < 3.0:
		var a2 := clampf(game.boost_time - 3.6, 0.0, 0.9)
		stext("HYPER JUMP", Vector2(0, v.y * 0.36), 64, Color(1, 0.9, 0.5, a2 + 0.1), BOLD, HORIZONTAL_ALIGNMENT_CENTER, v.x)
	if game.mode == "paused":
		draw_pause(v)
	elif game.mode == "failed":
		draw_failed(v)

func draw_progress(v: Vector2, th: Dictionary, portrait: bool) -> void:
	var w := minf(v.x - 80.0, 620.0)
	var y: float = 30.0 if not portrait else 26.0
	var x0 := (v.x - w) * 0.5
	var total: float = game.track.length(game.level)
	text("코스 %d · %s" % [game.level + 1, game.track.NAMES[game.level]], Vector2(0, y - 8), 15, Color(1, 1, 1, 0.75), BOLD, HORIZONTAL_ALIGNMENT_CENTER, v.x)
	var bar := Rect2(x0, y + 2, w, 6)
	box(bar.grow(3), Color(0.02, 0.04, 0.12, 0.6), Color(1, 1, 1, 0.12), 6)
	# 하이퍼 점프 구간
	var g0: float = (Track.LAUNCH_ROWS[game.level] + 2) / total
	var g1: float = (Track.SKY_GAP_ENDS[game.level] + 1) / total
	for k in int((g1 - g0) * w / 8.0):
		var gx := x0 + g0 * w + k * 8.0
		draw_rect(Rect2(gx, bar.position.y + 2, 4, 2), Color(1, 0.85, 0.4, 0.5))
	var prog: float = clampf(-game.player_z / (total * game.TILE_SIZE), 0, 1)
	draw_rect(Rect2(bar.position, Vector2(w * prog, bar.size.y)), Color(th.edge))
	# 소포 위치 점
	for i in game.parcels.size():
		var px: float = x0 + clampf(-game.parcels[i].z / (total * game.TILE_SIZE), 0, 1) * w
		var got: bool = i in game.parcels_got
		draw_circle(Vector2(px, bar.position.y + 3), 2.2, GOLD if got else Color(1, 1, 1, 0.35))
	# 체크포인트
	for ci in game.checkpoints.size():
		var cx: float = x0 + (float(game.checkpoints[ci]) + 0.5) / total * w
		var on: bool = ci <= game.checkpoint_i
		var c := Vector2(cx, bar.position.y + 3)
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -8), c + Vector2(6, 0), c + Vector2(0, 8), c + Vector2(-6, 0)]), SKY if on else Color(0.3, 0.4, 0.6))
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -5), c + Vector2(3.5, 0), c + Vector2(0, 5), c + Vector2(-3.5, 0)]), Color.WHITE if on else Color(0.15, 0.2, 0.35))
	# 결승 깃발
	var fx := x0 + w + 10
	draw_line(Vector2(fx, bar.position.y - 10), Vector2(fx, bar.position.y + 12), Color.WHITE, 2)
	for k in 3:
		draw_rect(Rect2(fx + 1 + k * 4, bar.position.y - 10, 4, 4), Color.WHITE if k % 2 == 0 else Color(0, 0, 0, 0.6))
		draw_rect(Rect2(fx + 1 + k * 4, bar.position.y - 6, 4, 4), Color(0, 0, 0, 0.6) if k % 2 == 0 else Color.WHITE)
	# 콩떡 표시
	var sx := x0 + w * prog
	draw_circle(Vector2(sx, bar.position.y + 3), 8, Color(1, 0.7, 0.3, 0.35))
	draw_circle(Vector2(sx, bar.position.y + 3), 5.5, Color("ffb050"))
	draw_circle(Vector2(sx, bar.position.y + 3), 2.5, Color.WHITE)

func gauge(r: Rect2, value: float, col: Color, label: String, is_fuel: bool) -> void:
	var low := value < 25.0
	var flash := low and fmod(t, 0.6) < 0.3
	box(r, Color(0.02, 0.04, 0.12, 0.62), Color(1, 0.3, 0.35, 0.8) if flash else Color(1, 1, 1, 0.12), 10, 1)
	var ic := r.position + Vector2(18, r.size.y * 0.5)
	if is_fuel: icon_fuel(ic, col)
	else: icon_oxy(ic, col)
	text(label, r.position + Vector2(36, 20), 15, Color(1, 1, 1, 0.75), BOLD)
	text("%d" % int(value), Vector2(r.end.x - 12, r.position.y + 20), 16, Color("ff7080") if low else Color.WHITE, BOLD, HORIZONTAL_ALIGNMENT_RIGHT, -1)
	var bar := Rect2(r.position.x + 36, r.end.y - 14, r.size.x - 48, 6)
	draw_rect(bar, Color(1, 1, 1, 0.1))
	var fill := Rect2(bar.position, Vector2(bar.size.x * clampf(value / 100.0, 0, 1), bar.size.y))
	draw_rect(fill, Color("ff4a5a") if low else col)
	for k in range(1, 4):
		draw_line(bar.position + Vector2(bar.size.x * k / 4.0, 0), bar.position + Vector2(bar.size.x * k / 4.0, bar.size.y), Color(0, 0, 0, 0.4), 1)

func draw_resources(v: Vector2, portrait: bool) -> void:
	var x := 20.0
	var y: float = 16.0 if not portrait else 64.0
	var w := 230.0
	gauge(Rect2(x, y, w, 46), game.fuel, FUEL, "연료", true)
	gauge(Rect2(x, y + 54, w, 46), game.oxygen, OXY, "산소", false)

func draw_speed(v: Vector2, portrait: bool) -> void:
	var c := Vector2(v.x - 92, v.y - 92) if not game.touch_ui else Vector2(v.x - 84, 190 if portrait else 150)
	if not game.touch_ui:
		c = Vector2(96, v.y - 86)
	var r := 58.0
	var spd: float = game.speed
	var k := clampf(spd / 66.0, 0.0, 1.0)
	draw_circle(c, r + 10, Color(0.02, 0.04, 0.12, 0.62))
	var a0 := PI * 0.75
	var a1 := PI * 2.25
	draw_arc(c, r, a0, a1, 48, Color(1, 1, 1, 0.12), 8, true)
	var boost: bool = game.boost_time > 0.0
	var col := GOLD if boost else SKY.lerp(Color("ff9a5a"), clampf((k - 0.6) / 0.4, 0, 1))
	draw_arc(c, r, a0, a0 + (a1 - a0) * k, 48, col, 8, true)
	for i in 7:
		var a := a0 + (a1 - a0) * i / 6.0
		draw_line(c + Vector2.from_angle(a) * (r - 14), c + Vector2.from_angle(a) * (r - 8), Color(1, 1, 1, 0.4), 2)
	text("%d" % int(spd * 10), Vector2(c.x - 60, c.y + 8), 28, Color.WHITE, BOLD, HORIZONTAL_ALIGNMENT_CENTER, 120)
	text("km/s", Vector2(c.x - 60, c.y + 28), 12, Color(1, 1, 1, 0.55), BOLD, HORIZONTAL_ALIGNMENT_CENTER, 120)
	if boost:
		text("BOOST", Vector2(c.x - 60, c.y - 20), 12, GOLD, BOLD, HORIZONTAL_ALIGNMENT_CENTER, 120)

func draw_right(v: Vector2, portrait: bool) -> void:
	var r := Rect2(v.x - 176, 16 if not portrait else 64, 156, 86)
	box(r, Color(0.02, 0.04, 0.12, 0.62), Color(1, 1, 1, 0.12), 10, 1)
	text(fmt(game.elapsed), Vector2(r.position.x, r.position.y + 34), 26, Color.WHITE, BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	# 소포 아이콘
	var ic := Vector2(r.position.x + 40, r.position.y + 62)
	draw_rect(Rect2(ic - Vector2(9, 7), Vector2(18, 14)), Color("c88a4a"))
	draw_rect(Rect2(ic - Vector2(9, 1.5), Vector2(18, 3)), GOLD)
	draw_rect(Rect2(ic - Vector2(1.5, 7), Vector2(3, 14)), GOLD)
	text("%d / %d" % [game.parcels_got.size(), game.parcels.size()], Vector2(ic.x + 18, ic.y + 7), 18, GOLD, BOLD)
	if game.combo >= 2 and game.combo_t > 0.0:
		var a := clampf(game.combo_t, 0, 1)
		stext("x%d 연속" % game.combo, Vector2(r.position.x, r.end.y + 26), 20, Color(1, 0.85, 0.4, a), BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

func draw_popups(v: Vector2) -> void:
	for i in game.popups.size():
		var pp: Array = game.popups[i]
		var age: float = pp[1]
		var a := clampf(1.6 - age, 0, 1) * clampf(age * 8.0, 0, 1)
		var y: float = v.y * 0.62 - (game.popups.size() - 1 - i) * 34 - age * 30
		stext(pp[0], Vector2(0, y), 24, Color(pp[2], a), BOLD, HORIZONTAL_ALIGNMENT_CENTER, v.x)

func draw_countdown(v: Vector2) -> void:
	var n := int(ceil(game.countdown))
	var frac: float = game.countdown - floor(game.countdown)
	var label := str(n) if n > 0 else "GO!"
	if n > 3: return
	var sz := int(110 + (1.0 - frac) * 0.0 + frac * 60.0)
	var a := clampf(frac * 2.5, 0, 1) if n > 0 else 1.0
	draw_circle(v * 0.5 + Vector2(0, -20), 80 + frac * 30, Color(0.02, 0.04, 0.12, 0.35 * a))
	stext(label, Vector2(0, v.y * 0.5 + sz * 0.3 - 20), sz, Color(1, 0.92, 0.6, a) if n > 0 else GOLD, BOLD, HORIZONTAL_ALIGNMENT_CENTER, v.x)
	if n > 0:
		var hint := "조이스틱으로 이동 · 가속/감속 버튼 · 점프 버튼" if game.touch_ui else "← → 이동   ↑ 가속   ↓ 감속   SPACE 점프   ESC 일시정지"
		var hw := FONT.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 40
		box(Rect2(v.x * 0.5 - hw * 0.5, v.y * 0.5 + 76, hw, 36), Color(0.02, 0.04, 0.12, 0.7), Color(1, 1, 1, 0.12), 18)
		text(hint, Vector2(0, v.y * 0.5 + 100), 17, Color(1, 1, 1, 0.85), FONT, HORIZONTAL_ALIGNMENT_CENTER, v.x)

func draw_pause(v: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, v), Color(0.01, 0.02, 0.08, 0.6))
	var r := Rect2(v.x * 0.5 - 220, v.y * 0.5 - 175, 440, 350)
	box(r, Color(0.04, 0.07, 0.2, 0.96), Color(SKY, 0.5), 22, 2)
	stext("일시정지", Vector2(r.position.x, r.position.y + 64), 40, Color.WHITE, BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	text("코스 %d · %s · %s" % [game.level + 1, game.track.NAMES[game.level], fmt(game.elapsed)], Vector2(r.position.x, r.position.y + 98), 16, Color(1, 1, 1, 0.6), FONT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var bx := r.position.x + 50
	var bw := r.size.x - 100
	button(Rect2(bx, r.position.y + 128, bw, 58), "계속하기", "ESC", func(): game.mode = "playing", true)
	button(Rect2(bx, r.position.y + 198, bw, 54), "처음부터 다시", "R", game.restart_course)
	button(Rect2(bx, r.position.y + 262, bw, 54), "표지로", "Q", game.go_title)

func draw_failed(v: Vector2) -> void:
	var a := clampf((game.crash_t - 0.5) * 3.0, 0, 1)
	draw_rect(Rect2(Vector2.ZERO, v), Color(0.08, 0.0, 0.03, 0.25 + 0.35 * a))
	if a <= 0.0:
		return
	var ph := 372.0 if game.checkpoint_i >= 0 else 306.0
	var r := Rect2(v.x * 0.5 - 240, v.y * 0.5 - ph * 0.5 + (1.0 - a) * 30, 480, ph)
	box(r, Color(0.06, 0.04, 0.14, 0.96 * a), Color(1, 0.45, 0.5, 0.6 * a), 22, 2)
	stext("배달 실패…", Vector2(r.position.x, r.position.y + 66), 42, Color(1, 0.75, 0.75, a), BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	text(game.message, Vector2(r.position.x, r.position.y + 104), 19, Color(1, 1, 1, 0.75 * a), FONT, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var prog: float = clampf(-game.player_z / (game.track.length(game.level) * game.TILE_SIZE), 0, 1)
	text("진행 %d%%  ·  소포 %d/%d" % [int(prog * 100), game.parcels_got.size(), game.parcels.size()], Vector2(r.position.x, r.position.y + 134), 16, Color(GOLD, 0.85 * a), BOLD, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	var bx := r.position.x + 50
	var bw := r.size.x - 100
	var y := r.position.y + 162
	if game.checkpoint_i >= 0:
		button(Rect2(bx, y, bw, 58), "체크포인트 %d에서 계속" % (game.checkpoint_i + 1), "ENTER", game._retry, true)
		y += 68
		button(Rect2(bx, y, bw, 52), "처음부터 다시", "R", game.restart_course)
	else:
		button(Rect2(bx, y, bw, 58), "다시 출발", "ENTER", game.restart_course, true)
	y += 62
	button(Rect2(bx, y, bw, 52), "표지로", "Q", game.go_title)
