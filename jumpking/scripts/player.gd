extends CharacterBody2D

signal launched
signal landed(strength: float)

const JumpMath = preload("res://scripts/jump_math.gd")
const GRAVITY := 1150.0
const WALK_SPEED := 145.0
const JUMP_HORIZONTAL_SPEED := 195.0

var charge_time := 0.0
var charging := false
var facing := 1.0
var effect_time := 0.0
var launch_flash := 0.0
var landing_squash := 0.0
var impact_ring := 0.0
var trail_timer := 0.0
var was_on_floor := false
var particles: Array[Dictionary] = []
var shadow_dist := -1.0
var blink_t := 2.0
var fall_speed := 0.0
var stun := 0.0  # 크게 떨어진 뒤 엎어져 있는 시간

func _ready() -> void:
	var shape := RectangleShape2D.new()
	shape.size = Vector2(24, 30)
	var collision := CollisionShape2D.new()
	collision.shape = shape
	add_child(collision)

func _physics_process(delta: float) -> void:
	effect_time += delta
	launch_flash = move_toward(launch_flash, 0.0, delta * 2.5)
	landing_squash = move_toward(landing_squash, 0.0, delta * 2.0)
	impact_ring = move_toward(impact_ring, 0.0, delta * 2.2)
	update_particles(delta)
	var direction := Input.get_axis("move_left", "move_right")
	if stun > 0.0:
		stun = maxf(0.0, stun - delta)
		direction = 0.0
		charging = false
		charge_time = 0.0
	if is_on_floor() and stun > 0.0:
		velocity.x = 0.0
	elif is_on_floor():
		if Input.is_action_just_pressed("jump"):
			charging = true
			charge_time = 0.0
		if charging:
			velocity.x = 0.0
			if direction != 0.0:
				facing = signf(direction)
			if Input.is_action_pressed("jump"):
				charge_time = minf(charge_time + delta, JumpMath.MAX_CHARGE)
			else:
				velocity.y = -JumpMath.launch_speed(charge_time)
				velocity.x = facing * JUMP_HORIZONTAL_SPEED
				launch_flash = 1.0
				spawn_particles(8, Color("fff4dc"), 0.9)
				launched.emit()
				charging = false
				charge_time = 0.0
		else:
			velocity.x = direction * WALK_SPEED
			if direction != 0.0:
				facing = signf(direction)
	else:
		velocity.y += GRAVITY * delta
		charging = false
		charge_time = 0.0

	var incoming_x := velocity.x
	var incoming_y := velocity.y
	move_and_slide()
	if is_on_floor() and not was_on_floor and incoming_y > 180.0:
		landing_squash = minf(1.0, incoming_y / 750.0)
		impact_ring = 1.0
		spawn_particles(10, Color("f0e6d0"), 1.1)
		landed.emit(landing_squash)
	was_on_floor = is_on_floor()
	if not is_on_floor() and absf(velocity.y) > 80.0:
		trail_timer += delta
		if trail_timer >= 0.055:
			trail_timer = 0.0
			pass
	if is_on_wall() and not is_on_floor():
		for i in get_slide_collision_count():
			if absf(get_slide_collision(i).get_normal().x) > 0.6:
				velocity.x = -incoming_x * 0.35
				spawn_particles(6, Color("b2c7e5"), 0.8)
				break
	# 발밑 그림자: 아래 발판까지 거리
	shadow_dist = -1.0
	var space := get_world_2d().direct_space_state
	if space:
		var q := PhysicsRayQueryParameters2D.create(global_position + Vector2(0, 14), global_position + Vector2(0, 340))
		q.exclude = [get_rid()]
		var hit := space.intersect_ray(q)
		if hit:
			shadow_dist = float(hit.position.y) - (global_position.y + 15.0)
	fall_speed = velocity.y if not is_on_floor() else 0.0
	if is_on_floor() and absf(velocity.x) > 5.0:
		walk_dust += delta
		if walk_dust > 0.18:
			walk_dust = 0.0
			spawn_particles(1, Color(1, 1, 1, 0.7), 0.25)
	blink_t -= delta
	if blink_t < -0.12:
		blink_t = randf_range(2.0, 4.5)
	position.x = clampf(position.x, 12.0, 948.0)
	if position.x <= 12.0 or position.x >= 948.0:
		velocity.x = 0.0
	queue_redraw()

