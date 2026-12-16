extends Node2D
# 구역별 원경·중경 실루엣(시차 스크롤). 각 레이어는 한 번만 그리고, 매 프레임 위치와 투명도만 바꾼다.
# 레이어 계수 f: 카메라가 1 움직일 때 화면에서 f만큼 움직인다(작을수록 멀다).
# 로컬 좌표 = f * (그때의 카메라 y) + 화면 오프셋

const FAR := 0.1
const MID := 0.3

class Layer extends Node2D:
	var painter: Callable
	var factor := 0.1
	var zone := 0
	func _draw() -> void:
		painter.call(self)

var game
var layers: Array = []

func _ready() -> void:
	z_index = -50
	for z in 5:
		for f in [FAR, MID]:
			var l := Layer.new()
			l.factor = f
			l.zone = z
			l.painter = Callable(self, "paint_%d_%s" % [z, "far" if f == FAR else "mid"])
			add_child(l)
			layers.append(l)

func update_view(cam: Vector2, alt: float, view_h := 540.0) -> void:
	# 1구역(마을) 배경은 땅에 붙어 있어야 하므로, 화면이 세로로 길면 그만큼 내려 준다
	var cy0 := 540.0 - maxf(540.0, view_h) * 0.5
	for l: Layer in layers:
		var extra := (1.0 - l.factor) * (270.0 - cy0) if l.zone == 0 else 0.0
		l.position = Vector2(0, cam.y * (1.0 - l.factor) + extra)
		var wgt := clampf(1.0 - absf(alt - l.zone) * 1.7, 0.0, 1.0)
		l.modulate.a = wgt * (0.62 if l.factor == MID else 0.9)
		l.visible = wgt > 0.0

# 카메라가 world_y에 있을 때 화면 중앙 기준 off만큼 아래에 보이는 로컬 y
func ly(l: Layer, world_y: float, off: float) -> float:
	return l.factor * world_y + off

func band_center(z: int) -> float:
	return (game.zone_top(z) + game.zone_bottom(z)) * 0.5

# ───────── 공통 도형 ─────────
func ridge(c: CanvasItem, base_y: float, height: float, rough: float, seed_: int, col: Color, step := 24.0) -> PackedVector2Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var pts := PackedVector2Array()
	pts.append(Vector2(-40, base_y + 2400))
	var x := -40.0
	var h := height * rng.randf_range(0.5, 1.0)
	var top := PackedVector2Array()
	while x <= 1000.0:
		h = clampf(h + rng.randf_range(-rough, rough), height * 0.25, height)
		var y := base_y - h - sin(x * 0.006 + seed_) * height * 0.25
		pts.append(Vector2(x, y))
		top.append(Vector2(x, y))
		x += step * rng.randf_range(0.6, 1.4)
	pts.append(Vector2(1000, base_y + 2400))
	c.draw_colored_polygon(pts, col)
	return top

func gradient_band(c: CanvasItem, y0: float, y1: float, col_top: Color, col_bottom: Color) -> void:
	c.draw_polygon(PackedVector2Array([Vector2(-40, y0), Vector2(1000, y0), Vector2(1000, y1), Vector2(-40, y1)]),
		PackedColorArray([col_top, col_top, col_bottom, col_bottom]))

func pine(c: CanvasItem, base: Vector2, h: float, col: Color) -> void:
	var w := h * 0.36
	c.draw_rect(Rect2(base.x - w * 0.06, base.y - h * 0.18, w * 0.12, h * 0.2), col.darkened(0.2))
	for k in 4:
		var t := k / 4.0
		var y := base.y - h * 0.15 - h * t * 0.8
		var ww := w * (1.0 - t * 0.7)
		c.draw_colored_polygon(PackedVector2Array([Vector2(base.x - ww, y), Vector2(base.x, y - h * 0.38), Vector2(base.x + ww, y)]), col)

