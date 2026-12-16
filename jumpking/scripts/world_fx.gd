extends Node2D
# 세계 안의 움직이는 것들: 별 조각, 캠프 깃발, 정상의 종, 날리는 입자, 최고 기록선, 떠오르는 글자

const ITEMS = preload("res://art/items.png")
const BELL = preload("res://art/bell.png")
const FONT = preload("res://fonts/NotoSansKR.ttf")
var game
var t := 0.0
var bursts: Array = []   # {p, v, life, col, size}
var popups: Array = []   # {text, p, t, col, big}
var ambient: Array = []
var bell_swing := 0.0
var bold: FontVariation

func _ready() -> void:
	z_index = 2
	bold = FontVariation.new()
	bold.base_font = FONT
	bold.variation_opentype = {"wght": 800}
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for i in 46:
		ambient.append({"x": rng.randf_range(0, 960), "y": rng.randf_range(0, 900), "s": rng.randf(), "ph": rng.randf() * TAU})

func px(v: Vector2) -> Vector2:
	return Vector2(roundf(v.x / 2.0) * 2.0, roundf(v.y / 2.0) * 2.0)

func sparkle(p: Vector2, col := Color("ffe04a"), n := 16) -> void:
	for i in n:
		var a := TAU * i / n + randf() * 0.3
		bursts.append({"p": p, "v": Vector2.from_angle(a) * randf_range(60, 190), "life": randf_range(0.35, 0.7), "col": col if i % 3 else Color.WHITE, "size": 4.0 if i % 2 else 2.0})

func confetti(p: Vector2, n := 60) -> void:
	var cols := [Color("ff5a5a"), Color("ffe04a"), Color("7ee06a"), Color("5ab4ff"), Color("ff9ae0"), Color.WHITE]
	for i in n:
		bursts.append({"p": p + Vector2(randf_range(-40, 40), 0), "v": Vector2(randf_range(-220, 220), randf_range(-520, -200)), "life": randf_range(1.2, 2.4), "col": cols[i % cols.size()], "size": 4.0, "g": 420.0})

func popup(text: String, p: Vector2, col := Color.WHITE, big := false) -> void:
	popups.append({"text": text, "p": p, "t": 0.0, "col": col, "big": big})

func ring_bell() -> void:
	bell_swing = 1.0

func _process(delta: float) -> void:
	t += delta
	bell_swing = move_toward(bell_swing, 0.0, delta * 0.25)
	for i in range(bursts.size() - 1, -1, -1):
		var b: Dictionary = bursts[i]
		b.life = float(b.life) - delta
		if b.life <= 0.0:
			bursts.remove_at(i)
			continue
		b.v = Vector2(b.v) * (1.0 - delta * (1.5 if not b.has("g") else 0.6)) + Vector2(0, float(b.get("g", 160.0)) * delta)
		b.p = Vector2(b.p) + Vector2(b.v) * delta
	for i in range(popups.size() - 1, -1, -1):
		popups[i].t = float(popups[i].t) + delta
		if popups[i].t > 1.6:
			popups.remove_at(i)
	queue_redraw()

