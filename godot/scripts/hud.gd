extends CanvasLayer
class_name BeelHUD
## Clean sunlit Beel Fishing HUD matching reference image 1 (Khalui counter, curved Strike meter, weapon toggle).

signal weapon_selected(wid: String)
signal time_cycle_requested
signal replay_requested
signal continue_endless_requested

const GOAL_COUNT := 10

var count_label: Label
var score_label: Label
var btn_koch: Button
var btn_teta: Button
var btn_time: Button
var toast_panel: PanelContainer
var toast_title: Label
var toast_sub: Label
var strike_meter: Control
var win_panel: PanelContainer
var win_stats: Label

var _toast_timer: float = 0.0
var _meter_active: bool = false
var _meter_val: float = 0.0
var _sweet_min: float = 0.56
var _sweet_max: float = 0.80
var _bn_font: Font

func _ready() -> void:
	if ResourceLoader.exists("res://assets/fonts/NotoSansBengali-Bold.ttf"):
		_bn_font = load("res://assets/fonts/NotoSansBengali-Bold.ttf")
	_build_ui()

func _build_ui() -> void:
	# 1. TOP-LEFT: Khalui Basket Catch Counter (matching ref image 1!)
	var khalui_box := Control.new()
	khalui_box.position = Vector2(24, 18)
	khalui_box.size = Vector2(128, 134)
	add_child(khalui_box)

	var icon := TextureRect.new()
	icon.texture = load("res://assets/textures/khalui_icon.png")
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size = Vector2(114, 114)
	khalui_box.add_child(icon)

	count_label = Label.new()
	count_label.text = "0/10"
	count_label.position = Vector2(6, 56)
	count_label.size = Vector2(102, 42)
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	count_label.add_theme_font_size_override("font_size", 28)
	count_label.add_theme_color_override("font_color", Color(1.0, 0.99, 0.94))
	count_label.add_theme_color_override("font_outline_color", Color(0.18, 0.11, 0.05))
	count_label.add_theme_constant_override("outline_size", 6)
	khalui_box.add_child(count_label)

	score_label = Label.new()
	score_label.text = "SCORE: 0"
	score_label.position = Vector2(4, 110)
	score_label.size = Vector2(150, 26)
	score_label.add_theme_font_size_override("font_size", 15)
	score_label.add_theme_color_override("font_color", Color(1.0, 1.0, 0.98, 0.95))
	score_label.add_theme_color_override("font_outline_color", Color(0.08, 0.20, 0.24, 0.85))
	score_label.add_theme_constant_override("outline_size", 4)
	khalui_box.add_child(score_label)

	# 2. TOP-CENTER: Subtle clean title
	var title_box := VBoxContainer.new()
	title_box.set_anchors_preset(Control.PRESET_TOP_WIDE)
	title_box.position = Vector2(0, 14)
	title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(title_box)

	var t_en := Label.new()
	t_en.text = "BEEL FISHING"
	t_en.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t_en.add_theme_font_size_override("font_size", 20)
	t_en.add_theme_color_override("font_color", Color(0.98, 0.99, 1.0, 0.82))
	t_en.add_theme_color_override("font_outline_color", Color(0.12, 0.30, 0.45, 0.55))
	t_en.add_theme_constant_override("outline_size", 4)
	title_box.add_child(t_en)

	var t_bn := Label.new()
	t_bn.text = "নৌকা ও কোচ / টেটা"
	t_bn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _bn_font:
		t_bn.add_theme_font_override("font", _bn_font)
	t_bn.add_theme_font_size_override("font_size", 14)
	t_bn.add_theme_color_override("font_color", Color(0.96, 0.99, 1.0, 0.88))
	t_bn.add_theme_color_override("font_outline_color", Color(0.10, 0.24, 0.36, 0.72))
	t_bn.add_theme_constant_override("outline_size", 3)
	title_box.add_child(t_bn)

	# 3. BOTTOM-LEFT: Weapon selector pills + subtle controls legend
	var bot_left := VBoxContainer.new()
	bot_left.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	bot_left.offset_left = 24
	bot_left.offset_bottom = -20
	bot_left.offset_top = -104
	bot_left.offset_right = 410
	bot_left.add_theme_constant_override("separation", 8)
	add_child(bot_left)

	var w_row := HBoxContainer.new()
	w_row.add_theme_constant_override("separation", 10)
	bot_left.add_child(w_row)

	btn_koch = _make_pill_button("[1] KOCH • কোচ", true)
	if _bn_font:
		btn_koch.add_theme_font_override("font", _bn_font)
	btn_koch.pressed.connect(func(): weapon_selected.emit("koch"))
	w_row.add_child(btn_koch)

	btn_teta = _make_pill_button("[2] TETA • টেটা", false)
	if _bn_font:
		btn_teta.add_theme_font_override("font", _bn_font)
	btn_teta.pressed.connect(func(): weapon_selected.emit("teta"))
	w_row.add_child(btn_teta)

	var hint := Label.new()
	hint.text = "WASD Row Boat  •  Mouse Aim  •  Hold LMB/Space Strike  •  C Camera  •  T Time"
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.97, 1.0, 1.0, 0.90))
	hint.add_theme_color_override("font_outline_color", Color(0.06, 0.16, 0.18, 0.78))
	hint.add_theme_constant_override("outline_size", 3)
	bot_left.add_child(hint)

	# 3b. TOP-RIGHT: Compact Time-of-Day pill button
	btn_time = _make_pill_button("[T] Bright Noon • দুপুর", false)
	btn_time.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	btn_time.offset_right = -24
	btn_time.offset_left = -256
	btn_time.offset_top = 18
	btn_time.offset_bottom = 54
	if _bn_font:
		btn_time.add_theme_font_override("font", _bn_font)
	btn_time.pressed.connect(func(): time_cycle_requested.emit())
	add_child(btn_time)

	# 4. BOTTOM-RIGHT: Curved Vertical Strike Timing Meter (faithful to ref image 1!)
	strike_meter = _StrikeArcControl.new()
	strike_meter.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	strike_meter.offset_left = -220
	strike_meter.offset_top = -290
	strike_meter.offset_right = -24
	strike_meter.offset_bottom = -24
	strike_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(strike_meter)

	# 5. CATCH TOAST (Center-Top pop-up)
	toast_panel = PanelContainer.new()
	toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	toast_panel.offset_left = -190
	toast_panel.offset_right = 190
	toast_panel.offset_top = 74
	toast_panel.offset_bottom = 148
	toast_panel.visible = false
	var tstyle := StyleBoxFlat.new()
	tstyle.bg_color = Color(0.08, 0.24, 0.26, 0.86)
	tstyle.border_color = Color(0.76, 0.96, 0.88, 0.85)
	tstyle.set_border_width_all(2)
	tstyle.set_corner_radius_all(14)
	tstyle.content_margin_left = 18
	tstyle.content_margin_right = 18
	tstyle.content_margin_top = 10
	tstyle.content_margin_bottom = 10
	toast_panel.add_theme_stylebox_override("panel", tstyle)
	add_child(toast_panel)

	var tvb := VBoxContainer.new()
	toast_panel.add_child(tvb)
	toast_title = Label.new()
	toast_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _bn_font:
		toast_title.add_theme_font_override("font", _bn_font)
	toast_title.add_theme_font_size_override("font_size", 20)
	toast_title.add_theme_color_override("font_color", Color(1.0, 0.96, 0.72))
	tvb.add_child(toast_title)
	toast_sub = Label.new()
	toast_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_sub.add_theme_font_size_override("font_size", 14)
	toast_sub.add_theme_color_override("font_color", Color(0.92, 0.98, 0.96))
	tvb.add_child(toast_sub)

	# 6. VICTORY MODAL (when Khalui hits 10/10!)
	win_panel = PanelContainer.new()
	win_panel.set_anchors_preset(Control.PRESET_CENTER)
	win_panel.offset_left = -220
	win_panel.offset_right = 220
	win_panel.offset_top = -130
	win_panel.offset_bottom = 130
	win_panel.visible = false
	var wstyle := StyleBoxFlat.new()
	wstyle.bg_color = Color(0.08, 0.22, 0.24, 0.94)
	wstyle.border_color = Color(0.92, 0.80, 0.44, 0.95)
	wstyle.set_border_width_all(3)
	wstyle.set_corner_radius_all(18)
	wstyle.content_margin_left = 26
	wstyle.content_margin_right = 26
	wstyle.content_margin_top = 22
	wstyle.content_margin_bottom = 22
	win_panel.add_theme_stylebox_override("panel", wstyle)
	add_child(win_panel)

	var wvb := VBoxContainer.new()
	wvb.add_theme_constant_override("separation", 12)
	win_panel.add_child(wvb)
	var wt := Label.new()
	wt.text = "খলুই ভরে গেছে! • Khalui Full!"
	if _bn_font:
		wt.add_theme_font_override("font", _bn_font)
	wt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wt.add_theme_font_size_override("font_size", 24)
	wt.add_theme_color_override("font_color", Color(1.0, 0.90, 0.50))
	wvb.add_child(wt)
	win_stats = Label.new()
	win_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	win_stats.add_theme_font_size_override("font_size", 16)
	win_stats.add_theme_color_override("font_color", Color(0.94, 0.98, 0.96))
	wvb.add_child(win_stats)
	var wbtns := HBoxContainer.new()
	wbtns.alignment = BoxContainer.ALIGNMENT_CENTER
	wbtns.add_theme_constant_override("separation", 12)
	wvb.add_child(wbtns)
	var b_cont := _make_pill_button("Keep Fishing", true)
	b_cont.pressed.connect(func():
		win_panel.visible = false
		continue_endless_requested.emit()
	)
	wbtns.add_child(b_cont)
	var b_rep := _make_pill_button("Play Again", false)
	b_rep.pressed.connect(func():
		win_panel.visible = false
		replay_requested.emit()
	)
	wbtns.add_child(b_rep)

