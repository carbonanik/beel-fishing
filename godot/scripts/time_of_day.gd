extends Node
class_name TimeOfDayManager
## Smooth Time-of-Day cycle: Morning Mist -> Bright Noon -> Golden Sunset (বিকেলের রোদ).

signal mood_changed(mood_name: String, label_text: String, auto_enabled: bool)

enum Mood { MORNING, NOON, SUNSET }

const MOOD_PRESETS := {
	Mood.MORNING: {
		"name": "morning",
		"label": "Morning Mist • সকাল",
		"sun_rot": Vector3(-16.5, 152.0, 0.0),
		"sun_color": Color(1.0, 0.87, 0.72),
		"sun_energy": 0.92,
		"ambient_color": Color(0.76, 0.84, 0.90),
		"ambient_energy": 0.42,
		"exposure": 0.92,
		"fog_color": Color(0.78, 0.83, 0.84),
		"fog_density": 0.0068,
		"fog_aerial": 0.44,
		"sky_zenith": Color(0.32, 0.52, 0.74),
		"sky_horizon": Color(0.84, 0.83, 0.80),
		"sky_ground_mist": Color(0.82, 0.84, 0.82),
		"cloud_lit": Color(0.98, 0.93, 0.88),
		"cloud_shadow": Color(0.70, 0.76, 0.82),
		"sun_glow": 0.78,
		"sun_sharp": 0.9986,
		"cloud_cov": 0.44,
		"mist_band": 0.78,
		"water_shallow": Color(0.14, 0.42, 0.40),
		"water_deep": Color(0.08, 0.25, 0.30),
		"water_mud": Color(0.20, 0.23, 0.16),
		"water_horizon": Color(0.68, 0.78, 0.80),
		"water_foam": Color(0.94, 0.95, 0.92),
		"water_caustic": Color(0.72, 0.88, 0.68),
		"water_duckweed": Color(0.50, 0.66, 0.32),
		"water_glint": 0.85,
		"water_refl": 0.50,
		"water_caustic_str": 0.30,
		"foliage_tint": Color(0.86, 0.94, 0.86),
		"foliage_shadow": Color(0.24, 0.34, 0.32),
		"foliage_rim_col": Color(1.0, 0.86, 0.66),
		"foliage_rim_str": 0.20,
		"palm_silhouette": 0.42,
		"flora_rim": 0.26,
		"hill_base": Color(0.32, 0.44, 0.44),
		"hill_ridge": Color(0.58, 0.68, 0.72),
		"hill_mist": 0.82,
		"hill_sun_haze": 0.48,
	},
	Mood.NOON: {
		"name": "noon",
		"label": "Bright Noon • দুপুর",
		"sun_rot": Vector3(-46.0, 42.0, 0.0),
		"sun_color": Color(1.0, 0.95, 0.84),
		"sun_energy": 1.08,
		"ambient_color": Color(0.74, 0.88, 0.98),
		"ambient_energy": 0.36,
		"exposure": 0.88,
		"fog_color": Color(0.64, 0.82, 0.92),
		"fog_density": 0.0028,
		"fog_aerial": 0.26,
		"sky_zenith": Color(0.14, 0.44, 0.82),
		"sky_horizon": Color(0.62, 0.82, 0.94),
		"sky_ground_mist": Color(0.62, 0.80, 0.90),
		"cloud_lit": Color(0.97, 0.98, 0.96),
		"cloud_shadow": Color(0.66, 0.78, 0.88),
		"sun_glow": 0.42,
		"sun_sharp": 0.9992,
		"cloud_cov": 0.48,
		"mist_band": 0.38,
		"water_shallow": Color(0.10, 0.44, 0.38),
		"water_deep": Color(0.05, 0.23, 0.28),
		"water_mud": Color(0.18, 0.22, 0.13),
		"water_horizon": Color(0.36, 0.66, 0.80),
		"water_foam": Color(0.93, 0.97, 0.96),
		"water_caustic": Color(0.64, 0.92, 0.66),
		"water_duckweed": Color(0.50, 0.70, 0.26),
		"water_glint": 0.55,
		"water_refl": 0.36,
		"water_caustic_str": 0.44,
		"foliage_tint": Color(0.98, 1.0, 0.90),
		"foliage_shadow": Color(0.16, 0.28, 0.18),
		"foliage_rim_col": Color(1.0, 0.94, 0.72),
		"foliage_rim_str": 0.22,
		"palm_silhouette": 0.0,
		"flora_rim": 0.20,
		"hill_base": Color(0.20, 0.36, 0.28),
		"hill_ridge": Color(0.42, 0.60, 0.66),
		"hill_mist": 0.48,
		"hill_sun_haze": 0.16,
	},
	Mood.SUNSET: {
		"name": "sunset",
		"label": "Golden Sunset • বিকেলের রোদ",
		"sun_rot": Vector3(-8.5, 168.0, 0.0),
		"sun_color": Color(1.0, 0.62, 0.28),
		"sun_energy": 1.38,
		"ambient_color": Color(0.68, 0.52, 0.48),
		"ambient_energy": 0.34,
		"exposure": 0.94,
		"fog_color": Color(0.84, 0.52, 0.36),
		"fog_density": 0.0040,
		"fog_aerial": 0.36,
		"sky_zenith": Color(0.18, 0.22, 0.44),
		"sky_horizon": Color(0.96, 0.56, 0.30),
		"sky_ground_mist": Color(0.88, 0.54, 0.34),
		"cloud_lit": Color(1.0, 0.78, 0.48),
		"cloud_shadow": Color(0.46, 0.32, 0.40),
		"sun_glow": 1.45,
		"sun_sharp": 0.9980,
		"cloud_cov": 0.52,
		"mist_band": 0.58,
		"water_shallow": Color(0.16, 0.28, 0.24),
		"water_deep": Color(0.09, 0.16, 0.22),
		"water_mud": Color(0.20, 0.16, 0.10),
		"water_horizon": Color(0.94, 0.56, 0.32),
		"water_foam": Color(0.98, 0.84, 0.68),
		"water_caustic": Color(0.96, 0.72, 0.36),
		"water_duckweed": Color(0.46, 0.52, 0.22),
		"water_glint": 1.95,
		"water_refl": 0.66,
		"water_caustic_str": 0.22,
		"foliage_tint": Color(0.76, 0.64, 0.48),
		"foliage_shadow": Color(0.10, 0.12, 0.14),
		"foliage_rim_col": Color(1.0, 0.64, 0.24),
		"foliage_rim_str": 0.48,
		"palm_silhouette": 0.68,
		"flora_rim": 0.58,
		"hill_base": Color(0.24, 0.20, 0.24),
		"hill_ridge": Color(0.56, 0.38, 0.36),
		"hill_mist": 0.56,
		"hill_sun_haze": 0.78,
	},
}

