extends Node3D
class_name BoatController
## Controls the Bangladeshi Nouka (dingi boat), rowing buoyancy, paddle visual, and dual camera rig.

@export var max_speed: float = 5.4
@export var accel: float = 4.2
@export var drag: float = 1.6
@export var turn_speed: float = 1.45
@export var water_boundary: float = 42.0

var speed: float = 0.0
var turn_vel: float = 0.0
var water_time: float = 0.0
var _bob_time: float = 0.0
var _row_phase: float = 0.0
var _paddle_sound_cd: float = 0.0
var _cam_mode: int = 0 # 0 = Aim over-shoulder (like ref 1), 1 = Sailing wide view
var _cam_orbit_yaw: float = 0.0
var _shake: float = 0.0

var boat_visual: Node3D
var fisherman_root: Node3D
var fisherman_rig: Skeleton3D
var boitha_node: Node3D
var cam_pivot: Node3D
var camera: Camera3D
var sfx: Node

func _ready() -> void:
	boat_visual = get_node_or_null("BoatVisual")
	fisherman_root = get_node_or_null("BoatVisual/Fisherman")
	if fisherman_root:
		fisherman_rig = _find_skeleton(fisherman_root)
	boitha_node = get_node_or_null("BoatVisual/Boitha")
	cam_pivot = get_node_or_null("CamPivot")
	camera = get_node_or_null("CamPivot/Camera3D")

func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var found := _find_skeleton(c)
		if found:
			return found
	return null

func toggle_camera() -> void:
	_cam_mode = 1 - _cam_mode

func add_shake(amount: float) -> void:
	_shake = minf(1.0, _shake + amount)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_C:
			toggle_camera()
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_cam_orbit_yaw -= event.relative.x * 0.0055
		_cam_orbit_yaw = clampf(_cam_orbit_yaw, -1.1, 1.1)

func _process(delta: float) -> void:
	_bob_time += delta
	_paddle_sound_cd = maxf(0.0, _paddle_sound_cd - delta)

	var throttle := Input.get_axis("move_backward", "move_forward")
	var steer := Input.get_axis("move_right", "move_left")

	# Row forward/reverse momentum
	if absf(throttle) > 0.05:
		speed = clampf(speed + throttle * accel * delta, -max_speed * 0.45, max_speed)
		_row_phase += delta * 5.2
		if _paddle_sound_cd <= 0.0:
			_paddle_sound_cd = 0.72
			if sfx and sfx.has_method("play_paddle"):
				sfx.play_paddle()
	else:
		speed = move_toward(speed, 0.0, drag * delta)

	# Steering (responsive even when gliding slowly)
	var steer_factor := clampf(0.55 + absf(speed) / max_speed * 0.75, 0.55, 1.3)
	var target_turn := steer * turn_speed * steer_factor
	turn_vel = lerpf(turn_vel, target_turn, clampf(delta * 5.0, 0.0, 1.0))
	rotation.y += turn_vel * delta

	# Translate along boat forward (-Z in Godot!)
	var fwd := -global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	global_position += fwd * speed * delta

	# Keep inside the navigable Beel basin
	var flat := Vector2(global_position.x, global_position.z)
	if flat.length() > water_boundary:
		flat = flat.normalized() * water_boundary
		global_position.x = flat.x
		global_position.z = flat.y
		speed *= 0.85

	# Natural wave-synced water buoyancy bob + slight roll while turning
	if boat_visual:
		var wh := WaterMath.wave_h(global_position.x, global_position.z, water_time)
		var slope := WaterMath.wave_slope(global_position.x, global_position.z, water_time)
		boat_visual.position.y = 0.16 + wh * 0.92 + sin(_bob_time * 1.15) * 0.012
		var pitch := clampf(slope.y * 0.45, -0.07, 0.07) - (speed / max_speed) * 0.028
		var roll := clampf(-slope.x * 0.45, -0.07, 0.07) + sin(_bob_time * 1.28) * 0.014 + turn_vel * 0.06
		boat_visual.rotation.x = lerpf(boat_visual.rotation.x, pitch, clampf(delta * 4.5, 0.0, 1.0))
		boat_visual.rotation.z = lerpf(boat_visual.rotation.z, roll, clampf(delta * 4.5, 0.0, 1.0))

	# Animate Boitha paddle resting or dipping when rowing
	if boitha_node:
		if absf(throttle) > 0.05:
			boitha_node.position = Vector3(-0.78, 0.28 + sin(_row_phase) * 0.14, 0.35 + cos(_row_phase) * 0.24)
			boitha_node.rotation_degrees = Vector3(22.0 + cos(_row_phase) * 30.0, 0.0, -18.0)
		else:
			boitha_node.position = Vector3(-0.34, 0.26, 0.62)
			boitha_node.rotation_degrees = Vector3(78.0, -12.0, -18.0)

	# Smooth follow camera matching reference image 1 framing!
	if cam_pivot and camera:
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			_cam_orbit_yaw = lerpf(_cam_orbit_yaw, 0.0, clampf(delta * 1.8, 0.0, 1.0))
		cam_pivot.rotation.y = lerpf(cam_pivot.rotation.y, _cam_orbit_yaw, clampf(delta * 6.0, 0.0, 1.0))
		var target_pos: Vector3
		var target_look: Vector3
		if _cam_mode == 0:
			# Iconic over-the-shoulder aiming angle showing fisherman + curved nouka + water ahead
			target_pos = Vector3(-0.88, 2.08, 2.95)
			target_look = Vector3(0.45, 0.58, -3.2)
		else:
			# Slightly elevated wide sailing view across the Beel
			target_pos = Vector3(-0.4, 4.15, 6.2)
			target_look = Vector3(0.0, 0.35, -4.5)
		camera.position = camera.position.lerp(target_pos, clampf(delta * 5.0, 0.0, 1.0))
		var shake_off := Vector3.ZERO
		if _shake > 0.005:
			shake_off = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0.0) * _shake * 0.14
			_shake = maxf(0.0, _shake - delta * 3.8)
		camera.position += shake_off
		camera.look_at(cam_pivot.to_global(target_look), Vector3.UP)

func get_forward_2d() -> Vector2:
	var f := -global_transform.basis.z
	return Vector2(f.x, f.z).normalized()
