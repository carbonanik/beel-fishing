extends Node
class_name SpearSystem
## Koch & Teta aiming arc, water ripple reticle, curved timing strike meter, throw & catch logic.

signal caught_fish(fish_data: Dictionary, weight_kg: float, points: int, perfect: bool)
signal missed_strike
signal weapon_changed(weapon_id: String)
signal meter_updated(active: bool, value: float, sweet_min: float, sweet_max: float)

const WEAPONS := {
	"koch": {
		"name": "Koch (কোচ)",
		"model": "res://assets/models/koch.glb",
		"range_max": 9.8,
		"hit_bonus": 0.42,
		"flight_time": 0.38,
		"sweet_min": 0.56,
		"sweet_max": 0.80,
		"speed_mult": 1.0,
	},
	"teta": {
		"name": "Teta (টেটা)",
		"model": "res://assets/models/teta.glb",
		"range_max": 12.2,
		"hit_bonus": 0.22,
		"flight_time": 0.30,
		"sweet_min": 0.62,
		"sweet_max": 0.78,
		"speed_mult": 1.25,
	},
}

var boat: BoatController
var camera: Camera3D
var water_mat: ShaderMaterial
var sfx: Node
var fish_container: Node3D
var hud: Node

var current_weapon: String = "koch"
var spear_node: Node3D
var _koch_model: Node3D
var _teta_model: Node3D

# Aiming visuals (dashed curved trajectory arc + concentric ripple reticle matching ref image 1)
var _arc_segments: Array[MeshInstance3D] = []
var _reticle_root: Node3D
var _reticle_outer: MeshInstance3D
var _reticle_inner: MeshInstance3D
var _splash_particles: CPUParticles3D

# Throw / Strike state machine
enum State { AIMING, CHARGING, THROWING, RETRIEVING }
var state: int = State.AIMING
var aim_point: Vector3 = Vector3(1.55, 0.0, -3.55)
var _mouse_active: bool = false
var _meter_val: float = 0.0
var _meter_dir: float = 1.0
var _flight_t: float = 0.0
var _flight_start: Vector3 = Vector3.ZERO
var _flight_end: Vector3 = Vector3.ZERO
var _flight_peak: float = 2.0
var _last_perfect: bool = false
var _caught_fish_ref: BeelFish = null
var _ripple_age: float = 99.0
var _ripple_pos: Vector2 = Vector2.ZERO

# Fisherman procedural pose bones (rest-relative so arms & spine bend cleanly!)
var _skel: Skeleton3D
var _rest_rots: Dictionary = {}
var _pose_charge: float = 0.0
var _pose_throw: float = 0.0

func setup(b: BoatController, cam: Camera3D, wmat: ShaderMaterial, f_cont: Node3D, sfx_node: Node) -> void:
	boat = b
	camera = cam
	water_mat = wmat
	fish_container = f_cont
	sfx = sfx_node
	_skel = boat.fisherman_rig
	_cache_rest_rotations()

	_build_weapon_models()
	_build_aim_arc_and_reticle()
	_build_splash_particles()

func _cache_rest_rotations() -> void:
	_rest_rots.clear()
	if _skel == null:
		return
	for i in range(_skel.get_bone_count()):
		var bname := _skel.get_bone_name(i)
		_rest_rots[bname] = _skel.get_bone_rest(i).basis.get_rotation_quaternion()

func _build_weapon_models() -> void:
	spear_node = Node3D.new()
	spear_node.name = "ActiveSpear"
	boat.boat_visual.add_child(spear_node)

	var ks: PackedScene = load(WEAPONS["koch"]["model"])
	_koch_model = ks.instantiate()
	spear_node.add_child(_koch_model)

	var ts: PackedScene = load(WEAPONS["teta"]["model"])
	_teta_model = ts.instantiate()
	_teta_model.visible = false
	spear_node.add_child(_teta_model)

