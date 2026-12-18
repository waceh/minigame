extends Node2D
# 전장 그리기: 배경, 장수, 적, 투사체, 효과, 떠오르는 글자
const P := preload("res://scripts/pix.gd")
const R := preload("res://scripts/roster.gd")
const BG := [preload("res://art/bg0_hd.png"), preload("res://art/bg1_hd.png"), preload("res://art/bg2_hd.png"), preload("res://art/bg3_hd.png"), preload("res://art/bg4_hd.png"), preload("res://art/bg5_hd.png")]

var game
var chapter := 0
var prev_chapter := -1
var fade := 0.0
var clock := 0.0
var fx: Array = []
var particles: Array = []
var texts: Array = []
var ambient: Array = []
var shake_amt := 0.0
var marker := {}
var target_uid := -1
var target_t := 0.0
var rnd := RandomNumberGenerator.new()

const AMBIENT_COL := [Color("ffd0e0"), Color("e8d8a0"), Color("c8d0c0"), Color("ffffff"), Color("d8ff7a"), Color("ff8a4a")]

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rnd.randomize()
	for i in range(40):
		ambient.append({"p": Vector2(rnd.randf() * 1280, rnd.randf() * 560), "v": Vector2(rnd.randf_range(-12, 12), rnd.randf_range(8, 26)), "ph": rnd.randf() * 6.0})

func reset() -> void:
	fx.clear()
	particles.clear()
	texts.clear()
	marker = {}
	target_uid = -1
	shake_amt = 0

func set_chapter(i: int, animate: bool) -> void:
	if animate and i != chapter:
		prev_chapter = chapter
		fade = 1.0
	chapter = i

# ───────────── 효과 생성 API ─────────────
func add_fx(d: Dictionary) -> void:
	d["t"] = 0.0
	fx.append(d)

func burst(p: Vector2, col: Color, n: int, spd: float = 120.0, life: float = 0.5, up: float = 60.0, size: float = 2.0) -> void:
	for i in range(n):
		var a := rnd.randf() * TAU
		var v := Vector2(cos(a), sin(a) * 0.6) * rnd.randf_range(spd * 0.3, spd) + Vector2(0, -up * rnd.randf())
		particles.append({"p": p, "v": v, "life": life * rnd.randf_range(0.6, 1.2), "t": 0.0, "col": col, "g": 220.0, "s": size})

func sparkle(p: Vector2, col: Color, n: int = 6) -> void:
	for i in range(n):
		particles.append({"p": p + Vector2(rnd.randf_range(-14, 14), rnd.randf_range(-36, 0)), "v": Vector2(0, -rnd.randf_range(20, 60)),
			"life": rnd.randf_range(0.4, 0.8), "t": 0.0, "col": col, "g": 0.0, "s": 2.0, "twinkle": true})

func float_text(p: Vector2, s: String, col: Color, size: int = 20) -> void:
	texts.append({"p": p, "s": s, "col": col, "t": 0.0, "life": 0.9, "size": size, "vy": -50.0})

func damage_number(p: Vector2, amount: float, crit: bool) -> void:
	var s := fmt_num(amount)
	if crit:
		texts.append({"p": p + Vector2(rnd.randf_range(-8, 8), -40), "s": s + "!", "col": Color("ffd23a"), "t": 0.0, "life": 0.7, "size": 20, "vy": -70.0, "pop": true})
	else:
		texts.append({"p": p + Vector2(rnd.randf_range(-10, 10), -36), "s": s, "col": Color("ffffff"), "t": 0.0, "life": 0.6, "size": 20, "vy": -50.0})
	if texts.size() > 40:
		texts.pop_front()

static func fmt_num(v: float) -> String:
	if v >= 1000000:
		return "%.1fM" % (v / 1000000.0)
	if v >= 10000:
		return "%.1fK" % (v / 1000.0)
	return str(int(v))

func skill_name(p: Vector2, s: String, col: Color) -> void:
	# 같은 자리에 기술명이 겹치지 않게 오래된 것을 지운다
	texts = texts.filter(func(t): return not (t.get("skill", false) and t.p.distance_to(p + Vector2(0, -64)) < 80))
	texts.append({"p": p + Vector2(0, -64), "s": s + "!", "col": col, "t": 0.0, "life": 1.0, "size": 20, "vy": -24.0, "pop": true, "skill": true})

