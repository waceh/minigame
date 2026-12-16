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
	# 별 조각
	for i in game.STARS.size():
		var p: Vector2 = game.STARS[i]
		if not view.has_point(p):
			continue
		var got: bool = game.run.has("stars") and i in game.run.stars
		if got:
			draw_star(p, 7, Color(1, 1, 1, 0.18))
		else:
			var pulse := 1.0 + sin(t * 4 + i) * 0.15
			draw_circle(p, 16 * pulse, Color(1, 0.9, 0.5, 0.15))
			draw_star(p + Vector2(0, sin(t * 2 + i) * 3), 9 * pulse, Color("ffe27a"))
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
	draw_line(p + Vector2(-6, -2), p + Vector2(6, -6), Color("6a4a2a"), 3)
	draw_line(p + Vector2(-6, -6), p + Vector2(6, -2), Color("6a4a2a"), 3)
	if lit:
		var f := 1.0 + sin(t * 12) * 0.2
		draw_circle(p + Vector2(0, -10), 18, Color(1, 0.6, 0.2, 0.15))
		draw_colored_polygon(PackedVector2Array([p + Vector2(-5, -5), p + Vector2(0, -18 * f), p + Vector2(5, -5)]), Color("ff9a3a"))
		draw_colored_polygon(PackedVector2Array([p + Vector2(-2.5, -5), p + Vector2(0, -11 * f), p + Vector2(2.5, -5)]), Color("ffe27a"))

func draw_npc(who: String, foot: Vector2) -> void:
	var bob := sin(t * 2.5) * 1.5
	var p := foot + Vector2(0, -12 + bob)
	match who:
		"할머니":
			draw_circle(p + Vector2(0, 2), 11, Color("8a5a9a"))
			draw_circle(p + Vector2(0, -12), 8, Color("e0b896"))
			draw_circle(p + Vector2(0, -19), 6, Color("e8e8e8"))
			draw_arc(p + Vector2(0, -12), 4, 0.2, PI - 0.2, 8, Color("444"), 1.2)
			draw_line(p + Vector2(11, -2), p + Vector2(16, 12), Color("6a4a2a"), 2)
		"까망":
			draw_circle(p, 9, Color("222233"))
			draw_circle(p + Vector2(4, -8), 6, Color("222233"))
			draw_colored_polygon(PackedVector2Array([p + Vector2(9, -9), p + Vector2(16, -7), p + Vector2(9, -5)]), Color("ffb347"))
			draw_circle(p + Vector2(6, -9), 1.5, Color.WHITE)
		"몽실":
			for k in 5:
				draw_circle(p + Vector2(-6 + k * 3, -2 + (k % 2) * 3), 7, Color.WHITE)
			draw_circle(p + Vector2(9, -4), 5, Color("333"))
			draw_circle(p + Vector2(10, -5), 1.2, Color.WHITE)
		"설이":
			draw_circle(p, 9, Color("f4f8ff"))
			draw_circle(p + Vector2(2, -10), 7, Color("f4f8ff"))
			draw_line(p + Vector2(-1, -16), p + Vector2(-3, -28), Color("f4f8ff"), 3)
			draw_line(p + Vector2(4, -16), p + Vector2(6, -28), Color("f4f8ff"), 3)
			draw_circle(p + Vector2(4, -11), 1.4, Color("e05a7a"))
		"루미":
			draw_circle(p + Vector2(0, -4), 18, Color(1, 0.9, 0.6, 0.15))
			draw_circle(p, 9, Color("6a4a9a"))
			draw_circle(p + Vector2(0, -12), 7, Color("ffe9d0"))
			draw_star(p + Vector2(0, -24), 6, Color("ffe27a"))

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
