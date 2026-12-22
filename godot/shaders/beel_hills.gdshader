shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, unshaded;

uniform vec4 base_color : source_color = vec4(0.22, 0.38, 0.34, 1.0);
uniform vec4 ridge_color : source_color = vec4(0.46, 0.64, 0.72, 1.0);
uniform vec4 mist_color : source_color = vec4(0.66, 0.80, 0.88, 1.0);
uniform float mist_strength = 0.55;
uniform float sun_haze_strength = 0.35;
uniform vec4 sun_color : source_color = vec4(1.0, 0.86, 0.62, 1.0);
uniform vec3 sun_dir = vec3(0.42, 0.25, -0.88);

varying vec3 v_world_pos;
varying float v_height_t;

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	v_world_pos = wp.xyz;
	v_height_t = UV.y;
}

void fragment() {
	float h = clamp(1.0 - v_height_t, 0.0, 1.0);
	// Lower slopes hold deeper misty valley color; crests lighten softly into sky haze
	vec3 col = mix(base_color.rgb, ridge_color.rgb, smoothstep(0.0, 0.92, h));
	// Low ground mist clinging to the foot of the village hills
	float foot_mist = (1.0 - smoothstep(0.0, 0.48, h)) * mist_strength;
	col = mix(col, mist_color.rgb, foot_mist * 0.78);
	// Gentle overall aerial perspective wash
	col = mix(col, mist_color.rgb, mist_strength * 0.34);

	// Warm sunset/morning haze glow toward the sun direction
	vec3 to_frag = normalize(v_world_pos - CAMERA_POSITION_WORLD);
	float toward_sun = pow(max(0.0, dot(to_frag, normalize(sun_dir))), 3.2);
	col = mix(col, sun_color.rgb, toward_sun * sun_haze_strength);

	ALBEDO = col;
	ALPHA = 1.0;
}