func spawn_particles(count: int, color: Color, force: float) -> void:
	for i in count:
		particles.append({
			"position": global_position + Vector2(randf_range(-8.0, 8.0), 13.0),
			"velocity": Vector2(randf_range(-100.0, 100.0), randf_range(-170.0, -45.0)) * force,
			"life": randf_range(0.3, 0.55),
			"radius": randf_range(1.5, 3.5),
			"color": color
		})
	while particles.size() > 60:
		particles.remove_at(0)

func update_particles(delta: float) -> void:
	for i in range(particles.size() - 1, -1, -1):
		var particle: Dictionary = particles[i]
		particle["life"] = float(particle["life"]) - delta
		if particle["life"] <= 0.0:
			particles.remove_at(i)
			continue
		particle["position"] = Vector2(particle["position"]) + Vector2(particle["velocity"]) * delta
		particle["velocity"] = Vector2(particle["velocity"]) + Vector2(0.0, 220.0) * delta
		particles[i] = particle

func _expression_state() -> String:
	if landing_squash > 0.1 or velocity.y > 60.0:
		return "falling"
	if charging or velocity.y < -60.0:
		return "jumping"
	return "neutral"

# ───────────────────────── 그리기 (도트: 1도트 = 2px) ─────────────────────────
const FOX_TEX = preload("res://art/fox.png")
const FRAME := {"idle": 0, "blink": 1, "walk1": 2, "walk2": 3, "crouch": 4, "charged": 5, "jump": 6, "fall": 7, "land": 8, "splat": 9, "cheer": 10, "look_up": 11}
const GAUGE_COLS := [Color("7ee06a"), Color("b4e84a"), Color("ffe04a"), Color("ffb030"), Color("ff7a30"), Color("ff4a4a")]
var show_guide := true
var cheer := false
var peeking := false
var walk_dust := 0.0

func frame_name() -> String:
	if cheer:
		return "cheer" if fmod(effect_time, 0.6) < 0.45 else "jump"
	if stun > 0.0 and is_on_floor():
		return "splat"
	if charging:
		return "charged" if charge_time >= JumpMath.MAX_CHARGE - 0.001 else "crouch"
	if not is_on_floor():
		return "jump" if velocity.y < 80.0 else "fall"
	if landing_squash > 0.25:
		return "land"
	if absf(velocity.x) > 5.0:
		return "walk1" if fmod(effect_time, 0.24) < 0.12 else "walk2"
	if peeking:
		return "look_up"
	if blink_t < 0.0:
		return "blink"
	return "idle"

func px(v: Vector2) -> Vector2:
	return Vector2(roundf(v.x / 2.0) * 2.0, roundf(v.y / 2.0) * 2.0)

