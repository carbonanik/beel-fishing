shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;

uniform sampler2D caustics_a_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D caustics_b_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D mud_sand_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D duckweed_tex : source_color, filter_linear_mipmap, repeat_enable;

uniform vec4 shallow_color : source_color = vec4(0.11, 0.42, 0.37, 1.0);
uniform vec4 deep_color : source_color = vec4(0.05, 0.22, 0.27, 1.0);
uniform vec4 shore_mud_color : source_color = vec4(0.17, 0.22, 0.13, 1.0);
uniform vec4 horizon_color : source_color = vec4(0.46, 0.72, 0.86, 1.0);
uniform vec4 foam_color : source_color = vec4(0.92, 0.96, 0.94, 1.0);
uniform vec4 caustic_color : source_color = vec4(0.62, 0.88, 0.64, 1.0);
uniform vec4 duckweed_tint : source_color = vec4(0.48, 0.68, 0.28, 1.0);
uniform vec4 sun_color : source_color = vec4(1.0, 0.93, 0.78, 1.0);
uniform vec3 sun_dir = vec3(0.42, 0.64, -0.64);
uniform float sun_glint_strength = 0.75;
uniform float reflection_strength = 0.52;
uniform float caustic_strength = 0.30;
uniform float duckweed_strength = 0.65;

uniform float water_time = 0.0;
uniform vec2 boat_pos = vec2(0.0, 0.0);
uniform vec2 boat_dir = vec2(0.0, -1.0);
uniform float boat_speed = 0.0;
uniform vec2 ripple_center = vec2(0.0, 0.0);
uniform float ripple_strength = 0.0;
uniform float ripple_time = 0.0;

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

// Exact shared Beel embankment contour (must match WaterMath.bank_radius in GDScript!)
float bank_radius(float angle) {
	float sa = sin(angle);
	float open_channel = 0.0;
	if (sa < -0.22) {
		float d = sa + 1.0;
		open_channel = 18.0 * exp(-d * d * 2.8);
	}
	return 56.0 + open_channel + 6.0 * sin(angle * 4.0) + 4.0 * cos(angle * 3.0) + 2.4 * sin(angle * 7.0 + 0.6);
}

// Exact shared wave math (must match WaterMath.wave_h in GDScript!)
float raw_wave_h(vec2 p, float t) {
	float w = sin(p.x * 0.55 + t * 1.15) * 0.028;
	w += cos(p.y * 0.42 - t * 0.92) * 0.024;
	w += sin((p.x + p.y) * 1.15 + t * 1.8) * 0.011;
	w += cos((p.x - p.y * 1.4) * 1.65 - t * 1.4) * 0.008;
	return w;
}

float wave_h(vec2 p, float t) {
	float ang = atan(p.y, p.x);
	float br = bank_radius(ang);
	float dist_shore = br - length(p);
	float damp = smoothstep(0.0, 8.5, dist_shore);
	return raw_wave_h(p, t) * (0.28 + 0.72 * damp);
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	wp.y += wave_h(wp.xz, water_time);
	world_pos = wp.xyz;
	VERTEX = (inverse(MODEL_MATRIX) * wp).xyz;
}

