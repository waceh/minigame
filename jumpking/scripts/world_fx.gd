extends Node2D
# 화면에 보이는 구역만 매 프레임 그리는 움직이는 요소: 별 조각, 주민, 모닥불, 목표, 날씨

var game
var t := 0.0
var sparkles: Array = []

func _process(delta: float) -> void:
	t += delta
	for i in range(sparkles.size() - 1, -1, -1):
		var s: Dictionary = sparkles[i]
		s.life -= delta
		s.p += s.v * delta
		if s.life <= 0:
			sparkles.remove_at(i)
	queue_redraw()

func sparkle(p: Vector2) -> void:
	for i in 18:
		sparkles.append({"p": p, "v": Vector2.from_angle(randf() * TAU) * randf_range(40, 160), "life": randf_range(0.4, 0.9)})

func view_rect() -> Rect2:
	var inv := get_viewport().get_canvas_transform().affine_inverse()
	var size := get_viewport_rect().size
	return Rect2(inv * Vector2.ZERO, inv.basis_xform(size)).grow(80)

func _draw() -> void:
	if game == null:
		return
	var view := view_rect()
	var z: int = game.zone_of(view.get_center().y)
	draw_weather(view, z)
	# 굴뚝 연기
	var chim := Vector2(177, 358)
	if view.has_point(chim):
		draw_smoke(chim)
	# 별 조각
	for i in game.STARS.size():
		var p: Vector2 = game.STARS[i]
		if not view.has_point(p):
			continue
		var got: bool = game.run.has("stars") and i in game.run.stars
		if got:
			draw_star(p, 7, Color(1, 1, 1, 0.18))
		else:
			var pulse := 1.0 + sin(t * 4 + i) * 0.12
			var sp := p + Vector2(0, sin(t * 2 + i) * 3)
			draw_circle(sp, 22 * pulse, Color(1, 0.9, 0.5, 0.07))
			draw_circle(sp, 14 * pulse, Color(1, 0.9, 0.5, 0.14))
			draw_star_rot(sp, 11 * pulse, Color("c88a20"), t * 0.8 + i)
			draw_star_rot(sp, 9.5 * pulse, Color("ffe27a"), t * 0.8 + i)
			draw_star_rot(sp + Vector2(-1.5, -1.5), 4.5 * pulse, Color("fff8d0"), t * 0.8 + i)
			var gl := maxf(0.0, sin(t * 2.6 + i * 1.7))
			if gl > 0.7:
				var gs := (gl - 0.7) / 0.3 * 9.0
				draw_line(sp + Vector2(5, -6) + Vector2(-gs, 0), sp + Vector2(5, -6) + Vector2(gs, 0), Color(1, 1, 1, 0.9), 1.2)
				draw_line(sp + Vector2(5, -6) + Vector2(0, -gs), sp + Vector2(5, -6) + Vector2(0, gs), Color(1, 1, 1, 0.9), 1.2)
	# 주민과 모닥불
	for zone in game.COURSE_TIERS:
		var ledge: Rect2 = game.PLATFORMS[game.camp_ledge(zone)]
		var base := Vector2(ledge.position.x + 10, ledge.position.y) if zone > 0 else Vector2(220, 500)
		if not view.has_point(base):
			continue
		var npc: String = game.Story.ZONES[zone].npc if zone > 0 else "할머니"
		draw_npc(npc, base + Vector2(0, 0))
		if game.mode == "journey" and zone > 0:
			draw_campfire(Vector2(ledge.end.x - 8, ledge.position.y), zone <= int(game.run.get("camp", 0)))
	# 목표: 별나무와 목도리
	var top: Rect2 = game.PLATFORMS[-1]
	var goal := Vector2(top.get_center().x, top.position.y)
	if view.has_point(goal):
		draw_line(goal, goal + Vector2(0, -60), Color("8a6a4a"), 6)
		for k in 6:
			var a := -PI / 2 + (k - 2.5) * 0.45
			draw_line(goal + Vector2(0, -50), goal + Vector2(0, -50) + Vector2.from_angle(a) * 34, Color("8a6a4a"), 3)
			draw_star(goal + Vector2(0, -50) + Vector2.from_angle(a) * 36, 6 + sin(t * 3 + k), Color("fff3a8"))
		var sway := sin(t * 2) * 4
		draw_polyline(PackedVector2Array([goal + Vector2(-8, -58), goal + Vector2(-14 + sway, -40), goal + Vector2(-10 + sway, -24)]), Color("e0483a"), 7)
		draw_polyline(PackedVector2Array([goal + Vector2(-14 + sway, -40), goal + Vector2(-4 + sway, -36)]), Color("ffffff"), 3)
	for s in sparkles:
		draw_star(s.p, 4 * s.life, Color(1, 0.95, 0.6, s.life))

