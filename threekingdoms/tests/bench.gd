extends SceneTree
# 성능 측정: 자리 N개, 장수 가득, 적 많을 때 시뮬레이션 한 번(1/60초)에 걸리는 시간
const R = preload("res://scripts/roster.gd")
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 else 2
	var list: Array = []
	for i in range(n):
		list.append({"seat": i, "name": "p%d" % i})
	var g = load("res://main.tscn").instantiate()
	g.persist = false
	root.add_child(g)
	g.set_process(false)
	g.start_multi(5, 1, list, 0)
	var ids := [24, 31, 9, 1, 7, 16, 11, 26, 300, 15, 202, 37]
	for s in g.active:
		g.switch_seat(s)
		for k in range(50):
			var p: Vector2 = g.free_spot()
			g.add_unit(ids[k % ids.size()], p, p)
		g.switch_seat(g.local_seat)
	g.wave = 18
	for s in g.active:
		for k in range(70):
			var e: Dictionary = g.spawn_enemy("grunt", 0, s)
			e.d = k * 40.0
			e.hp *= 50
			e.max = e.hp
	if args.size() > 1 and args[1] == "nofx":
		g.fields = []
		g.hud = null
	for i in range(60):
		g.step(1.0 / 60.0)
	var t0 := Time.get_ticks_usec()
	var steps := 300
	for i in range(steps):
		g.step(1.0 / 60.0)
	var us := (Time.get_ticks_usec() - t0) / float(steps)
	var tw := 0
	var te := 0
	var tu := 0
	var ts := 0
	var tsep := 0
	for i in range(100):
		var a := Time.get_ticks_usec()
		g.update_wave(1.0 / 60.0)
		var b := Time.get_ticks_usec()
		g.update_enemies(1.0 / 60.0)
		var c := Time.get_ticks_usec()
		var all: Array = g.enemies
		g.enemies_all = all
		g.seat_phase = true
		for st in g.active:
			g.switch_seat(st)
			g.enemies = all.filter(func(e): return e.q == st)
			var d := Time.get_ticks_usec()
			g.update_units(1.0 / 60.0)
			var e2 := Time.get_ticks_usec()
			g.update_shots(1.0 / 60.0)
			var f2 := Time.get_ticks_usec()
			tu += e2 - d
			ts += f2 - e2
			g.enemies = all
		g.seat_phase = false
		g.switch_seat(g.local_seat)
		g.cleanup()
		tw += b - a
		te += c - b
	print("wave %d enemies %d units %d shots %d (us/step)" % [tw / 100, te / 100, tu / 100, ts / 100])
	print("seats=%d units=%d enemies=%d step=%.0fus (%.1f%% of a 60fps frame)" % [n, n * 50, g.enemies.size(), us, us / 16666.0 * 100])
	quit()
