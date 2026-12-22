extends Node3D
## Main Beel Fishing world assembler: sky, sun, riverbed, animated water, flora, treeline, boat, fish & HUD.

var boat: BoatController
var env_res: Environment
var sky_mat: ShaderMaterial
var sun_light: DirectionalLight3D
var water_mat: ShaderMaterial
var bed_mat: ShaderMaterial
var scenery: BeelScenery
var time_mgr: TimeOfDayManager
var fish_container: Node3D
var spear_sys: SpearSystem
var hud: BeelHUD
var sfx: Node

var water_time: float = 0.0
var caught_count: int = 0
var score: int = 0
var total_weight: float = 0.0
var endless_mode: bool = false
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	_build_environment()
	_build_water_and_bed()
	_build_scenery()
	_build_sfx()
	_build_boat_and_character()
	_build_fish_school()
	_build_systems_and_hud()
	_build_time_of_day()

func _build_environment() -> void:
	# Atmospheric sky shader with clouds, sun halo & horizon mist
	sky_mat = ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/beel_sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env_res = Environment.new()
	env_res.background_mode = Environment.BG_SKY
	env_res.sky = sky
	env_res.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env_res.ambient_light_color = Color(0.74, 0.88, 0.98)
	env_res.ambient_light_energy = 0.36
	env_res.tonemap_mode = Environment.TONE_MAPPER_ACES
	env_res.tonemap_exposure = 0.88
	env_res.fog_enabled = true
	env_res.fog_light_color = Color(0.64, 0.82, 0.92)
	env_res.fog_density = 0.0028
	env_res.fog_aerial_perspective = 0.26

	var we := WorldEnvironment.new()
	we.environment = env_res
	add_child(we)

	# Directional sun driven by TimeOfDayManager
	sun_light = DirectionalLight3D.new()
	sun_light.light_color = Color(1.0, 0.95, 0.84)
	sun_light.light_energy = 1.08
	sun_light.shadow_enabled = true
	sun_light.rotation_degrees = Vector3(-46.0, 42.0, 0.0)
	add_child(sun_light)

func _build_water_and_bed() -> void:
	# Shallow sunlit sandy-emerald riverbed with soft mud/sand variation
	var bed := MeshInstance3D.new()
	var bplane := PlaneMesh.new()
	bplane.size = Vector2(220.0, 220.0)
	bed.mesh = bplane
	bed.position.y = -0.82
	bed_mat = ShaderMaterial.new()
	bed_mat.shader = load("res://shaders/beel_bed.gdshader")
	bed_mat.set_shader_parameter("mud_sand_tex", load("res://assets/textures/mud_sand.png"))
	bed.material_override = bed_mat
	add_child(bed)

	# Organic Beel water plane with dual scrolling caustics, duckweed, shoreline fade & sun reflections
	var water := MeshInstance3D.new()
	var wplane := PlaneMesh.new()
	wplane.size = Vector2(220.0, 220.0)
	wplane.subdivide_width = 96
	wplane.subdivide_depth = 96
	water.mesh = wplane
	water.position.y = 0.0
	water_mat = ShaderMaterial.new()
	water_mat.shader = load("res://shaders/beel_water.gdshader")
	water_mat.set_shader_parameter("caustics_a_tex", load("res://assets/textures/caustics_a.png"))
	water_mat.set_shader_parameter("caustics_b_tex", load("res://assets/textures/caustics_b.png"))
	water_mat.set_shader_parameter("mud_sand_tex", load("res://assets/textures/mud_sand.png"))
	water_mat.set_shader_parameter("duckweed_tex", load("res://assets/textures/duckweed.png"))
	water.material_override = water_mat
	add_child(water)

func _build_scenery() -> void:
	scenery = BeelScenery.new()
	scenery.name = "BeelScenery"
	add_child(scenery)
	scenery.build_all()

func _build_time_of_day() -> void:
	time_mgr = TimeOfDayManager.new()
	time_mgr.name = "TimeOfDay"
	add_child(time_mgr)
	time_mgr.setup(env_res, sky_mat, sun_light, water_mat, bed_mat, scenery)
	time_mgr.mood_changed.connect(func(_n, label, auto_en): hud.set_time_label(label, auto_en))
	hud.time_cycle_requested.connect(func(): time_mgr.cycle_next())
	hud.set_time_label(TimeOfDayManager.MOOD_PRESETS[TimeOfDayManager.Mood.NOON]["label"], false)

func _build_sfx() -> void:
	var sfx_script: Script = load("res://scripts/sfx_manager.gd")
	sfx = Node.new()
	sfx.set_script(sfx_script)
	add_child(sfx)

