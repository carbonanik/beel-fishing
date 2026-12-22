extends Node3D
class_name BeelScenery
## Builds layered alpha-card treeline, coconut palms, bamboo groves, marsh reeds,
## sculpted earthen embankment, misty layered village hills, upgraded huts,
## vertex-colored Kochuripana/Shapla clusters with wave bobbing & water-contact rim foam rings.

var foliage_materials: Array[ShaderMaterial] = []
var flora_materials: Array[ShaderMaterial] = []
var foam_materials: Array[ShaderMaterial] = []
var hill_materials: Array[ShaderMaterial] = []
var floating_items: Array[Dictionary] = []

var _bank_mat: StandardMaterial3D
var _bark_mat: StandardMaterial3D
var _bamboo_culm_mat: StandardMaterial3D
var _hut_wall_mat: StandardMaterial3D
var _hut_roof_mat: StandardMaterial3D
var _hut_wood_mat: StandardMaterial3D
var _hut_dark_mat: StandardMaterial3D

var _tex_foliage: Texture2D
var _tex_palm: Texture2D
var _tex_bamboo: Texture2D
var _tex_reed: Texture2D
var _tex_tree_imp: Texture2D
var _tex_palm_imp: Texture2D
var _tex_lilypad: Texture2D
var _tex_duckweed: Texture2D

var _mat_tree_leaf: ShaderMaterial
var _mat_bush_leaf: ShaderMaterial
var _mat_palm_frond: ShaderMaterial
var _mat_bamboo_spray: ShaderMaterial
var _mat_reed: ShaderMaterial
var _mat_tree_imp: ShaderMaterial
var _mat_palm_imp: ShaderMaterial
var _foam_shader: Shader
var _flora_shader: Shader
var _hill_shader: Shader

var _rng := RandomNumberGenerator.new()

func build_all() -> void:
	_rng.seed = 202612
	_load_resources()
	_build_embankment_ring()
	_build_misty_village_hills()
	_build_treeline_and_groves()
	_build_village_huts()
	_build_floating_flora()

func _load_resources() -> void:
	_tex_foliage = load("res://assets/textures/foliage_cluster.png")
	_tex_palm = load("res://assets/textures/palm_frond.png")
	_tex_bamboo = load("res://assets/textures/bamboo_spray.png")
	_tex_reed = load("res://assets/textures/reed_blade.png")
	_tex_tree_imp = load("res://assets/textures/tree_impostor.png")
	_tex_palm_imp = load("res://assets/textures/palm_impostor.png")
	_tex_lilypad = load("res://assets/models/shapla_cluster_lilypad.png")
	_tex_duckweed = load("res://assets/textures/duckweed.png")

	var fcard_shader: Shader = load("res://shaders/beel_foliage_card.gdshader")
	_foam_shader = load("res://shaders/beel_contact_foam.gdshader")
	_flora_shader = load("res://shaders/beel_floating_flora.gdshader")
	_hill_shader = load("res://shaders/beel_hills.gdshader")

	_mat_tree_leaf = _make_foliage_mat(fcard_shader, _tex_foliage, 0.42, 0.14, 0.0, Color(0.95, 0.98, 0.90))
	_mat_bush_leaf = _make_foliage_mat(fcard_shader, _tex_foliage, 0.42, 0.08, 0.0, Color(0.84, 0.94, 0.80))
	_mat_palm_frond = _make_foliage_mat(fcard_shader, _tex_palm, 0.38, 0.22, 1.0, Color(0.92, 0.96, 0.86))
	_mat_bamboo_spray = _make_foliage_mat(fcard_shader, _tex_bamboo, 0.40, 0.18, 0.0, Color(0.96, 1.0, 0.86))
	_mat_reed = _make_foliage_mat(fcard_shader, _tex_reed, 0.38, 0.18, 0.0, Color(0.94, 0.96, 0.86))
	_mat_tree_imp = _make_foliage_mat(fcard_shader, _tex_tree_imp, 0.42, 0.10, 0.0, Color(0.78, 0.86, 0.76))
	_mat_palm_imp = _make_foliage_mat(fcard_shader, _tex_palm_imp, 0.38, 0.16, 0.0, Color(0.78, 0.86, 0.76))

	_bank_mat = StandardMaterial3D.new()
	_bank_mat.vertex_color_use_as_albedo = true
	_bank_mat.roughness = 0.94
	_bank_mat.metallic_specular = 0.10

	_bark_mat = StandardMaterial3D.new()
	_bark_mat.albedo_texture = load("res://assets/textures/bark.png")
	_bark_mat.albedo_color = Color(0.76, 0.68, 0.58)
	_bark_mat.roughness = 0.94
	_bark_mat.uv1_scale = Vector3(1.0, 3.0, 1.0)

	_bamboo_culm_mat = StandardMaterial3D.new()
	_bamboo_culm_mat.albedo_color = Color(0.42, 0.52, 0.24)
	_bamboo_culm_mat.roughness = 0.62

	_hut_wall_mat = StandardMaterial3D.new()
	_hut_wall_mat.albedo_texture = load("res://assets/textures/hut_mud_wall.png")
	_hut_wall_mat.roughness = 0.92
	_hut_wall_mat.uv1_scale = Vector3(2.0, 1.0, 1.0)

	_hut_roof_mat = StandardMaterial3D.new()
	_hut_roof_mat.albedo_texture = load("res://assets/textures/hut_tin_roof.png")
	_hut_roof_mat.roughness = 0.58
	_hut_roof_mat.metallic = 0.28
	_hut_roof_mat.uv1_scale = Vector3(2.5, 1.4, 1.0)

	_hut_wood_mat = StandardMaterial3D.new()
	_hut_wood_mat.albedo_color = Color(0.28, 0.20, 0.13)
	_hut_wood_mat.roughness = 0.88

	_hut_dark_mat = StandardMaterial3D.new()
	_hut_dark_mat.albedo_color = Color(0.08, 0.06, 0.05)
	_hut_dark_mat.roughness = 0.95

func _make_foliage_mat(sh: Shader, tex: Texture2D, alpha_cut: float, sway_amp: float, sway_mode: float, tint: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("leaf_tex", tex)
	m.set_shader_parameter("alpha_cut", alpha_cut)
	m.set_shader_parameter("tint_color", tint)
	m.set_shader_parameter("sway_amp", sway_amp)
	m.set_shader_parameter("sway_mode", sway_mode)
	foliage_materials.append(m)
	return m

# ---------------------------------------------------------------------------
# 1. UNEVEN SCULPTED EARTHEN EMBANKMENT RING
# ---------------------------------------------------------------------------
func _build_embankment_ring() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var segs := 144
	var rings := [
		[-1.8, -0.55, Color(0.16, 0.18, 0.11)],   # submerged muddy toe
		[0.4, 0.08, Color(0.26, 0.25, 0.14)],     # wet shoreline silt
		[3.2, 0.72, Color(0.20, 0.34, 0.13)],     # damp grassy edge
		[7.8, 1.85, Color(0.18, 0.36, 0.12)],     # lush bank ridge
		[15.5, 2.35, Color(0.15, 0.31, 0.12)],    # village terrace plateau
		[32.0, 1.55, Color(0.14, 0.27, 0.13)],    # gentle back slope
	]

	var grid: Array = []
	for i in range(segs + 1):
		var a := (float(i) / float(segs)) * TAU
		var br := WaterMath.bank_radius(a)
		var roll_h := 0.55 * sin(a * 5.0 + 0.4) + 0.40 * cos(a * 9.0 - 0.7) + 0.22 * sin(a * 15.0)
		var col_row: Array = []
		for r_idx in range(rings.size()):
			var r_off: float = rings[r_idx][0]
			var base_y: float = rings[r_idx][1]
			var c: Color = rings[r_idx][2]
			var rad := br + r_off
			var h_scale := 0.0 if r_idx == 0 else (0.35 if r_idx == 1 else 1.0)
			var y := base_y + roll_h * h_scale
			# Organic tint variation along bank
			var tint_v := 0.90 + 0.16 * sin(a * 7.0 + r_idx * 0.9)
			var vc := Color(c.r * tint_v, c.g * tint_v, c.b * tint_v)
			col_row.append({"pos": Vector3(cos(a) * rad, y, sin(a) * rad), "col": vc})
		grid.append(col_row)

	for i in range(segs):
		for j in range(rings.size() - 1):
			var p00: Dictionary = grid[i][j]
			var p10: Dictionary = grid[i + 1][j]
			var p11: Dictionary = grid[i + 1][j + 1]
			var p01: Dictionary = grid[i][j + 1]
			st.set_color(p00["col"]); st.add_vertex(p00["pos"])
			st.set_color(p11["col"]); st.add_vertex(p11["pos"])
			st.set_color(p10["col"]); st.add_vertex(p10["pos"])
			st.set_color(p00["col"]); st.add_vertex(p00["pos"])
			st.set_color(p01["col"]); st.add_vertex(p01["pos"])
			st.set_color(p11["col"]); st.add_vertex(p11["pos"])

	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "BeelEmbankment"
	mi.mesh = st.commit()
	mi.material_override = _bank_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)

