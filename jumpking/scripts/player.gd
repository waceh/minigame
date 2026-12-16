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
				spawn_particles(8, Color("ffd78a"), 1.0)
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
		spawn_particles(10, Color("a7d5cf"), 1.2)
		landed.emit(landing_squash)
	was_on_floor = is_on_floor()
	if not is_on_floor() and absf(velocity.y) > 80.0:
		trail_timer += delta
		if trail_timer >= 0.055:
			trail_timer = 0.0
			spawn_particles(1, Color("f7c76a"), 0.4)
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

func _draw() -> void:
	for particle: Dictionary in particles:
		var particle_color: Color = particle["color"]
		particle_color.a = minf(1.0, float(particle["life"]) * 2.2)
		draw_circle(to_local(Vector2(particle["position"])), float(particle["radius"]), particle_color)
	if stun > 0.0 and is_on_floor():
		draw_splat()
		return
	var charge_ratio: float = charge_time / JumpMath.MAX_CHARGE
	var compression := 6.0 * charge_ratio
	# 그림자
	if shadow_dist >= 0.0:
		var k := clampf(1.0 - shadow_dist / 320.0, 0.0, 1.0)
		var sw := 13.0 * (0.4 + 0.6 * k) + compression * 0.6
		var sy := 15.0 + shadow_dist
		var pts := PackedVector2Array()
		for i in 16:
			var a := TAU * i / 16.0
			pts.append(Vector2(cos(a) * sw, sy + sin(a) * sw * 0.28))
		draw_colored_polygon(pts, Color(0, 0, 0, 0.28 * k))
	# 빠르게 떨어질 때 속도선
	if fall_speed > 520.0:
		var a2 := clampf((fall_speed - 520.0) / 400.0, 0.0, 1.0) * 0.5
		for i in 4:
			var x := -14.0 + i * 9.0 + sin(effect_time * 40.0 + i) * 2.0
			draw_line(Vector2(x, -30.0 - i % 2 * 6.0), Vector2(x, -52.0 - i % 2 * 10.0), Color(1, 1, 1, a2), 1.5)
	if charging:
		var pulse := 0.5 + 0.5 * sin(effect_time * 12.0)
		var full := charge_ratio >= 0.999
		draw_circle(Vector2.ZERO, 22.0 + pulse * 3.0, Color(1.0, 0.8, 0.35, 0.08 + charge_ratio * 0.16))
		# 충전 링
		draw_arc(Vector2(0, 2), 25, -PI / 2, -PI / 2 + TAU * charge_ratio, 32, Color(1, 0.84, 0.43, 0.25), 6)
		draw_arc(Vector2(0, 2), 25, -PI / 2, -PI / 2 + TAU * charge_ratio, 32, Color("fff0b0") if full else Color("ffd56d"), 2.5)
		if full:
			draw_arc(Vector2(0, 2), 28 + pulse * 3.0, 0, TAU, 32, Color(1, 0.95, 0.7, 0.5 * pulse), 1.5)
		# 모이는 빛 알갱이
		for i in 5:
			var ph := fmod(effect_time * 1.6 + i * 0.2, 1.0)
			var ang := i * 1.256 + effect_time
			draw_circle(Vector2.from_angle(ang) * (34.0 * (1.0 - ph)) + Vector2(0, 2), 1.6, Color(1, 0.9, 0.6, ph * charge_ratio))
	if launch_flash > 0.0:
		draw_circle(Vector2(0, 8), 24.0 + (1.0 - launch_flash) * 10.0, Color(1.0, 0.86, 0.52, launch_flash * 0.22))
	if impact_ring > 0.0:
		draw_arc(Vector2(0, 14), 18.0 + (1.0 - impact_ring) * 28.0, 0.0, TAU, 32, Color(0.65, 0.9, 0.9, impact_ring * 0.7), 2.0)
	var head_y := -4.0 + compression + landing_squash * 3.0 - launch_flash * 5.0
	var fur := Color("d99052")
	var cream := Color("fff0d6")
	var outline := Color("70452e")
	var eyes := Color("211c1b")
	var face_x := facing * 2.0
	var expression := _expression_state()
	var walking := is_on_floor() and absf(velocity.x) > 5.0 and not charging
	if walking:
		head_y -= absf(sin(effect_time * 14.0)) * 2.0
	if charging and charge_ratio >= 0.999:
		head_y += sin(effect_time * 60.0) * 0.6
	var tail_x := -facing * (14.0 + sin(effect_time * 3.0) * 1.5)
	var tail_lift := sin(effect_time * 3.0) * 2.0 - (velocity.y * 0.006 if not is_on_floor() else 0.0)
	draw_circle(Vector2(tail_x, head_y + 7 + tail_lift * 0.3), 7.5, outline)
	draw_circle(Vector2(tail_x - facing * 3, head_y + 2 + tail_lift), 6.0, outline)
	draw_circle(Vector2(tail_x, head_y + 6 + tail_lift * 0.3), 6.0, fur)
	draw_circle(Vector2(tail_x - facing * 3, head_y + 2 + tail_lift), 4.8, fur)
	draw_circle(Vector2(tail_x - facing * 5, head_y - 1 + tail_lift), 3.0, cream)
	draw_circle(Vector2(0, head_y + 8), 12.5, outline)
	draw_circle(Vector2(0, head_y + 7), 11.5, fur)
	draw_circle(Vector2(0, head_y + 9), 7.0, cream)
	for side in [-1.0, 1.0]:
		var ear := PackedVector2Array([Vector2(side * 5, head_y - 10), Vector2(side * 10, head_y - 22), Vector2(side * 13, head_y - 8)])
		draw_colored_polygon(ear, outline)
		var inner_ear := PackedVector2Array([Vector2(side * 7, head_y - 11), Vector2(side * 10, head_y - 18), Vector2(side * 11, head_y - 10)])
		draw_colored_polygon(inner_ear, Color("f1b59c"))
	draw_circle(Vector2(0, head_y - 2), 12.5, outline)
	draw_circle(Vector2(0, head_y - 2), 11.5, fur)
	draw_circle(Vector2(face_x - facing * 4, head_y + 2), 5.5, cream)
	draw_circle(Vector2(face_x + facing * 4, head_y + 3), 6.5, cream)
	draw_circle(Vector2(face_x + facing * 2, head_y + 5), 5.0, cream)
	var near_eye := Vector2(facing * 5, head_y - 5)
	var far_eye := Vector2(-facing * 5, head_y - 5)
	var mouth := Vector2(face_x + facing * 4, head_y + 7)
	if expression == "jumping":
		draw_arc(near_eye + Vector2(0, 1), 2.3, PI, TAU, 8, eyes, 1.5)
		draw_arc(far_eye + Vector2(0, 1), 2.3, PI, TAU, 8, eyes, 1.5)
		draw_circle(Vector2(face_x - facing * 6, head_y + 3), 1.4, Color("f2a5a0"))
		draw_circle(mouth, 1.9, Color("5a2a24"))
		draw_circle(mouth + Vector2(0, 0.8), 1.0, Color("f19c9c"))
	elif expression == "falling":
		for eye in [near_eye, far_eye]:
			draw_line(eye + Vector2(-2, -1), eye + Vector2(2, 1), eyes, 1.7)
			draw_line(eye + Vector2(-2, 1), eye + Vector2(2, -1), eyes, 1.7)
		draw_line(mouth + Vector2(-3, 0), mouth + Vector2(-1, -1), eyes, 1.5)
		draw_line(mouth + Vector2(-1, -1), mouth + Vector2(1, 1), eyes, 1.5)
		draw_line(mouth + Vector2(1, 1), mouth + Vector2(3, 0), eyes, 1.5)
	elif blink_t < 0.0:
		draw_line(near_eye + Vector2(-2, 0), near_eye + Vector2(2, 0), eyes, 1.4)
		draw_line(far_eye + Vector2(-2, 0), far_eye + Vector2(2, 0), eyes, 1.4)
		draw_line(mouth + Vector2(-2, 0), mouth + Vector2(2, 0), eyes, 1.0)
	else:
		draw_circle(near_eye, 2.0, eyes)
		draw_circle(far_eye, 2.0, eyes)
		draw_circle(near_eye + Vector2(facing * 0.5, -0.7), 0.7, Color.WHITE)
		draw_circle(far_eye + Vector2(facing * 0.5, -0.7), 0.7, Color.WHITE)
		draw_line(mouth + Vector2(-2, 0), mouth, eyes, 1.0)
		draw_line(mouth, mouth + Vector2(2, 0), eyes, 1.0)
	draw_circle(Vector2(face_x + facing * 7, head_y + 2), 1.7, eyes)
	draw_circle(Vector2(face_x + facing * 6.6, head_y + 1.4), 0.6, Color(1, 1, 1, 0.6))
	for side in [-1.0, 1.0]:
		var step := sin(effect_time * 14.0 + (0.0 if side < 0 else PI)) * 2.0 if walking else 0.0
		var foot := Vector2(side * 6 + step * facing * 0.5, 12 + compression * 0.3 - maxf(0.0, step))
		draw_circle(foot, 4.0, outline)
		draw_circle(foot + Vector2(0, -1), 3.5, cream)
	# 볼 홍조
	draw_circle(Vector2(face_x + facing * 9, head_y + 1), 1.8, Color(1, 0.55, 0.55, 0.35))

