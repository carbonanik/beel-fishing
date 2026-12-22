shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform sampler2D mud_sand_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 tint_color : source_color = vec4(0.88, 0.98, 0.86, 1.0);
uniform vec4 shore_color : source_color = vec4(0.18, 0.22, 0.12, 1.0);

varying vec3 v_world_pos;

float bank_radius(float angle) {
	float sa = sin(angle);
	float open_channel = 0.0;
	if (sa < -0.22) {
		float d = sa + 1.0;
		open_channel = 18.0 * exp(-d * d * 2.8);
	}
	return 56.0 + open_channel + 6.0 * sin(angle * 4.0) + 4.0 * cos(angle * 3.0) + 2.4 * sin(angle * 7.0 + 0.6);
}

void vertex() {
	vec4 wp = MODEL_MATRIX * vec4(VERTEX, 1.0);
	v_world_pos = wp.xyz;
}

void fragment() {
	vec2 p = v_world_pos.xz;
	vec3 c1 = texture(mud_sand_tex, p * 0.055).rgb;
	vec3 c2 = texture(mud_sand_tex, p * 0.16 + vec2(0.37, 0.21)).rgb;
	vec3 bed = mix(c1, c2, 0.35) * tint_color.rgb;
	float br = bank_radius(atan(p.y, p.x));
	float shore_t = smoothstep(14.0, 0.0, br - length(p));
	bed = mix(bed, shore_color.rgb, shore_t * 0.72);
	ALBEDO = bed;
	ROUGHNESS = 0.95;
	SPECULAR = 0.08;
}