# ---------------------------------------------------------------------------
# 2. MISTY LAYERED DISTANT VILLAGE HILLS (3 concentric horizon ridges)
# ---------------------------------------------------------------------------
func _build_misty_village_hills() -> void:
	var layers := [
		{"name": "HillsNear", "rad": 108.0, "base_y": -1.0, "min_h": 6.5, "amp": 7.5, "freq1": 4.0, "freq2": 9.0, "phase": 0.4,
		 "base_c": Color(0.18, 0.34, 0.24), "ridge_c": Color(0.30, 0.48, 0.42), "mist_mul": 0.65},
		{"name": "HillsMid", "rad": 136.0, "base_y": -1.0, "min_h": 11.5, "amp": 10.5, "freq1": 3.0, "freq2": 7.0, "phase": 1.9,
		 "base_c": Color(0.24, 0.40, 0.36), "ridge_c": Color(0.42, 0.58, 0.62), "mist_mul": 0.85},
		{"name": "HillsFar", "rad": 168.0, "base_y": -1.5, "min_h": 17.5, "amp": 13.0, "freq1": 5.0, "freq2": 11.0, "phase": 3.1,
		 "base_c": Color(0.34, 0.49, 0.54), "ridge_c": Color(0.56, 0.70, 0.78), "mist_mul": 1.0},
	]
	var segs := 144
	for cfg in layers:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rad: float = cfg["rad"]
		var by: float = cfg["base_y"]
		var mh: float = cfg["min_h"]
		var amp: float = cfg["amp"]
		var f1: float = cfg["freq1"]
		var f2: float = cfg["freq2"]
		var ph: float = cfg["phase"]

		for i in range(segs):
			var a0 := (float(i) / float(segs)) * TAU
			var a1 := (float(i + 1) / float(segs)) * TAU
			var h0 := mh + amp * (0.5 + 0.32 * sin(a0 * f1 + ph) + 0.18 * cos(a0 * f2 - ph * 1.4)) + 2.2 * sin(a0 * 17.0 + ph)
			var h1 := mh + amp * (0.5 + 0.32 * sin(a1 * f1 + ph) + 0.18 * cos(a1 * f2 - ph * 1.4)) + 2.2 * sin(a1 * 17.0 + ph)

			var b0 := Vector3(cos(a0) * rad, by, sin(a0) * rad)
			var b1 := Vector3(cos(a1) * rad, by, sin(a1) * rad)
			var t0 := Vector3(cos(a0) * rad, by + h0, sin(a0) * rad)
			var t1 := Vector3(cos(a1) * rad, by + h1, sin(a1) * rad)

			st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(b0)
			st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(t1)
			st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(b1)

			st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(b0)
			st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(t0)
			st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(t1)

		var mat := ShaderMaterial.new()
		mat.shader = _hill_shader
		mat.set_shader_parameter("base_color", cfg["base_c"])
		mat.set_shader_parameter("ridge_color", cfg["ridge_c"])
		mat.set_shader_parameter("mist_strength", 0.45 * float(cfg["mist_mul"]))
		mat.set_meta("mist_mul", cfg["mist_mul"])
		hill_materials.append(mat)

		var mi := MeshInstance3D.new()
		mi.name = cfg["name"]
		mi.mesh = st.commit()
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

# ---------------------------------------------------------------------------
# 3. LAYERED ALPHA-CARD TREELINE, PALMS, BAMBOO & MARSH REEDS
# ---------------------------------------------------------------------------
func _bank_ground_y(a: float, r_off: float) -> float:
	var roll_h := 0.55 * sin(a * 5.0 + 0.4) + 0.40 * cos(a * 9.0 - 0.7) + 0.22 * sin(a * 15.0)
	if r_off < 3.2:
		return lerpf(0.08, 0.72, clampf((r_off - 0.4) / 2.8, 0.0, 1.0)) + roll_h * 0.65
	elif r_off < 7.8:
		return lerpf(0.72, 1.85, (r_off - 3.2) / 4.6) + roll_h
	else:
		return lerpf(1.85, 2.35, clampf((r_off - 7.8) / 7.7, 0.0, 1.0)) + roll_h