func summon_fx(p: Vector2, rank: int) -> void:
	add_fx({"type": "summon", "p": p, "life": 0.7 + rank * 0.15, "col": P.rank_color(rank), "rank": rank})
	burst(p + Vector2(0, -10), P.rank_color(rank), 10 + rank * 8, 140.0, 0.6, 120.0)
	if rank >= 2:
		shake(2 + rank)

func merge_fx(froms: Array, to: Vector2, rank: int) -> void:
	for f in froms:
		add_fx({"type": "trail", "from": f, "p": to, "life": 0.35, "col": P.rank_color(rank)})
	add_fx({"type": "summon", "p": to, "life": 0.9 + rank * 0.15, "col": P.rank_color(rank), "rank": rank})
	add_fx({"type": "ring", "p": to, "life": 0.6, "col": P.rank_color(rank), "r": 90.0 + rank * 20})
	burst(to + Vector2(0, -14), P.rank_color(rank), 18 + rank * 10, 180.0, 0.7, 140.0)
	if rank >= 3:
		shake(6)

func slash(p: Vector2, face: float, col: Color, wide: bool, rad: float = 40.0) -> void:
	add_fx({"type": "slash", "p": p + Vector2(0, -14), "face": face, "life": 0.18 if not wide else 0.26, "col": col.lightened(0.4), "r": 22.0 if not wide else rad * 0.8})
	if wide:
		add_fx({"type": "ring", "p": p, "life": 0.25, "col": col.lightened(0.3), "r": rad})

func impact(p: Vector2, col: Color) -> void:
	burst(p + Vector2(0, -12), col.lightened(0.5), 4, 90.0, 0.25, 20.0)

func stars(p: Vector2) -> void:
	add_fx({"type": "stars", "p": p, "life": 0.9})

func bolt(p: Vector2, rad: float, col: Color) -> void:
	var pts: Array = []
	var x := p.x + rnd.randf_range(-20, 20)
	for i in range(7):
		pts.append(Vector2(x + rnd.randf_range(-12, 12), p.y - 220 + i * 34))
	pts.append(p)
	add_fx({"type": "bolt", "p": p, "pts": pts, "life": 0.22, "col": col})
	add_fx({"type": "ring", "p": p, "life": 0.25, "col": col, "r": rad})
	burst(p, Color("ffffff"), 6, 120.0, 0.3, 30.0)

func fire_burst(p: Vector2, rad: float) -> void:
	add_fx({"type": "fire", "p": p, "life": 0.5, "r": rad})
	for i in range(int(rad / 4)):
		var a := rnd.randf() * TAU
		var d := rnd.randf() * rad
		particles.append({"p": p + Vector2(cos(a) * d, sin(a) * d * 0.5), "v": Vector2(rnd.randf_range(-10, 10), -rnd.randf_range(40, 110)),
			"life": rnd.randf_range(0.3, 0.7), "t": 0.0, "col": [Color("fff6a0"), Color("ffb43a"), Color("f0622a")][rnd.randi() % 3], "g": -30.0, "s": 4.0})

func quake(p: Vector2, rad: float) -> void:
	add_fx({"type": "ring", "p": p, "life": 0.45, "col": Color("e8c890"), "r": rad})
	add_fx({"type": "ring", "p": p, "life": 0.3, "col": Color("ffffff"), "r": rad * 0.6})
	burst(p, Color("a88a5a"), 20, 160.0, 0.5, 80.0, 4.0)

func war_drum(p: Vector2) -> void:
	add_fx({"type": "ring", "p": p, "life": 0.7, "col": Color("ffd23a"), "r": 240.0})
	sparkle(p, Color("ffd23a"), 16)

func death_fx(e: Dictionary) -> void:
	add_fx({"type": "corpse", "p": e.pos, "life": 0.45, "sprite": e.sprite, "kind": e.kind, "dir": e.dir})
	burst(e.pos + Vector2(0, -10), Color("f0e8ff"), 6, 70.0, 0.4, 50.0, 4.0)
	particles.append({"p": e.pos + Vector2(0, -20), "v": Vector2(rnd.randf_range(-30, 30), -120), "life": 0.5, "t": 0.0, "col": Color("ffd23a"), "g": 320.0, "s": 4.0, "coin": true})