func draw_star_rot(c: Vector2, r: float, col: Color, rot: float) -> void:
	var pts := PackedVector2Array()
	var sq := 0.75 + 0.25 * cos(rot)
	for k in 10:
		var rr := r if k % 2 == 0 else r * 0.45
		var v := Vector2.from_angle(-PI / 2 + k * TAU / 10) * rr
		pts.append(c + Vector2(v.x * sq, v.y))
	draw_colored_polygon(pts, col)

func draw_star(c: Vector2, r: float, col: Color) -> void:
	if r < 1.0:
		draw_circle(c, maxf(r, 0.3), col)
		return
	var pts := PackedVector2Array()
	for k in 10:
		var rr := r if k % 2 == 0 else r * 0.45
		pts.append(c + Vector2.from_angle(-PI / 2 + k * TAU / 10) * rr)
	draw_colored_polygon(pts, col)

func draw_campfire(p: Vector2, lit: bool) -> void:
	# 돌 받침
	for k in 5:
		var sx := -9.0 + k * 4.5
		draw_circle(p + Vector2(sx, -1.5), 2.8, Color("6a6470"))
		draw_circle(p + Vector2(sx - 0.6, -2.2), 1.6, Color("8a8490"))
	draw_line(p + Vector2(-7, -3), p + Vector2(7, -7), Color("5a3a22"), 3.5)
	draw_line(p + Vector2(-7, -7), p + Vector2(7, -3), Color("6a4a2a"), 3.5)
	if lit:
		var f := 1.0 + sin(t * 12) * 0.15 + sin(t * 17.3) * 0.08
		draw_circle(p + Vector2(0, -10), 34, Color(1, 0.6, 0.2, 0.06))
		draw_circle(p + Vector2(0, -10), 20, Color(1, 0.6, 0.2, 0.12))
		var sway := sin(t * 5.0) * 1.5
		draw_colored_polygon(PackedVector2Array([p + Vector2(-6, -5), p + Vector2(-3, -12), p + Vector2(sway, -21 * f), p + Vector2(3, -12), p + Vector2(6, -5)]), Color("ff7a2a"))
		draw_colored_polygon(PackedVector2Array([p + Vector2(-4, -5), p + Vector2(sway * 0.7, -15 * f), p + Vector2(4, -5)]), Color("ffb84a"))
		draw_colored_polygon(PackedVector2Array([p + Vector2(-2, -5), p + Vector2(sway * 0.4, -10 * f), p + Vector2(2, -5)]), Color("fff3b0"))
		for k in 4:
			var ph := fmod(t * 0.9 + k * 0.27, 1.0)
			var sp := p + Vector2(sin(k * 2.1 + t * 2.0) * 5.0 * ph, -14 - ph * 30)
			draw_circle(sp, 1.2 * (1.0 - ph), Color(1, 0.8, 0.4, 1.0 - ph))
	else:
		draw_circle(p + Vector2(0, -5), 2, Color(0.4, 0.4, 0.45, 0.6))

func outlined_circle(c: Vector2, r: float, fill: Color, line := Color("2a2030")) -> void:
	draw_circle(c, r + 1.2, line)
	draw_circle(c, r, fill)