func _build_aim_arc_and_reticle() -> void:
	var seg_mat := StandardMaterial3D.new()
	seg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	seg_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	seg_mat.albedo_color = Color(0.92, 0.99, 1.0, 0.78)
	seg_mat.no_depth_test = false

	var world_root: Node = boat.get_parent() if boat and boat.get_parent() else get_tree().root

	# 11 clean glowing dash segments curving from spear tip down to target water point
	for i in range(11):
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.085, 0.028, 0.24)
		mi.mesh = box
		mi.material_override = seg_mat
		world_root.add_child(mi)
		_arc_segments.append(mi)

	# Concentric glowing water reticle (matching ref image 1!)
	_reticle_root = Node3D.new()
	world_root.add_child(_reticle_root)

	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.albedo_color = Color(0.94, 1.0, 1.0, 0.88)

	_reticle_outer = _make_ring(0.76, 0.84, ring_mat)
	_reticle_root.add_child(_reticle_outer)
	_reticle_inner = _make_ring(0.36, 0.42, ring_mat)
	_reticle_root.add_child(_reticle_inner)

	# 4 short crosshair ticks around outer ring
	for k in range(4):
		var tick := MeshInstance3D.new()
		var tbox := BoxMesh.new()
		tbox.size = Vector3(0.06, 0.012, 0.28)
		tick.mesh = tbox
		tick.material_override = ring_mat
		var a := float(k) * PI * 0.5
		tick.position = Vector3(sin(a) * 0.86, 0.02, cos(a) * 0.86)
		tick.rotation.y = a
		_reticle_root.add_child(tick)

func _make_ring(r_in: float, r_out: float, mat: Material) -> MeshInstance3D:
	var torus := TorusMesh.new()
	torus.inner_radius = r_in
	torus.outer_radius = r_out
	torus.rings = 32
	torus.ring_segments = 8
	var mi := MeshInstance3D.new()
	mi.mesh = torus
	mi.scale = Vector3(1.0, 0.12, 1.0)
	mi.material_override = mat
	return mi

func _build_splash_particles() -> void:
	_splash_particles = CPUParticles3D.new()
	_splash_particles.emitting = false
	_splash_particles.one_shot = true
	_splash_particles.amount = 28
	_splash_particles.lifetime = 0.72
	_splash_particles.explosiveness = 0.92
	_splash_particles.direction = Vector3(0.0, 1.0, 0.0)
	_splash_particles.spread = 36.0
	_splash_particles.initial_velocity_min = 2.6
	_splash_particles.initial_velocity_max = 5.4
	_splash_particles.gravity = Vector3(0.0, -9.8, 0.0)
	_splash_particles.scale_amount_min = 0.08
	_splash_particles.scale_amount_max = 0.20
	var pm := SphereMesh.new()
	pm.radius = 0.5
	pm.height = 1.0
	pm.radial_segments = 6
	pm.rings = 4
	_splash_particles.mesh = pm
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.albedo_color = Color(0.92, 0.98, 1.0, 0.85)
	_splash_particles.material_override = pmat
	var world_root: Node = boat.get_parent() if boat and boat.get_parent() else get_tree().root
	world_root.add_child(_splash_particles)

func switch_weapon(wid: String) -> void:
	if not WEAPONS.has(wid) or wid == current_weapon:
		return
	current_weapon = wid
	_koch_model.visible = (wid == "koch")
	_teta_model.visible = (wid == "teta")
	if sfx and sfx.has_method("play_switch"):
		sfx.play_switch()
	weapon_changed.emit(current_weapon)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse_active = true
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_1:
			switch_weapon("koch")
		elif event.keycode == KEY_2:
			switch_weapon("teta")
		elif event.keycode == KEY_TAB:
			switch_weapon("teta" if current_weapon == "koch" else "koch")
		elif event.keycode == KEY_SPACE and state == State.AIMING:
			_begin_charge()
	elif event is InputEventKey and not event.pressed:
		if event.keycode == KEY_SPACE and state == State.CHARGING:
			_release_strike()

	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and state == State.AIMING:
			_begin_charge()
		elif not event.pressed and state == State.CHARGING:
			_release_strike()