func boss_death(p: Vector2) -> void:
	for i in range(3):
		add_fx({"type": "ring", "p": p, "life": 0.6 + i * 0.25, "col": [Color("ffffff"), Color("ffd23a"), Color("ff6a3a")][i], "r": 120.0 + i * 60})
	burst(p + Vector2(0, -30), Color("ffd23a"), 40, 260.0, 1.0, 200.0, 4.0)
	burst(p + Vector2(0, -30), Color("ffffff"), 20, 200.0, 0.8, 160.0, 2.0)

func move_marker(p: Vector2, attack: bool) -> void:
	marker = {"p": p, "t": 0.0, "attack": attack}

func target_marker(uid: int) -> void:
	target_uid = uid
	target_t = 0.0

func shake(a: float) -> void:
	shake_amt = maxf(shake_amt, a)

# ───────────── 갱신 ─────────────
func _process(dt: float) -> void:
	var sdt: float = dt * (game.speed if game and game.state == "play" and not game.paused else 1)
	if game and game.paused:
		sdt = 0.0
	clock += dt
	fade = maxf(0.0, fade - dt * 0.6)
	shake_amt = maxf(0.0, shake_amt - dt * 20.0)
	for f in fx:
		f.t += sdt
	fx = fx.filter(func(f): return f.t < f.life)
	for p in particles:
		p.t += sdt
		p.v.y += p.g * sdt
		p.p += p.v * sdt
	particles = particles.filter(func(p): return p.t < p.life)
	if particles.size() > 500:
		particles = particles.slice(particles.size() - 500)
	for t in texts:
		t.t += sdt
		t.p.y += t.vy * sdt
		t.vy *= 0.94
	texts = texts.filter(func(t): return t.t < t.life)
	for a in ambient:
		a.p += a.v * dt
		a.p.x += sin(clock * 1.3 + a.ph) * 12 * dt
		if a.p.y > 570:
			a.p.y = -10
			a.p.x = rnd.randf() * 1280
		if a.p.x < -10:
			a.p.x = 1290
		elif a.p.x > 1290:
			a.p.x = -10
	if marker.size() > 0:
		marker.t += dt
		if marker.t > 0.6:
			marker = {}
	target_t += dt
	if shake_amt > 0.2:
		position = Vector2(0, game.FIELD_Y if game else 44.0) + Vector2(round(rnd.randf_range(-shake_amt, shake_amt) / 2) * 2, round(rnd.randf_range(-shake_amt, shake_amt) / 2) * 2)
	else:
		position = Vector2(0, game.FIELD_Y if game else 44.0)
	queue_redraw()

