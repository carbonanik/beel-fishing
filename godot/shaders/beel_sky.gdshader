shader_type sky;

uniform vec3 zenith_color : source_color = vec3(0.14, 0.44, 0.82);
uniform vec3 horizon_color : source_color = vec3(0.62, 0.82, 0.94);
uniform vec3 ground_mist_color : source_color = vec3(0.58, 0.78, 0.88);
uniform vec3 cloud_lit : source_color = vec3(0.96, 0.97, 0.95);
uniform vec3 cloud_shadow : source_color = vec3(0.68, 0.79, 0.88);
uniform vec3 sun_color : source_color = vec3(1.0, 0.92, 0.78);
uniform float sun_glow_strength = 0.50;
uniform float sun_disk_sharpness = 0.9990;
uniform float cloud_coverage = 0.48;
uniform float mist_band_strength = 0.45;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		v += noise(p) * amp;
		p *= 2.05;
		amp *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float h = clamp(dir.y, 0.0, 1.0);
	// Smooth atmospheric sky gradient
	vec3 sky = mix(horizon_color, zenith_color, pow(h, 0.55));

	// Below-horizon soft reflection fill matching Beel mist
	if (dir.y < 0.0) {
		sky = mix(horizon_color, ground_mist_color, clamp(-dir.y * 4.0, 0.0, 1.0));
	}

	// Atmospheric sunlit halo + crisp sun disk
	float sun_dot = max(0.0, dot(dir, LIGHT0_DIRECTION));
	sky += sun_color * pow(sun_dot, 8.0) * 0.22 * sun_glow_strength;
	sky += sun_color * pow(sun_dot, 42.0) * 0.55 * sun_glow_strength;
	sky += sun_color * smoothstep(sun_disk_sharpness - 0.0012, sun_disk_sharpness + 0.0004, sun_dot) * (1.2 + sun_glow_strength * 0.8);

	// Painterly fluffy cumulus clouds along the Beel horizon band
	if (dir.y > 0.005) {
		vec2 cuv = dir.xz / (dir.y + 0.16) * 0.92 + vec2(TIME * 0.004, TIME * 0.0014);
		float n = fbm(cuv * 1.32);
		float n2 = fbm(cuv * 1.32 + vec2(0.0, 0.16));
		float band = smoothstep(0.01, 0.13, dir.y) * (1.0 - smoothstep(0.42, 0.88, dir.y));
		float thr = mix(0.60, 0.41, cloud_coverage);
		float cloud = smoothstep(thr, thr + 0.18, n) * (0.24 + 0.76 * band);
		float shade = smoothstep(0.40, 0.70, n - n2 * 0.24 + 0.44 + pow(sun_dot, 4.0) * 0.14);
		vec3 cc = mix(cloud_shadow, cloud_lit, shade);
		// Warm sunlit cloud rims when looking near sun
		cc += sun_color * pow(sun_dot, 5.0) * (1.0 - smoothstep(thr, thr + 0.24, n)) * 0.42 * sun_glow_strength;
		sky = mix(sky, cc, cloud * 0.90);
	}

	// Soft horizon mist band blending seamlessly into distant village hills
	float mist_band = exp(-pow(abs(dir.y) * 9.5, 1.5)) * mist_band_strength;
	sky = mix(sky, ground_mist_color, clamp(mist_band, 0.0, 0.82));

	COLOR = sky;
}