func _begin_charge() -> void:
	state = State.CHARGING
	_meter_val = 0.08
	_meter_dir = 1.0

func _release_strike() -> void:
	var wd: Dictionary = WEAPONS[current_weapon]
	var smin: float = wd["sweet_min"]
	var smax: float = wd["sweet_max"]
	_last_perfect = (_meter_val >= smin and _meter_val <= smax)
	meter_updated.emit(false, _meter_val, smin, smax)

	state = State.THROWING
	_flight_t = 0.0
	_flight_start = spear_node.global_position
	_flight_end = aim_point
	_flight_peak = maxf(_flight_start.y, _flight_end.y) + clampf(_flight_start.distance_to(_flight_end) * 0.24, 1.0, 2.5)
	_pose_throw = 1.0

	if sfx and sfx.has_method("play_throw"):
		sfx.play_throw(_last_perfect)

func _process(delta: float) -> void:
	_update_ripple_uniform(delta)
	_update_aim_point()

	var wd: Dictionary = WEAPONS[current_weapon]

	if state == State.AIMING:
		_pose_charge = lerpf(_pose_charge, 0.0, delta * 6.0)
		_pose_throw = lerpf(_pose_throw, 0.0, delta * 6.0)
		_position_spear_in_hand(0.0)
		_update_arc_visuals(true)
		meter_updated.emit(false, 0.0, wd["sweet_min"], wd["sweet_max"])

	elif state == State.CHARGING:
		_pose_charge = lerpf(_pose_charge, 1.0, delta * 8.0)
		var osc_spd := 1.45 * float(wd["speed_mult"])
		_meter_val += _meter_dir * osc_spd * delta
		if _meter_val >= 1.0:
			_meter_val = 1.0
			_meter_dir = -1.0
		elif _meter_val <= 0.0:
			_meter_val = 0.0
			_meter_dir = 1.0
		_position_spear_in_hand(_pose_charge)
		_update_arc_visuals(true)
		meter_updated.emit(true, _meter_val, wd["sweet_min"], wd["sweet_max"])

	elif state == State.THROWING:
		_update_arc_visuals(false)
		var dur: float = float(wd["flight_time"]) * (0.85 if _last_perfect else 1.0)
		_flight_t += delta / dur
		var u := clampf(_flight_t, 0.0, 1.0)
		var pos := _parabola(_flight_start, _flight_end, _flight_peak, u)
		var next_pos := _parabola(_flight_start, _flight_end, _flight_peak, minf(1.0, u + 0.04))
		# Reparent visually via world transform during flight
		spear_node.global_position = pos
		var dir := (next_pos - pos)
		if dir.length() > 0.001:
			spear_node.look_at(pos + dir.normalized(), Vector3.UP)
		if u >= 1.0:
			_resolve_impact()

	elif state == State.RETRIEVING:
		_update_arc_visuals(false)
		_flight_t += delta / (0.68 if _caught_fish_ref else 0.42)
		var u := clampf(_flight_t, 0.0, 1.0)
		var hand_world := boat.boat_visual.to_global(Vector3(0.32, 1.62, -0.18))
		var p := _flight_end.lerp(hand_world, u) + Vector3(0.0, sin(u * PI) * 0.85, 0.0)
		spear_node.global_position = p
		spear_node.look_at(hand_world, Vector3.UP)
		if _caught_fish_ref:
			_caught_fish_ref.global_position = p + spear_node.global_transform.basis.z * -1.95
		if u >= 1.0:
			if _caught_fish_ref:
				_caught_fish_ref.queue_free()
				_caught_fish_ref = null
			state = State.AIMING
			_pose_throw = 0.0
			_position_spear_in_hand(0.0)

	_apply_fisherman_pose()

