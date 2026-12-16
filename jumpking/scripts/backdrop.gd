extends CanvasLayer
# 도트 시차 배경: 구역마다 먼 층·가까운 층, 떠다니는 구름. 화면 좌표로 그린다.

var game
var canvas: Node2D
var cam := Vector2(480, 270)
var alt := 0.0
var zoom := 1.0
var t := 0.0
var far_tex: Array[Texture2D] = []
var mid_tex: Array[Texture2D] = []
const CLOUDS = preload("res://art/clouds.png")
var clouds: Array = []

class Painter extends Node2D:
	var owner_bd
	func _draw() -> void:
		owner_bd.paint(self)

func _ready() -> void:
	layer = -10
	for z in 5:
		far_tex.append(load("res://art/bg%d_far.png" % z))
		mid_tex.append(load("res://art/bg%d_mid.png" % z))
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for i in 34:
		clouds.append({"y": rng.randf_range(-7000.0, 250.0), "x": rng.randf_range(0.0, 1200.0), "v": rng.randf_range(6.0, 16.0), "k": rng.randi() % 3, "p": rng.randf_range(0.35, 0.6)})
	canvas = Painter.new()
	canvas.owner_bd = self
	add_child(canvas)

func update_view(c: Vector2, a: float, _view_h: float) -> void:
	cam = c
	alt = a
	var vp := get_viewport()
	var c2 := vp.get_camera_2d()
	zoom = c2.zoom.x if c2 else 1.0
	canvas.queue_redraw()

func _process(delta: float) -> void:
	t += delta

func anchor(z: int) -> float:
	return 450.0 - z * 1680.0 - 270.0

func paint(ci: Node2D) -> void:
	var vs := get_viewport().get_visible_rect().size
	var s := zoom * 2.0  # 1도트의 화면 크기
	var x0 := vs.x * 0.5 - 480.0 * zoom
	# 떠다니는 구름 (4구역 밤하늘에서는 어둡게)
	for cl in clouds:
		var sy := vs.y * 0.5 + (float(cl.y) - cam.y) * float(cl.p) * zoom
		if sy < -60.0 or sy > vs.y + 20.0:
			continue
		var w := 64.0 * s
		var span := 960.0 * zoom + w
		var sx := fposmod(float(cl.x) + t * float(cl.v), span / zoom) * zoom - w + x0
		var a := clampf(1.0 - (alt - 3.0), 0.25, 1.0)
		var col := Color(1, 1, 1, 0.85 * a) if alt < 3.5 else Color(0.55, 0.5, 0.85, 0.5)
		ci.draw_texture_rect_region(CLOUDS, Rect2(roundf(sx), roundf(sy), w, 24.0 * s), Rect2(int(cl.k) * 64, 0, 64, 24), col)
	for z in 5:
		var w := clampf(1.0 - absf(alt - z), 0.0, 1.0)
		if w <= 0.01:
			continue
		var off := maxf(0.0, anchor(z) - cam.y)
		var col := Color(1, 1, 1, w)
		var fy := vs.y + 30.0 * zoom + off * 0.08 * zoom - 200.0 * s
		ci.draw_texture_rect(far_tex[z], Rect2(x0, roundf(fy), 480.0 * s, 200.0 * s), false, col)
		var my := vs.y + 40.0 * zoom + off * 0.2 * zoom - 200.0 * s
		ci.draw_texture_rect(mid_tex[z], Rect2(x0, roundf(my), 480.0 * s, 200.0 * s), false, col)