func _draw() -> void:
	var cam := get_viewport().get_camera_2d()
	var cy: float = cam.get_screen_center_position().y if cam else 270.0
	var view_h := get_viewport_rect().size.y / (cam.zoom.y if cam else 1.0)
	var top := cy - view_h * 0.5 - 80.0
	var bottom := cy + view_h * 0.5 + 80.0
	draw_best_line(top, bottom)
	# 캠프 깃발
	for z in range(1, game.COURSE_TIERS):
		var ledge: Rect2 = game.PLATFORMS[game.camp_ledge(z)]
		if ledge.position.y < top or ledge.position.y > bottom:
			continue
		var raised: bool = int(game.run.get("camp", 0)) >= z
		var f := 0 if not raised else (1 if fmod(t, 0.5) < 0.25 else 2)
		var base := px(Vector2(ledge.end.x - 14.0, ledge.position.y))
		draw_texture_rect_region(ITEMS, Rect2(base - Vector2(8, 32), Vector2(32, 32)), Rect2(f * 16, 16, 16, 16))
	# 별 조각
	for i in game.STARS.size():
		if i in game.run.stars:
			continue
		var s: Vector2 = game.STARS[i]
		if s.y < top or s.y > bottom:
			continue
		var bob := roundf(sin(t * 3.0 + i) * 2.0) * 2.0
		var fr := int(t * 8.0 + i) % 4
		draw_rect(Rect2(px(s) - Vector2(10, 10 - bob), Vector2(20, 20)), Color(1, 0.9, 0.4, 0.12 + 0.06 * sin(t * 4.0 + i)))
		draw_texture_rect_region(ITEMS, Rect2(px(s) - Vector2(16, 16 - bob), Vector2(32, 32)), Rect2(fr * 16, 0, 16, 16))
		if int(t * 2.0 + i) % 3 == 0:
			var sp := px(s + Vector2(sin(i * 7.0) * 14.0, cos(i * 5.0) * 12.0))
			var sf := 4 + int(t * 10.0) % 3
			draw_texture_rect_region(ITEMS, Rect2(sp - Vector2(16, 16), Vector2(32, 32)), Rect2(sf * 16, 0, 16, 16))
	# 정상의 종
	var summit: Rect2 = game.PLATFORMS[-1]
	if summit.position.y > top - 100:
		var sw := sin(t * 9.0) * bell_swing
		var bf := 0 if absf(sw) < 0.3 else (1 if sw < 0.0 else 2)
		var bp := px(Vector2(summit.get_center().x, summit.position.y))
		draw_rect(Rect2(bp - Vector2(40, 104), Vector2(80, 80)), Color(1, 0.9, 0.5, 0.08 + 0.05 * sin(t * 2.0)))
		draw_texture_rect_region(BELL, Rect2(bp - Vector2(32, 64), Vector2(64, 64)), Rect2(bf * 32, 0, 32, 32))
	draw_ambient(cy, view_h)
	for b in bursts:
		var c: Color = b.col
		c.a = minf(1.0, float(b.life) * 2.5)
		var sz: float = b.size
		draw_rect(Rect2(px(b.p), Vector2(sz, sz)), c)

func draw_best_line(top: float, bottom: float) -> void:
	var by: float = game.record_line_y
	if by >= 400.0 or by < top or by > bottom:
		return
	var y := roundf(by / 2.0) * 2.0
	var col := Color(1, 1, 1, 0.55)
	var x := 0.0
	while x < 960.0:
		draw_rect(Rect2(x, y, 8, 2), col)
		x += 16.0

func draw_ambient(cy: float, view_h: float) -> void:
	var z: int = game.zone_of(cy)
	var cols := [Color("a6e55a"), Color("ffb07a"), Color(1, 1, 1, 0.8), Color.WHITE, Color("7cf4e0")]
	var col: Color = cols[z]
	for a in ambient:
		var span := view_h + 160.0
		var x := 0.0
		var y := 0.0
		match z:
			0, 1:  # 나뭇잎·꽃잎: 비스듬히 떨어짐
				y = fposmod(float(a.y) + t * (30.0 + float(a.s) * 30.0), span)
				x = fposmod(float(a.x) + t * 25.0 + sin(t * 1.5 + float(a.ph)) * 20.0, 960.0)
			2:  # 바람 줄기: 옆으로 빠르게
				y = fposmod(float(a.y), span)
				x = fposmod(float(a.x) + t * (160.0 + float(a.s) * 120.0), 1100.0) - 70.0
			3:  # 눈
				y = fposmod(float(a.y) + t * (40.0 + float(a.s) * 40.0), span)
				x = fposmod(float(a.x) + sin(t + float(a.ph)) * 18.0, 960.0)
			_:  # 반딧불
				y = fposmod(float(a.y) + sin(t * 0.7 + float(a.ph)) * 30.0, span)
				x = fposmod(float(a.x) + cos(t * 0.5 + float(a.ph)) * 30.0, 960.0)
		var p := px(Vector2(x, cy - view_h * 0.5 - 80.0 + y))
		if z == 2:
			if float(a.s) < 0.35:
				draw_rect(Rect2(p, Vector2(18 + float(a.s) * 30.0, 2)), Color(1, 1, 1, 0.35))
			continue
		if z == 4:
			var tw := 0.5 + 0.5 * sin(t * 3.0 + float(a.ph) * 5.0)
			draw_rect(Rect2(p, Vector2(2, 2)), Color(col, tw))
			if tw > 0.8: draw_rect(Rect2(p - Vector2(2, 2), Vector2(6, 6)), Color(col, 0.15))
			continue
		if float(a.s) < 0.5:
			var c2 := col
			if z == 1 and int(float(a.ph) * 10.0) % 2 == 0: c2 = Color("ff9ab0")
			draw_rect(Rect2(p, Vector2(4 if float(a.s) < 0.2 else 2, 2)), c2)