func _draw() -> void:
	# 먼지·반짝이 (네모 도트)
	for particle: Dictionary in particles:
		var c: Color = particle["color"]
		c.a = minf(1.0, float(particle["life"]) * 3.0)
		var sz := 4.0 if float(particle["radius"]) > 2.5 else 2.0
		draw_rect(Rect2(px(to_local(Vector2(particle["position"]))), Vector2(sz, sz)), c)
	var ratio: float = charge_time / JumpMath.MAX_CHARGE
	# 발밑 그림자: 가까울수록 진하고 넓다
	if shadow_dist >= 0.0 and shadow_dist < 330.0:
		var k := clampf(1.0 - shadow_dist / 330.0, 0.0, 1.0)
		var hw := roundf((6.0 + 6.0 * k) / 2.0) * 2.0
		var sy := roundf((15.0 + shadow_dist) / 2.0) * 2.0
		var col := Color(0.08, 0.04, 0.12, 0.18 + 0.2 * k)
		draw_rect(Rect2(-hw, sy - 2, hw * 2, 2), col)
		draw_rect(Rect2(-hw + 2, sy, hw * 2 - 4, 2), col)
	# 점프 가이드 (캐주얼): 정점까지와 조금 더
	if charging and show_guide:
		var vy := JumpMath.launch_speed(charge_time)
		var apex := vy / GRAVITY
		var t := 0.06
		var i := 0
		while t < apex + 0.22:
			var p := Vector2(facing * JUMP_HORIZONTAL_SPEED * t, -vy * t + 0.5 * GRAVITY * t * t)
			if absf(position.x + p.x - 480.0) > 470.0:
				break
			var a := clampf(1.15 - (t / (apex + 0.22)), 0.2, 1.0)
			var sz := 4.0 if i % 2 == 0 else 2.0
			var q := px(p) - Vector2(sz, sz) * 0.5
			draw_rect(Rect2(q - Vector2(2, 2), Vector2(sz + 4, sz + 4)), Color(0.16, 0.09, 0.14, a * 0.7))
			draw_rect(Rect2(q, Vector2(sz, sz)), Color(1, 1, 1, a))
			t += 0.05
			i += 1
	# 몸: 스쿼시·스트레치는 발을 기준으로
	var sx := 1.0
	var sy2 := 1.0
	if charging:
		sx = 1.0 + 0.08 * ratio
		sy2 = 1.0 - 0.1 * ratio
	elif not is_on_floor() and velocity.y < -250.0:
		sx = 0.9
		sy2 = 1.12
	elif landing_squash > 0.0:
		sx = 1.0 + 0.22 * landing_squash
		sy2 = 1.0 - 0.2 * landing_squash
	var shake := Vector2.ZERO
	if charging and ratio >= 0.999:
		shake.x = 2.0 if fmod(effect_time, 0.08) < 0.04 else 0.0
	var flip := -1.0 if facing < 0.0 else 1.0
	draw_set_transform(Vector2(shake.x * flip, 15.0 * (1.0 - sy2)), 0.0, Vector2(sx * flip, sy2))
	var f: int = FRAME[frame_name()]
	draw_texture_rect_region(FOX_TEX, Rect2(-20, -21, 40, 36), Rect2(f * 20, 0, 20, 18))
	draw_set_transform(Vector2.ZERO)
	# 엎어졌을 때 도는 별
	if stun > 0.0 and is_on_floor():
		for i2 in 3:
			var ang := effect_time * 6.0 + i2 * TAU / 3.0
			var c2 := px(Vector2(facing * 6 + cos(ang) * 14.0, -2 + sin(ang) * 4.0))
			var col2 := Color("ffe04a") if sin(ang) > -0.2 else Color(1, 0.88, 0.3, 0.5)
			draw_rect(Rect2(c2 - Vector2(1, 3), Vector2(2, 6)), col2)
			draw_rect(Rect2(c2 - Vector2(3, 1), Vector2(6, 2)), col2)
	# 충전 게이지: 머리 위 6칸 도트 막대
	if charging:
		var n := 6
		var filled := int(ceil(ratio * n - 0.001))
		var bw := 6.0 * n + 2.0
		var top := Vector2(-bw * 0.5, -34.0)
		draw_rect(Rect2(top - Vector2(2, 2), Vector2(bw + 4, 10)), Color("2a1824"))
		draw_rect(Rect2(top, Vector2(bw, 6)), Color("4a3a52"))
		var full := ratio >= 0.999
		var flash := full and fmod(effect_time, 0.16) < 0.08
		for k in filled:
			var col3: Color = Color.WHITE if flash else GAUGE_COLS[k]
			draw_rect(Rect2(top + Vector2(2 + k * 6, 0), Vector2(4, 4)), col3)
			draw_rect(Rect2(top + Vector2(2 + k * 6, 4), Vector2(4, 2)), col3.darkened(0.3))
		if full:
			draw_rect(Rect2(top + Vector2(bw + 4, -2), Vector2(4, 10)), Color("2a1824"))
			draw_rect(Rect2(top + Vector2(bw + 6, 0), Vector2(2, 4)), Color.WHITE if flash else Color("ffe04a"))
			draw_rect(Rect2(top + Vector2(bw + 6, 6) - Vector2(0, 2), Vector2(2, 2)), Color("ffe04a"))
