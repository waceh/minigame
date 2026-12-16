extends CanvasLayer
# 도트 하늘: 높이(alt 0~4)에 따라 색이 바뀌는 계단식 그라데이션 + 디더링 + 별

const SKY_TOP := [Color("5ab4e8"), Color("6a4a8a"), Color("4aa0f0"), Color("3a5aa0"), Color("0c0a26")]
const SKY_BOT := [Color("c8f0f0"), Color("ffb07a"), Color("e4f4ff"), Color("bfe8f8"), Color("4a2a72")]

const CODE := """
shader_type canvas_item;
uniform vec3 top_col;
uniform vec3 bot_col;
uniform float px = 2.0;
uniform float stars = 0.0;
uniform float cam_y = 0.0;
uniform float time = 0.0;
float bayer(vec2 p) {
	int x = int(mod(p.x, 4.0));
	int y = int(mod(p.y, 4.0));
	int i = x + y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[i] + 0.5) / 16.0;
}
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	vec2 cell = floor(FRAGCOORD.xy / px);
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE / px;
	float t = clamp(cell.y / res.y, 0.0, 1.0);
	float bands = 9.0;
	float b = t * bands;
	float f = fract(b);
	float level = floor(b) + step(bayer(cell), f);
	vec3 col = mix(top_col, bot_col, pow(level / bands, 1.1));
	// 별: 화면보다 느리게 움직인다
	if (stars > 0.0) {
		vec2 sc = vec2(cell.x, cell.y + floor(cam_y * 0.05 / px));
		float h = hash(sc);
		if (h > 0.9965) {
			float tw = 0.6 + 0.4 * sin(time * (2.0 + h * 40.0) + h * 100.0);
			col = mix(col, vec3(1.0, 0.97, 0.85), stars * tw * (1.0 - t * 0.6));
		}
	}
	COLOR = vec4(col, 1.0);
}
"""

var mat: ShaderMaterial
var t := 0.0

func _ready() -> void:
	layer = -20
	var r := ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = CODE
	mat = ShaderMaterial.new()
	mat.shader = sh
	r.material = mat
	add_child(r)
	set_view(0.0, 270.0)

func _process(delta: float) -> void:
	t += delta
	mat.set_shader_parameter("time", t)

func set_view(alt: float, cy: float, screen_px := 2.0) -> void:
	var i := clampi(int(floor(alt)), 0, 4)
	var j := mini(i + 1, 4)
	var k := alt - i
	var top: Color = SKY_TOP[i].lerp(SKY_TOP[j], k)
	var bot: Color = SKY_BOT[i].lerp(SKY_BOT[j], k)
	mat.set_shader_parameter("top_col", Vector3(top.r, top.g, top.b))
	mat.set_shader_parameter("bot_col", Vector3(bot.r, bot.g, bot.b))
	mat.set_shader_parameter("stars", clampf(alt - 3.0, 0.0, 1.0) + clampf(alt - 0.6, 0.0, 0.4) * 0.0)
	mat.set_shader_parameter("cam_y", cy)
	mat.set_shader_parameter("px", screen_px)

class Overlay extends CanvasLayer:
	# 화면 전환용 페이드 (도트 느낌을 살리려 비네트는 쓰지 않는다)
	var fade := 0.0
	var rect: ColorRect
	func _ready() -> void:
		layer = 5
		rect = ColorRect.new()
		rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rect.color = Color(0.08, 0.05, 0.12, 0)
		add_child(rect)
	func _process(delta: float) -> void:
		fade = move_toward(fade, 0.0, delta * 2.6)
		rect.color.a = ease(fade, 1.6)