# ───────────── 그리기 ─────────────
func _draw() -> void:
	draw_texture_rect(BG[chapter], Rect2(0, 0, 1280, 560), false)
	if fade > 0 and prev_chapter >= 0:
		draw_texture_rect(BG[prev_chapter], Rect2(0, 0, 1280, 560), false, Color(1, 1, 1, fade))
	if game == null:
		return
	draw_summon_circle()
	draw_gate()
	# 선택 장수 사거리
	var sel: Dictionary = game.unit_by_uid(game.selected)
	if not sel.is_empty() and game.state == "play":
		var r: float = game.reach(sel)
		draw_dashed_ellipse(sel.pos, r, Color(1, 1, 1, 0.35))
	# 이동 표시
	if marker.size() > 0:
		var k: float = 1.0 - marker.t / 0.6
		var col := Color("ff6a5a") if marker.attack else Color("8cff9a")
		draw_ellipse_outline(marker.p, 6 + 18 * k, (6 + 18 * k) * 0.5, Color(col.r, col.g, col.b, k))
	# 깊이 정렬
	var items: Array = []
	for e in game.enemies:
		items.append([e.pos.y, 0, e])
	for u in game.units:
		items.append([u.pos.y + 0.5, 1, u])
	for f in fx:
		if f.type == "corpse":
			items.append([f.p.y - 0.1, 2, f])
	items.sort_custom(func(a, b): return a[0] < b[0])
	# 그림자 먼저
	for it in items:
		var o: Dictionary = it[2]
		if it[1] == 0:
			var big: bool = o.kind != "grunt"
			draw_shadow(o.pos, 14.0 if not big else 26.0)
		elif it[1] == 1:
			draw_unit_base(o)
	for it in items:
		match it[1]:
			0: draw_enemy(it[2])
			1: draw_unit(it[2])
			2: draw_corpse(it[2])
	for s in game.shots:
		draw_shot(s)
	for f in fx:
		draw_fx(f)
	for p in particles:
		var a: float = 1.0 - p.t / p.life
		var c: Color = p.col
		if p.get("twinkle", false) and int(p.t * 20) % 2 == 0:
			c = Color.WHITE
		var s: float = p.s
		draw_rect(Rect2(snap(p.p) - Vector2(s, s) * 0.5, Vector2(s, s)), Color(c.r, c.g, c.b, minf(1.0, a * 1.5)))
	for a in ambient:
		var c2: Color = AMBIENT_COL[chapter]
		var ap := snap(a.p)
		if chapter == 4:
			if int(clock * 2 + a.ph) % 3 == 0:
				draw_rect(Rect2(ap, Vector2(2, 2)), c2)
		else:
			draw_rect(Rect2(ap, Vector2(2, 2)), Color(c2.r, c2.g, c2.b, 0.7))
	# 선택 상자
	if game.dragging and game.drag_start.distance_to(game.drag_now) > 10:
		var rect := Rect2(game.drag_start, game.drag_now - game.drag_start).abs()
		draw_rect(rect, Color(0.5, 1, 0.6, 0.12))
		draw_rect(rect, Color("8cff9a"), false, 2.0)
	for t in texts:
		var k: float = t.t / t.life
		var col: Color = t.col
		col.a = 1.0 if k < 0.7 else (1.0 - k) / 0.3
		var size: int = t.size
		if t.get("pop", false) and t.t < 0.12:
			size = 36 if size >= 24 else 24
		P.text(self, t.p, t.s, size, col, 1, Color(0.11, 0.08, 0.15, col.a))

func snap(p: Vector2) -> Vector2:
	return Vector2(round(p.x / 2) * 2, round(p.y / 2) * 2)

func draw_shadow(p: Vector2, w: float) -> void:
	var c := Color(0.08, 0.05, 0.12, 0.35)
	var pp := snap(p)
	draw_rect(Rect2(pp + Vector2(-w * 0.5, -2), Vector2(w, 4)), c)
	draw_rect(Rect2(pp + Vector2(-w * 0.5 + 4, -4), Vector2(w - 8, 8)), c)

func draw_ellipse_outline(c: Vector2, rx: float, ry: float, col: Color, w: float = 2.0) -> void:
	var pts := PackedVector2Array()
	for i in range(33):
		var a := TAU * i / 32.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_polyline(pts, col, w)

func draw_dashed_ellipse(c: Vector2, r: float, col: Color) -> void:
	var n := int(r / 6)
	for i in range(n):
		if i % 2 == 0:
			var a := TAU * i / n + clock * 0.3
			var p := c + Vector2(cos(a) * r, sin(a) * r * 0.62)
			draw_rect(Rect2(snap(p), Vector2(4, 2)), col)

func draw_summon_circle() -> void:
	var c: Vector2 = game.SUMMON_POINT
	var pulse := 0.5 + 0.5 * sin(clock * 2.5)
	for i in range(12):
		var a := clock * 0.6 + TAU * i / 12.0
		var p := c + Vector2(cos(a) * 48, sin(a) * 25)
		draw_rect(Rect2(snap(p) - Vector2(2, 2), Vector2(4, 4)), Color(1, 0.85, 0.3, 0.5 + 0.4 * pulse))
	for i in range(6):
		var a2 := -clock * 0.9 + TAU * i / 6.0
		var p2 := c + Vector2(cos(a2) * 30, sin(a2) * 15)
		draw_rect(Rect2(snap(p2) - Vector2(2, 2), Vector2(4, 4)), Color(1, 1, 1, 0.35 + 0.3 * pulse))
	if game.state == "play" and game.gold >= R.SUMMON_COST and game.units.size() < game.MAX_UNITS:
		draw_rect(Rect2(snap(c) - Vector2(2, 30 + 4 * pulse), Vector2(4, 8)), Color(1, 0.9, 0.4, 0.4 * pulse))