func _update_aim_point() -> void:
	if camera == null or state in [State.THROWING, State.RETRIEVING] or not _mouse_active:
		return
	var mp := get_viewport().get_mouse_position()
	var ray_o := camera.project_ray_origin(mp)
	var ray_d := camera.project_ray_normal(mp)
	# Intersect ray with water plane y = 0
	if absf(ray_d.y) > 0.001:
		var t := -ray_o.y / ray_d.y
		if t > 0.5 and t < 45.0:
			var hit := ray_o + ray_d * t
			var boat_pos := boat.global_position
			var offset := Vector3(hit.x - boat_pos.x, 0.0, hit.z - boat_pos.z)
			var max_r: float = float(WEAPONS[current_weapon]["range_max"])
			if offset.length() > max_r:
				offset = offset.normalized() * max_r
			if offset.length() < 1.85:
				offset = offset.normalized() * 1.85
			aim_point = Vector3(boat_pos.x + offset.x, 0.0, boat_pos.z + offset.z)

func _position_spear_in_hand(charge: float) -> void:
	# Held naturally out to his right side angled forward-downward toward the target fish!
	var hand_local := Vector3(0.46, 1.48 + charge * 0.14, -0.35 + charge * 0.35)
	spear_node.position = hand_local
	var aim_world := aim_point + Vector3(0.0, -0.10, 0.0)
	spear_node.look_at(aim_world, Vector3.UP)

func _update_arc_visuals(show: bool) -> void:
	if _reticle_root == null:
		return
	for s in _arc_segments:
		s.visible = show
	_reticle_root.visible = show
	if not show:
		return

	var p0 := spear_node.global_position + (-spear_node.global_transform.basis.z * 0.85)
	var p1 := aim_point + Vector3(0.0, 0.04, 0.0)
	var peak := maxf(p0.y, p1.y) + clampf(p0.distance_to(p1) * 0.18, 0.55, 1.15)

	for i in range(_arc_segments.size()):
		var u := float(i + 1) / float(_arc_segments.size() + 1)
		var pos := _parabola(p0, p1, peak, u)
		var next := _parabola(p0, p1, peak, minf(1.0, u + 0.05))
		var seg := _arc_segments[i]
		seg.global_position = pos
		seg.look_at(next, Vector3.UP)
		# Gently pulse dashed arc forward!
		var pulse := 0.85 + 0.25 * sin(Time.get_ticks_msec() * 0.008 - float(i) * 0.7)
		seg.scale = Vector3(pulse, 1.0, 1.0)

	_reticle_root.global_position = Vector3(aim_point.x, 0.04, aim_point.z)
	var r_pulse := 0.94 + 0.08 * sin(Time.get_ticks_msec() * 0.006)
	_reticle_outer.scale = Vector3(r_pulse, 0.12, r_pulse)
	var i_pulse := 1.06 - 0.14 * _meter_val if state == State.CHARGING else 0.92 + 0.08 * cos(Time.get_ticks_msec() * 0.008)
	_reticle_inner.scale = Vector3(i_pulse, 0.12, i_pulse)

func _parabola(p0: Vector3, p1: Vector3, peak_y: float, u: float) -> Vector3:
	var p := p0.lerp(p1, u)
	var arc := 4.0 * u * (1.0 - u)
	var base_y := lerpf(p0.y, p1.y, u)
	p.y = base_y + (peak_y - base_y) * arc
	return p

func _resolve_impact() -> void:
	# Trigger water splash & expanding ring shader ripple
	_ripple_pos = Vector2(_flight_end.x, _flight_end.z)
	_ripple_age = 0.0
	_splash_particles.global_position = Vector3(_flight_end.x, 0.12, _flight_end.z)
	_splash_particles.restart()
	_splash_particles.emitting = true
	boat.add_shake(0.45 if _last_perfect else 0.22)

	var wd: Dictionary = WEAPONS[current_weapon]
	var hit_bonus: float = float(wd["hit_bonus"]) * (1.35 if _last_perfect else 1.0)
	var best_fish: BeelFish = null
	var best_dist := 999.0

	if fish_container:
		for child in fish_container.get_children():
			if child is BeelFish and not child.caught:
				var d := Vector2(child.global_position.x - _flight_end.x, child.global_position.z - _flight_end.z).length()
				if d <= child.get_hit_radius() + hit_bonus and d < best_dist:
					best_dist = d
					best_fish = child
				elif d < 5.5:
					child.spook_from(_flight_end)

	if best_fish:
		best_fish.mark_caught()
		_caught_fish_ref = best_fish
		var mult := 1.5 if _last_perfect else 1.0
		if current_weapon == "teta":
			mult *= float(best_fish.data.get("teta_bonus", 1.0))
		var pts := int(round(float(best_fish.data["points"]) * mult))
		if sfx and sfx.has_method("play_splash"):
			sfx.play_splash(true)
		if sfx and sfx.has_method("play_catch"):
			sfx.play_catch(best_fish.species in ["shol", "boal"])
		caught_fish.emit(best_fish.data, best_fish.weight_kg, pts, _last_perfect)
	else:
		if sfx and sfx.has_method("play_splash"):
			sfx.play_splash(false)
		missed_strike.emit()

	state = State.RETRIEVING
	_flight_t = 0.0