func _build_treeline_and_groves() -> void:
	var grove_root := Node3D.new()
	grove_root.name = "VillageGroves"
	add_child(grove_root)

	# Build shared geometry templates with tight trimmed silhouette cards & reduced overdraw!
	var tree_variants := [
		_create_layered_tree_mesh(7.8, 3.8, 11),
		_create_layered_tree_mesh(10.6, 4.9, 23),
		_create_layered_tree_mesh(6.4, 3.4, 37),
	]
	var palm_variants := [
		_create_coconut_palm_mesh(12.2, 1.85, 41),
		_create_coconut_palm_mesh(9.8, 1.35, 53),
		_create_coconut_palm_mesh(14.0, 2.25, 67),
	]
	var bamboo_mesh := _create_bamboo_clump_mesh(81)
	var bush_mesh := _create_bush_cluster_mesh(93)
	var reed_mesh := _create_reed_tuft_mesh()
	var tree_imp_mesh := _create_tree_impostor_mesh(10.8, 9.6)
	var palm_imp_mesh := _create_palm_impostor_mesh(13.2, 8.8)

	# Collect transforms & subtle color variations per MultiMesh batch (GPU instancing!)
	var tree_batches: Array[Array] = [[], [], []]
	var palm_batches: Array[Array] = [[], [], []]
	var bamboo_batch: Array = []
	var bush_batch: Array = []
	var reed_batch: Array = []
	var tree_imp_batch: Array = []
	var palm_imp_batch: Array = []

	var grove_count := 32
	for g in range(grove_count):
		var base_a := (float(g) / float(grove_count)) * TAU + _rng.randf_range(-0.045, 0.045)
		var in_channel_view := sin(base_a) < -0.55 and absf(cos(base_a)) < 0.45
		var trees_in_grove := _rng.randi_range(2, 4) if not in_channel_view else _rng.randi_range(1, 2)

		for ti in range(trees_in_grove):
			var a := base_a + _rng.randf_range(-0.068, 0.068)
			var r_off := _rng.randf_range(5.2, 13.5)
			var rad := WaterMath.bank_radius(a) + r_off
			var gy := _bank_ground_y(a, r_off) - 0.15
			var sc := _rng.randf_range(0.88, 1.38)
			var pos := Vector3(cos(a) * rad, gy, sin(a) * rad)
			var tint_v := _rng.randf_range(0.88, 1.08)
			var inst_col := Color(tint_v * _rng.randf_range(0.94, 1.04), tint_v, tint_v * _rng.randf_range(0.90, 1.04))

			if r_off < 8.8:
				# Front hero row: layered 3D multi-branch tree (tight trimmed cards, batched!)
				var yaw := _rng.randf_range(0.0, TAU)
				var svec := Vector3(sc * _rng.randf_range(0.92, 1.12), sc * _rng.randf_range(0.86, 1.18), sc)
				var xf := Transform3D(Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(svec), pos)
				tree_batches[_rng.randi() % tree_variants.size()].append({"xf": xf, "col": inst_col})
			else:
				# Back row: ultra-cheap GTA-6-style inward-facing whole-tree impostor (1 cutout card!)
				var to_center := atan2(-pos.x, -pos.z) + _rng.randf_range(-0.18, 0.18)
				var svec := Vector3(sc * _rng.randf_range(0.90, 1.18), sc * _rng.randf_range(0.82, 1.16), sc)
				var xf := Transform3D(Basis.from_euler(Vector3(0.0, to_center, 0.0)).scaled(svec), pos)
				tree_imp_batch.append({"xf": xf, "col": inst_col * 0.94})

		# Coconut palms rising gracefully above the canopy
		if _rng.randf() < (0.82 if in_channel_view else 0.56):
			var p_count := _rng.randi_range(1, 2)
			for pi in range(p_count):
				var pa := base_a + _rng.randf_range(-0.08, 0.08)
				var pr_off := _rng.randf_range(4.2, 10.5)
				var prad := WaterMath.bank_radius(pa) + pr_off
				var pgy := _bank_ground_y(pa, pr_off) - 0.2
				var ppos := Vector3(cos(pa) * prad, pgy, sin(pa) * prad)
				var psc := _rng.randf_range(0.85, 1.25)
				var p_col := Color(_rng.randf_range(0.92, 1.06), _rng.randf_range(0.94, 1.06), _rng.randf_range(0.88, 1.02))
				if pr_off < 8.2:
					var pyaw := _rng.randf_range(0.0, TAU)
					var xf := Transform3D(Basis.from_euler(Vector3(0.0, pyaw, 0.0)).scaled(Vector3.ONE * psc), ppos)
					palm_batches[_rng.randi() % palm_variants.size()].append({"xf": xf, "col": p_col})
				else:
					var to_center := atan2(-ppos.x, -ppos.z) + _rng.randf_range(-0.15, 0.15)
					var flip_x := -1.0 if _rng.randf() < 0.5 else 1.0
					var xf := Transform3D(Basis.from_euler(Vector3(0.0, to_center, 0.0)).scaled(Vector3(psc * flip_x, psc, psc)), ppos)
					palm_imp_batch.append({"xf": xf, "col": p_col})

		# Feathery bamboo clumps framing groves & huts
		if _rng.randf() < 0.55:
			var ba := base_a + _rng.randf_range(-0.09, 0.09)
			var br_off := _rng.randf_range(4.0, 9.2)
			var brad := WaterMath.bank_radius(ba) + br_off
			var bgy := _bank_ground_y(ba, br_off) - 0.15
			var bsc := _rng.randf_range(0.95, 1.42)
			var xf := Transform3D(Basis.from_euler(Vector3(0.0, _rng.randf_range(0.0, TAU), 0.0)).scaled(Vector3.ONE * bsc), Vector3(cos(ba) * brad, bgy, sin(ba) * brad))
			bamboo_batch.append({"xf": xf, "col": Color.WHITE * _rng.randf_range(0.90, 1.06)})

	# Dense understory bushes softening trunk bases along the whole embankment
	for i in range(68):
		var a := (float(i) / 68.0) * TAU + _rng.randf_range(-0.03, 0.03)
		var r_off := _rng.randf_range(3.0, 8.8)
		var rad := WaterMath.bank_radius(a) + r_off
		var sc := _rng.randf_range(0.95, 1.72)
		var svec := Vector3(sc * 1.25, sc * _rng.randf_range(0.75, 1.15), sc)
		var xf := Transform3D(Basis.from_euler(Vector3(0.0, _rng.randf_range(0.0, TAU), 0.0)).scaled(svec), Vector3(cos(a) * rad, _bank_ground_y(a, r_off) - 0.1, sin(a) * rad))
		bush_batch.append({"xf": xf, "col": Color.WHITE * _rng.randf_range(0.86, 1.08)})

	# Tall shoreline marsh reeds & Kashful plumes hugging the water's edge
	for i in range(96):
		var a := (float(i) / 96.0) * TAU + _rng.randf_range(-0.025, 0.025)
		var r_off := _rng.randf_range(-0.5, 2.5)
		var rad := WaterMath.bank_radius(a) + r_off
		var sc := _rng.randf_range(1.1, 2.15)
		var svec := Vector3(sc, sc * _rng.randf_range(0.85, 1.35), sc)
		var xf := Transform3D(Basis.from_euler(Vector3(0.0, _rng.randf_range(0.0, TAU), 0.0)).scaled(svec), Vector3(cos(a) * rad, -0.10, sin(a) * rad))
		reed_batch.append({"xf": xf, "col": Color.WHITE * _rng.randf_range(0.88, 1.08)})

	# Emit ONE MultiMeshInstance3D per variant/material (opaque trunks cast cheap shadows; alpha-cutout leaves DO NOT!)
	for vi in range(tree_variants.size()):
		_spawn_multimesh(grove_root, "TreeTrunks_%d" % vi, tree_variants[vi]["trunk"], _bark_mat, tree_batches[vi], false, true)
		_spawn_multimesh(grove_root, "TreeLeaves_%d" % vi, tree_variants[vi]["leaves"], _mat_tree_leaf, tree_batches[vi], true, false)
	for vi in range(palm_variants.size()):
		_spawn_multimesh(grove_root, "PalmTrunks_%d" % vi, palm_variants[vi]["trunk"], _bark_mat, palm_batches[vi], false, true)
		_spawn_multimesh(grove_root, "PalmFronds_%d" % vi, palm_variants[vi]["leaves"], _mat_palm_frond, palm_batches[vi], true, false)
	_spawn_multimesh(grove_root, "BambooCulms", bamboo_mesh["trunk"], _bamboo_culm_mat, bamboo_batch, false, true)
	_spawn_multimesh(grove_root, "BambooSprays", bamboo_mesh["leaves"], _mat_bamboo_spray, bamboo_batch, true, false)
	_spawn_multimesh(grove_root, "UnderstoryBushes", bush_mesh, _mat_bush_leaf, bush_batch, true, false)
	_spawn_multimesh(grove_root, "ShorelineReeds", reed_mesh, _mat_reed, reed_batch, true, false)
	_spawn_multimesh(grove_root, "DistantTreeImpostors", tree_imp_mesh, _mat_tree_imp, tree_imp_batch, true, false)
	_spawn_multimesh(grove_root, "DistantPalmImpostors", palm_imp_mesh, _mat_palm_imp, palm_imp_batch, true, false)

func _spawn_multimesh(parent: Node3D, node_name: String, mesh: Mesh, mat: Material, items: Array, use_colors: bool, cast_shadows: bool) -> void:
	if items.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = use_colors
	mm.mesh = mesh
	mm.instance_count = items.size()
	for i in range(items.size()):
		mm.set_instance_transform(i, items[i]["xf"])
		if use_colors:
			mm.set_instance_color(i, items[i]["col"])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)

