extends Node
## 화면 맞춤: 게임(1280×800 고정 배치)을 SubViewport에 그리고, 창 크기에 맞춰 키워 가운데 놓는다.
## 창이 세로(폰을 세로로 든 상태)면 90° 돌려서 화면을 꽉 채운다. 입력은 같은 변환을 거꾸로 해서 넘긴다.
## 테스트는 main.tscn을 바로 쓰므로 이 파일과 무관하다.

const BASE := Vector2(1280, 800)

var vp: SubViewport
var view: Sprite2D
var rotated := false
var allow_rotate := true   # 게임 페이지의 '화면 돌리기' 버튼 (localStorage 'tk.rotate', '0'이면 끔)
var check_t := 0.0

func _read_allow_rotate() -> bool:
	if not OS.has_feature("web"):
		return true
	var v = JavaScriptBridge.eval("(function(){try{return localStorage.getItem('tk.rotate')!=='0'}catch(e){return true}})()", true)
	return v != false

func _process(dt: float) -> void:
	check_t -= dt
	if check_t > 0.0:
		return
	check_t = 0.5
	var a := _read_allow_rotate()
	if a != allow_rotate:
		allow_rotate = a
		_layout()

func _ready() -> void:
	var win := get_window()
	win.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	vp = SubViewport.new()
	vp.size_2d_override = Vector2i(BASE)
	vp.size_2d_override_stretch = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.handle_input_locally = true
	add_child(vp)
	vp.add_child(load("res://main.tscn").instantiate())
	view = Sprite2D.new()
	view.texture = vp.get_texture()
	view.centered = true
	add_child(view)
	allow_rotate = _read_allow_rotate()
	win.size_changed.connect(_layout)
	_layout()

func _layout() -> void:
	var screen := Vector2(get_window().size)
	if screen.x <= 0 or screen.y <= 0:
		return
	rotated = allow_rotate and screen.y > screen.x * 1.05
	var fit := screen if not rotated else Vector2(screen.y, screen.x)
	var s: float = minf(fit.x / BASE.x, fit.y / BASE.y)
	# 화면에 보일 크기 그대로 그려서 글자·도트가 흐려지지 않게 한다
	var px := Vector2i(maxi(1, roundi(BASE.x * s)), maxi(1, roundi(BASE.y * s)))
	vp.size = px
	vp.oversampling_override = s
	view.position = (screen / 2.0).round()
	view.rotation = PI / 2.0 if rotated else 0.0
	view.scale = Vector2.ONE

func _input(event: InputEvent) -> void:
	# 화면 좌표 → 스프라이트 안 좌표(가운데가 0) → SubViewport 픽셀 좌표
	var xf := Transform2D(0.0, Vector2(vp.size) / 2.0) * view.get_global_transform().affine_inverse()
	vp.push_input(event.xformed_by(xf))
	get_viewport().set_input_as_handled()