func _update_ripple_uniform(delta: float) -> void:
	if water_mat == null:
		return
	if _ripple_age < 2.2:
		_ripple_age += delta
		var strength := clampf(1.0 - _ripple_age / 2.2, 0.0, 1.0)
		water_mat.set_shader_parameter("ripple_center", _ripple_pos)
		water_mat.set_shader_parameter("ripple_strength", strength)
		water_mat.set_shader_parameter("ripple_time", _ripple_age)
	else:
		water_mat.set_shader_parameter("ripple_strength", 0.0)

func _apply_fisherman_pose() -> void:
	if _skel == null:
		return
	# Compute parent-relative world-space bone deltas so arms ALWAYS lower & bend
	# cleanly into a natural two-handed Koch/Teta aiming stance (no T-pose!).
	var aim_arm := func(bname: String, target_dir: Vector3):
		var idx := _skel.find_bone(bname)
		if idx < 0:
			return
		var parent_idx := _skel.get_bone_parent(idx)
		var parent_glob := _skel.get_bone_global_pose(parent_idx).basis.get_rotation_quaternion() if parent_idx >= 0 else Quaternion.IDENTITY
		var rest_dir := Vector3(0.0, 1.0, 0.0) # Godot bone points along local +Y
		var desired_glob := Quaternion(rest_dir, target_dir.normalized())
		# Align with skeleton rest rotation in world-aligned bone space
		_skel.set_bone_pose_rotation(idx, parent_glob.inverse() * desired_glob)

	var lean_rad := deg_to_rad(8.0 - _pose_charge * 12.0 + _pose_throw * 18.0)
	var twist_rad := deg_to_rad(-14.0 - _pose_charge * 18.0 + _pose_throw * 24.0)
	var set_rel := func(bname: String, rx: float, ry: float, rz: float):
		var idx := _skel.find_bone(bname)
		if idx >= 0 and _rest_rots.has(bname):
			_skel.set_bone_pose_rotation(idx, _rest_rots[bname] * Quaternion.from_euler(Vector3(rx, ry, rz)))

	set_rel.call("Spine", lean_rad, twist_rad * 0.4, 0.0)
	set_rel.call("Chest", lean_rad * 0.6, twist_rad * 0.6, 0.0)
	set_rel.call("Head", -lean_rad * 0.5, -twist_rad * 0.5, 0.0)

	# In Fisherman local space (facing -Z forward, +X right, +Y up):
	# Right arm reaches forward-right and slightly down gripping the mid-shaft
	var c := _pose_charge
	var t := _pose_throw
	aim_arm.call("UpperArm.R", Vector3(0.55, -0.35 - c * 0.15 + t * 0.25, -0.72 + c * 0.45 - t * 0.25))
	aim_arm.call("Forearm.R", Vector3(0.18, 0.22 - c * 0.10, -0.95 + c * 0.35))
	# Left arm bends across & up supporting the upper shaft forward
	aim_arm.call("UpperArm.L", Vector3(-0.32, -0.25, -0.88 + c * 0.28))
	aim_arm.call("Forearm.L", Vector3(0.68, 0.28, -0.68))
