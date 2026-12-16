extends RefCounted
# 셰이더와 머티리얼 모음: 우주 하늘, 네온 길, 특수 발판, 빛나는 효과

const SKY_SHADER := """
shader_type sky;
uniform vec3 neb_a : source_color = vec3(0.35, 0.23, 0.66);
uniform vec3 neb_b : source_color = vec3(0.12, 0.7, 0.8);
uniform vec3 space : source_color = vec3(0.02, 0.04, 0.13);
uniform vec3 planet_col : source_color = vec3(0.9, 0.6, 1.0);
uniform vec3 planet_dir = vec3(-0.55, 0.22, -0.8);
uniform float planet_size = 0.16;
uniform float ring = 1.0;

float h3(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float n3(vec3 x) {
	vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1,0,0)), f.x), mix(h3(i + vec3(0,1,0)), h3(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h3(i + vec3(0,0,1)), h3(i + vec3(1,0,1)), f.x), mix(h3(i + vec3(0,1,1)), h3(i + vec3(1,1,1)), f.x), f.y), f.z);
}
float fbm(vec3 p) { float v = 0.0, a = 0.5; for (int i = 0; i < 4; i++) { v += a * n3(p); p = p * 2.07 + 3.1; a *= 0.5; } return v; }

void sky() {
	vec3 d = EYEDIR;
	vec3 col = space * (0.7 + 0.5 * (1.0 - abs(d.y)));
	// 은하 띠
	vec3 band_n = normalize(vec3(0.25, 1.0, 0.35));
	float band = exp(-pow(dot(d, band_n) * 3.2, 2.0));
	float n = fbm(d * 3.0 + vec3(0.0, 0.0, TIME * 0.003));
	float n2 = fbm(d * 6.5 + n * 1.5);
	vec3 neb = mix(neb_a, neb_b, smoothstep(0.35, 0.75, n2));
	col += neb * smoothstep(0.38, 0.85, n) * (0.35 + band * 0.75);
	col += mix(neb_b, vec3(1.0), 0.5) * pow(smoothstep(0.55, 0.95, n2), 3.0) * band * 0.6;
	// 어두운 먼지 줄기
	col *= 1.0 - smoothstep(0.55, 0.8, fbm(d * 9.0 + 7.0)) * band * 0.45;
	// 별
	vec3 sp = d * 220.0;
	vec3 cell = floor(sp);
	float r = h3(cell);
	if (r > 0.92) {
		vec3 c = cell + vec3(h3(cell + 1.3), h3(cell + 2.7), h3(cell + 4.1));
		float dist = length(sp - c);
		float tw = 0.7 + 0.3 * sin(TIME * (1.0 + r * 5.0) + r * 40.0);
		float s = smoothstep(0.35 + (r - 0.92) * 4.0, 0.0, dist) * tw;
		vec3 sc = mix(vec3(0.7, 0.85, 1.0), vec3(1.0, 0.85, 0.7), h3(cell + 9.0));
		col += sc * s * (1.0 + band);
	}
	vec3 sp2 = d * 90.0;
	vec3 cell2 = floor(sp2);
	float r2 = h3(cell2 + 5.0);
	if (r2 > 0.985) {
		vec3 c2 = cell2 + vec3(h3(cell2 + 1.1), h3(cell2 + 2.2), h3(cell2 + 3.3));
		float dist2 = length(sp2 - c2);
		col += vec3(1.0) * (smoothstep(0.25, 0.0, dist2) * 2.0 + exp(-dist2 * 6.0) * 0.6);
	}
	// 행성
	vec3 pd = normalize(planet_dir);
	float cosang = dot(d, pd);
	float ang = acos(clamp(cosang, -1.0, 1.0));
	if (ang < planet_size * 1.9) {
		vec3 up = normalize(cross(pd, vec3(0.0, 1.0, 0.0)));
		vec3 vv = cross(up, pd);
		vec2 q = vec2(dot(d - pd * cosang, up), dot(d - pd * cosang, vv)) / planet_size;
		float rr = length(q);
		// 고리 (뒤쪽)
		vec2 rq = vec2(q.x, q.y * 3.2 - q.x * 0.9);
		float rl = length(rq);
		float ring_m = ring * smoothstep(1.35, 1.4, rl) * smoothstep(1.85, 1.75, rl) * (0.6 + 0.4 * sin(rl * 40.0));
		if (rr < 1.0) {
			float z = sqrt(1.0 - rr * rr);
			vec3 nrm = normalize(vec3(q.x, q.y, z));
			float light = clamp(dot(nrm, normalize(vec3(-0.6, 0.5, 0.6))), 0.0, 1.0);
			float bands = 0.85 + 0.15 * sin(q.y * 14.0 + fbm(vec3(q * 3.0, 1.0)) * 6.0);
			vec3 pc = planet_col * bands * (0.12 + light * 1.0);
			pc += planet_col * pow(1.0 - z, 3.0) * 0.8; // 대기 테두리
			float front = step(0.0, rq.y);
			col = mix(pc, col + planet_col * ring_m * 0.6, front * ring_m);
			if (front < 0.5 || ring_m < 0.01) col = pc;
		} else {
			col += planet_col * ring_m * 0.55;
			col += planet_col * exp(-(rr - 1.0) * 9.0) * 0.35;
		}
	}
	COLOR = col;
}
"""

