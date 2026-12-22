extends SceneTree
## Live screenshot verifier for Beel Fishing (Noon, Wide, Golden Sunset, Morning Mist).
var frames := 0
var main_node: Node

func _init() -> void:
	main_node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main_node)
	current_scene = main_node

func _save_shot(path: String, label: String) -> void:
	var img := root.get_texture().get_image()
	if img:
		img.save_png(path)
		print("SAVED ", label, ": ", img.get_width(), "x", img.get_height())

func _process(_delta: float) -> bool:
	frames += 1
	if main_node.has_node("PlayerNouka"):
		var b: Node3D = main_node.get_node("PlayerNouka")
		b.global_position = Vector3.ZERO
		b.rotation = Vector3.ZERO
		b.speed = 0.0
	if frames == 5:
		if main_node.has_node("SpearSystem"):
			main_node.get_node("SpearSystem").aim_point = Vector3(1.55, 0.0, -3.55)
	if frames == 12:
		_save_shot("/home/carbonanik/code/game/fishing/godot/preview_main.png", "NOON MAIN")
		if main_node.has_node("PlayerNouka"):
			main_node.get_node("PlayerNouka").toggle_camera()
	if frames == 26:
		_save_shot("/home/carbonanik/code/game/fishing/godot/preview_wide.png", "NOON WIDE")
		if main_node.has_node("PlayerNouka"):
			main_node.get_node("PlayerNouka").toggle_camera()
		if main_node.time_mgr:
			main_node.time_mgr.set_mood(TimeOfDayManager.Mood.SUNSET, true)
	if frames == 38:
		_save_shot("/home/carbonanik/code/game/fishing/godot/preview_sunset.png", "GOLDEN SUNSET")
		if main_node.time_mgr:
			main_node.time_mgr.set_mood(TimeOfDayManager.Mood.MORNING, true)
	if frames == 50:
		_save_shot("/home/carbonanik/code/game/fishing/godot/preview_morning.png", "MORNING MIST")
		print("BOAT POS: ", main_node.get_node("PlayerNouka").global_position)
		print("FISH COUNT: ", main_node.get_node("FishSchool").get_child_count())
		print("FLOATING PATCHES: ", main_node.scenery.floating_items.size())
		quit(0)
	return false
