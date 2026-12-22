extends Node3D
class_name BeelFish
## Autonomous swimming AI for Bangladeshi Beel fish (Shol, Taki, Boal, Punti).

const SPECIES_DATA := {
	"shol": {
		"name_en": "Shol Snakehead",
		"name_bn": "শোল মাছ",
		"model": "res://assets/models/fish_shol.glb",
		"speed": 1.65,
		"hit_radius": 0.62,
		"scale": 1.38,
		"points": 220,
		"weight_min": 1.2,
		"weight_max": 3.4,
		"teta_bonus": 1.4,
		"depth": -0.18,
	},
	"taki": {
		"name_en": "Taki Snakehead",
		"name_bn": "টাকি মাছ",
		"model": "res://assets/models/fish_taki.glb",
		"speed": 1.25,
		"hit_radius": 0.54,
		"scale": 1.22,
		"points": 120,
		"weight_min": 0.4,
		"weight_max": 1.1,
		"teta_bonus": 1.1,
		"depth": -0.16,
	},
	"boal": {
		"name_en": "Boal Catfish",
		"name_bn": "বোয়াল মাছ",
		"model": "res://assets/models/fish_boal.glb",
		"speed": 1.95,
		"hit_radius": 0.66,
		"scale": 1.28,
		"points": 320,
		"weight_min": 2.1,
		"weight_max": 5.8,
		"teta_bonus": 1.6,
		"depth": -0.22,
	},
	"punti": {
		"name_en": "Punti Carp",
		"name_bn": "পুঁটি মাছ",
		"model": "res://assets/models/fish_punti.glb",
		"speed": 1.45,
		"hit_radius": 0.48,
		"scale": 1.35,
		"points": 90,
		"weight_min": 0.15,
		"weight_max": 0.5,
		"teta_bonus": 1.0,
		"depth": -0.15,
	},
}

var species: String = "taki"
var data: Dictionary = {}
var weight_kg: float = 0.8
var caught: bool = false
var spook_timer: float = 0.0
var home_center: Vector3 = Vector3.ZERO
var roam_radius: float = 12.0

var _target: Vector3 = Vector3.ZERO
var _velocity: Vector3 = Vector3.ZERO
var _swim_phase: float = 0.0
var _retarget_timer: float = 0.0
var _visual: Node3D
var _shadow_disc: MeshInstance3D
var _rng := RandomNumberGenerator.new()

func setup(sp: String, spawn_pos: Vector3, arena_center: Vector3 = Vector3.ZERO, arena_rad: float = 34.0) -> void:
	species = sp if SPECIES_DATA.has(sp) else "taki"
	data = SPECIES_DATA[species]
	_rng.randomize()
	weight_kg = snappedf(_rng.randf_range(data["weight_min"], data["weight_max"]), 0.05)
	home_center = arena_center
	roam_radius = arena_rad
	global_position = Vector3(spawn_pos.x, data["depth"], spawn_pos.z)
	_swim_phase = _rng.randf_range(0.0, TAU)

	var scene: PackedScene = load(data["model"])
	if scene:
		_visual = scene.instantiate()
		_visual.scale = Vector3.ONE * float(data["scale"])
		add_child(_visual)

	# Dark soft shadow cast directly below the fish onto the riverbed (boosts visibility!)
	_shadow_disc = MeshInstance3D.new()
	var quad := QuadMesh.new()
	var sl: float = 0.95 if species in ["shol", "boal"] else 0.65
	quad.size = Vector2(sl * 0.48, sl * 1.15)
	_shadow_disc.mesh = quad
	_shadow_disc.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	_shadow_disc.position = Vector3(0.0, -0.45, 0.0)
	var smat := StandardMaterial3D.new()
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(0.04, 0.14, 0.14, 0.42)
	_shadow_disc.material_override = smat
	add_child(_shadow_disc)

	_pick_new_target()

func _pick_new_target() -> void:
	var ang := _rng.randf_range(0.0, TAU)
	var dist := _rng.randf_range(4.0, roam_radius)
	_target = Vector3(
		home_center.x + cos(ang) * dist,
		float(data["depth"]) + _rng.randf_range(-0.04, 0.04),
		home_center.z + sin(ang) * dist
	)
	_retarget_timer = _rng.randf_range(3.5, 8.5)

func spook_from(origin: Vector3) -> void:
	if caught:
		return
	var away := (global_position - origin)
	away.y = 0.0
	if away.length() < 0.05:
		away = Vector3(1.0, 0.0, 0.0)
	away = away.normalized()
	_target = global_position + away * _rng.randf_range(8.0, 14.0)
	_target.y = float(data["depth"])
	spook_timer = 1.65

func mark_caught() -> void:
	caught = true
	if _shadow_disc:
		_shadow_disc.visible = false

func _process(delta: float) -> void:
	if caught:
		# Frantic wiggle on the spear tip while lifted!
		_swim_phase += delta * 26.0
		if _visual:
			_visual.rotation.y = sin(_swim_phase) * 0.28
		return

	_retarget_timer -= delta
	if _retarget_timer <= 0.0 or global_position.distance_to(_target) < 1.4:
		_pick_new_target()

	var base_spd: float = float(data["speed"])
	var spd := base_spd * (2.6 if spook_timer > 0.0 else 1.0)
	if spook_timer > 0.0:
		spook_timer = maxf(0.0, spook_timer - delta)

	var desired := (_target - global_position)
	desired.y = 0.0
	if desired.length() > 0.01:
		desired = desired.normalized() * spd
	_velocity = _velocity.lerp(desired, clampf(delta * 2.4, 0.0, 1.0))

	global_position += _velocity * delta
	global_position.y = float(data["depth"]) + sin(_swim_phase * 0.35) * 0.025

	# Clamp inside navigable Beel basin
	var offset := Vector2(global_position.x, global_position.z)
	if offset.length() > roam_radius + 2.0:
		offset = offset.normalized() * (roam_radius + 2.0)
		global_position.x = offset.x
		global_position.z = offset.y
		_pick_new_target()

	# Smoothly face swim direction (-Z forward in Godot!)
	if _velocity.length() > 0.08:
		var yaw := atan2(-_velocity.x, -_velocity.z)
		rotation.y = lerp_angle(rotation.y, yaw, clampf(delta * 4.5, 0.0, 1.0))

	# Lively swimming tail-swish motion
	var swim_rate := 5.5 + _velocity.length() * 3.8
	_swim_phase += delta * swim_rate
	if _visual:
		_visual.rotation.y = sin(_swim_phase) * (0.14 if spook_timer > 0.0 else 0.09)
		_visual.rotation.z = sin(_swim_phase * 0.5) * 0.035

func get_hit_radius() -> float:
	return float(data.get("hit_radius", 0.55))

func get_display_name() -> String:
	return "%s • %s" % [data["name_bn"], data["name_en"]]
