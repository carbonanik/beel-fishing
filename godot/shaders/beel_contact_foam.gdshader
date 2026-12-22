shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;

uniform vec4 foam_color : source_color = vec4(0.92, 0.96, 0.93, 1.0);
uniform float water_time = 0.0;
uniform float ring_radius = 0.66;
uniform float ring_width = 0.22;
uniform float opacity = 0.55;

varying vec3 v_world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

float bank_radius(float angle) {
	float sa = sin(angle);
	float open_channel = 0.0;
	if (sa < -0.22) {
		float d = sa + 1.0;
		open_channel = 18.0 * exp(-d * d * 2.8);
	}
	return 56.0 + open_channel + 6.0 * sin(angle * 4.0) + 4.0 * cos(angle * 3.0) + 2.4 * sin(angle * 7.0 + 0.6);
}

float wave_h(vec2 p, float t) {
	float ang = atan(p.y, p.x);
	float dist_shore = bank_radius(ang) - length(p);
	float damp = smoothstep(0.0, 8.5, dist_shore);
	float w = sin(p.x * 0.55 + t * 1.15) * 0.028;
	w += cos(p.y * 0.42 - t * 0.92) * 0.024;
	w += sin((p.x + p.y) * 1.15 + t * 1.8) * 0.011;
	w += cos((p.x - p.y * 1.4) * 1.65 - t * 1.4) * 0.008;
	return w * (0.28 + 0.72 * damp);
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	wp.y = wave_h(wp.xz, water_time) + 0.028;
	v_world_pos = wp.xyz;
	VERTEX = (inverse(MODEL_MATRIX) * wp).xyz;
}

void fragment() {
	vec2 centered = UV * 2.0 - 1.0;
	float r = length(centered);
	float n = vnoise(v_world_pos.xz * 3.8 + vec2(water_time * 0.25, -water_time * 0.18));
	float n2 = vnoise(v_world_pos.xz * 7.2 - vec2(water_time * 0.32, water_time * 0.24));
	float wobble = (n - 0.5) * 0.14;
	float pulse = sin(water_time * 1.45 + v_world_pos.x * 0.7 + v_world_pos.z * 0.5) * 0.035;
	float d = abs(r - (ring_radius + wobble + pulse));
	float ring = 1.0 - smoothstep(0.0, ring_width, d);
	// Soft delicate meniscus breakup
	float breakup = smoothstep(0.20, 0.78, n * 0.65 + n2 * 0.45);
	// Faint outer secondary ripple halo
	float outer_d = abs(r - (ring_radius + 0.18 + wobble * 0.8 + pulse * 1.5));
	float outer_ring = (1.0 - smoothstep(0.0, 0.09, outer_d)) * 0.35 * breakup;
	float alpha = clamp((ring * breakup + outer_ring) * opacity, 0.0, 0.88);
	if (alpha < 0.02) {
		discard;
	}
	ALBEDO = foam_color.rgb;
	ALPHA = alpha;
}