func _make_pill_button(text: String, active: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 14)
	_style_pill(b, active)
	return b

func _style_pill(b: Button, active: bool) -> void:
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.14, 0.50, 0.46, 0.92) if active else Color(0.08, 0.18, 0.22, 0.72)
	st.border_color = Color(0.84, 0.98, 0.92, 0.95) if active else Color(0.75, 0.88, 0.90, 0.45)
	st.set_border_width_all(2)
	st.set_corner_radius_all(12)
	st.content_margin_left = 14
	st.content_margin_right = 14
	st.content_margin_top = 7
	st.content_margin_bottom = 7
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", st)
	b.add_theme_stylebox_override("pressed", st)
	b.add_theme_color_override("font_color", Color(1.0, 1.0, 0.96) if active else Color(0.85, 0.93, 0.94))

func update_score(caught: int, score: int) -> void:
	count_label.text = "%d/%d" % [caught, GOAL_COUNT]
	score_label.text = "SCORE: %d" % score

func set_active_weapon(wid: String) -> void:
	_style_pill(btn_koch, wid == "koch")
	_style_pill(btn_teta, wid == "teta")

func set_time_label(label_text: String, active_cycle: bool = false) -> void:
	if btn_time:
		btn_time.text = "[T] " + label_text
		_style_pill(btn_time, active_cycle)