func draw_gate() -> void:
	# 적 진입로의 화살표 깜빡임
	if game.state != "play":
		return
	var k := int(clock * 4) % 3
	for i in range(3):
		var a := 0.6 if i == k else 0.2
		var p := Vector2(20 + i * 16, game.PT)
		draw_rect(Rect2(p + Vector2(0, -6), Vector2(4, 4)), Color(1, 0.4, 0.3, a))
		draw_rect(Rect2(p + Vector2(4, -2), Vector2(4, 4)), Color(1, 0.4, 0.3, a))
		draw_rect(Rect2(p + Vector2(0, 2), Vector2(4, 4)), Color(1, 0.4, 0.3, a))

func unit_frame(u: Dictionary) -> String:
	if u.atk > 0:
		return "wind" if u.atk > 0.13 else "strike"
	if u.moving or (u.pos.distance_to(u.anchor) > 3 and u.order != "hold"):
		return "walk0" if int(u.walk * 8) % 2 == 0 else "walk1"
	return "idle0" if int((clock + u.phase) * 1.6) % 2 == 0 else "idle1"

func draw_unit_base(u: Dictionary) -> void:
	var p := snap(u.pos)
	draw_shadow(p, 22)
	var rank: int = u.rank
	var col := P.rank_color(rank)
	var selected: bool = game.selection.has(u.uid)
	if rank >= 1 or selected:
		var w := 30.0
		var c := col if not selected else Color("8cff9a")
		var a := 0.9 if selected else (0.55 + (0.3 * sin(clock * 4 + u.phase) if rank >= 3 else 0.0))
		c.a = a
		# 도트 타원 고리
		draw_rect(Rect2(p + Vector2(-w * 0.5 + 4, -6), Vector2(w - 8, 2)), c)
		draw_rect(Rect2(p + Vector2(-w * 0.5 + 4, 4), Vector2(w - 8, 2)), c)
		draw_rect(Rect2(p + Vector2(-w * 0.5, -4), Vector2(4, 8)), c)
		draw_rect(Rect2(p + Vector2(w * 0.5 - 4, -4), Vector2(4, 8)), c)
		if selected and rank >= 1:
			draw_rect(Rect2(p + Vector2(-w * 0.5 + 6, -2), Vector2(w - 12, 4)), Color(col.r, col.g, col.b, 0.5))

func draw_unit(u: Dictionary) -> void:
	var p := snap(u.pos)
	var rank: int = u.rank
	var lift := 0.0
	if u.born < 0.25:
		lift = (1.0 - u.born / 0.25) * 30.0
	# 높은 등급 오라
	if rank >= 3:
		var col := P.rank_color(rank)
		for i in range(3):
			var t := fmod(clock * 0.8 + i / 3.0 + u.phase, 1.0)
			var x := sin((u.phase + i) * 7.3) * 12
			draw_rect(Rect2(snap(p + Vector2(x, -t * 50)), Vector2(2, 2)), Color(col.r, col.g, col.b, 1.0 - t))
	var mod := Color.WHITE
	if u.haste > 0 and int(clock * 10) % 2 == 0:
		mod = Color(1.15, 1.1, 0.8)
	P.unit(self, u.id, p - Vector2(0, lift), unit_frame(u), 2, u.face < 0, mod)
	# 기력
	if rank >= 2:
		var k: float = u.mana / 100.0
		draw_rect(Rect2(p + Vector2(-14, 6), Vector2(28, 4)), Color("1d1526"))
		draw_rect(Rect2(p + Vector2(-12, 6), Vector2(round(24 * k / 2) * 2, 2)), Color("6ac8ff") if k < 0.95 else Color("ffffff"))
	if u.order == "hold":
		P.icon(self, "shield", p + Vector2(10, -62), 1)
	if u.focus >= 0 and u.order == "attack":
		P.icon(self, "target", p + Vector2(10, -62), 1)