var env: Environment
var sky_mat: ShaderMaterial
var sun: DirectionalLight3D
var water_mat: ShaderMaterial
var bed_mat: ShaderMaterial
var scenery: BeelScenery

var auto_cycle: bool = false
var cycle_speed: float = 0.018 # Full Morning -> Noon -> Sunset loop ~55s
var current_mood: int = Mood.NOON
var _phase: float = 1.0 # 0 = Morning, 1 = Noon, 2 = Sunset
var _target_phase: float = 1.0

func setup(e: Environment, sm: ShaderMaterial, s: DirectionalLight3D, wm: ShaderMaterial, bm: ShaderMaterial, sc: BeelScenery) -> void:
	env = e
	sky_mat = sm
	sun = s
	water_mat = wm
	bed_mat = bm
	scenery = sc
	set_mood(Mood.NOON, true)

func set_mood(mood: int, instant: bool = false) -> void:
	current_mood = mood
	auto_cycle = false
	_target_phase = float(mood)
	if instant:
		_phase = _target_phase
		_apply_blended(_phase)
	var p: Dictionary = MOOD_PRESETS[mood]
	mood_changed.emit(p["name"], p["label"], false)

func cycle_next() -> void:
	if not auto_cycle:
		if current_mood == Mood.NOON:
			set_mood(Mood.SUNSET)
		elif current_mood == Mood.SUNSET:
			set_mood(Mood.MORNING)
		else:
			auto_cycle = true
			mood_changed.emit("auto", "Auto Cycle • দিন-বিকেল", true)
	else:
		set_mood(Mood.NOON)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_T:
			cycle_next()

func _process(delta: float) -> void:
	if auto_cycle:
		_phase = fposmod(_phase + delta * cycle_speed * 3.0, 3.0)
		_apply_blended(_phase)
	elif absf(_phase - _target_phase) > 0.002:
		_phase = lerpf(_phase, _target_phase, clampf(delta * 2.2, 0.0, 1.0))
		_apply_blended(_phase)

