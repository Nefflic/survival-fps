shader_type spatial;
render_mode cull_disabled;

uniform sampler2D pattern_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float pattern_scale = 0.8;
uniform float pattern_strength = 0.6;
uniform float noise_strength = 0.16;
uniform float noise_scale_a = 0.05;
uniform float noise_scale_b = 0.31;
uniform float rough = 0.95;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
    wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
    vec3 an = abs(normalize(wnrm));
    float vw = an.x + an.z;
    float pat = 1.0;
    if (vw > 0.001) {
        float px = texture(pattern_tex, vec2(wpos.z, -wpos.y) * pattern_scale).r;
        float pz = texture(pattern_tex, vec2(wpos.x, -wpos.y) * pattern_scale).r;
        pat = (px * an.x + pz * an.z) / vw;
    }
    vec2 nuv = vec2(wpos.x + wpos.z, wpos.y);
    float n1 = texture(noise_tex, nuv * noise_scale_a).r;
    float n2 = texture(noise_tex, nuv * noise_scale_b + vec2(0.37, 0.71)).r;
    float nz = (n1 * 0.65 + n2 * 0.35 - 0.5) * 2.0;
    nz *= smoothstep(0.25, 0.75, vw);
    ALBEDO = COLOR.rgb * tint.rgb * mix(1.0, pat, pattern_strength) * (1.0 + nz * noise_strength);
    ROUGHNESS = rough;
}