func enemy_texture(e: Dictionary) -> Array:
	# [텍스처, 영역, 크기]
	if e.kind == "grunt":
		var f := int((clock + e.phase) * 6) % 2
		return [P.ENEMIES, Rect2(f * 64, e.sprite * 64, 64, 64), 32]
	var f2 := int((clock + e.phase) * 4) % 2
	var row: int = e.sprite
	return [P.BOSSES, Rect2(f2 * 96, row * 96, 96, 96), 48]

func draw_enemy(e: Dictionary) -> void:
	var t := enemy_texture(e)
	var size: int = t[2]
	var p := snap(e.pos)
	var bob := 0.0
	if e.stun <= 0:
		bob = -2.0 if int((clock + e.phase) * 6) % 2 == 0 else 0.0
	var feet := p + Vector2(0, bob)
	var dst := Rect2(feet - Vector2(size, (size - 2) * 2), Vector2(size, size) * 2)
	var mod := Color.WHITE
	if e.slow > 0:
		mod = Color(0.7, 0.85, 1.3)
	if e.burn > 0:
		mod = Color(1.3, 0.85, 0.7)
	if e.elite:
		var pulse := 0.5 + 0.5 * sin(clock * 6)
		draw_rect(Rect2(feet + Vector2(-16, -4), Vector2(32, 6)), Color(1, 0.2, 0.2, 0.25 + 0.2 * pulse))
	var flip: bool = e.dir < 0
	if flip:
		draw_set_transform(Vector2(feet.x * 2, 0), 0, Vector2(-1, 1))
	draw_texture_rect_region(t[0], dst, t[1], mod)
	if e.flash > 0:
		draw_texture_rect_region(t[0], dst, t[1], Color(4, 4, 4, 0.75))
	if flip:
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	if e.elite:
		P.icon(self, "skull", feet + Vector2(-6, -84), 1, Color(1, 0.5, 0.5))
	# 체력바
	var top := feet.y - size * 2 + (6 if size == 32 else 0)
	if e.kind != "grunt" or e.hp < e.max or e.elite:
		var w := 32.0 if size == 32 else 64.0
		var k: float = clampf(e.hp / e.max, 0, 1)
		var col := Color("ff5a4a") if e.kind != "side" else Color("ffb84a")
		if e.kind == "grunt":
			col = Color("8cdc5a") if k > 0.5 else (Color("f4c542") if k > 0.25 else Color("ff5a4a"))
		draw_rect(Rect2(feet.x - w * 0.5 - 2, top - 2, w + 4, 8), Color("1d1526"))
		draw_rect(Rect2(feet.x - w * 0.5, top, round(w * k / 2) * 2, 4), col)
	if e.kind == "side":
		var k2: float = e.timer / 45.0
		P.text(self, Vector2(feet.x, top - 26), "%d" % int(ceil(e.timer)), 20, Color("ffb84a") if k2 > 0.3 else Color("ff5a4a"), 1)
	if e.kind == "boss":
		P.icon(self, "crown", feet + Vector2(-12, top - feet.y - 30), 2)
	if e.stun > 0:
		for i in range(3):
			var a := clock * 6 + TAU * i / 3
			draw_rect(Rect2(snap(feet + Vector2(cos(a) * 14, -size * 2 + 6 + sin(a) * 4)), Vector2(4, 4)), Color("ffe066"))
	if e.burn > 0 and int(clock * 12 + e.phase) % 3 == 0:
		particles.append({"p": feet + Vector2(rnd.randf_range(-10, 10), -rnd.randf_range(6, 40)), "v": Vector2(0, -60), "life": 0.3, "t": 0.0, "col": Color("ffb43a"), "g": 0.0, "s": 4.0})
	if target_uid == e.uid and target_t < 0.8:
		var k3 := 1.0 - target_t / 0.8
		draw_ellipse_outline(feet, 20 + 10 * k3, 10 + 5 * k3, Color(1, 0.35, 0.3, k3), 2.0)

func draw_corpse(f: Dictionary) -> void:
	var k: float = f.t / f.life
	var e := {"kind": f.kind, "sprite": f.sprite, "phase": 0.0}
	var t := enemy_texture(e)
	var size: int = t[2]
	var feet: Vector2 = snap(f.p)
	var h: float = size * 2 * (1.0 - k * 0.6)
	var dst := Rect2(feet.x - size, feet.y - h, size * 2, h)
	draw_texture_rect_region(t[0], dst, t[1], Color(1.6, 1.6, 1.6, 1.0 - k))

