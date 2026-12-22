shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

uniform sampler2D leaf_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float alpha_cut = 0.42;
uniform vec4 tint_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.18, 0.30, 0.22, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.78, 0.42, 1.0);
uniform vec3 sun_dir = vec3(0.42, 0.64, -0.64);
uniform float rim_strength = 0.32;
uniform float silhouette_darkness = 0.0;
uniform float wind_time = 0.0;
uniform float sway_amp = 0.14;
uniform float sway_mode = 0.0; // 0 = bottom-anchored UV.y, 1 = stem-anchored UV.x (palm fronds)

void vertex() {
	// Fast local-space wind sway (NO expensive inverse(MODEL_MATRIX) per vertex!)
	vec2 inst_xz = MODEL_MATRIX[3].xz;
	float sway_w = mix(clamp(1.0 - UV.y, 0.0, 1.0), clamp(UV.x, 0.0, 1.0), sway_mode);
	float ph = inst_xz.x * 0.16 + inst_xz.y * 0.14 + VERTEX.x * 0.22;
	float s = sin(wind_time * 1.15 + ph) * sway_amp * sway_w;
	float c = cos(wind_time * 0.90 + ph * 1.2) * sway_amp * 0.55 * sway_w;
	VERTEX.x += s;
	VERTEX.y += s * 0.22 * sway_mode;
	VERTEX.z += c;
}

void fragment() {
	vec4 tex = texture(leaf_tex, UV);
	// Built-in alpha scissor routes cleanly into the optimized scissor pass in Godot 4
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;

	// Vertex color provides deep olive underside AO -> sunlit yellow-green tips
	// (and combines automatically with MultiMesh per-instance color variation!)
	vec3 col = tex.rgb * COLOR.rgb * tint_color.rgb;
	col = mix(col, shadow_tint.rgb, silhouette_darkness * (0.45 + 0.55 * (1.0 - COLOR.g)));

	// Warm sunlit translucency / rim glow when backlit by low sun (subtle edge kiss, never neon!)
	vec3 view_dir_w = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float back_lit = pow(max(0.0, dot(-view_dir_w, sun_dir)), 4.5);
	col += rim_color.rgb * back_lit * rim_strength * (0.35 + 0.45 * tex.g);

	ALBEDO = col;
	ROUGHNESS = 0.82;
	SPECULAR = 0.12;
}