func show_catch_toast(fish_name: String, weight_kg: float, pts: int, perfect: bool) -> void:
	toast_title.text = ("★ PERFECT! " if perfect else "✓ ") + fish_name
	toast_sub.text = "%.2f kg   •   +%d pts" % [weight_kg, pts]
	toast_panel.visible = true
	_toast_timer = 2.6

func show_miss_toast() -> void:
	toast_title.text = "Splash! Missed..."
	toast_sub.text = "Aim right ahead of the swimming fish!"
	toast_panel.visible = true
	_toast_timer = 1.5

func show_victory(caught: int, score: int, total_kg: float) -> void:
	win_stats.text = "Caught: %d fish   •   Total Weight: %.2f kg\nFinal Score: %d pts" % [caught, total_kg, score]
	win_panel.visible = true

func update_strike_meter(active: bool, val: float, smin: float, smax: float) -> void:
	_meter_active = active
	_meter_val = val
	_sweet_min = smin
	_sweet_max = smax
	strike_meter.call("set_state", active, val, smin, smax)

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			toast_panel.visible = false


class _StrikeArcControl extends Control:
	var active: bool = false
	var val: float = 0.0
	var smin: float = 0.56
	var smax: float = 0.80

	func set_state(a: bool, v: float, mn: float, mx: float) -> void:
		active = a
		val = v
		smin = mn
		smax = mx
		queue_redraw()

	func _draw() -> void:
		# Curved arc matching the iconic bottom-right meter in reference image 1!
		var center := Vector2(-42.0, 92.0)
		var r_in := 152.0
		var r_out := 172.0
		var a_start := deg_to_rad(44.0)   # bottom (0.0)
		var a_end := deg_to_rad(-16.0)    # top (1.0)
		var segs := 28

		var bg_alpha := 0.72 if active else 0.42
		# Draw outer curved bar background
		var poly := PackedVector2Array()
		for i in range(segs + 1):
			var a := lerpf(a_start, a_end, float(i) / segs)
			poly.append(center + Vector2(cos(a), sin(a)) * r_out)
		for i in range(segs, -1, -1):
			var a := lerpf(a_start, a_end, float(i) / segs)
			poly.append(center + Vector2(cos(a), sin(a)) * r_in)
		draw_colored_polygon(poly, Color(0.06, 0.14, 0.18, bg_alpha * 0.65))
		draw_polyline(poly + PackedVector2Array([poly[0]]), Color(0.92, 0.98, 0.98, bg_alpha), 2.0, true)

		# Sweet spot highlight band (bright cyan-turquoise glow!)
		var s_poly := PackedVector2Array()
		var s_segs := 10
		for i in range(s_segs + 1):
			var u := lerpf(smin, smax, float(i) / s_segs)
			var a := lerpf(a_start, a_end, u)
			s_poly.append(center + Vector2(cos(a), sin(a)) * (r_out - 2.0))
		for i in range(s_segs, -1, -1):
			var u := lerpf(smin, smax, float(i) / s_segs)
			var a := lerpf(a_start, a_end, u)
			s_poly.append(center + Vector2(cos(a), sin(a)) * (r_in + 2.0))
		draw_colored_polygon(s_poly, Color(0.42, 0.96, 0.88, 0.78 if active else 0.42))

		# Fill progress bar while charging
		if active and val > 0.01:
			var f_poly := PackedVector2Array()
			for i in range(segs + 1):
				var u := lerpf(0.0, val, float(i) / segs)
				var a := lerpf(a_start, a_end, u)
				f_poly.append(center + Vector2(cos(a), sin(a)) * (r_out - 3.0))
			for i in range(segs, -1, -1):
				var u := lerpf(0.0, val, float(i) / segs)
				var a := lerpf(a_start, a_end, u)
				f_poly.append(center + Vector2(cos(a), sin(a)) * (r_in + 3.0))
			draw_colored_polygon(f_poly, Color(0.68, 1.0, 0.96, 0.85))

		# Crisp oscillating white needle marker
		var needle_u := val if active else 0.34
		var na := lerpf(a_start, a_end, needle_u)
		var p_in := center + Vector2(cos(na), sin(na)) * (r_in - 8.0)
		var p_out := center + Vector2(cos(na), sin(na)) * (r_out + 8.0)
		draw_line(p_in, p_out, Color(1.0, 1.0, 1.0, 0.98), 4.0, true)

		# Small rounded pill label underneath arc: "LMB STRIKE"
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.95, 0.98, 0.98, 0.94 if active else 0.80)
		sb.set_corner_radius_all(8)
		sb.border_color = Color(0.18, 0.42, 0.42, 0.45)
		sb.set_border_width_all(1)
		draw_style_box(sb, Rect2(Vector2(24, 224), Vector2(130, 30)))
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(39, 244), "LMB   STRIKE", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.08, 0.22, 0.24))