func _build_boat_and_character() -> void:
	boat = BoatController.new()
	boat.name = "PlayerNouka"
	boat.sfx = sfx
	add_child(boat)

	var bv := Node3D.new()
	bv.name = "BoatVisual"
	bv.position.y = 0.16
	boat.add_child(bv)

	# Wooden Bangladeshi Nouka
	var nouka_scn: PackedScene = load("res://assets/models/nouka.glb")
	var nouka_inst := nouka_scn.instantiate() as Node3D
	nouka_inst.name = "NoukaHull"
	bv.add_child(nouka_inst)

	# Barefoot Bangladeshi fisherman in plaid lungi standing mid-fore inside boat
	var fish_scn: PackedScene = load("res://assets/models/fisherman.glb")
	var f_inst := fish_scn.instantiate() as Node3D
	f_inst.name = "Fisherman"
	f_inst.position = Vector3(-0.04, -0.06, -0.22)
	f_inst.rotation_degrees = Vector3(0.0, -18.0, 0.0)
	bv.add_child(f_inst)

	# Props inside the boat: Khalui woven basket, Boitha paddle, bamboo Logi pole
	var khalui := (load("res://assets/models/khalui.glb") as PackedScene).instantiate() as Node3D
	khalui.position = Vector3(0.14, -0.05, 0.88)
	khalui.rotation_degrees = Vector3(0.0, 28.0, 0.0)
	bv.add_child(khalui)

	var boitha := (load("res://assets/models/boitha.glb") as PackedScene).instantiate() as Node3D
	boitha.name = "Boitha"
	boitha.position = Vector3(-0.34, 0.26, 0.62)
	boitha.rotation_degrees = Vector3(78.0, -12.0, -18.0)
	bv.add_child(boitha)

	var logi := (load("res://assets/models/logi.glb") as PackedScene).instantiate() as Node3D
	logi.position = Vector3(-0.44, 0.34, -0.10)
	logi.rotation_degrees = Vector3(0.0, -3.0, 0.0)
	bv.add_child(logi)

	# Camera rig
	var pivot := Node3D.new()
	pivot.name = "CamPivot"
	boat.add_child(pivot)
	var cam := Camera3D.new()
	cam.name = "Camera3D"
	cam.fov = 58.0
	cam.near = 0.1
	cam.far = 260.0
	cam.position = Vector3(-0.88, 2.08, 2.95)
	pivot.add_child(cam)
	cam.current = true
	cam.look_at(Vector3(0.45, 0.58, -3.2), Vector3.UP)

	# Re-bind cached refs after creating children
	boat.boat_visual = bv
	boat.fisherman_root = f_inst
	boat.fisherman_rig = boat._find_skeleton(f_inst)
	boat.boitha_node = boitha
	boat.cam_pivot = pivot
	boat.camera = cam

func _build_fish_school() -> void:
	fish_container = Node3D.new()
	fish_container.name = "FishSchool"
	add_child(fish_container)

	# Guarantee an iconic hero Shol snakehead swimming clearly right off the starboard bow!
	_spawn_fish("shol", Vector3(1.55, 0.0, -3.55))
	_spawn_fish("punti", Vector3(-1.4, 0.0, -5.2))
	_spawn_fish("taki", Vector3(2.8, 0.0, -5.6))

	# Spawn lively school of all 4 species across the Beel
	var pool := ["taki", "taki", "punti", "punti", "shol", "shol", "boal"]
	for i in range(18):
		var a := _rng.randf_range(0.0, TAU)
		var d := _rng.randf_range(4.5, 28.0)
		var sp: String = pool[i % pool.size()]
		_spawn_fish(sp, Vector3(cos(a) * d, 0.0, sin(a) * d))

func _spawn_fish(species: String, pos: Vector3) -> void:
	var f := BeelFish.new()
	fish_container.add_child(f)
	f.setup(species, pos, Vector3.ZERO, 34.0)

func _build_systems_and_hud() -> void:
	spear_sys = SpearSystem.new()
	spear_sys.name = "SpearSystem"
	add_child(spear_sys)
	spear_sys.setup(boat, boat.camera, water_mat, fish_container, sfx)

	hud = BeelHUD.new()
	hud.name = "HUD"
	add_child(hud)

	spear_sys.caught_fish.connect(_on_fish_caught)
	spear_sys.missed_strike.connect(func(): hud.show_miss_toast())
	spear_sys.weapon_changed.connect(func(wid): hud.set_active_weapon(wid))
	spear_sys.meter_updated.connect(func(a, v, mn, mx): hud.update_strike_meter(a, v, mn, mx))
	hud.weapon_selected.connect(func(wid): spear_sys.switch_weapon(wid))
	hud.replay_requested.connect(_reset_game)
	hud.continue_endless_requested.connect(func(): endless_mode = true)
	hud.update_score(0, 0)

func _on_fish_caught(fdata: Dictionary, weight_kg: float, pts: int, perfect: bool) -> void:
	caught_count += 1
	score += pts
	total_weight += weight_kg
	hud.update_score(caught_count, score)
	hud.show_catch_toast("%s • %s" % [fdata["name_bn"], fdata["name_en"]], weight_kg, pts, perfect)

	# Keep the Beel lively by respawning a fresh fish slightly away
	var sp_keys := ["taki", "shol", "punti", "boal"]
	var a := _rng.randf_range(0.0, TAU)
	var d := _rng.randf_range(8.0, 22.0)
	_spawn_fish(sp_keys[_rng.randi() % sp_keys.size()], boat.global_position + Vector3(cos(a) * d, 0.0, sin(a) * d))

	if not endless_mode and caught_count >= BeelHUD.GOAL_COUNT:
		hud.show_victory(caught_count, score, total_weight)

func _reset_game() -> void:
	caught_count = 0
	score = 0
	total_weight = 0.0
	endless_mode = false
	hud.update_score(0, 0)
	boat.global_position = Vector3.ZERO
	boat.rotation = Vector3.ZERO
	boat.speed = 0.0

func _process(delta: float) -> void:
	water_time += delta
	if scenery:
		scenery.update_wave_and_wind(water_time, boat.global_position if boat else Vector3(999.0, 0.0, 999.0))
	if water_mat and boat:
		water_mat.set_shader_parameter("water_time", water_time)
		water_mat.set_shader_parameter("boat_pos", Vector2(boat.global_position.x, boat.global_position.z))
		water_mat.set_shader_parameter("boat_dir", boat.get_forward_2d())
		water_mat.set_shader_parameter("boat_speed", boat.speed)
		boat.water_time = water_time
