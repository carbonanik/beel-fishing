shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform bool use_texture = false;
uniform bool use_alpha_scissor = false;
uniform vec4 base_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.84, 0.48, 1.0);
uniform vec3 sun_dir = vec3(0.42, 0.64, -0.64);
uniform float rim_strength = 0.22;
uniform float roughness_val = 0.52;
uniform float specular_val = 0.30;

void fragment() {
	vec3 col = base_color.rgb * COLOR.rgb;
	if (use_texture) {
		vec4 t = texture(albedo_tex, UV);
		if (use_alpha_scissor && t.a < 0.42) {
			discard;
		}
		col = t.rgb * COLOR.rgb * base_color.rgb;
	}

	// Soft sunlit waxy sheen / rim translucency on floating petals & leaves
	vec3 view_dir_w = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float ndv = 1.0 - clamp(dot(normalize(VIEW), NORMAL), 0.0, 1.0);
	float back_lit = pow(max(0.0, dot(-view_dir_w, normalize(sun_dir))), 3.0);
	col += rim_color.rgb * (back_lit * 0.65 + pow(ndv, 3.0) * 0.35) * rim_strength;

	ALBEDO = col;
	ROUGHNESS = roughness_val;
	SPECULAR = specular_val;
}