func _add_tapered_branch(st: SurfaceTool, pts: Array[Vector3], radii: Array[float], segs: int = 7) -> void:
	var rings: Array = []
	for i in range(pts.size()):
		var p: Vector3 = pts[i]
		var dir: Vector3
		if i == 0:
			dir = (pts[1] - pts[0]).normalized()
		elif i == pts.size() - 1:
			dir = (pts[i] - pts[i - 1]).normalized()
		else:
			dir = (pts[i + 1] - pts[i - 1]).normalized()
		var ref := Vector3.RIGHT if absf(dir.x) < 0.8 else Vector3.FORWARD
		var u := dir.cross(ref).normalized()
		var v := dir.cross(u).normalized()
		var ring: Array[Vector3] = []
		var r: float = radii[i]
		for j in range(segs):
			var ang := (float(j) / float(segs)) * TAU
			ring.append(p + (u * cos(ang) + v * sin(ang)) * r)
		rings.append(ring)

	for i in range(rings.size() - 1):
		var v0 := float(i) / float(rings.size() - 1)
		var v1 := float(i + 1) / float(rings.size() - 1)
		for j in range(segs):
			var nj := (j + 1) % segs
			var u0 := float(j) / float(segs)
			var u1 := float(j + 1) / float(segs)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(rings[i][j])
			st.set_uv(Vector2(u1, v1)); st.add_vertex(rings[i + 1][nj])
			st.set_uv(Vector2(u1, v0)); st.add_vertex(rings[i][nj])
			st.set_uv(Vector2(u0, v0)); st.add_vertex(rings[i][j])
			st.set_uv(Vector2(u0, v1)); st.add_vertex(rings[i + 1][j])
			st.set_uv(Vector2(u1, v1)); st.add_vertex(rings[i + 1][nj])

func _add_crossed_leaf_cards(st: SurfaceTool, center: Vector3, card_size: float, color_tint: Color, rng: RandomNumberGenerator, card_count: int = 2) -> void:
	# Tight 8-vertex octagon cutout silhouette (trims empty transparent corners to cut overdraw ~28%!)
	var hs := card_size * 0.5
	var oct_pts := [
		Vector2(-0.52, -0.92), Vector2(0.52, -0.92),
		Vector2(0.96, -0.38), Vector2(0.96, 0.38),
		Vector2(0.52, 0.92), Vector2(-0.52, 0.92),
		Vector2(-0.96, 0.38), Vector2(-0.96, -0.38),
	]
	var c_bot := color_tint * 0.58
	var c_mid := color_tint * 0.86
	var c_top := Color(minf(1.0, color_tint.r * 1.02), minf(1.0, color_tint.g * 1.04), minf(1.0, color_tint.b * 0.86))

	for k in range(card_count):
		var basis := Basis.from_euler(Vector3(
			rng.randf_range(-0.45, 0.45),
			(float(k) / float(card_count)) * PI + rng.randf_range(-0.3, 0.3),
			rng.randf_range(-0.35, 0.35)
		))
		var n := (basis * Vector3.FORWARD).normalized()
		for oi in range(8):
			var a: Vector2 = oct_pts[oi]
			var b: Vector2 = oct_pts[(oi + 1) % 8]
			var va := center + basis * Vector3(a.x * hs, a.y * hs * 0.88, 0.0)
			var vb := center + basis * Vector3(b.x * hs, b.y * hs * 0.88, 0.0)
			var uva := Vector2(0.5 + a.x * 0.5, 0.5 - a.y * 0.5)
			var uvb := Vector2(0.5 + b.x * 0.5, 0.5 - b.y * 0.5)
			var ca := c_bot.lerp(c_top, clampf(0.5 + a.y * 0.5, 0.0, 1.0))
			var cb := c_bot.lerp(c_top, clampf(0.5 + b.y * 0.5, 0.0, 1.0))
			st.set_normal(n); st.set_color(c_mid); st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(center)
			st.set_normal(n); st.set_color(cb); st.set_uv(uvb); st.add_vertex(vb)
			st.set_normal(n); st.set_color(ca); st.set_uv(uva); st.add_vertex(va)

