shader_type spatial;

uniform vec3 stone_a : source_color = vec3(0.44, 0.41, 0.37);
uniform vec3 stone_b : source_color = vec3(0.29, 0.28, 0.27);
uniform vec3 joint_col : source_color = vec3(0.10, 0.09, 0.08);
uniform float scale = 2.2;

varying vec3 wpos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = wpos.xz * scale;
	float row = floor(uv.y);
	uv.x += row * 0.37 + hash21(vec2(row, 3.0)) * 0.5;
	vec2 id = floor(uv);
	vec2 f = fract(uv) - 0.5;
	float h = hash21(id);
	vec2 b = vec2(0.34);
	vec2 q = abs(f) - b;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.1;
	float mask = 1.0 - smoothstep(-0.02, 0.03, d);
	vec3 col = mix(stone_b, stone_a, h);
	col *= 0.85 + 0.3 * hash21(id + 7.0);
	col *= mix(0.7, 1.0, smoothstep(-0.12, -0.02, d));
	ALBEDO = mix(joint_col, col, mask);
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
}