func draw_npc(who: String, foot: Vector2) -> void:
	var bob := sin(t * 2.5) * 1.2
	var p := foot + Vector2(0, -12 + bob)
	var blink := fmod(t + who.length(), 3.7) < 0.12
	draw_colored_polygon(_ellipse(foot + Vector2(0, -0.5), 11, 2.5), Color(0, 0, 0, 0.22))
	match who:
		"할머니":
			var line := Color("3a2830")
			# 치마와 숄
			draw_colored_polygon(PackedVector2Array([p + Vector2(-11, 12), p + Vector2(-8, -4), p + Vector2(8, -4), p + Vector2(11, 12)]), line)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-10, 11), p + Vector2(-7, -3), p + Vector2(7, -3), p + Vector2(10, 11)]), Color("8a5a9a"))
			draw_colored_polygon(PackedVector2Array([p + Vector2(-9, -3), p + Vector2(9, -3), p + Vector2(0, 6)]), Color("c0686a"))
			draw_line(p + Vector2(-9, 10), p + Vector2(9, 10), Color("6a3a7a"), 2)
			# 머리
			outlined_circle(p + Vector2(0, -11), 7.5, Color("f0c8a0"), line)
			draw_circle(p + Vector2(0, -16), 6.5, Color("ececf2"))
			draw_circle(p + Vector2(0, -21), 4, Color("dcdce6"))
			draw_circle(p + Vector2(-1, -22), 1.6, Color("ffffff"))
			# 안경과 웃는 눈
			draw_arc(p + Vector2(-3, -11), 2.4, 0, TAU, 10, Color("8a6a4a"), 1)
			draw_arc(p + Vector2(3, -11), 2.4, 0, TAU, 10, Color("8a6a4a"), 1)
			draw_arc(p + Vector2(-3, -10.5), 1.2, PI, TAU, 6, line, 1)
			draw_arc(p + Vector2(3, -10.5), 1.2, PI, TAU, 6, line, 1)
			draw_arc(p + Vector2(0, -8), 1.8, 0.3, PI - 0.3, 6, line, 1)
			draw_circle(p + Vector2(-5, -8), 1.3, Color(1, 0.5, 0.5, 0.4))
			draw_circle(p + Vector2(5, -8), 1.3, Color(1, 0.5, 0.5, 0.4))
			# 지팡이
			draw_line(p + Vector2(13, -6), p + Vector2(15, 12 - bob), Color("6a4a2a"), 2)
			draw_arc(p + Vector2(11, -6), 2, PI, TAU, 6, Color("6a4a2a"), 2)
			# 뜨개 바구니
			draw_rect(Rect2(p + Vector2(-20, 4 - bob), Vector2(8, 7)), Color("a07a4e"))
			draw_circle(p + Vector2(-16, 3 - bob), 2.6, Color("e0483a"))
		"까망":
			var line := Color("0a0a14")
			# 몸 (까마귀)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-12, 6), p + Vector2(-4, -6), p + Vector2(8, -6), p + Vector2(10, 6), p + Vector2(0, 10)]), line)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-10, 5), p + Vector2(-3, -5), p + Vector2(7, -5), p + Vector2(9, 5), p + Vector2(0, 9)]), Color("262838"))
			draw_colored_polygon(PackedVector2Array([p + Vector2(-12, 6), p + Vector2(-19, 2), p + Vector2(-17, 8)]), Color("1a1c2a"))
			draw_arc(p + Vector2(0, 1), 6, PI * 0.9, PI * 1.7, 8, Color("4a5070"), 1.5)
			outlined_circle(p + Vector2(5, -10), 6.5, Color("262838"), line)
			draw_circle(p + Vector2(3, -13), 2, Color("3a3e58"))
			draw_colored_polygon(PackedVector2Array([p + Vector2(10, -12), p + Vector2(18, -9), p + Vector2(10, -7)]), Color("ffb347"))
			if not blink:
				draw_circle(p + Vector2(7, -11), 1.8, Color.WHITE)
				draw_circle(p + Vector2(7.5, -11), 0.9, line)
			else:
				draw_line(p + Vector2(5.5, -11), p + Vector2(8.5, -11), Color.WHITE, 1)
			# 작은 모자 (기사)
			draw_rect(Rect2(p + Vector2(0, -18), Vector2(10, 3)), Color("8a2a3a"))
			draw_line(p + Vector2(5, -18), p + Vector2(2, -23), Color("d0a050"), 1.5)
			draw_line(p + Vector2(-2, 9), p + Vector2(-2, 12 - bob), Color("ffb347"), 1.5)
			draw_line(p + Vector2(3, 9), p + Vector2(3, 12 - bob), Color("ffb347"), 1.5)
		"몽실":
			var line := Color("6a7a9a")
			var puffs := [Vector2(-8, -2), Vector2(-4, -6), Vector2(2, -7), Vector2(7, -4), Vector2(-6, 4), Vector2(0, 5), Vector2(6, 3)]
			for q in puffs: draw_circle(p + q, 6.5, line)
			for q in puffs: draw_circle(p + q, 5.6, Color("fbfdff"))
			for q in puffs: draw_circle(p + q + Vector2(-1.5, -1.5), 2.4, Color.WHITE)
			draw_line(p + Vector2(-5, 9), p + Vector2(-5, 12 - bob), Color("3a3a48"), 2)
			draw_line(p + Vector2(4, 9), p + Vector2(4, 12 - bob), Color("3a3a48"), 2)
			outlined_circle(p + Vector2(11, -4), 5, Color("3e3e4e"), Color("1a1a24"))
			draw_circle(p + Vector2(8, -9), 2.5, Color("fbfdff"))
			draw_circle(p + Vector2(12, -9), 2.5, Color("fbfdff"))
			draw_colored_polygon(PackedVector2Array([p + Vector2(7, -5), p + Vector2(3, -3), p + Vector2(6, -2)]), Color("3e3e4e"))
			if not blink:
				draw_circle(p + Vector2(12.5, -5), 1.2, Color.WHITE)
			draw_circle(p + Vector2(14, -2), 1, Color(1, 0.6, 0.6, 0.6))
		"설이":
			var line := Color("8a9ab8")
			outlined_circle(p + Vector2(0, 2), 8.5, Color("f4f8ff"), line)
			draw_circle(p + Vector2(-8, 4), 3.5, Color("ffffff"))
			# 귀
			for e in [[-2.0, -0.15], [4.0, 0.2]]:
				var base := p + Vector2(e[0], -14)
				var ang: float = e[1] + sin(t * 1.5 + e[0]) * 0.06
				var tip := base + Vector2(sin(ang), -cos(ang)) * 14
				draw_line(base, tip, line, 6.5)
				draw_line(base, tip, Color("f4f8ff"), 5)
				draw_line(base + Vector2(0, -2), tip + Vector2(0, 3), Color("ffc8d8"), 2)
			outlined_circle(p + Vector2(2, -10), 7, Color("f4f8ff"), line)
			if not blink:
				draw_circle(p + Vector2(5, -11), 1.6, Color("d04a6a"))
				draw_circle(p + Vector2(5.4, -11.5), 0.5, Color.WHITE)
			else:
				draw_line(p + Vector2(3.6, -11), p + Vector2(6.4, -11), Color("d04a6a"), 1)
			draw_circle(p + Vector2(8.5, -8), 1, Color("ff9ab0"))
			draw_circle(p + Vector2(4, -7), 1.4, Color(1, 0.6, 0.7, 0.35))
			# 파란 목도리
			draw_line(p + Vector2(-4, -4), p + Vector2(8, -4), Color("4aa0e8"), 3)
			draw_line(p + Vector2(-3, -4), p + Vector2(-6, 3), Color("4aa0e8"), 3)
		"루미":
			var line := Color("1a1030")
			var gl := 0.5 + 0.5 * sin(t * 2.0)
			draw_circle(p + Vector2(0, -8), 26, Color(1, 0.9, 0.6, 0.06 + gl * 0.05))
			draw_circle(p + Vector2(0, -8), 16, Color(1, 0.9, 0.6, 0.08 + gl * 0.06))
			# 별 망토
			draw_colored_polygon(PackedVector2Array([p + Vector2(-12, 12), p + Vector2(-6, -6), p + Vector2(6, -6), p + Vector2(12, 12)]), line)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-11, 11), p + Vector2(-5, -5), p + Vector2(5, -5), p + Vector2(11, 11)]), Color("4a3a8a"))
			for k in 4: draw_star(p + Vector2(-6 + k * 4, 2 + (k % 2) * 5), 1.6, Color("ffe27a"))
			outlined_circle(p + Vector2(0, -11), 7, Color("ffe9d0"), line)
			draw_arc(p + Vector2(0, -12), 7.5, PI * 1.05, TAU - 0.05, 12, Color("c8d0ff"), 3)
			if not blink:
				draw_circle(p + Vector2(-2.5, -10), 1.3, line)
				draw_circle(p + Vector2(2.5, -10), 1.3, line)
			draw_arc(p + Vector2(0, -8), 1.5, 0.3, PI - 0.3, 6, line, 1)
			# 별 지팡이
			draw_line(p + Vector2(10, 10), p + Vector2(12, -18), Color("c8a060"), 1.5)
			draw_star(p + Vector2(12, -20), 5 + gl, Color("ffe27a"))
			draw_circle(p + Vector2(12, -20), 9, Color(1, 0.95, 0.6, 0.15 * gl))