void fragment() {
	float t = water_time;
	vec2 p = world_pos.xz;
	float dist_boat = length(p - boat_pos);
	float ang = atan(p.y, p.x);
	float br = bank_radius(ang);
	float r_len = length(p);
	float dist_shore = br - r_len;

	// Analytical wave normal + subtle micro-ripple shimmer for sunset glitter
	float e = 0.14;
	float h0 = wave_h(p, t);
	float hx = wave_h(p + vec2(e, 0.0), t);
	float hz = wave_h(p + vec2(0.0, e), t);
	vec2 micro = vec2(
		value_noise(p * 1.9 + vec2(t * 0.42, -t * 0.25)) - 0.5,
		value_noise(p * 2.2 - vec2(t * 0.31, t * 0.38)) - 0.5
	) * 0.018;
	vec3 world_n = normalize(vec3((h0 - hx) + micro.x, 0.22, (h0 - hz) + micro.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(world_n, 0.0)).xyz);

	// Distance ratios
	float radial = clamp(r_len / max(br, 1.0), 0.0, 1.0);
	float clear_near = 1.0 - smoothstep(2.0, 18.0, dist_boat);
	float shore_zone = 1.0 - smoothstep(-1.5, 11.5, dist_shore);

	// Soft underwater mud/sand bed variation tinted into the Beel depth
	vec3 bed_col = texture(mud_sand_tex, p * 0.045 + vec2(0.12, -0.07)).rgb;
	vec3 bed_detail = texture(mud_sand_tex, p * 0.13 - vec2(0.35, 0.22)).rgb;
	vec3 mud_var = mix(bed_col, bed_detail, 0.36);

	vec3 base_col = mix(shallow_color.rgb, deep_color.rgb, smoothstep(0.08, 0.72, radial) * 0.65 + (1.0 - clear_near) * 0.22);
	base_col = mix(base_col, base_col * (0.68 + mud_var * 1.15), 0.52 * (1.0 - radial * 0.45));
	// Soft warm olive-mud shallow transition near the banks
	base_col = mix(base_col, mix(shore_mud_color.rgb, mud_var * 0.9, 0.45), shore_zone * 0.78);

	// Blended dual scrolling organic caustic textures with slow domain warp
	vec2 warp = vec2(
		sin(p.y * 0.32 + t * 0.55) * 0.028 + cos(p.x * 0.24 - t * 0.41) * 0.022,
		cos(p.x * 0.29 - t * 0.48) * 0.028 + sin(p.y * 0.21 + t * 0.37) * 0.022
	);
	vec2 cuv1 = p * 0.115 + warp + vec2(t * 0.026, -t * 0.019);
	vec2 cuv2 = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80)) * (p * 0.088) - warp * 0.8 + vec2(-t * 0.018, t * 0.023);
	float ca1 = texture(caustics_a_tex, cuv1).r;
	float ca2 = texture(caustics_b_tex, cuv2).r;
	float caustic = clamp(ca1 * 0.58 + ca2 * 0.58 + ca1 * ca2 * 0.55, 0.0, 1.0);
	float caustic_mask = (0.22 + 0.78 * clear_near) * (1.0 - radial * 0.65) * (1.0 - shore_zone * 0.75);
	vec3 col = base_col + caustic_color.rgb * pow(caustic, 1.15) * caustic_mask * caustic_strength;

	// Fresnel sky reflection + subtle rippled horizon sheen
	vec3 view_dir_w = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float ndv = clamp(dot(normalize(VIEW), NORMAL), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 3.2);
	float refl_mix = clamp(fresnel * reflection_strength + radial * 0.28 * reflection_strength, 0.0, 0.82);
	col = mix(col, horizon_color.rgb, refl_mix * (1.0 - shore_zone * 0.55));

	// Golden/morning sun-path reflection shimmering across ripples!
	vec3 sdir = normalize(sun_dir);
	vec3 refl = reflect(-sdir, world_n);
	float sun_spec = max(0.0, dot(refl, view_dir_w));
	float broad_glow = pow(sun_spec, 16.0) * 0.34;
	float tight_glint = pow(sun_spec, 180.0) * 1.45;
	// Modulate glitter slightly with fine ripples for organic sparkling ribbon
	float sparkle = 0.72 + 0.45 * value_noise(p * 3.1 + vec2(t * 0.65, -t * 0.55));
	col += sun_color.rgb * (broad_glow + tight_glint * sparkle) * sun_glint_strength * (1.0 - shore_zone * 0.45);

	// Floating algae / duckweed (ক্ষুদিপানা) drifting organically, denser near shores & quiet pockets
	vec2 dw_uv1 = p * 0.095 + vec2(t * 0.005, -t * 0.003);
	vec2 dw_uv2 = mat2(vec2(0.70, 0.71), vec2(-0.71, 0.70)) * (p * 0.055) + vec2(-t * 0.003, t * 0.004);
	vec4 dw1 = texture(duckweed_tex, dw_uv1);
	vec4 dw2 = texture(duckweed_tex, dw_uv2);
	float dw_cluster_mask = smoothstep(0.46, 0.74, value_noise(p * 0.14 + vec2(2.3, -1.7)));
	float dw_shore_bias = smoothstep(16.0, 0.5, dist_shore) * 0.85;
	// Keep hero fish zone directly in front of the boat mostly clear so fish remain crisp
	float boat_clear = smoothstep(2.2, 6.2, dist_boat);
	float dw_alpha = clamp((dw1.a * 0.72 + dw2.a * 0.42) * clamp(dw_cluster_mask * 0.58 + dw_shore_bias, 0.0, 1.0) * boat_clear * duckweed_strength, 0.0, 0.88);
	vec3 dw_col = mix(dw1.rgb, dw2.rgb, 0.35) * duckweed_tint.rgb * 1.45;
	col = mix(col, dw_col, dw_alpha);

	// Organic broken foam noise
	float foam_noise = value_noise(p * 2.8 + vec2(t * 0.35, -t * 0.28)) * 0.65 + value_noise(p * 6.4 - vec2(t * 0.55, t * 0.42)) * 0.35;

	// Boat hull waterline contact rim foam + trailing V-wake ripples
	vec2 rel = p - boat_pos;
	vec2 side_dir = vec2(-boat_dir.y, boat_dir.x);
	float fwd = dot(rel, boat_dir);
	float side = abs(dot(rel, side_dir));
	float norm_f = clamp(abs(fwd) / 2.65, 0.0, 1.0);
	float hull_half_w = 0.72 * pow(max(0.0, 1.0 - pow(norm_f, 2.05)), 0.78);
	float hull_dist = abs(side - hull_half_w);
	float hull_contact = (1.0 - smoothstep(0.0, 0.22 + 0.14 * foam_noise, hull_dist)) * step(abs(fwd), 2.75);
	float bow_foam = (1.0 - smoothstep(0.0, 0.35, length(vec2(side * 1.3, fwd - 2.35)))) * clamp(0.45 + abs(boat_speed) * 0.22, 0.35, 1.0);
	float boat_foam = clamp(hull_contact * (0.48 + 0.52 * foam_noise) * 0.82 + bow_foam * 0.55, 0.0, 1.0);

	// Trailing wake ripples when moving
	float wake = 0.0;
	if (fwd < -1.8 && fwd > -11.5) {
		float wake_spread = 0.58 + (-fwd - 1.8) * 0.29;
		float wake_line = abs(side - wake_spread);
		float wake_fade = smoothstep(-11.5, -2.0, fwd) * clamp(abs(boat_speed) * 0.36, 0.10, 1.0);
		wake = (1.0 - smoothstep(0.0, 0.34, wake_line)) * wake_fade * (0.4 + 0.6 * sin(fwd * 4.2 + t * 4.8)) * (0.55 + 0.45 * foam_noise);
	}

	// Soft lapping shoreline foam along the earthen bank contour
	float shore_lap = sin(dist_shore * 2.2 - t * 1.65 + foam_noise * 2.5) * 0.5 + 0.5;
	float shore_foam = (1.0 - smoothstep(-0.2, 2.8, abs(dist_shore - 0.6))) * smoothstep(0.25, 0.85, shore_lap * 0.65 + foam_noise * 0.55) * 0.42;

	// Impact / target expanding water ripple ring
	float imp_foam = 0.0;
	if (ripple_strength > 0.01) {
		float dr = length(p - ripple_center);
		float ring_r = ripple_time * 3.4;
		float ring = exp(-pow((dr - ring_r) * 3.6, 2.0)) * ripple_strength;
		float ring2 = exp(-pow((dr - max(0.0, ring_r - 0.55)) * 4.2, 2.0)) * ripple_strength * 0.65;
		imp_foam = clamp(ring + ring2, 0.0, 1.0);
	}

	float total_foam = clamp(boat_foam + wake * 0.82 + shore_foam + imp_foam * 0.95, 0.0, 1.0);
	col = mix(col, foam_color.rgb, total_foam * 0.88);

	ALBEDO = col;
	ROUGHNESS = clamp(mix(0.07, 0.72, max(total_foam * 0.75, dw_alpha * 0.95)), 0.05, 0.85);
	SPECULAR = mix(0.78, 0.22, dw_alpha);

	// Soft clear water near boat for swimming fish, turning opaque near shoreline mud & duckweed!
	float base_alpha = mix(0.46, 0.88, clamp(smoothstep(2.0, 21.0, dist_boat) * 0.72 + radial * 0.36, 0.0, 1.0));
	float alpha_with_shore = mix(base_alpha, 0.98, smoothstep(5.5, 0.0, dist_shore));
	ALPHA = clamp(max(mix(alpha_with_shore, 0.96, total_foam), dw_alpha * 0.92), 0.38, 0.99);
}