const ROAD_SHADER := """
shader_type spatial;
render_mode specular_schlick_ggx;
uniform vec3 base : source_color = vec3(0.11, 0.16, 0.37);
uniform vec3 base2 : source_color = vec3(0.13, 0.2, 0.44);
uniform vec3 edge : source_color = vec3(0.43, 0.89, 1.0);
uniform float lit = 1.0;
varying vec3 wpos;
varying vec3 wnrm;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	float tx = (wpos.x + 10.0) / 4.0;
	float tz = -wpos.z / 4.0;
	vec2 f = vec2(fract(tx), fract(tz));
	float de = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
	float checker = mod(floor(tx) + floor(tz), 2.0);
	vec3 alb = mix(base, base2, checker);
	// 안쪽 미세 격자와 육각 무늬 느낌
	vec2 g = fract(vec2(tx, tz) * 4.0);
	float grid = smoothstep(0.06, 0.0, min(min(g.x, 1.0 - g.x), min(g.y, 1.0 - g.y)));
	float rim = smoothstep(0.05, 0.0, de);
	float inner = smoothstep(0.11, 0.08, de) * (1.0 - rim);
	float pulse = pow(0.5 + 0.5 * sin(wpos.z * 0.12 + TIME * 7.0), 10.0);
	float top = step(0.5, wnrm.y);
	vec3 em = edge * (rim * (0.9 + pulse * 1.6) + inner * 0.18 + grid * 0.05) * top * lit;
	// 옆면: 어둡게, 아래쪽에 빛줄
	float side_line = smoothstep(0.06, 0.0, abs(wpos.y + 0.36)) * (1.0 - top);
	em += edge * side_line * 0.8 * lit;
	ALBEDO = alb * (top > 0.5 ? 1.0 : 0.45);
	EMISSION = em;
	METALLIC = 0.4;
	ROUGHNESS = 0.32 - grid * 0.1;
}
"""

const PAD_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec3 col : source_color = vec3(0.2, 0.75, 1.0);
uniform float kind = 0.0; // 0 연료(화살표), 1 산소(거품), 2 부스트(빠른 V), 3 위험(사선)
uniform float speed = 1.5;
void fragment() {
	vec2 uv = UV * 2.0 - 1.0; // -1..1
	float a = 0.0;
	if (kind < 0.5 || kind > 1.5 && kind < 2.5) {
		float v = fract((uv.y + abs(uv.x) * 0.6) * 1.5 + TIME * speed);
		a = smoothstep(0.0, 0.08, v) * smoothstep(0.42, 0.3, v) * step(abs(uv.x), 0.85);
	} else if (kind < 1.5) {
		vec2 cell = vec2(floor(uv.x * 3.0 + 3.0), 0.0);
		float y = fract(uv.y * 0.5 + 0.5 + TIME * 0.4 + sin(cell.x * 7.0) * 0.5);
		vec2 c = vec2((cell.x + 0.5) / 3.0 - 1.0, y * 2.0 - 1.0);
		float d = length(uv - c);
		a = smoothstep(0.2, 0.15, d) * smoothstep(0.08, 0.12, d) * 1.5;
	} else {
		float v = fract((uv.x + uv.y) * 2.0 + TIME * 0.5);
		a = step(0.5, v) * 0.7;
	}
	float frame = smoothstep(0.86, 0.92, max(abs(uv.x), abs(uv.y)));
	ALBEDO = col * (a + frame * 0.9 + 0.12);
	ALPHA = 1.0;
}
"""

const GLOW_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec3 col : source_color = vec3(0.4, 0.9, 1.0);
uniform float strength = 1.0;
void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float a = pow(clamp(1.0 - d, 0.0, 1.0), 2.2) * strength;
	ALBEDO = col * a;
}
"""

const GLOW_BB_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec3 col : source_color = vec3(0.4, 0.9, 1.0);
uniform float strength = 1.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}
void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float a = pow(clamp(1.0 - d, 0.0, 1.0), 1.6) * strength * COLOR.a;
	ALBEDO = col * COLOR.rgb * a;
}
"""

const SHADOW_SHADER := """
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled;
uniform float strength = 0.55;
void fragment() {
	float d = length(UV * 2.0 - 1.0);
	ALBEDO = vec3(0.0);
	ALPHA = smoothstep(1.0, 0.2, d) * strength;
}
"""

static func shader_mat(code: String, params := {}) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	for k in params:
		m.set_shader_parameter(k, params[k])
	return m

static func emissive(color: Color, energy := 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color.darkened(0.3)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m

static func solid(color: Color, metallic := 0.1, roughness := 0.7) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	return m

# 일회성 반짝이 파편
static func burst(parent: Node3D, pos: Vector3, color: Color, amount := 24, speed := 8.0, life := 0.7) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = amount
	p.lifetime = life
	p.explosiveness = 0.95
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -6, 0)
	p.damping_min = 2.0
	p.damping_max = 4.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var q := QuadMesh.new()
	q.size = Vector2(0.25, 0.25)
	q.material = shader_mat(GLOW_BB_SHADER, {"col": color, "strength": 2.0})
	p.mesh = q
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1, 1, 1, 1))
	ramp.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = ramp
	p.position = pos
	parent.add_child(p)
	p.finished.connect(p.queue_free)