func cloud_blob(c: CanvasItem, p: Vector2, s: float, body: Color, shade: Color, light: Color, seed_: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var puffs: Array = []
	var n := 7
	for k in n:
		var t := float(k) / (n - 1)
		var r := s * (0.45 + 0.55 * sin(t * PI)) * rng.randf_range(0.8, 1.1)
		puffs.append([p + Vector2((t - 0.5) * s * 3.2, -r * 0.35 + rng.randf_range(-4, 4)), r])
	for q in puffs: c.draw_circle(q[0] + Vector2(0, s * 0.18), q[1], shade)
	for q in puffs: c.draw_circle(q[0], q[1], body)
	for q in puffs: c.draw_circle(q[0] + Vector2(-q[1] * 0.2, -q[1] * 0.25), q[1] * 0.6, light)
	c.draw_rect(Rect2(p.x - s * 1.6, p.y, s * 3.2, s * 0.35), body)

func island(c: CanvasItem, p: Vector2, w: float, top_col: Color, rock: Color, seed_: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var pts := PackedVector2Array([p + Vector2(-w * 0.5, 0)])
	var steps := 8
	for k in range(1, steps):
		var t := float(k) / steps
		pts.append(p + Vector2(-w * 0.5 + w * t, w * 0.55 * sin(t * PI) * rng.randf_range(0.75, 1.1) + w * 0.08 * (1.0 - absf(t - 0.5) * 2.0)))
	pts.append(p + Vector2(w * 0.5, 0))
	c.draw_colored_polygon(pts, rock)
	c.draw_rect(Rect2(p + Vector2(-w * 0.52, -w * 0.06), Vector2(w * 1.04, w * 0.08)), top_col)

# ───────── 1구역: 바람숲 마을 (아침) ─────────
func paint_0_far(l: Layer) -> void:
	var base := ly(l, 270.0, 300.0)
	var sky := Color("9ad1b8")
	var cols := [Color("7fa7b5"), Color("5f8a9a"), Color("4a7383")]
	for k in 3:
		var top := ridge(l, base - k * 18.0, 250.0 - k * 50.0, 30.0, 11 + k, cols[k].lerp(sky, 0.25 - k * 0.08), 26.0 - k * 4.0)
		if k == 0:
			for p in top:
				if p.y < base - 175.0:
					l.draw_colored_polygon(PackedVector2Array([p + Vector2(-12, 14), p, p + Vector2(12, 14)]), Color(1, 1, 1, 0.75))
	gradient_band(l, base - 90.0, base + 40.0, Color(0.85, 0.95, 0.9, 0.0), Color(0.85, 0.95, 0.9, 0.55))

func paint_0_mid(l: Layer) -> void:
	var base := ly(l, 270.0, 290.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for row in 2:
		var col := Color("2f5a4a") if row == 0 else Color("244a3c")
		var x := -20.0 + row * 17.0
		while x < 990.0:
			pine(l, Vector2(x, base + row * 22.0), rng.randf_range(70, 140) - row * 10.0, col)
			x += rng.randf_range(18, 36)
	l.draw_rect(Rect2(-40, base + 20, 1040, 2400), Color("244a3c"))
	gradient_band(l, base - 40.0, base + 60.0, Color(0.8, 0.92, 0.88, 0.0), Color(0.8, 0.92, 0.88, 0.45))

# ───────── 2구역: 잊힌 성벽 (해 질 녘) ─────────
func paint_1_far(l: Layer) -> void:
	var c := band_center(1)
	var base := ly(l, c, 230.0)
	var hill := Color("6a3a55")
	ridge(l, base + 40.0, 120.0, 14.0, 21, hill, 30.0)
	# 언덕 위의 먼 성
	var cx := 690.0
	var stone := Color("4a2945")
	var windows := Color("ffc070")
	l.draw_rect(Rect2(cx - 120, base - 80, 240, 90), stone)
	for k in 9: l.draw_rect(Rect2(cx - 120 + k * 28, base - 92, 14, 14), stone)
	for tw in [[-130, 150, 34], [-40, 200, 40], [60, 170, 34], [130, 130, 28]]:
		var x: float = cx + float(tw[0])
		var h: float = tw[1]
		var w: float = tw[2]
		l.draw_rect(Rect2(x - w * 0.5, base - h, w, h), stone)
		l.draw_colored_polygon(PackedVector2Array([Vector2(x - w * 0.62, base - h), Vector2(x, base - h - w * 1.2), Vector2(x + w * 0.62, base - h)]), Color("3a1d38"))
		l.draw_line(Vector2(x, base - h - w * 1.2), Vector2(x, base - h - w * 1.2 - 16), stone, 2)
		l.draw_colored_polygon(PackedVector2Array([Vector2(x, base - h - w * 1.2 - 16), Vector2(x + 12, base - h - w * 1.2 - 12), Vector2(x, base - h - w * 1.2 - 8)]), Color("c0484a"))
		for k in 3:
			l.draw_rect(Rect2(x - 3, base - h + 20 + k * 30, 6, 10), windows if (k + int(x)) % 3 != 0 else Color("2a1530"))
	gradient_band(l, base - 60.0, base + 60.0, Color(1.0, 0.6, 0.45, 0.0), Color(1.0, 0.6, 0.45, 0.35))

func paint_1_mid(l: Layer) -> void:
	var c := band_center(1)
	var base := ly(l, c, 280.0)
	var dark := Color("5a3550")
	var rim := Color(1.0, 0.62, 0.38, 0.45)
	# 무너진 열주랑
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for k in 7:
		var x := 40.0 + k * 140.0 + rng.randf_range(-20, 20)
		var h := rng.randf_range(140, 330)
		var w := rng.randf_range(34, 46)
		var top_y := base - h
		l.draw_rect(Rect2(x - w * 0.5, top_y, w, h), dark)
		l.draw_rect(Rect2(x - w * 0.5 - 6, base - 14, w + 12, 14), dark)
		l.draw_rect(Rect2(x - w * 0.5 - 4, top_y, w + 8, 10), dark)
		# 부서진 윗부분
		l.draw_colored_polygon(PackedVector2Array([Vector2(x - w * 0.5, top_y), Vector2(x - w * 0.1, top_y - rng.randf_range(10, 26)), Vector2(x + w * 0.2, top_y - 6), Vector2(x + w * 0.5, top_y - rng.randf_range(6, 18)), Vector2(x + w * 0.5, top_y)]), dark)
		l.draw_line(Vector2(x - w * 0.5, top_y), Vector2(x - w * 0.5, base), rim, 2)
		for s in 4: l.draw_line(Vector2(x - w * 0.5 + 8 + s * 8, top_y + 12), Vector2(x - w * 0.5 + 8 + s * 8, base - 16), Color(0, 0, 0, 0.18), 2)
		if k % 2 == 0 and k < 6:
			var nx := x + 140.0
			l.draw_arc(Vector2((x + nx) * 0.5, top_y + 30), 70, PI, TAU, 24, dark, 16)
		if k % 3 == 1:
			# 낡은 깃발
			var bx := x + w * 0.5
			var pts := PackedVector2Array([Vector2(bx, top_y + 20), Vector2(bx + 30, top_y + 22), Vector2(bx + 26, top_y + 70), Vector2(bx + 15, top_y + 60), Vector2(bx + 4, top_y + 74)])
			l.draw_colored_polygon(pts, Color("8a2a3a"))
			l.draw_line(Vector2(bx, top_y + 20), Vector2(bx + 30, top_y + 22), Color("d0a050"), 2)
	gradient_band(l, base - 30.0, base + 60.0, Color(0.95, 0.55, 0.45, 0.0), Color(0.95, 0.55, 0.45, 0.5))

# ───────── 3구역: 구름 다리 (한낮) ─────────
func paint_2_far(l: Layer) -> void:
	var c := band_center(2)
	var body := Color(0.92, 0.96, 1.0, 0.85)
	var shade := Color(0.70, 0.80, 0.95, 0.85)
	var light := Color(1, 1, 1, 0.9)
	for k in 5:
		var y := ly(l, c, -220.0 + k * 120.0)
		var x: float = [180.0, 760.0, 420.0, 880.0, 90.0][k]
		cloud_blob(l, Vector2(x, y), 60.0 + k * 6.0, body, shade, light, 40 + k)
	# 먼 떠 있는 섬과 폭포
	var ip := Vector2(640, ly(l, c, -40.0))
	island(l, ip, 150.0, Color("8ccf86"), Color("8a9ab8"), 3)
	l.draw_rect(Rect2(ip.x + 20, ip.y + 2, 8, 120), Color(0.85, 0.95, 1.0, 0.7))
	l.draw_circle(ip + Vector2(-20, -24), 18, Color("5f9f6a"))
	l.draw_circle(ip + Vector2(6, -30), 22, Color("6aad73"))

func paint_2_mid(l: Layer) -> void:
	var c := band_center(2)
	for k in 4:
		var y := ly(l, c, -260.0 + k * 170.0)
		var x: float = [60.0, 900.0, 140.0, 820.0][k]
		cloud_blob(l, Vector2(x, y), 46.0, Color(0.86, 0.92, 1.0, 0.8), Color(0.66, 0.76, 0.94, 0.8), Color(0.95, 0.97, 1.0, 0.8), 60 + k)
	# 열기구
	var b := Vector2(300, ly(l, c, -120.0))
	var r := 34.0
	var stripes := [Color("e8604c"), Color("f4c64e"), Color("e8604c"), Color("5cb8e0"), Color("e8604c"), Color("f4c64e")]
	for k in 6:
		var u0 := -1.0 + k / 3.0
		var u1 := u0 + 1.0 / 3.0
		var pts := PackedVector2Array()
		for s in 13:
			var th := PI * s / 12.0
			pts.append(b + Vector2(r * u0 * sin(th), -r * cos(th) * 1.1))
		for s in range(12, -1, -1):
			var th := PI * s / 12.0
			pts.append(b + Vector2(r * u1 * sin(th), -r * cos(th) * 1.1))
		l.draw_colored_polygon(pts, stripes[k])
	l.draw_colored_polygon(PackedVector2Array([b + Vector2(-r * 0.86, r * 0.55), b + Vector2(r * 0.86, r * 0.55), b + Vector2(10, r * 1.25), b + Vector2(-10, r * 1.25)]), Color("c0483a"))
	l.draw_circle(b + Vector2(-12, -16), 10, Color(1, 1, 1, 0.28))
	l.draw_line(b + Vector2(-9, r * 1.25), b + Vector2(-8, r * 1.25 + 14), Color("6a4a2a"), 1.5)
	l.draw_line(b + Vector2(9, r * 1.25), b + Vector2(8, r * 1.25 + 14), Color("6a4a2a"), 1.5)
	l.draw_rect(Rect2(b.x - 10, b.y + r * 1.25 + 14, 20, 13), Color("8a5a32"))
	l.draw_rect(Rect2(b.x - 10, b.y + r * 1.25 + 14, 20, 3), Color("b07a48"))

# ───────── 4구역: 얼음 첨탑 (황혼) ─────────
func paint_3_far(l: Layer) -> void:
	var c := band_center(3)
	var base := ly(l, c, 260.0)
	var top := ridge(l, base, 300.0, 70.0, 77, Color("33557e"), 34.0)
	for i in range(1, top.size()):
		var a := top[i - 1]
		var b := top[i]
		if b.y < a.y:
			l.draw_line(a, b, Color(0.75, 0.92, 1.0, 0.75), 2)
	ridge(l, base + 30.0, 180.0, 40.0, 78, Color("26456a"), 26.0)
	gradient_band(l, base - 40.0, base + 60.0, Color(0.55, 0.8, 0.9, 0.0), Color(0.55, 0.8, 0.9, 0.5))

func paint_3_mid(l: Layer) -> void:
	var c := band_center(3)
	var base := ly(l, c, 300.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 90
	for k in 9:
		var x := rng.randf_range(0, 960)
		var h := rng.randf_range(160, 420)
		var w := rng.randf_range(26, 44)
		var tip := Vector2(x, base - h)
		l.draw_colored_polygon(PackedVector2Array([Vector2(x - w * 0.5, base), Vector2(x - w * 0.5, base - h * 0.8), tip, Vector2(x + w * 0.5, base - h * 0.8), Vector2(x + w * 0.5, base)]), Color(0.42, 0.62, 0.82, 0.9))
		l.draw_colored_polygon(PackedVector2Array([Vector2(x, base), Vector2(x, base - h * 0.8), tip, Vector2(x + w * 0.5, base - h * 0.8), Vector2(x + w * 0.5, base)]), Color(0.62, 0.82, 0.96, 0.9))
		l.draw_line(Vector2(x - w * 0.5 + 3, base), Vector2(x - w * 0.5 + 3, base - h * 0.78), Color(1, 1, 1, 0.4), 2)
	gradient_band(l, base - 60.0, base + 40.0, Color(0.7, 0.9, 0.95, 0.0), Color(0.7, 0.9, 0.95, 0.6))

# ───────── 5구역: 별빛 정원 (밤) ─────────
func paint_4_far(l: Layer) -> void:
	var c := band_center(4)
	# 고리 행성
	var p := Vector2(190, ly(l, c, 10.0))
	l.draw_arc(p, 110, PI * 1.05, TAU - 0.05, 48, Color(0.85, 0.75, 1.0, 0.35), 10)
	l.draw_circle(p, 70, Color("5a3a8a"))
	l.draw_circle(p + Vector2(-18, -18), 54, Color("7a5aaa"))
	l.draw_circle(p + Vector2(-30, -30), 30, Color(1, 1, 1, 0.08))
	for k in 4: l.draw_arc(p, 70 - k * 2, PI * 0.1 + k * 0.4, PI * 0.5 + k * 0.4, 12, Color(0.3, 0.2, 0.5, 0.4), 6)
	l.draw_arc(p, 110, 0.05, PI - 0.05, 48, Color(0.95, 0.85, 1.0, 0.55), 10)
	for k in 3:
		var ip := Vector2([150.0, 420.0, 900.0][k], ly(l, c, [80.0, 200.0, 140.0][k]))
		island(l, ip, [120.0, 80.0, 70.0][k], Color("3a2a5a"), Color("22183a"), 100 + k)
		l.draw_circle(ip + Vector2(0, -24), 16, Color(0.6, 0.9, 1.0, 0.5))
		l.draw_circle(ip + Vector2(0, -24), 8, Color(0.8, 1.0, 1.0, 0.8))

func paint_4_mid(l: Layer) -> void:
	var c := band_center(4)
	var rng := RandomNumberGenerator.new()
	rng.seed = 120
	for k in 10:
		var p := Vector2(rng.randf_range(20, 940), ly(l, c, rng.randf_range(-280, 280)))
		var s := rng.randf_range(8, 18)
		var pts := PackedVector2Array([p + Vector2(0, -s * 1.8), p + Vector2(s * 0.7, 0), p + Vector2(0, s * 1.2), p + Vector2(-s * 0.7, 0)])
		l.draw_circle(p, s * 2.2, Color(0.7, 0.5, 1.0, 0.12))
		l.draw_colored_polygon(pts, Color(0.75, 0.6, 1.0, 0.85))
		l.draw_colored_polygon(PackedVector2Array([pts[0], pts[1], p]), Color(0.9, 0.85, 1.0, 0.9))