func _create_layered_tree_mesh(height: float, crown_rad: float, seed_val: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var st_trunk := SurfaceTool.new()
	st_trunk.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_leaf := SurfaceTool.new()
	st_leaf.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Curved natural main trunk with root flare
	var lean_x := rng.randf_range(-0.65, 0.65)
	var lean_z := rng.randf_range(-0.65, 0.65)
	var trunk_pts: Array[Vector3] = [
		Vector3(0.0, -0.35, 0.0),
		Vector3(lean_x * 0.25, height * 0.24, lean_z * 0.25),
		Vector3(lean_x * 0.65, height * 0.50, lean_z * 0.65),
		Vector3(lean_x, height * 0.72, lean_z),
	]
	_add_tapered_branch(st_trunk, trunk_pts, [0.58, 0.38, 0.29, 0.18], 6)

	var fork_origin := trunk_pts[2]
	var top_origin := trunk_pts[3]
	var branch_tips: Array[Vector3] = [top_origin + Vector3(0.0, height * 0.14, 0.0)]

	# 4 spreading primary limbs for rich organic mango/rain tree silhouette
	var n_limbs := 4
	for i in range(n_limbs):
		var a: float = (float(i) / float(n_limbs)) * TAU + rng.randf_range(-0.32, 0.32)
		var out_d := crown_rad * rng.randf_range(0.58, 0.90)
		var b_start := fork_origin.lerp(top_origin, rng.randf_range(0.20, 0.85))
		var b_mid := b_start + Vector3(cos(a) * out_d * 0.55, height * rng.randf_range(0.12, 0.22), sin(a) * out_d * 0.55)
		var b_end := b_start + Vector3(cos(a) * out_d, height * rng.randf_range(0.16, 0.32), sin(a) * out_d)
		_add_tapered_branch(st_trunk, [b_start, b_mid, b_end], [0.22, 0.13, 0.06], 5)
		branch_tips.append(b_end)

	# Optimized crown: ~14-18 larger tight-cutout crossed octagon cards (down from 99 square quads!)
	var min_y := height * 0.44
	var max_y := height * 1.04
	for idx in range(branch_tips.size()):
		var tip: Vector3 = branch_tips[idx]
		var card_n := 2
		var clusters := 2 if idx == 0 else 1
		for _c in range(clusters):
			var offset := Vector3(
				rng.randf_range(-0.55, 0.55),
				rng.randf_range(-0.15, 0.45),
				rng.randf_range(-0.55, 0.55)
			)
			var pos := tip + offset
			var h_t := clampf((pos.y - min_y) / maxf(0.5, max_y - min_y), 0.0, 1.0)
			var col := Color(0.24, 0.34, 0.16).lerp(Color(0.95, 1.02, 0.66), h_t)
			_add_crossed_leaf_cards(st_leaf, pos, rng.randf_range(4.4, 5.6), col, rng, card_n)

	# Fill mid-crown core with 2 broad crossed cards so canopies feel full & cohesive
	_add_crossed_leaf_cards(st_leaf, top_origin + Vector3(0.0, 0.55, 0.0), crown_rad * 1.38, Color(0.54, 0.68, 0.34), rng, 2)

	st_trunk.generate_normals()
	return {"trunk": st_trunk.commit(), "leaves": st_leaf.commit()}

func _create_coconut_palm_mesh(height: float, bend: float, seed_val: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var st_trunk := SurfaceTool.new()
	st_trunk.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_leaf := SurfaceTool.new()
	st_leaf.begin(Mesh.PRIMITIVE_TRIANGLES)

	var pts: Array[Vector3] = []
	var radii: Array[float] = []
	var steps := 8
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		pts.append(Vector3(sin(t * PI * 0.68) * bend, t * height, 0.0))
		radii.append(0.32 * (1.0 - 0.56 * t))
	_add_tapered_branch(st_trunk, pts, radii, 6)

	var crown := pts[pts.size() - 1]
	# 10 graceful arched feathery fronds with 4 segments each (down from 12 × 6)
	var n_fronds := 10
	for fi in range(n_fronds):
		var a := (float(fi) / float(n_fronds)) * TAU + rng.randf_range(-0.14, 0.14)
		var tier_pitch := 0.42 if fi < 3 else (0.14 if fi < 7 else -0.22)
		var flen := rng.randf_range(4.2, 5.4)
		var fw := rng.randf_range(1.75, 2.25)
		var droop := rng.randf_range(1.7, 2.5)
		var shade_t := clampf((tier_pitch + 0.35) / 0.85, 0.0, 1.0)
		var f_col := Color(0.36, 0.46, 0.24).lerp(Color(0.95, 1.0, 0.68), shade_t)

		var fwd := Vector3(cos(a), 0.0, sin(a))
		var right := Vector3(-sin(a), 0.0, cos(a))
		var fsegs := 4
		for s in range(fsegs):
			var u0 := float(s) / float(fsegs)
			var u1 := float(s + 1) / float(fsegs)
			var c0 := crown + fwd * (u0 * flen) + Vector3(0.0, u0 * flen * tier_pitch - droop * u0 * u0, 0.0)
			var c1 := crown + fwd * (u1 * flen) + Vector3(0.0, u1 * flen * tier_pitch - droop * u1 * u1, 0.0)
			var hw := fw * 0.5
			var p0l := c0 - right * hw + Vector3(0.0, -0.14, 0.0)
			var p0r := c0 + right * hw + Vector3(0.0, -0.14, 0.0)
			var p1l := c1 - right * hw + Vector3(0.0, -0.14, 0.0)
			var p1r := c1 + right * hw + Vector3(0.0, -0.14, 0.0)
			var col0 := f_col * lerpf(0.76, 1.0, u0)
			var col1 := f_col * lerpf(0.76, 1.0, u1)

			st_leaf.set_normal(Vector3.UP); st_leaf.set_color(col0); st_leaf.set_uv(Vector2(u0, 0.0)); st_leaf.add_vertex(p0l)
			st_leaf.set_normal(Vector3.UP); st_leaf.set_color(col1); st_leaf.set_uv(Vector2(u1, 1.0)); st_leaf.add_vertex(p1r)
			st_leaf.set_normal(Vector3.UP); st_leaf.set_color(col0); st_leaf.set_uv(Vector2(u0, 1.0)); st_leaf.add_vertex(p0r)

			st_leaf.set_normal(Vector3.UP); st_leaf.set_color(col0); st_leaf.set_uv(Vector2(u0, 0.0)); st_leaf.add_vertex(p0l)
			st_leaf.set_normal(Vector3.UP); st_leaf.set_color(col1); st_leaf.set_uv(Vector2(u1, 0.0)); st_leaf.add_vertex(p1l)
			st_leaf.set_normal(Vector3.UP); st_leaf.set_color(col1); st_leaf.set_uv(Vector2(u1, 1.0)); st_leaf.add_vertex(p1r)

	st_trunk.generate_normals()
	return {"trunk": st_trunk.commit(), "leaves": st_leaf.commit()}

func _create_bamboo_clump_mesh(seed_val: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var st_culm := SurfaceTool.new()
	st_culm.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_leaf := SurfaceTool.new()
	st_leaf.begin(Mesh.PRIMITIVE_TRIANGLES)

	for i in range(7):
		var a := (float(i) / 7.0) * TAU + rng.randf_range(-0.22, 0.22)
		var base := Vector3(cos(a) * rng.randf_range(0.15, 0.72), -0.2, sin(a) * rng.randf_range(0.15, 0.72))
		var h := rng.randf_range(7.0, 10.6)
		var arch := rng.randf_range(1.1, 2.8)
		var dir := Vector3(cos(a), 0.0, sin(a))
		var pts: Array[Vector3] = [
			base,
			base + dir * (arch * 0.18) + Vector3(0.0, h * 0.36, 0.0),
			base + dir * (arch * 0.56) + Vector3(0.0, h * 0.72, 0.0),
			base + dir * arch + Vector3(0.0, h * 0.96, 0.0),
		]
		_add_tapered_branch(st_culm, pts, [0.085, 0.068, 0.048, 0.022], 5)
		var tint := Color(0.54, 0.72, 0.34).lerp(Color(0.95, 1.04, 0.65), 0.75)
		_add_crossed_leaf_cards(st_leaf, pts[2].lerp(pts[3], 0.55), rng.randf_range(3.5, 4.4), tint, rng, 2)

	st_culm.generate_normals()
	return {"trunk": st_culm.commit(), "leaves": st_leaf.commit()}

func _create_bush_cluster_mesh(seed_val: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 3 fuller crossed tight-cutout octagon clusters (down from 8 square quads!)
	for i in range(2):
		var p := Vector3(rng.randf_range(-0.9, 0.9), rng.randf_range(0.75, 1.25), rng.randf_range(-0.9, 0.9))
		var tint := Color(0.34, 0.48, 0.22).lerp(Color(0.84, 0.94, 0.58), clampf(p.y / 1.5, 0.0, 1.0))
		_add_crossed_leaf_cards(st, p, rng.randf_range(2.6, 3.4), tint, rng, 2)
	return st.commit()

func _create_reed_tuft_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 2 crossed trimmed cards instead of 3 square quads
	for k in range(2):
		var a := (float(k) / 2.0) * PI + 0.35
		var b := Basis.from_euler(Vector3(0.0, a, 0.0))
		var hw := 0.78
		var h := 2.15
		var p0 := b * Vector3(-hw * 0.75, 0.0, 0.0)
		var p1 := b * Vector3(hw * 0.75, 0.0, 0.0)
		var p2 := b * Vector3(hw, h, 0.0)
		var p3 := b * Vector3(-hw, h, 0.0)
		var c_bot := Color(0.42, 0.52, 0.28)
		var c_top := Color(0.95, 1.0, 0.74)
		st.set_color(c_bot); st.set_uv(Vector2(0.12, 1.0)); st.add_vertex(p0)
		st.set_color(c_top); st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(p2)
		st.set_color(c_bot); st.set_uv(Vector2(0.88, 1.0)); st.add_vertex(p1)
		st.set_color(c_bot); st.set_uv(Vector2(0.12, 1.0)); st.add_vertex(p0)
		st.set_color(c_top); st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(p3)
		st.set_color(c_top); st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(p2)
	return st.commit()

func _create_tree_impostor_mesh(height: float, width: float) -> ArrayMesh:
	# Tight T-shaped silhouette polygon: wide canopy + narrow trunk strip (cuts empty transparent corners!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := width * 0.5
	var c_bot := Color(0.42, 0.48, 0.38)
	var c_mid := Color(0.58, 0.66, 0.50)
	var c_top := Color(0.76, 0.82, 0.62)
	# Narrow trunk strip (y: 0 -> 0.48*h)
	var tw := hw * 0.30
	var ty := height * 0.48
	st.set_normal(Vector3.FORWARD); st.set_color(c_bot); st.set_uv(Vector2(0.35, 1.0)); st.add_vertex(Vector3(-tw, 0.0, 0.0))
	st.set_normal(Vector3.FORWARD); st.set_color(c_mid); st.set_uv(Vector2(0.65, 0.52)); st.add_vertex(Vector3(tw, ty, 0.0))
	st.set_normal(Vector3.FORWARD); st.set_color(c_bot); st.set_uv(Vector2(0.65, 1.0)); st.add_vertex(Vector3(tw, 0.0, 0.0))
	st.set_normal(Vector3.FORWARD); st.set_color(c_bot); st.set_uv(Vector2(0.35, 1.0)); st.add_vertex(Vector3(-tw, 0.0, 0.0))
	st.set_normal(Vector3.FORWARD); st.set_color(c_mid); st.set_uv(Vector2(0.35, 0.52)); st.add_vertex(Vector3(-tw, ty, 0.0))
	st.set_normal(Vector3.FORWARD); st.set_color(c_mid); st.set_uv(Vector2(0.65, 0.52)); st.add_vertex(Vector3(tw, ty, 0.0))
	# Full crown trapezoid/pentagon (y: 0.42*h -> 1.0*h)
	var cy0 := height * 0.42
	var cy1 := height * 0.78
	st.set_normal(Vector3.FORWARD); st.set_color(c_mid); st.set_uv(Vector2(0.0, 0.58)); st.add_vertex(Vector3(-hw, cy0, 0.0))
	st.set_normal(Vector3.FORWARD); st.set_color(c_top); st.set_uv(Vector2(1.0, 0.22)); st.add_vertex(Vector3(hw, cy1, 0.0))
	st.set_normal(Vector3.FORWARD); st.set_color(c_mid); st.set_uv(Vector2(1.0, 0.58)); st.add_vertex(Vector3(hw, cy0, 0.0))
	st.set_normal(Vector3.FORWARD); st.set_color(c_mid); st.set_uv(Vector2(0.0, 0.58)); st.add_vertex(Vector3(-hw, cy0, 0.0))
	st.set_normal(Vector3.FORWARD); st.set_color(c_top); st.set_uv(Vector2(0.0, 0.22)); st.add_vertex(Vector3(-hw, cy1, 0.0))
	st.set_normal(Vector3.FORWARD); st.set_color(c_top); st.set_uv(Vector2(1.0, 0.22)); st.add_vertex(Vector3(hw, cy1, 0.0))
	# Rounded crown cap
	st.set_normal(Vector3.FORWARD); st.set_color(c_top); st.set_uv(Vector2(0.0, 0.22)); st.add_vertex(Vector3(-hw, cy1, 0.0))
	st.set_normal(Vector3.FORWARD); st.set_color(c_top); st.set_uv(Vector2(0.76, 0.0)); st.add_vertex(Vector3(hw * 0.52, height, 0.0))
	st.set_normal(Vector3.FORWARD); st.set_color(c_top); st.set_uv(Vector2(1.0, 0.22)); st.add_vertex(Vector3(hw, cy1, 0.0))
	st.set_normal(Vector3.FORWARD); st.set_color(c_top); st.set_uv(Vector2(0.0, 0.22)); st.add_vertex(Vector3(-hw, cy1, 0.0))
	st.set_normal(Vector3.FORWARD); st.set_color(c_top); st.set_uv(Vector2(0.24, 0.0)); st.add_vertex(Vector3(-hw * 0.52, height, 0.0))
	st.set_normal(Vector3.FORWARD); st.set_color(c_top); st.set_uv(Vector2(0.76, 0.0)); st.add_vertex(Vector3(hw * 0.52, height, 0.0))
	return st.commit()

func _create_palm_impostor_mesh(height: float, width: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := width * 0.5
	var c_bot := Color(0.44, 0.48, 0.38)
	var c_top := Color(0.74, 0.80, 0.60)
	# Lower slender trunk strip + wide upper crown card
	var ty := height * 0.44
	st.set_normal(Vector3.FORWARD); st.set_color(c_bot); st.set_uv(Vector2(0.32, 1.0)); st.add_vertex(Vector3(-hw * 0.36, 0.0, 0.0))
	st.set_normal(Vector3.FORWARD); st.set_color(c_bot); st.set_uv(Vector2(0.68, 0.56)); st.add_vertex(Vector3(hw * 0.36, ty, 0.0))
	st.set_normal(Vector3.FORWARD); st.set_color(c_bot); st.set_uv(Vector2(0.68, 1.0)); st.add_vertex(Vector3(hw * 0.36, 0.0, 0.0))
	st.set_normal(Vector3.FORWARD); st.set_color(c_bot); st.set_uv(Vector2(0.32, 1.0)); st.add_vertex(Vector3(-hw * 0.36, 0.0, 0.0))
	st.set_normal(Vector3.FORWARD); st.set_color(c_bot); st.set_uv(Vector2(0.32, 0.56)); st.add_vertex(Vector3(-hw * 0.36, ty, 0.0))
	st.set_normal(Vector3.FORWARD); st.set_color(c_bot); st.set_uv(Vector2(0.68, 0.56)); st.add_vertex(Vector3(hw * 0.36, ty, 0.0))
	# Full feathery crown
	st.set_normal(Vector3.FORWARD); st.set_color(c_bot); st.set_uv(Vector2(0.10, 0.66)); st.add_vertex(Vector3(-hw * 0.80, height * 0.34, 0.0))
	st.set_normal(Vector3.FORWARD); st.set_color(c_top); st.set_uv(Vector2(0.95, 0.0)); st.add_vertex(Vector3(hw * 0.90, height, 0.0))
	st.set_normal(Vector3.FORWARD); st.set_color(c_bot); st.set_uv(Vector2(0.95, 0.66)); st.add_vertex(Vector3(hw * 0.90, height * 0.34, 0.0))
	st.set_normal(Vector3.FORWARD); st.set_color(c_bot); st.set_uv(Vector2(0.10, 0.66)); st.add_vertex(Vector3(-hw * 0.80, height * 0.34, 0.0))
	st.set_normal(Vector3.FORWARD); st.set_color(c_top); st.set_uv(Vector2(0.10, 0.0)); st.add_vertex(Vector3(-hw * 0.80, height, 0.0))
	st.set_normal(Vector3.FORWARD); st.set_color(c_top); st.set_uv(Vector2(0.95, 0.0)); st.add_vertex(Vector3(hw * 0.90, height, 0.0))
	return st.commit()

# ---------------------------------------------------------------------------
# 4. UPGRADED RURAL BANGLADESHI VILLAGE HUTS
# ---------------------------------------------------------------------------
func _build_village_huts() -> void:
	var placements := [
		{"ang": -0.68, "roff": 9.8, "sc": 1.15},
		{"ang": -2.28, "roff": 9.2, "sc": 1.08},
		{"ang": 0.34, "roff": 10.2, "sc": 1.12},
	]
	for p in placements:
		var a: float = p["ang"]
		var r_off: float = p["roff"]
		var rad := WaterMath.bank_radius(a) + r_off
		var hut := _create_rural_hut()
		var pos := Vector3(cos(a) * rad, _bank_ground_y(a, r_off) - 0.15, sin(a) * rad)
		add_child(hut)
		hut.look_at_from_position(pos, Vector3(0.0, pos.y, 0.0), Vector3.UP)
		hut.scale = Vector3.ONE * float(p["sc"])

func _create_rural_hut() -> Node3D:
	var h := Node3D.new()
	# Raised mud plinth
	var plinth := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(7.4, 0.55, 5.2)
	plinth.mesh = pm
	plinth.position.y = 0.25
	plinth.material_override = _hut_wood_mat
	h.add_child(plinth)

	# Warm mud-plaster house walls
	var walls := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(6.2, 2.75, 4.0)
	walls.mesh = wm
	walls.position.y = 1.88
	walls.material_override = _hut_wall_mat
	h.add_child(walls)

	# Dark recessed doorway facing the Beel (+Z / -Z front)
	var door := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(1.15, 1.95, 0.12)
	door.mesh = dm
	door.position = Vector3(0.0, 1.48, -2.02)
	door.material_override = _hut_dark_mat
	h.add_child(door)

	# Front verandah bamboo/timber support posts
	for sx in [-2.75, -0.95, 0.95, 2.75]:
		var post := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.075
		cm.bottom_radius = 0.085
		cm.height = 2.55
		post.mesh = cm
		post.position = Vector3(sx, 1.72, -2.45)
		post.material_override = _hut_wood_mat
		h.add_child(post)

	# Overhanging corrugated tin pitched chala roof
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rx := 3.95
	var rz := 3.15
	var eave_y := 2.92
	var ridge_y := 4.85
	var fl := Vector3(-rx, eave_y, -rz)
	var fr := Vector3(rx, eave_y, -rz)
	var bl := Vector3(-rx, eave_y, rz)
	var br := Vector3(rx, eave_y, rz)
	var rl := Vector3(-rx * 0.96, ridge_y, 0.0)
	var rr := Vector3(rx * 0.96, ridge_y, 0.0)

	# Front slope
	st.set_uv(Vector2(0, 1)); st.add_vertex(fl)
	st.set_uv(Vector2(1, 0)); st.add_vertex(rr)
	st.set_uv(Vector2(1, 1)); st.add_vertex(fr)
	st.set_uv(Vector2(0, 1)); st.add_vertex(fl)
	st.set_uv(Vector2(0, 0)); st.add_vertex(rl)
	st.set_uv(Vector2(1, 0)); st.add_vertex(rr)
	# Back slope
	st.set_uv(Vector2(0, 1)); st.add_vertex(br)
	st.set_uv(Vector2(1, 0)); st.add_vertex(rl)
	st.set_uv(Vector2(1, 1)); st.add_vertex(bl)
	st.set_uv(Vector2(0, 1)); st.add_vertex(br)
	st.set_uv(Vector2(0, 0)); st.add_vertex(rr)
	st.set_uv(Vector2(1, 0)); st.add_vertex(rl)
	st.generate_normals()
	var roof := MeshInstance3D.new()
	roof.mesh = st.commit()
	roof.material_override = _hut_roof_mat
	h.add_child(roof)

	# Gable triangles
	var gst := SurfaceTool.new()
	gst.begin(Mesh.PRIMITIVE_TRIANGLES)
	gst.add_vertex(Vector3(-3.1, 3.25, -2.0)); gst.add_vertex(Vector3(-3.1, 4.78, 0.0)); gst.add_vertex(Vector3(-3.1, 3.25, 2.0))
	gst.add_vertex(Vector3(3.1, 3.25, 2.0)); gst.add_vertex(Vector3(3.1, 4.78, 0.0)); gst.add_vertex(Vector3(3.1, 3.25, -2.0))
	gst.generate_normals()
	var gable := MeshInstance3D.new()
	gable.mesh = gst.commit()
	gable.material_override = _hut_wall_mat
	h.add_child(gable)
	return h

# ---------------------------------------------------------------------------
# 5. UPGRADED KOCHURIPANA & SHAPLA (vertex-colored depth + wave bob + rim foam!)
# ---------------------------------------------------------------------------
func _build_floating_flora() -> void:
	var flora_col := Node3D.new()
	flora_col.name = "FloatingFlora"
	add_child(flora_col)

	var kp_scn: PackedScene = load("res://assets/models/kochuripana_cluster.glb")
	var sh_scn: PackedScene = load("res://assets/models/shapla_cluster.glb")

	var kp_mesh_colored := _build_vertex_colored_mesh(kp_scn, "kochuripana")
	var sh_mesh_colored := _build_vertex_colored_mesh(sh_scn, "shapla")

	var foam_kp_mat := ShaderMaterial.new()
	foam_kp_mat.shader = _foam_shader
	foam_kp_mat.set_shader_parameter("ring_radius", 0.72)
	foam_kp_mat.set_shader_parameter("ring_width", 0.20)
	foam_kp_mat.set_shader_parameter("opacity", 0.72)
	foam_materials.append(foam_kp_mat)

	var foam_sh_mat := ShaderMaterial.new()
	foam_sh_mat.shader = _foam_shader
	foam_sh_mat.set_shader_parameter("ring_radius", 0.68)
	foam_sh_mat.set_shader_parameter("ring_width", 0.18)
	foam_sh_mat.set_shader_parameter("opacity", 0.64)
	foam_materials.append(foam_sh_mat)

	var dw_decal_mat := StandardMaterial3D.new()
	dw_decal_mat.albedo_texture = _tex_duckweed
	dw_decal_mat.albedo_color = Color(0.76, 0.90, 0.56, 0.88)
	dw_decal_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dw_decal_mat.roughness = 0.78
	dw_decal_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	# Shared planes
	var foam_quad := PlaneMesh.new()
	foam_quad.size = Vector2(3.65, 3.65)
	foam_quad.subdivide_width = 4
	foam_quad.subdivide_depth = 4

	var dw_quad := PlaneMesh.new()
	dw_quad.size = Vector2(3.6, 3.6)

	var spawn_item := func(pos: Vector3, is_kp: bool, sc: float):
		var root := Node3D.new()
		root.position = Vector3(pos.x, 0.0, pos.z)
		root.rotation.y = _rng.randf_range(0.0, TAU)
		root.scale = Vector3.ONE * sc
		flora_col.add_child(root)

		var mi := MeshInstance3D.new()
		mi.mesh = kp_mesh_colored if is_kp else sh_mesh_colored
		mi.position.y = -0.02 if is_kp else 0.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(mi)

		# Water-contact rim foam ring collar directly beneath the patch (world-space wave-synced!)
		var f_mi := MeshInstance3D.new()
		f_mi.mesh = foam_quad
		f_mi.material_override = foam_kp_mat if is_kp else foam_sh_mat
		f_mi.scale = Vector3(0.95 if is_kp else 0.85, 1.0, 0.95 if is_kp else 0.85)
		f_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(f_mi)

		# Subtle organic floating duckweed (ক্ষুদিপানা) halo tucked around select Kochuripana patches
		if is_kp and _rng.randf() < 0.48:
			var dw := MeshInstance3D.new()
			dw.mesh = dw_quad
			dw.material_override = dw_decal_mat
			dw.position = Vector3(_rng.randf_range(-0.4, 0.4), 0.015, _rng.randf_range(-0.4, 0.4))
			dw.rotation.y = _rng.randf_range(0.0, TAU)
			dw.scale = Vector3.ONE * _rng.randf_range(0.85, 1.35)
			dw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(dw)

		floating_items.append({
			"node": root,
			"base_x": pos.x,
			"base_z": pos.z,
			"x": pos.x,
			"z": pos.z,
			"push_r": 1.65 * sc if is_kp else 1.25 * sc,
			"base_yaw": root.rotation.y,
			"base_y": -0.015 if is_kp else -0.005,
			"phase": _rng.randf_range(0.0, TAU),
		})

	# Hero framing clusters around starting channel
	var hero_kp := [
		Vector3(-3.4, 0.0, -4.6), Vector3(-5.0, 0.0, -7.2), Vector3(-2.4, 0.0, -8.8),
		Vector3(5.6, 0.0, -6.2), Vector3(4.8, 0.0, -9.4), Vector3(7.4, 0.0, -4.2),
		Vector3(-4.2, 0.0, -1.6), Vector3(-7.6, 0.0, -12.5), Vector3(9.0, 0.0, -13.0),
	]
	for p in hero_kp:
		spawn_item.call(p, true, _rng.randf_range(1.25, 1.65))

	var hero_sh := [
		Vector3(3.2, 0.0, -2.8), Vector3(4.2, 0.0, -4.4), Vector3(-2.8, 0.0, -3.5),
		Vector3(2.4, 0.0, -7.8), Vector3(-4.8, 0.0, -9.8), Vector3(6.2, 0.0, -7.5),
	]
	for p in hero_sh:
		spawn_item.call(p, false, _rng.randf_range(1.12, 1.40))

	# Organic patches scattered across the navigable Beel basin
	for i in range(44):
		var a := _rng.randf_range(0.0, TAU)
		var r := _rng.randf_range(12.0, 46.0)
		var pos := Vector3(cos(a) * r, 0.0, sin(a) * r)
		var is_kp := _rng.randf() < 0.62
		spawn_item.call(pos, is_kp, _rng.randf_range(1.3, 2.05) if is_kp else _rng.randf_range(1.05, 1.48))

func _build_vertex_colored_mesh(scn: PackedScene, kind: String) -> ArrayMesh:
	var temp := scn.instantiate()
	var mi := _find_first_mesh(temp)
	if mi == null or mi.mesh == null:
		temp.queue_free()
		return ArrayMesh.new()
	var src_mesh: Mesh = mi.mesh
	var out_mesh := ArrayMesh.new()

	for s_idx in range(src_mesh.get_surface_count()):
		var arrays := src_mesh.surface_get_arrays(s_idx)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] else PackedVector3Array()
		var orig_mat: Material = src_mesh.surface_get_material(s_idx)
		var mat_name := orig_mat.resource_name.to_lower() if orig_mat else ""

		# Compute height bounds for smooth gradient tinting
		var y_min := 999.0
		var y_max := -999.0
		for v in verts:
			y_min = minf(y_min, v.y)
			y_max = maxf(y_max, v.y)
		var y_span := maxf(0.04, y_max - y_min)

		var cols := PackedColorArray()
		cols.resize(verts.size())
		var is_leaf := ("leaf" in mat_name or "stem" in mat_name or "lily" in mat_name)
		var is_petal := ("petal" in mat_name or "white" in mat_name)

		for vi in range(verts.size()):
			var v := verts[vi]
			var n := norms[vi] if vi < norms.size() else Vector3.UP
			var h_t := clampf((v.y - y_min) / y_span, 0.0, 1.0)
			var up_t := clampf(n.y * 0.5 + 0.5, 0.0, 1.0)
			var rad_t := clampf(Vector2(v.x, v.z).length() / 1.05, 0.0, 1.0)
			var var_noise := 0.90 + 0.16 * sin(v.x * 4.5 + v.z * 3.8)

			if kind == "kochuripana":
				if "petal" in mat_name:
					# Deep violet base -> luminous lavender petal tips
					cols[vi] = Color(0.56, 0.42, 0.78).lerp(Color(1.06, 0.92, 1.12), h_t * 0.75 + up_t * 0.25)
				elif "eye" in mat_name:
					cols[vi] = Color(1.0, 0.88, 0.34)
				elif "stem" in mat_name:
					# Deep submerged olive base -> rich fresh green stem top
					cols[vi] = Color(0.18, 0.30, 0.12).lerp(Color(0.68, 0.84, 0.36), h_t)
				else:
					# Signature Kochuripana depth: deep olive undersides -> sunlit yellow-green tips!
					var shade := h_t * 0.52 + up_t * 0.38 + rad_t * 0.10
					var c_deep := Color(0.15, 0.28, 0.10)
					var c_mid := Color(0.46, 0.74, 0.24)
					var c_tip := Color(0.84, 0.96, 0.42)
					var vc := c_deep.lerp(c_mid, clampf(shade * 1.35, 0.0, 1.0)).lerp(c_tip, smoothstep(0.52, 1.0, shade))
					cols[vi] = Color(vc.r * var_noise, vc.g * var_noise, vc.b * var_noise)
			else:
				if "gold" in mat_name:
					cols[vi] = Color(1.0, 0.82, 0.28)
				elif is_petal or "white" in mat_name:
					# Subtle creamy blush near cup base -> crisp sunlit ivory petal tips
					cols[vi] = Color(0.88, 0.84, 0.76).lerp(Color(1.04, 1.02, 0.96), h_t * 0.7 + up_t * 0.3)
				elif "stem" in mat_name:
					cols[vi] = Color(0.16, 0.28, 0.12).lerp(Color(0.58, 0.74, 0.34), h_t)
				else:
					# Lilypad: rich olive rim/center variation -> warm sunlit leaf wash
					var c_in := Color(0.46, 0.62, 0.32)
					var c_out := Color(0.82, 0.92, 0.56)
					var vc := c_in.lerp(c_out, rad_t * 0.65 + 0.25)
					cols[vi] = Color(vc.r * var_noise, vc.g * var_noise, vc.b * var_noise)

		arrays[Mesh.ARRAY_COLOR] = cols
		out_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

		# Build cohesive custom ShaderMaterial matching vertex colors + subtle sunset rim translucency
		var smat := ShaderMaterial.new()
		smat.shader = _flora_shader
		var use_tex := ("lily" in mat_name)
		smat.set_shader_parameter("use_texture", use_tex)
		smat.set_shader_parameter("use_alpha_scissor", use_tex)
		if use_tex and _tex_lilypad:
			smat.set_shader_parameter("albedo_tex", _tex_lilypad)
			smat.set_shader_parameter("base_color", Color(0.88, 0.94, 0.80))
		elif orig_mat is StandardMaterial3D:
			var std := orig_mat as StandardMaterial3D
			var bc := std.albedo_color
			# Prevent flat pastel washout on hyacinth leaves
			if kind == "kochuripana" and is_leaf:
				bc = Color(0.76, 0.86, 0.62)
			smat.set_shader_parameter("base_color", bc)
		smat.set_shader_parameter("roughness_val", 0.44 if is_leaf else 0.56)
		smat.set_shader_parameter("specular_val", 0.34 if is_leaf else 0.22)
		smat.set_shader_parameter("rim_strength", 0.28 if (is_leaf or is_petal) else 0.14)
		out_mesh.surface_set_material(s_idx, smat)
		flora_materials.append(smat)

	temp.queue_free()
	return out_mesh

func _find_first_mesh(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n
	for c in n.get_children():
		var f := _find_first_mesh(c)
		if f:
			return f
	return null

# ---------------------------------------------------------------------------
# 6. LIVE FRAME UPDATES (shared wave bobbing + wind time sync)
# ---------------------------------------------------------------------------
func update_wave_and_wind(water_time: float, boat_pos: Vector3 = Vector3(999.0, 0.0, 999.0)) -> void:
	for m in foliage_materials:
		m.set_shader_parameter("wind_time", water_time)
	for m in foam_materials:
		m.set_shader_parameter("water_time", water_time)

	# Gently bob & tilt every floating Kochuripana & Shapla cluster using EXACT wave math,
	# and softly part floating patches out of the wooden Nouka hull so they never clip inside!
	var b2 := Vector2(boat_pos.x, boat_pos.z)
	for item in floating_items:
		var node: Node3D = item["node"]
		var bx: float = item["base_x"]
		var bz: float = item["base_z"]
		var cur := Vector2(float(item["x"]), float(item["z"]))
		var min_sep: float = float(item["push_r"]) + 1.15
		var d_vec := cur - b2
		var d_len := d_vec.length()
		if d_len < min_sep:
			var push_dir := d_vec / maxf(d_len, 0.001)
			if d_len < 0.001:
				push_dir = Vector2(1.0, 0.0)
			cur = b2 + push_dir * min_sep
		else:
			cur = cur.lerp(Vector2(bx, bz), 0.015)
		item["x"] = cur.x
		item["z"] = cur.y
		node.position.x = cur.x
		node.position.z = cur.y

		var h := WaterMath.wave_h(cur.x, cur.y, water_time)
		var slope := WaterMath.wave_slope(cur.x, cur.y, water_time)
		node.position.y = float(item["base_y"]) + h
		node.rotation = Vector3(
			clampf(slope.y * 0.55, -0.10, 0.10),
			float(item["base_yaw"]) + sin(water_time * 0.24 + float(item["phase"])) * 0.035,
			clampf(-slope.x * 0.55, -0.10, 0.10)
		)
