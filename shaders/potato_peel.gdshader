shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D peel_mask : hint_default_black, repeat_disable, filter_linear;
uniform float highlight_remaining : hint_range(0.0, 1.0) = 0.0;
uniform float defect_tint : hint_range(0.0, 1.0) = 0.0;
uniform vec3 peel_color : source_color = vec3(0.54, 0.38, 0.21);
uniform vec3 dirt_color : source_color = vec3(0.29, 0.20, 0.11);
uniform vec3 flesh_color : source_color = vec3(0.95, 0.82, 0.42);
uniform vec3 defect_color : source_color = vec3(0.45, 0.31, 0.18);

const float TEX_SIZE = 128.0;
const float HALF_TEXEL = 0.5 / 128.0;
const float STEP_UV = 1.0 / 128.0;

vec2 wrap_uv(vec2 uv) {
	return vec2(fract(uv.x), clamp(uv.y, HALF_TEXEL, 1.0 - HALF_TEXEL));
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	vec2 wuv = wrap_uv(UV);
	float mask_val = textureLod(peel_mask, wuv, 0.0).r;
	VERTEX -= NORMAL * mask_val * 0.013;
}

void fragment() {
	vec2 wuv = wrap_uv(UV);
	float mask_val = texture(peel_mask, wuv).r;
	float peeled = smoothstep(0.38, 0.62, mask_val);

	float n1 = vnoise(vec2(wuv.x * 24.0, wuv.y * 12.0));
	float n2 = vnoise(vec2(wuv.x * 48.0, wuv.y * 24.0));
	float speck = smoothstep(0.62, 0.85, n1 * 0.7 + n2 * 0.3);

	vec3 skin = mix(peel_color, dirt_color, speck * 0.65);
	skin *= (0.88 + 0.22 * n2);

	float eye_noise = vnoise(vec2(wuv.x * 16.0, wuv.y * 8.0));
	float eye_dimple = smoothstep(0.84, 0.94, eye_noise);
	skin = mix(skin, vec3(0.24, 0.16, 0.09), eye_dimple * 0.6);

	vec3 inside = flesh_color * (0.94 + 0.08 * n2);
	inside = mix(inside, defect_color, defect_tint * 0.7);

	vec3 final_albedo = mix(skin, inside, peeled);
	float final_rough = mix(0.92, 0.34, peeled);
	float final_spec = mix(0.18, 0.56, peeled);

	// Procedural micro-bump on peel side
	vec3 perturbed = normalize(vec3(
		(n2 - 0.5) * 0.45 * (1.0 - peeled),
		(n1 - 0.5) * 0.45 * (1.0 - peeled),
		1.0
	));
	NORMAL_MAP = perturbed * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.65 * (1.0 - peeled);

	// "Глазомер" contour highlight on dirty/clean boundary
	float emission_boost = 0.0;
	if (highlight_remaining > 0.01) {
		float m_curr = texture(peel_mask, wuv).r;
		float m_l = texture(peel_mask, wrap_uv(wuv + vec2(-STEP_UV, 0.0))).r;
		float m_r = texture(peel_mask, wrap_uv(wuv + vec2(STEP_UV, 0.0))).r;
		float m_u = texture(peel_mask, wrap_uv(wuv + vec2(0.0, -STEP_UV))).r;
		float m_d = texture(peel_mask, wrap_uv(wuv + vec2(0.0, STEP_UV))).r;

		bool is_dirty = m_curr < 0.5;
		bool near_clean = (m_l >= 0.5) || (m_r >= 0.5) || (m_u >= 0.5) || (m_d >= 0.5);
		float pulse = 0.55 + 0.45 * sin(TIME * 5.0);
		if (is_dirty && near_clean) {
			emission_boost = 0.95 * pulse * highlight_remaining;
		} else if (is_dirty) {
			// Gentle hint over remaining skin
			emission_boost = 0.16 * pulse * highlight_remaining;
		}
	}

	ALBEDO = final_albedo;
	ROUGHNESS = final_rough;
	SPECULAR = final_spec;
	EMISSION = vec3(1.0, 0.56, 0.12) * emission_boost;
}