# 크게 떨어진 뒤: 납작 엎어진 콩이와 머리 위를 도는 별
func draw_splat() -> void:
	var fur := Color("d99052")
	var cream := Color("fff0d6")
	var outline := Color("70452e")
	var eyes := Color("211c1b")
	var k := clampf(stun / 0.85, 0.0, 1.0)
	var flat := 0.55 + 0.45 * (1.0 - k)  # 일어나면서 점점 둥글어짐
	var by := 15.0 - 9.0 * flat
	draw_colored_polygon(_ell(Vector2(0, 15), 18, 3), Color(0, 0, 0, 0.25))
	# 꼬리 (축 늘어짐)
	draw_colored_polygon(_ell(Vector2(-facing * 17, 12), 8, 4), outline)
	draw_colored_polygon(_ell(Vector2(-facing * 17, 11.5), 7, 3.2), fur)
	draw_colored_polygon(_ell(Vector2(-facing * 22, 11.5), 3, 2.4), cream)
	# 몸
	draw_colored_polygon(_ell(Vector2(-facing * 3, by + 2), 14, 7 * flat + 1), outline)
	draw_colored_polygon(_ell(Vector2(-facing * 3, by + 1.5), 13, 6 * flat + 1), fur)
	# 머리 (땅에 얼굴 박음)
	var hp := Vector2(facing * 10, by + 1)
	draw_colored_polygon(_ell(hp, 11, 8 * flat + 1), outline)
	draw_colored_polygon(_ell(hp, 10, 7 * flat + 1), fur)
	for side in [-1.0, 1.0]:
		var e := hp + Vector2(side * 6, -5 * flat)
		draw_colored_polygon(PackedVector2Array([e, e + Vector2(side * 7, -4 * flat - 2), e + Vector2(side * 2, 3)]), outline)
	# 꼭 감은 눈 (> <)
	var eye := hp + Vector2(facing * 3, -1)
	draw_line(eye + Vector2(-2, -1.5), eye + Vector2(0, 0), eyes, 1.4)
	draw_line(eye + Vector2(0, 0), eye + Vector2(-2, 1.5), eyes, 1.4)
	draw_circle(hp + Vector2(facing * 9, 2), 1.6, eyes)
	# 다리 (뻗음)
	for side in [-1.0, 1.0]:
		draw_circle(Vector2(-facing * 3 + side * 9, 14), 3.2, outline)
		draw_circle(Vector2(-facing * 3 + side * 9, 13.5), 2.6, cream)
	# 도는 별
	for i in 3:
		var a := effect_time * 5.0 + i * TAU / 3.0
		var c := hp + Vector2(cos(a) * 13, -14 + sin(a) * 4)
		var pts := PackedVector2Array()
		for j in 10:
			pts.append(c + Vector2.from_angle(-PI / 2 + j * TAU / 10) * (3.6 if j % 2 == 0 else 1.5))
		draw_colored_polygon(pts, Color(1, 0.88, 0.4, 0.95 if sin(a) > -0.3 else 0.5))

func _ell(c: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 16:
		var a := TAU * i / 16.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return pts