func _apply_blended(ph: float) -> void:
	var a_idx: int = int(floorf(ph)) % 3
	var b_idx: int = (a_idx + 1) % 3
	var t: float = ph - floorf(ph)
	t = t * t * (3.0 - 2.0 * t)
	var pa: Dictionary = MOOD_PRESETS[a_idx]
	var pb: Dictionary = MOOD_PRESETS[b_idx]

	var lc := func(k: String) -> Color: return (pa[k] as Color).lerp(pb[k] as Color, t)
	var lf := func(k: String) -> float: return lerpf(float(pa[k]), float(pb[k]), t)

	# Sun orientation & lighting
	if sun:
		var ra: Vector3 = pa["sun_rot"]
		var rb: Vector3 = pb["sun_rot"]
		sun.rotation_degrees = ra.lerp(rb, t)
		sun.light_color = lc.call("sun_color")
		sun.light_energy = lf.call("sun_energy")

	var sun_dir := sun.global_transform.basis.z.normalized() if sun else Vector3(0.4, 0.6, -0.6).normalized()
	var sun_col: Color = lc.call("sun_color")

	if env:
		env.ambient_light_color = lc.call("ambient_color")
		env.ambient_light_energy = lf.call("ambient_energy")
		env.tonemap_exposure = lf.call("exposure")
		env.fog_light_color = lc.call("fog_color")
		env.fog_density = lf.call("fog_density")
		env.fog_aerial_perspective = lf.call("fog_aerial")

	if sky_mat:
		sky_mat.set_shader_parameter("zenith_color", lc.call("sky_zenith"))
		sky_mat.set_shader_parameter("horizon_color", lc.call("sky_horizon"))
		sky_mat.set_shader_parameter("ground_mist_color", lc.call("sky_ground_mist"))
		sky_mat.set_shader_parameter("cloud_lit", lc.call("cloud_lit"))
		sky_mat.set_shader_parameter("cloud_shadow", lc.call("cloud_shadow"))
		sky_mat.set_shader_parameter("sun_color", sun_col)
		sky_mat.set_shader_parameter("sun_glow_strength", lf.call("sun_glow"))
		sky_mat.set_shader_parameter("sun_disk_sharpness", lf.call("sun_sharp"))
		sky_mat.set_shader_parameter("cloud_coverage", lf.call("cloud_cov"))
		sky_mat.set_shader_parameter("mist_band_strength", lf.call("mist_band"))

	if water_mat:
		water_mat.set_shader_parameter("shallow_color", lc.call("water_shallow"))
		water_mat.set_shader_parameter("deep_color", lc.call("water_deep"))
		water_mat.set_shader_parameter("shore_mud_color", lc.call("water_mud"))
		water_mat.set_shader_parameter("horizon_color", lc.call("water_horizon"))
		water_mat.set_shader_parameter("foam_color", lc.call("water_foam"))
		water_mat.set_shader_parameter("caustic_color", lc.call("water_caustic"))
		water_mat.set_shader_parameter("duckweed_tint", lc.call("water_duckweed"))
		water_mat.set_shader_parameter("sun_color", sun_col)
		water_mat.set_shader_parameter("sun_dir", sun_dir)
		water_mat.set_shader_parameter("sun_glint_strength", lf.call("water_glint"))
		water_mat.set_shader_parameter("reflection_strength", lf.call("water_refl"))
		water_mat.set_shader_parameter("caustic_strength", lf.call("water_caustic_str"))

	if bed_mat:
		bed_mat.set_shader_parameter("tint_color", lc.call("water_shallow").lerp(Color.WHITE, 0.45))

	if scenery:
		var f_tint: Color = lc.call("foliage_tint")
		var f_shad: Color = lc.call("foliage_shadow")
		var f_rim_c: Color = lc.call("foliage_rim_col")
		var f_rim_s: float = lf.call("foliage_rim_str")
		var p_sil: float = lf.call("palm_silhouette")
		for fm in scenery.foliage_materials:
			fm.set_shader_parameter("tint_color", f_tint)
			fm.set_shader_parameter("shadow_tint", f_shad)
			fm.set_shader_parameter("rim_color", f_rim_c)
			fm.set_shader_parameter("rim_strength", f_rim_s)
			fm.set_shader_parameter("sun_dir", sun_dir)
			fm.set_shader_parameter("silhouette_darkness", p_sil)

		var fl_rim: float = lf.call("flora_rim")
		for flm in scenery.flora_materials:
			flm.set_shader_parameter("sun_dir", sun_dir)
			flm.set_shader_parameter("rim_color", f_rim_c)
			flm.set_shader_parameter("rim_strength", fl_rim)

		var foam_c: Color = lc.call("water_foam")
		for cm in scenery.foam_materials:
			cm.set_shader_parameter("foam_color", foam_c)

		var h_base: Color = lc.call("hill_base")
		var h_ridge: Color = lc.call("hill_ridge")
		var h_mist_c: Color = lc.call("fog_color")
		var h_mist_s: float = lf.call("hill_mist")
		var h_sun_h: float = lf.call("hill_sun_haze")
		for hm in scenery.hill_materials:
			var mul: float = float(hm.get_meta("mist_mul", 1.0))
			hm.set_shader_parameter("base_color", h_base.lerp(h_mist_c, (mul - 0.65) * 0.45))
			hm.set_shader_parameter("ridge_color", h_ridge.lerp(h_mist_c, (mul - 0.55) * 0.35))
			hm.set_shader_parameter("mist_color", h_mist_c)
			hm.set_shader_parameter("mist_strength", clampf(h_mist_s * mul, 0.0, 0.96))
			hm.set_shader_parameter("sun_haze_strength", h_sun_h * mul)
			hm.set_shader_parameter("sun_color", sun_col)
			hm.set_shader_parameter("sun_dir", sun_dir)