func _ellipse(c: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 14:
		var a := TAU * i / 14.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts

func draw_smoke(base: Vector2) -> void:
	for k in 6:
		var ph := fmod(t * 0.25 + k / 6.0, 1.0)
		var p := base + Vector2(sin(ph * 5.0 + k) * 8.0 + ph * 30.0, -ph * 110.0)
		draw_circle(p, 5.0 + ph * 14.0, Color(0.95, 0.95, 0.98, 0.35 * (1.0 - ph)))

func draw_weather(view: Rect2, z: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77 + z
	match game.Story.ZONES[z].deco:
		"forest", "garden":
			for i in 26:
				var base := Vector2(rng.randf_range(0, 960), view.position.y + rng.randf() * view.size.y)
				var p := base + Vector2(sin(t * 0.7 + i) * 30, cos(t * 0.5 + i * 2) * 20)
				var a := 0.4 + 0.4 * sin(t * 3 + i)
				draw_circle(p, 2.2, Color(1, 0.95, 0.5, a))
		"clouds":
			for i in 8:
				var x := fposmod(rng.randf_range(0, 1200) + t * rng.randf_range(10, 30), 1300.0) - 170
				var y := view.position.y + rng.randf() * view.size.y
				var s := rng.randf_range(30, 60)
				for k in 4:
					draw_circle(Vector2(x + k * s * 0.6, y + sin(k) * s * 0.2), s * 0.8, Color(1, 1, 1, 0.25))
		"ice":
			for i in 60:
				var x := fposmod(rng.randf_range(0, 960) + sin(t + i) * 20, 960.0)
				var y := view.position.y + fposmod(rng.randf() * view.size.y + t * rng.randf_range(30, 70), view.size.y)
				draw_circle(Vector2(x, y), rng.randf_range(1.2, 2.6), Color(1, 1, 1, 0.8))
		"ruins":
			for i in 18:
				var x := fposmod(rng.randf_range(0, 960) + t * 20, 960.0)
				var y := view.position.y + fposmod(rng.randf() * view.size.y + t * 25, view.size.y)
				draw_rect(Rect2(x, y, 4, 2), Color(0.9, 0.6, 0.4, 0.5))
