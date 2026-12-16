extends CanvasLayer
# 화면 전체 하늘: 구역별 그라데이션·해/달·구름·별·오로라·성운을 셰이더 한 장으로 그린다.
# alt = 구역 위치(0~4, 구역 경계에서 부드럽게 이어짐), cam_y = 카메라 높이(구름 시차용)

const SHADER := """
shader_type canvas_item;
render_mode unshaded;

uniform float alt = 0.0;
uniform float cam_y = 0.0;
uniform float aspect = 1.7778;

const vec3 TOPS[5] = vec3[5](vec3(0.20, 0.47, 0.62), vec3(0.24, 0.13, 0.33), vec3(0.22, 0.52, 0.90), vec3(0.06, 0.12, 0.30), vec3(0.02, 0.01, 0.08));
const vec3 MIDS[5] = vec3[5](vec3(0.47, 0.74, 0.80), vec3(0.78, 0.36, 0.38), vec3(0.52, 0.76, 0.98), vec3(0.18, 0.36, 0.55), vec3(0.14, 0.06, 0.26));
const vec3 BOTS[5] = vec3[5](vec3(0.86, 0.93, 0.80), vec3(1.00, 0.72, 0.42), vec3(0.90, 0.96, 1.00), vec3(0.62, 0.86, 0.92), vec3(0.36, 0.17, 0.42));

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0, a = 0.5;
	for (int i = 0; i < 4; i++) { v += a * noise(p); p = p * 2.03 + vec2(1.7, 9.2); a *= 0.5; }
	return v;
}
float w(float z) { return clamp(1.0 - abs(alt - z), 0.0, 1.0); }
vec3 pick(int which, float a) {
	int i0 = int(clamp(floor(a), 0.0, 4.0));
	int i1 = min(i0 + 1, 4);
	float t = clamp(a - float(i0), 0.0, 1.0);
	if (which == 0) return mix(TOPS[i0], TOPS[i1], t);
	if (which == 1) return mix(MIDS[i0], MIDS[i1], t);
	return mix(BOTS[i0], BOTS[i1], t);
}

void fragment() {
	vec2 uv = UV;
	// 가로폭 기준 좌표(16:9 화면에서 y 0~1). 세로 화면에서도 해·별 크기가 일정하다
	vec2 p = vec2(uv.x * 1.7778, uv.y * 1.7778 / aspect);
	float t = TIME;
	// 3단 그라데이션
	float h = uv.y;
	vec3 col = h < 0.55 ? mix(pick(0, alt), pick(1, alt), smoothstep(0.0, 0.55, h)) : mix(pick(1, alt), pick(2, alt), smoothstep(0.55, 1.0, h));

	// 별 (해 질 녘부터 밤 구역)
	float night = w(3.0) * 0.8 + clamp(alt - 3.0, 0.0, 1.0) + w(1.0) * 0.15;
	if (night > 0.01) {
		vec2 sp = p * 90.0 + vec2(0.0, cam_y * 0.02);
		vec2 cell = floor(sp);
		float r = hash(cell);
		if (r > 0.965) {
			vec2 c = cell + vec2(hash(cell + 3.1), hash(cell + 7.7));
			float d = length(sp - c);
			float tw = 0.6 + 0.4 * sin(t * (1.5 + r * 4.0) + r * 50.0);
			float star = smoothstep(0.12 + (r - 0.965) * 6.0, 0.0, d) * tw;
			col += vec3(1.0, 0.95, 0.85) * star * night * (1.0 - h * 0.6);
		}
	}
	// 성운 (별빛 정원)
	float neb = clamp(alt - 3.2, 0.0, 1.0);
	if (neb > 0.01) {
		vec2 q = p * 2.2 + vec2(t * 0.004, cam_y * 0.00012);
		float n = fbm(q + fbm(q * 1.7) * 1.4);
		vec3 nc = mix(vec3(0.55, 0.20, 0.70), vec3(0.15, 0.55, 0.85), fbm(q * 0.8 + 4.0));
		col += nc * smoothstep(0.45, 0.85, n) * 0.55 * neb;
		col += vec3(1.0, 0.75, 0.9) * pow(smoothstep(0.62, 0.95, n), 3.0) * 0.4 * neb;
	}
	// 오로라 (얼음 첨탑)
	float au = w(3.0);
	if (au > 0.01) {
		for (int k = 0; k < 3; k++) {
			float fk = float(k);
			float y0 = 0.18 + fk * 0.09 + 0.05 * sin(uv.x * 5.0 + t * 0.25 + fk * 2.0) + 0.03 * sin(uv.x * 13.0 - t * 0.4);
			float band = exp(-pow((uv.y - y0) * (26.0 - fk * 4.0), 2.0));
			float curtain = 0.55 + 0.45 * sin(uv.x * 40.0 + fbm(vec2(uv.x * 6.0, t * 0.1 + fk)) * 8.0);
			vec3 ac = mix(vec3(0.25, 1.0, 0.65), vec3(0.45, 0.55, 1.0), fk * 0.5);
			col += ac * band * curtain * 0.35 * au;
		}
	}
	// 해·달
	vec2 sun_pos = vec2(1.7778 * 0.78, 0.22);
	vec3 sun_col = vec3(1.0, 0.95, 0.80);
	float sun_size = 0.05;
	sun_pos = mix(sun_pos, vec2(1.7778 * 0.24, 0.80), w(1.0));      // 성벽: 지는 해
	sun_col = mix(sun_col, vec3(1.0, 0.62, 0.30), w(1.0));
	sun_size = mix(sun_size, 0.11, w(1.0));
	sun_pos = mix(sun_pos, vec2(1.7778 * 0.80, 0.16), w(2.0));
	sun_pos = mix(sun_pos, vec2(1.7778 * 0.80, 0.24), clamp(alt - 2.0, 0.0, 2.0) / 2.0); // 달
	sun_col = mix(sun_col, vec3(0.85, 0.92, 1.0), clamp(alt - 2.3, 0.0, 1.0));
	float d = length(p - sun_pos);
	float disc = smoothstep(sun_size, sun_size - 0.006, d);
	vec3 disc_col = mix(sun_col, vec3(1.0), smoothstep(sun_size, 0.0, d) * 0.6);
	col = mix(col, disc_col, disc);
	col += sun_col * smoothstep(sun_size + 0.012, sun_size, d) * (1.0 - disc) * 0.35;
	col += sun_col * (exp(-d * 7.0) * 0.35 + exp(-d * 2.2) * 0.12) * (1.0 - neb * 0.3);
	// 달의 바다 무늬
	float moon = clamp(alt - 2.3, 0.0, 1.0) * disc;
	col -= vec3(0.08, 0.07, 0.04) * smoothstep(0.45, 0.7, fbm((p - sun_pos) * 40.0)) * moon;
	// 빛줄기 (해 질 녘)
	float rays = w(1.0) + w(0.0) * 0.4;
	if (rays > 0.01) {
		vec2 dv = p - sun_pos;
		float ang = atan(dv.y, dv.x);
		float beam = pow(0.5 + 0.5 * sin(ang * 18.0 + sin(ang * 7.0 + t * 0.15) * 2.0), 6.0);
		col += sun_col * beam * exp(-length(dv) * 1.6) * 0.16 * rays;
	}
	// 구름
	float cloud_amt = w(0.0) * 0.55 + w(1.0) * 0.45 + w(2.0) * 1.0 + w(3.0) * 0.25;
	if (cloud_amt > 0.01) {
		for (int k = 0; k < 2; k++) {
			float fk = float(k);
			vec2 q = vec2(p.x * (1.6 + fk), p.y * (4.0 + fk * 2.0)) + vec2(t * (0.006 + fk * 0.008), cam_y * (0.0006 + fk * 0.0009));
			float n = fbm(q + fk * 13.0);
			float c = smoothstep(0.52 - cloud_amt * 0.08, 0.78, n);
			vec3 cc = mix(pick(2, alt), vec3(1.0), 0.65);
			cc = mix(cc, vec3(1.0, 0.70, 0.55), w(1.0) * 0.7);
			cc = mix(cc, vec3(0.70, 0.80, 0.95), w(3.0) * 0.6);
			float shade = smoothstep(0.55, 0.95, fbm(q * 1.3 + vec2(0.0, 0.08)));
			cc *= 1.0 - shade * 0.18;
			col = mix(col, cc, c * cloud_amt * (0.45 + fk * 0.25));
		}
	}
	// 아래쪽 대기 안개
	col = mix(col, pick(2, alt), smoothstep(0.65, 1.0, h) * 0.35);
	COLOR = vec4(col, 1.0);
}
"""