func draw_shot(s: Dictionary) -> void:
	var p: Vector2 = snap(s.pos)
	match s.kind:
		"rapid":
			var dir: Vector2 = (s.last - s.pos).normalized()
			draw_line(p - dir * 12, p, Color("6e4826"), 2.0)
			draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color("ffffff"))
		"fire":
			draw_rect(Rect2(p - Vector2(6, 6), Vector2(12, 12)), Color("f0622a"))
			draw_rect(Rect2(p - Vector2(4, 4), Vector2(8, 8)), Color("ffb43a"))
			draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color("fff6a0"))
			if rnd.randf() < 0.6:
				particles.append({"p": p, "v": Vector2(rnd.randf_range(-20, 20), rnd.randf_range(-20, 20)), "life": 0.25, "t": 0.0, "col": Color("ffb43a"), "g": 0.0, "s": 4.0})
		"slow":
			draw_rect(Rect2(p - Vector2(4, 4), Vector2(8, 8)), Color("6ac8ff"))
			draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color("ffffff"))
		_:
			draw_rect(Rect2(p - Vector2(5, 5), Vector2(10, 10)), Color(s.col.r, s.col.g, s.col.b, 0.6))
			draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), Color("fff3a6"))

func draw_fx(f: Dictionary) -> void:
	var k: float = f.t / f.life
	match f.type:
		"summon":
			var col: Color = f.col
			var w: float = (1.0 - k) * (16 + f.rank * 6)
			col.a = 1.0 - k
			draw_rect(Rect2(snap(f.p) + Vector2(-w * 0.5, -360), Vector2(round(w / 2) * 2, 360)), Color(col.r, col.g, col.b, col.a * 0.55))
			draw_rect(Rect2(snap(f.p) + Vector2(-w * 0.25, -360), Vector2(round(w / 4) * 2, 360)), Color(1, 1, 1, col.a * 0.7))
			draw_ellipse_outline(f.p, 20 + 40 * k, (20 + 40 * k) * 0.5, col, 4.0)
		"ring":
			var c2: Color = f.col
			c2.a = 1.0 - k
			draw_ellipse_outline(f.p, f.r * (0.3 + 0.7 * k), f.r * (0.3 + 0.7 * k) * 0.55, c2, 4.0)
		"trail":
			var pos: Vector2 = f.from.lerp(f.p, k * k)
			draw_rect(Rect2(snap(pos) - Vector2(4, 24), Vector2(8, 8)), f.col)
			draw_rect(Rect2(snap(pos) - Vector2(2, 22), Vector2(4, 4)), Color.WHITE)
		"slash":
			var c3: Color = f.col
			c3.a = 1.0 - k
			var r: float = f.r
			var face: float = f.face
			var a0 := -1.4 + k * 0.6
			var pts := PackedVector2Array()
			for i in range(9):
				var a := a0 + i * 0.32
				pts.append(f.p + Vector2(cos(a) * r * face, sin(a) * r * 0.6))
			draw_polyline(pts, c3, 4.0)
			draw_polyline(pts, Color(1, 1, 1, c3.a), 2.0)
		"bolt":
			var c4: Color = f.col
			c4.a = 1.0 - k
			var pts2 := PackedVector2Array(f.pts)
			draw_polyline(pts2, c4, 6.0)
			draw_polyline(pts2, Color(1, 1, 1, 1.0 - k), 2.0)
		"fire":
			var r2: float = f.r * (0.4 + 0.6 * k)
			draw_ellipse_outline(f.p, r2, r2 * 0.5, Color(1, 0.6, 0.2, 1.0 - k), 6.0)
			draw_ellipse_outline(f.p, r2 * 0.7, r2 * 0.35, Color(1, 0.9, 0.5, 1.0 - k), 4.0)
		"stars":
			for i in range(3):
				var a2: float = f.t * 8 + TAU * i / 3
				draw_rect(Rect2(snap(f.p + Vector2(cos(a2) * 14, -64 + sin(a2) * 4)), Vector2(4, 4)), Color(1, 0.9, 0.3, 1.0 - k))