var rect: ColorRect
var mat: ShaderMaterial

func _ready() -> void:
	layer = -20
	rect = ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SHADER
	mat = ShaderMaterial.new()
	mat.shader = sh
	rect.material = mat
	add_child(rect)

func set_view(alt: float, cam_y: float) -> void:
	mat.set_shader_parameter("alt", alt)
	mat.set_shader_parameter("cam_y", cam_y)
	var s := rect.get_viewport_rect().size
	mat.set_shader_parameter("aspect", s.x / maxf(1.0, s.y))

# 화면 위에 덮는 비네트 + 장면 전환 페이드
class Overlay extends CanvasLayer:
	const CODE := """
shader_type canvas_item;
uniform float fade = 0.0;
uniform float strength = 0.35;
void fragment() {
	vec2 d = UV - 0.5;
	d.x *= 1.25;
	float v = smoothstep(0.35, 0.85, length(d)) * strength;
	COLOR = vec4(mix(vec3(0.02, 0.02, 0.06), vec3(0.02, 0.02, 0.06), 0.0), clamp(v + fade, 0.0, 1.0));
}
"""
	var mat: ShaderMaterial
	var fade := 0.0
	func _ready() -> void:
		layer = 5
		var r := ColorRect.new()
		r.set_anchors_preset(Control.PRESET_FULL_RECT)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sh := Shader.new()
		sh.code = CODE
		mat = ShaderMaterial.new()
		mat.shader = sh
		r.material = mat
		add_child(r)
	func _process(delta: float) -> void:
		fade = move_toward(fade, 0.0, delta * 2.2)
		mat.set_shader_parameter("fade", ease(fade, 1.6))
