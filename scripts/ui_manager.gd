class_name UIManager
extends CanvasLayer

signal shop_toggled(open: bool)
signal tool_buy_or_equip(tool_id: int)
signal buy_power_requested()
signal buy_bag_requested()
signal buy_pickup_requested()
signal buy_jetpack_requested()
signal buy_flea_requested()
signal buy_flea_power_requested()
signal buy_drone_requested()
signal buy_drone_power_requested()
signal buy_speed_requested()
signal hextech_chosen(aug: Dictionary)
signal stratagem_slot_reroll_requested(slot_idx: int)
signal resume_requested()
signal mute_toggled()
signal view_cycle_requested()
signal return_base_requested()
signal restart_requested()
signal dev_toggled(open: bool)
signal dev_action(action: String, value: Variant)

const C_TEXT := Color(0.08, 0.12, 0.20)
const C_SUB := Color(0.35, 0.42, 0.52)
const C_BLUE := Color(0.18, 0.52, 0.94)
const C_GOLD := Color(0.86, 0.56, 0.06)
const C_MINT := Color(0.10, 0.65, 0.46)
const C_CORAL := Color(0.88, 0.34, 0.22)
const C_VIOLET := Color(0.48, 0.30, 0.88)
const C_BORDER := Color(0.88, 0.91, 0.96)
const C_TRACK := Color(0.92, 0.94, 0.98)

# Custom Crisp Radial-Arc Crosshair (shows live tug progress + spring pop!)
class CrosshairArc extends Control:
	var progress: float = 0.0
	var ring_color: Color = Color(1.0, 1.0, 1.0, 0.92)
	var arc_color: Color = Color(0.10, 0.72, 0.48, 0.98)
	var pulse_scale: float = 1.0
	var base_scale: float = 1.0

	func _init() -> void:
		custom_minimum_size = Vector2(44, 44)
		position = Vector2(-22, -22)
		size = Vector2(44, 44)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		if absf(pulse_scale - base_scale) > 0.002:
			pulse_scale = lerpf(pulse_scale, base_scale, clampf(delta * 15.0, 0.0, 1.0))
			queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := 11.5 * pulse_scale
		# Soft dark contrast halo so reticle stays razor-sharp against bright sky OR jet-black hair
		draw_arc(c, r, 0.0, TAU, 32, Color(0.06, 0.10, 0.18, 0.34), 4.0, true)
		draw_arc(c, r, 0.0, TAU, 32, ring_color, 2.0, true)
		if progress > 0.01:
			var start_a := -PI * 0.5
			var end_a := start_a + TAU * clampf(progress, 0.0, 1.0)
			draw_arc(c, r + 3.2, start_a, end_a, 28, arc_color, 3.0, true)
		draw_circle(c, 2.4, Color(0.08, 0.14, 0.24, 0.92))
		draw_circle(c, 1.3, Color(1.0, 1.0, 1.0, 0.95))

# Custom Stylized Cloth/Canvas Hair-Collection Sack Graphic (bottom-left bag appearance!)
class BagSackGraphic extends Control:
	var fill_ratio: float = 0.0
	var count_text: String = "0/10"
	var is_full: bool = false
	var magnet_active: bool = false
	var _bounce: float = 0.0
	var _anim_fill: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(96, 108)
		size = Vector2(96, 108)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func trigger_bounce() -> void:
		_bounce = 1.0

	func _process(delta: float) -> void:
		var dirty := false
		if absf(_anim_fill - fill_ratio) > 0.002:
			_anim_fill = lerpf(_anim_fill, fill_ratio, clampf(delta * 9.0, 0.0, 1.0))
			dirty = true
		if _bounce > 0.002:
			_bounce = maxf(0.0, _bounce - delta * 5.2)
			dirty = true
		if is_full:
			dirty = true
		if dirty:
			queue_redraw()

	func _sack_half_width(ny: float) -> float:
		# ny in [0.0 = neck (y=26), 1.0 = bottom (y=98)] -> plump pear-shaped cloth sack profile!
		if ny < 0.22:
			return lerpf(15.0, 29.0, ny / 0.22)
		if ny < 0.68:
			var t := (ny - 0.22) / 0.46
			return lerpf(29.0, 39.5, sin(t * PI * 0.5))
		var t2 := (ny - 0.68) / 0.32
		return 39.5 * cos(t2 * PI * 0.48)

	func _draw() -> void:
		var cx := size.x * 0.5
		var sq := sin(_bounce * PI) * 0.11
		var sx := 1.0 + sq
		var sy := 1.0 - sq * 0.65
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008) if is_full else 0.0

		# Soft contact shadow beneath the sack
		var sh_pts := PackedVector2Array()
		for k in 20:
			var a := float(k) / 20.0 * TAU
			sh_pts.append(Vector2(cx + cos(a) * 34.0 * sx, 100.0 + sin(a) * 6.5))
		draw_colored_polygon(sh_pts, Color(0.10, 0.14, 0.22, 0.16))

		var neck_y := 27.0 + (1.0 - sy) * 32.0
		var bot_y := 98.0
		var body_h := bot_y - neck_y

		# Pleated cloth sack top ruffle collar above drawstring
		var ruffle := PackedVector2Array([
			Vector2(cx - 14.0 * sx, neck_y + 2.0),
			Vector2(cx - 24.0 * sx, neck_y - 14.0 * sy),
			Vector2(cx - 10.0 * sx, neck_y - 19.0 * sy),
			Vector2(cx, neck_y - 13.0 * sy),
			Vector2(cx + 11.0 * sx, neck_y - 19.0 * sy),
			Vector2(cx + 24.0 * sx, neck_y - 13.0 * sy),
			Vector2(cx + 14.0 * sx, neck_y + 2.0)
		])
		draw_colored_polygon(ruffle, Color(0.95, 0.88, 0.74))
		draw_polyline(ruffle, Color(0.66, 0.48, 0.28), 2.2, true)
		# Tiny pleat fold lines on ruffle
		draw_line(Vector2(cx - 8.0 * sx, neck_y - 14.0 * sy), Vector2(cx - 5.0 * sx, neck_y - 1.0), Color(0.74, 0.56, 0.36, 0.7), 1.4, true)
		draw_line(Vector2(cx + 8.0 * sx, neck_y - 14.0 * sy), Vector2(cx + 5.0 * sx, neck_y - 1.0), Color(0.74, 0.56, 0.36, 0.7), 1.4, true)

		# Build plump pear-shaped sack belly polygon
		var steps := 18
		var left_side: Array[Vector2] = []
		var right_side: Array[Vector2] = []
		for i in range(steps + 1):
			var ny := float(i) / float(steps)
			var py := neck_y + ny * body_h
			var hw := _sack_half_width(ny) * sx
			left_side.append(Vector2(cx - hw, py))
			right_side.append(Vector2(cx + hw, py))

		var sack_poly := PackedVector2Array()
		for p in right_side:
			sack_poly.append(p)
		for i in range(steps, -1, -1):
			sack_poly.append(left_side[i])

		# Outer full-warning soft glow halo when bag is full
		if is_full:
			draw_polyline(sack_poly, Color(0.94, 0.34, 0.22, 0.35 + 0.35 * pulse), 6.0, true)

		# Warm linen-canvas sack base fill
		draw_colored_polygon(sack_poly, Color(0.98, 0.93, 0.84))

		# Live stuffed-hair fill level rising from bottom of sack silhouette!
		var f := clampf(_anim_fill, 0.0, 1.0)
		if f > 0.005:
			var top_ny := clampf(1.0 - f * 0.90, 0.08, 0.98)
			var fill_poly := PackedVector2Array()
			var top_y := neck_y + top_ny * body_h
			var top_hw := maxf(2.0, _sack_half_width(top_ny) * sx - 3.0)
			fill_poly.append(Vector2(cx - top_hw, top_y))
			fill_poly.append(Vector2(cx + top_hw, top_y))
			for i in range(steps + 1):
				var ny := float(i) / float(steps)
				if ny > top_ny:
					var py := neck_y + ny * body_h - 1.5
					var hw := maxf(1.5, _sack_half_width(ny) * sx - 3.0)
					fill_poly.append(Vector2(cx + hw, py))
			for i in range(steps, -1, -1):
				var ny := float(i) / float(steps)
				if ny > top_ny:
					var py := neck_y + ny * body_h - 1.5
					var hw := maxf(1.5, _sack_half_width(ny) * sx - 3.0)
					fill_poly.append(Vector2(cx - hw, py))
			var hair_col := Color(0.24, 0.16, 0.18, 0.88) if not is_full else Color(0.32, 0.15, 0.16, 0.92)
			if fill_poly.size() >= 3:
				draw_colored_polygon(fill_poly, hair_col)
				# Subtle wavy surface cap & tiny pearly hair-root dots inside the stuffed hair!
				draw_line(Vector2(cx - top_hw + 2.0, top_y + 1.0), Vector2(cx + top_hw - 2.0, top_y + 1.0), Color(0.96, 0.86, 0.56, 0.55), 2.0, true)

		# Subtle warm 3D cloth highlight arc on left cheek of sack
		draw_arc(Vector2(cx - 10.0 * sx, neck_y + body_h * 0.52), 20.0, PI * 0.72, PI * 1.24, 14, Color(1.0, 0.99, 0.95, 0.52), 3.0, true)

		# Crisp stitched canvas border outline
		var border_col := Color(0.88, 0.34, 0.22) if is_full else (Color(0.86, 0.56, 0.06) if f >= 0.80 else Color(0.64, 0.45, 0.25))
		var closed_outline := sack_poly.duplicate()
		closed_outline.append(sack_poly[0])
		draw_polyline(closed_outline, border_col, 2.8, true)

		# Cinched drawstring ribbon & bow around sack neck
		var rib_col := Color(0.14, 0.66, 0.52) if magnet_active else Color(0.88, 0.36, 0.24)
		var rib_rect := Rect2(cx - 17.5 * sx, neck_y - 3.5, 35.0 * sx, 7.5)
		draw_rect(rib_rect, rib_col, true)
		draw_rect(rib_rect, Color(0.45, 0.18, 0.12, 0.45), false, 1.4)
		# Cute bow knot & two dangling ribbon tails on right side of neck
		draw_circle(Vector2(cx + 12.0 * sx, neck_y), 4.6, rib_col)
		draw_line(Vector2(cx + 13.0 * sx, neck_y + 2.0), Vector2(cx + 22.0 * sx, neck_y + 13.0), rib_col, 2.8, true)
		draw_line(Vector2(cx + 10.0 * sx, neck_y + 2.0), Vector2(cx + 16.0 * sx, neck_y + 15.0), rib_col, 2.5, true)

		# Front stitched cream badge patch right on the belly of the sack
		var patch_w := 56.0
		var patch_h := 24.0
		var patch := Rect2(cx - patch_w * 0.5, neck_y + body_h * 0.44 - patch_h * 0.5, patch_w, patch_h)
		draw_rect(patch, Color(1.0, 0.99, 0.97, 0.96), true)
		draw_rect(patch, border_col, false, 1.8)
		var font := ThemeDB.fallback_font
		var fsize := 13
		var tsize := font.get_string_size(count_text, HORIZONTAL_ALIGNMENT_CENTER, -1, fsize)
		var tx := cx - tsize.x * 0.5
		var ty := patch.position.y + patch_h * 0.5 + tsize.y * 0.30
		var txt_col := Color(0.88, 0.30, 0.20) if is_full else Color(0.10, 0.16, 0.24)
		draw_string(font, Vector2(tx, ty), count_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, txt_col)

# Sleek Screen-Space Player Location Cursor in Highest Planet Overview View!
class OverviewPlayerMarker extends Control:
	var marker_pos: Vector2 = Vector2.ZERO
	var is_behind: bool = false
	var edge_angle: float = 0.0

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func _process(_delta: float) -> void:
		if visible:
			queue_redraw()

	func _draw() -> void:
		var t := Time.get_ticks_msec() * 0.001
		var pulse := 0.5 + 0.5 * sin(t * 5.2)
		var p := marker_pos
		var font := ThemeDB.fallback_font

		if is_behind:
			# Player is on the far side of the head planet -> crisp glowing edge arrow pointing toward them!
			var dir := Vector2(cos(edge_angle), sin(edge_angle))
			var perp := Vector2(-dir.y, dir.x)
			var tip := p + dir * 16.0
			var tri := PackedVector2Array([tip, p - dir * 6.0 + perp * 10.0, p - dir * 6.0 - perp * 10.0])
			draw_colored_polygon(tri, Color(1.0, 0.78, 0.14, 0.96))
			draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color.WHITE, 2.2, true)
			var btxt := "你在星球背面"
			var bsz := font.get_string_size(btxt, HORIZONTAL_ALIGNMENT_CENTER, -1, 13)
			var tx := clampf(p.x - bsz.x * 0.5, 16.0, size.x - bsz.x - 16.0)
			var ty := clampf(p.y + 26.0, 28.0, size.y - 16.0)
			draw_string_outline(font, Vector2(tx, ty), btxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(1.0, 1.0, 1.0, 0.95))
			draw_string(font, Vector2(tx, ty), btxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.86, 0.52, 0.04))
			return

		# Visible hemisphere -> pulsing sky-blue/gold target ring + bouncing pointer arrow + crisp label!
		var outer_r := 18.0 + pulse * 8.0
		draw_arc(p, outer_r, 0.0, TAU, 32, Color(0.16, 0.66, 1.0, 0.55 * (1.0 - pulse * 0.55)), 2.8, true)
		draw_arc(p, 11.0, 0.0, TAU, 28, Color.WHITE, 4.2, true)
		draw_arc(p, 11.0, 0.0, TAU, 28, Color(0.14, 0.60, 0.98, 0.98), 2.4, true)
		draw_circle(p, 4.2, Color(1.0, 0.80, 0.16, 0.98))

		var bob := sin(t * 5.8) * 5.0
		var ay := p.y - 20.0 - bob
		var arrow := PackedVector2Array([
			Vector2(p.x, ay + 9.0),
			Vector2(p.x - 8.5, ay - 5.0),
			Vector2(p.x + 8.5, ay - 5.0)
		])
		draw_colored_polygon(arrow, Color(1.0, 0.80, 0.16, 0.98))
		draw_polyline(PackedVector2Array([arrow[0], arrow[1], arrow[2], arrow[0]]), Color.WHITE, 2.0, true)

		var txt := "你在这里"
		var tsz := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 13)
		var lpos := Vector2(p.x - tsz.x * 0.5, ay - 11.0)
		draw_string_outline(font, lpos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 5, Color(1.0, 1.0, 1.0, 0.96))
		draw_string(font, lpos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.08, 0.16, 0.28))

var is_shop_open: bool = false
var is_hex_open: bool = false
var is_victory_open: bool = false
var is_dev_open: bool = false

var _root: Control
var _hair_count_lbl: Label
var _hair_bar: ProgressBar
var _coin_lbl: Label
var _rate_lbl: Label
var _shine_lbl: Label
var _display_coins: float = 0.0
var _target_coins: int = 0

var _quest_title: Label
var _quest_desc: Label
var _quest_bar: ProgressBar
var _quest_tier_pill: Label

var _top_bar: HBoxContainer
var _bottom_bar_row: HBoxContainer
var _bag_container: HBoxContainer
var _bag_sack: BagSackGraphic
var _bag_count_lbl: Label
var _bag_sub_lbl: Label
var _bag_hint_lbl: Label

var _view_btn: Button
var _home_btn: Button
var _mute_btn: Button
var _tool_badge_lbl: Label
var _helper_badge_lbl: Label
var _capture_banner: PanelContainer
var _base_prompt: PanelContainer
var _recycle_prompt: PanelContainer
var _recycle_prompt_lbl: Label
var _pickup_prompt: PanelContainer
var _pickup_prompt_lbl: Label
var _chest_prompt: PanelContainer
var _chest_prompt_lbl: Label
var _overview_banner: PanelContainer
var _last_upgrade_ready: bool = false

var _crosshair: Control
var _crosshair_arc: CrosshairArc
var _pull_hud: VBoxContainer
var _pull_lbl: Label
var _pull_bar: ProgressBar
var _pull_bar_fill: StyleBoxFlat
var _pull_hint_lbl: Label
var _overview_pin: OverviewPlayerMarker
var _jetpack_hud: VBoxContainer
var _jetpack_lbl: Label
var _jetpack_bar: ProgressBar
var _bottom_hint_lbl: Label

var _toast_lbl: Label
var _toast_timer: float = 0.0

var _shop_overlay: ColorRect
var _shop_coins_lbl: Label
var _shop_tab_idx: int = 0
var _shop_tab_btns: Array[Button] = []
var _shop_pages: Array[Control] = []
var _tool_rows: Array[Dictionary] = [] # Persistent rows: NEVER destroyed on refresh!
var _power_val_lbl: Label
var _power_buy_btn: Button
var _bag_val_lbl: Label
var _bag_buy_btn: Button
var _pickup_val_lbl: Label
var _pickup_buy_btn: Button
var _speed_val_lbl: Label
var _speed_buy_btn: Button
var _jetpack_val_lbl: Label
var _jetpack_buy_btn: Button
var _flea_info_lbl: Label
var _flea_detail_lbl: Label
var _flea_buy_btn: Button
var _flea_pow_btn: Button
var _drone_info_lbl: Label
var _drone_detail_lbl: Label
var _drone_buy_btn: Button
var _drone_pow_btn: Button
var _augs_grid: GridContainer
var _last_aug_count: int = -1

var _hex_overlay: ColorRect
var _hex_vbox: VBoxContainer
var _hex_header_lbl: Label
var _hex_cards_row: HBoxContainer
var _strat_slots: Array[Dictionary] = []

var _victory_overlay: ColorRect
var _victory_stats_lbl: Label

var _dev_overlay: ColorRect
var _dev_syncing: bool = false
var _dev_power_spin: SpinBox
var _dev_speed_spin: SpinBox
var _dev_atk_spin: SpinBox
var _dev_nodrag_chk: CheckButton
var _dev_flea_spin: SpinBox
var _dev_drone_spin: SpinBox
var _dev_status_lbl: Label

var _float_layer: Control
var _float_items: Array[Dictionary] = []

func _ready() -> void:
	layer = 10
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_float_layer = Control.new()
	_float_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_float_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_float_layer)

	_overview_pin = OverviewPlayerMarker.new()
	_root.add_child(_overview_pin)

	_build_crosshair()
	_build_top_bar_layout()
	_build_bottom_bar()
	_build_toast()
	_build_shop_modal()
	_build_hex_modal()
	_build_dev_modal()
	_build_victory_modal()

func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_lbl.get_parent().visible = false

	# Silky rolling coin display for satisfying incremental-game feel
	if absf(_display_coins - float(_target_coins)) > 0.4:
		_display_coins = lerpf(_display_coins, float(_target_coins), clampf(delta * 14.0, 0.0, 1.0))
		if absf(_display_coins - float(_target_coins)) < 0.8:
			_display_coins = float(_target_coins)
		if _coin_lbl:
			_coin_lbl.text = "毛囊币 %s" % GameData.format_compact(int(round(_display_coins)))

	var i := _float_items.size() - 1
	while i >= 0:
		var it: Dictionary = _float_items[i]
		it["age"] = float(it["age"]) + delta
		var t: float = float(it["age"]) / float(it["life"])
		var lbl: Label = it["lbl"]
		if t >= 1.0:
			lbl.queue_free()
			_float_items.remove_at(i)
		else:
			var vel: Vector2 = it["vel"]
			lbl.position += vel * delta
			vel.y *= 0.93
			it["vel"] = vel
			# Tactile elastic pop-in scale on spawn
			var pop_s := 1.0 + sin(minf(t * 5.0, 1.0) * PI) * 0.14 if t < 0.22 else 1.0
			lbl.scale = Vector2(pop_s, pop_s)
			lbl.modulate.a = 1.0 - smoothstep(0.45, 1.0, t)
		i -= 1

# -------------------------------------------------------------------------
# Light-Mode Pure-White Card Style Helpers
# -------------------------------------------------------------------------
func _card_style(radius: int = 18, bg: Color = Color(1.0, 1.0, 1.0, 0.96), border: Color = C_BORDER, border_w: int = 1, shadow_sz: int = 14) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.shadow_color = Color(0.07, 0.13, 0.24, 0.11)
	sb.shadow_size = shadow_sz
	sb.shadow_offset = Vector2(0, 4)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb

func _btn_style(bg: Color, radius: int = 11, border: Color = Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	if border.a > 0.01:
		sb.border_color = border
		sb.set_border_width_all(1)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	return sb

func _style_button(btn: Button, bg: Color, text_col: Color, radius: int = 11, border: Color = Color(0, 0, 0, 0)) -> void:
	btn.add_theme_stylebox_override("normal", _btn_style(bg, radius, border))
	btn.add_theme_stylebox_override("hover", _btn_style(bg.lightened(0.06), radius, border))
	btn.add_theme_stylebox_override("pressed", _btn_style(bg.darkened(0.06), radius, border))
	btn.add_theme_stylebox_override("disabled", _btn_style(Color(0.93, 0.95, 0.97), radius, C_BORDER))
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.add_theme_color_override("font_disabled_color", Color(0.58, 0.63, 0.70))
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.focus_mode = Control.FOCUS_NONE

func _label(text: String, size: int = 15, col: Color = C_TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l

# Frameless crisp HUD label with clean white halo outline (zero clunky white boxes!)
func _hud_label(text: String, size: int = 14, col: Color = C_TEXT, outline_px: int = 4) -> Label:
	var l := _label(text, size, col)
	l.add_theme_color_override("font_outline_color", Color(1.0, 1.0, 1.0, 0.92))
	l.add_theme_constant_override("outline_size", outline_px)
	l.add_theme_color_override("font_shadow_color", Color(0.08, 0.14, 0.24, 0.18))
	l.add_theme_constant_override("shadow_offset_x", 0)
	l.add_theme_constant_override("shadow_offset_y", 1)
	return l

func _frost_pill_style(bg: Color = Color(1.0, 1.0, 1.0, 0.72), radius: int = 14) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0.08, 0.14, 0.24, 0.08)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 2)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb

func _style_compact_hud_btn(btn: Button, bg: Color, text_col: Color, radius: int = 10) -> void:
	var make_sb := func(c: Color) -> StyleBoxFlat:
		var s := StyleBoxFlat.new()
		s.bg_color = c
		s.set_corner_radius_all(radius)
		s.content_margin_left = 9
		s.content_margin_right = 9
		s.content_margin_top = 5
		s.content_margin_bottom = 5
		return s
	btn.add_theme_stylebox_override("normal", make_sb.call(bg))
	btn.add_theme_stylebox_override("hover", make_sb.call(bg.lightened(0.07)))
	btn.add_theme_stylebox_override("pressed", make_sb.call(bg.darkened(0.06)))
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", text_col)
	btn.add_theme_color_override("font_pressed_color", text_col)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.focus_mode = Control.FOCUS_NONE

func _make_progress_bar(fill_col: Color, height: int = 10) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, height)
	var bg := StyleBoxFlat.new()
	bg.bg_color = C_TRACK
	bg.set_corner_radius_all(height / 2)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill_col
	fg.set_corner_radius_all(height / 2)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	return bar

# -------------------------------------------------------------------------
# Crosshair + Hair Multi-Tug Progress Pill
# -------------------------------------------------------------------------
func _build_crosshair() -> void:
	_crosshair = Control.new()
	_crosshair.set_anchors_preset(Control.PRESET_CENTER)
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_crosshair)

	_crosshair_arc = CrosshairArc.new()
	_crosshair.add_child(_crosshair_arc)

	# Borderless floating Hair Tug HP bar directly below crosshair (zero white box!)
	_pull_hud = VBoxContainer.new()
	_pull_hud.position = Vector2(-112, 24)
	_pull_hud.custom_minimum_size = Vector2(224, 0)
	_pull_hud.add_theme_constant_override("separation", 3)
	_pull_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pull_hud.visible = false
	_crosshair.add_child(_pull_hud)

	_pull_lbl = _hud_label("浅层绒发区 · 韧性 10 / 10", 12, C_TEXT, 4)
	_pull_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pull_hud.add_child(_pull_lbl)

	_pull_bar = _make_progress_bar(C_MINT, 6)
	_pull_bar_fill = _pull_bar.get_theme_stylebox("fill") as StyleBoxFlat
	_pull_hud.add_child(_pull_bar)

	_pull_hint_lbl = _hud_label("", 11, C_MINT, 4)
	_pull_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pull_hint_lbl.visible = false
	_pull_hud.add_child(_pull_hint_lbl)

func pulse_crosshair(strong: bool = false) -> void:
	if _crosshair_arc:
		_crosshair_arc.pulse_scale = 1.34 if strong else 1.18
		_crosshair_arc.queue_redraw()

func _build_top_bar_layout() -> void:
	# Frameless responsive full-width top bar (zero ugly white boxes & mathematically zero overlap!)
	_top_bar = HBoxContainer.new()
	_top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_bar.offset_left = 18
	_top_bar.offset_right = -18
	_top_bar.offset_top = 12
	_top_bar.offset_bottom = 96
	_top_bar.add_theme_constant_override("separation", 18)
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_top_bar)

	_build_quest_card(_top_bar)
	_build_top_hud(_top_bar)
	_build_top_right_controls(_top_bar)

func _build_top_hud(parent: Control) -> void:
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	vb.custom_minimum_size = Vector2(280, 0)
	vb.add_theme_constant_override("separation", 4)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(vb)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 10)
	vb.add_child(row1)

	_hair_count_lbl = _hud_label("已拔 0 / 100,000 根 (0.00%)", 15, C_TEXT, 5)
	_hair_count_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row1.add_child(_hair_count_lbl)

	_coin_lbl = _hud_label("毛囊币 0", 15, C_GOLD, 5)
	row1.add_child(_coin_lbl)

	_hair_bar = _make_progress_bar(C_BLUE, 8)
	_hair_bar.max_value = GameData.TOTAL_HAIRS
	vb.add_child(_hair_bar)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 10)
	vb.add_child(row2)

	_rate_lbl = _hud_label("速率：0 根/秒", 12, C_TEXT, 4)
	_rate_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(_rate_lbl)

	_shine_lbl = _hud_label("单次拔力：1", 12, C_GOLD, 4)
	row2.add_child(_shine_lbl)

func _build_quest_card(parent: Control) -> void:
	var vb := VBoxContainer.new()
	vb.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	vb.custom_minimum_size = Vector2(215, 0)
	vb.add_theme_constant_override("separation", 3)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(vb)

	var hdr := HBoxContainer.new()
	vb.add_child(hdr)
	var tag := _hud_label("阶段任务", 12, C_SUB, 4)
	tag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(tag)
	_quest_tier_pill = _hud_label("白银强化", 12, Color(0.24, 0.36, 0.54), 4)
	hdr.add_child(_quest_tier_pill)

	_quest_title = _hud_label("破冰起步 0.05%", 14, C_TEXT, 5)
	vb.add_child(_quest_title)

	_quest_desc = _hud_label("累计拔掉 50 根头发 (0 / 50)", 11, C_TEXT, 4)
	vb.add_child(_quest_desc)

	_quest_bar = _make_progress_bar(C_MINT, 6)
	vb.add_child(_quest_bar)

func pulse_bag_sack() -> void:
	if _bag_sack:
		_bag_sack.trigger_bounce()

func _build_bag_card(parent: Control) -> void:
	# Bottom-Left Stylized Cloth Sack + clean frameless outlined text (no ugly white box!)
	_bag_container = HBoxContainer.new()
	_bag_container.size_flags_vertical = Control.SIZE_SHRINK_END
	_bag_container.alignment = BoxContainer.ALIGNMENT_BEGIN
	_bag_container.add_theme_constant_override("separation", 8)
	_bag_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(_bag_container)

	_bag_sack = BagSackGraphic.new()
	_bag_container.add_child(_bag_sack)

	var tag_wrap := CenterContainer.new()
	tag_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bag_container.add_child(tag_wrap)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag_wrap.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	vb.add_child(hdr)
	hdr.add_child(_hud_label("毛发袋", 13, Color(0.42, 0.26, 0.12), 4))
	_bag_count_lbl = _hud_label("0 / 10 根", 14, C_MINT, 5)
	hdr.add_child(_bag_count_lbl)

	_bag_sub_lbl = _hud_label("估值 0 币 · 地上 0 根", 12, C_TEXT, 4)
	vb.add_child(_bag_sub_lbl)

	_bag_hint_lbl = _hud_label("按 [F] 捡起 · 回收站按 [F] 交货", 11, C_BLUE, 4)
	vb.add_child(_bag_hint_lbl)

func _build_top_right_controls(parent: Control) -> void:
	# Frameless row of sleek compact translucent pill buttons (zero bulky white outer box!)
	var hb := HBoxContainer.new()
	hb.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	hb.add_theme_constant_override("separation", 6)
	parent.add_child(hb)

	_view_btn = Button.new()
	_view_btn.text = "第一人称"
	_view_btn.add_theme_font_size_override("font_size", 12)
	_style_compact_hud_btn(_view_btn, Color(1.0, 1.0, 1.0, 0.74), C_BLUE, 10)
	_view_btn.pressed.connect(func(): view_cycle_requested.emit())
	hb.add_child(_view_btn)

	_home_btn = Button.new()
	_home_btn.text = "回基地 [H]"
	_home_btn.add_theme_font_size_override("font_size", 12)
	_style_compact_hud_btn(_home_btn, Color(0.18, 0.54, 0.95, 0.90), Color.WHITE, 10)
	_home_btn.pressed.connect(func(): return_base_requested.emit())
	hb.add_child(_home_btn)

	_mute_btn = Button.new()
	_mute_btn.text = "音效开"
	_mute_btn.add_theme_font_size_override("font_size", 12)
	_style_compact_hud_btn(_mute_btn, Color(1.0, 1.0, 1.0, 0.74), C_TEXT, 10)
	_mute_btn.pressed.connect(func(): mute_toggled.emit())
	hb.add_child(_mute_btn)

	var dev_btn := Button.new()
	dev_btn.text = "开发 [F1]"
	dev_btn.add_theme_font_size_override("font_size", 12)
	_style_compact_hud_btn(dev_btn, Color(0.95, 0.92, 1.0, 0.80), C_VIOLET, 10)
	dev_btn.pressed.connect(func(): set_dev_open(not is_dev_open))
	hb.add_child(dev_btn)

func _build_bottom_bar() -> void:
	# Sleek minimal borderless frosted prompts (zero chunky white boxes!)
	_base_prompt = PanelContainer.new()
	_base_prompt.add_theme_stylebox_override("panel", _frost_pill_style(Color(0.94, 0.98, 1.0, 0.78), 16))
	_base_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_base_prompt.offset_left = -165
	_base_prompt.offset_right = 165
	_base_prompt.offset_top = -148
	_base_prompt.offset_bottom = -112
	_base_prompt.visible = false
	_base_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_base_prompt)

	var bp_lbl := _label("到达基地补给商店 · 按 [E] 打开购买", 14, C_BLUE)
	bp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_base_prompt.add_child(bp_lbl)

	_recycle_prompt = PanelContainer.new()
	_recycle_prompt.add_theme_stylebox_override("panel", _frost_pill_style(Color(0.92, 0.99, 0.96, 0.82), 16))
	_recycle_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_recycle_prompt.offset_left = -210
	_recycle_prompt.offset_right = 210
	_recycle_prompt.offset_top = -148
	_recycle_prompt.offset_bottom = -112
	_recycle_prompt.visible = false
	_recycle_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_recycle_prompt)

	_recycle_prompt_lbl = _label("到达毛发回收站 · 按 [F] 交付毛发换钱", 14, C_MINT)
	_recycle_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_recycle_prompt.add_child(_recycle_prompt_lbl)

	_pickup_prompt = PanelContainer.new()
	_pickup_prompt.add_theme_stylebox_override("panel", _frost_pill_style(Color(1.0, 0.98, 0.92, 0.78), 16))
	_pickup_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_pickup_prompt.offset_left = -195
	_pickup_prompt.offset_right = 195
	_pickup_prompt.offset_top = -148
	_pickup_prompt.offset_bottom = -112
	_pickup_prompt.visible = false
	_pickup_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_pickup_prompt)

	_pickup_prompt_lbl = _label("地上有掉落毛发 · 按 [F] 捡入毛发袋", 14, C_GOLD)
	_pickup_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pickup_prompt.add_child(_pickup_prompt_lbl)

	_chest_prompt = PanelContainer.new()
	_chest_prompt.add_theme_stylebox_override("panel", _frost_pill_style(Color(1.0, 0.98, 0.92, 0.82), 16))
	_chest_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_chest_prompt.offset_left = -220
	_chest_prompt.offset_right = 220
	_chest_prompt.offset_top = -148
	_chest_prompt.offset_bottom = -112
	_chest_prompt.visible = false
	_chest_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_chest_prompt)

	_chest_prompt_lbl = _label("发现发林宝箱 · 按 [E] 开启抽取强化！", 14, C_GOLD)
	_chest_prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chest_prompt.add_child(_chest_prompt_lbl)

	_overview_banner = PanelContainer.new()
	_overview_banner.add_theme_stylebox_override("panel", _frost_pill_style(Color(1.0, 0.99, 0.94, 0.78), 16))
	_overview_banner.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_overview_banner.offset_left = -245
	_overview_banner.offset_right = 245
	_overview_banner.offset_top = -148
	_overview_banner.offset_bottom = -112
	_overview_banner.visible = false
	_overview_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_overview_banner)

	var ov_lbl := _label("星球全景观察中（禁用道具）· 金蓝光标即你位置 · 按 [V] 返回", 13, C_GOLD)
	ov_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overview_banner.add_child(ov_lbl)

	_capture_banner = PanelContainer.new()
	_capture_banner.add_theme_stylebox_override("panel", _frost_pill_style(Color(0.18, 0.52, 0.94, 0.0), 16))
	_capture_banner.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_capture_banner.offset_left = -220
	_capture_banner.offset_right = 220
	_capture_banner.offset_top = -156
	_capture_banner.offset_bottom = -110
	_root.add_child(_capture_banner)

	var play_btn := Button.new()
	play_btn.text = "点击进入第一人称拔发  (F 捡毛/交货 · E 商店/宝箱)"
	play_btn.add_theme_font_size_override("font_size", 14)
	_style_button(play_btn, C_BLUE, Color.WHITE, 14)
	play_btn.pressed.connect(func(): resume_requested.emit())
	_capture_banner.add_child(play_btn)

	# Sleek frameless Jetpack fuel indicator right above bottom center when flying/recharging!
	_jetpack_hud = VBoxContainer.new()
	_jetpack_hud.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_jetpack_hud.offset_left = -105
	_jetpack_hud.offset_right = 105
	_jetpack_hud.offset_top = -98
	_jetpack_hud.offset_bottom = -64
	_jetpack_hud.add_theme_constant_override("separation", 3)
	_jetpack_hud.visible = false
	_jetpack_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_jetpack_hud)

	_jetpack_lbl = _hud_label("飞行背包燃料 100%", 12, C_BLUE, 4)
	_jetpack_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_jetpack_hud.add_child(_jetpack_lbl)

	_jetpack_bar = _make_progress_bar(C_BLUE, 7)
	_jetpack_bar.max_value = 100.0
	_jetpack_hud.add_child(_jetpack_bar)

	# Frameless Bottom HUD Row: Bottom-Left Cloth Sack + Bottom-Right Clean Outlined Text (ZERO white box!)
	_bottom_bar_row = HBoxContainer.new()
	_bottom_bar_row.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bottom_bar_row.offset_left = 18
	_bottom_bar_row.offset_right = -18
	_bottom_bar_row.offset_top = -120
	_bottom_bar_row.offset_bottom = -12
	_bottom_bar_row.add_theme_constant_override("separation", 16)
	_bottom_bar_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_bottom_bar_row)

	_build_bag_card(_bottom_bar_row)

	var right_vb := VBoxContainer.new()
	right_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_vb.size_flags_vertical = Control.SIZE_SHRINK_END
	right_vb.add_theme_constant_override("separation", 3)
	right_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bottom_bar_row.add_child(right_vb)

	var stat_row := HBoxContainer.new()
	stat_row.alignment = BoxContainer.ALIGNMENT_END
	stat_row.add_theme_constant_override("separation", 14)
	right_vb.add_child(stat_row)

	_tool_badge_lbl = _hud_label("工具：眉镊", 14, C_BLUE, 5)
	stat_row.add_child(_tool_badge_lbl)

	_helper_badge_lbl = _hud_label("小跳蚤 0 · 无人机 0", 14, C_MINT, 5)
	stat_row.add_child(_helper_badge_lbl)

	_bottom_hint_lbl = _hud_label("WASD 跑 · Space 跳 · F 停拔捡毛/交货 · E 商店/宝箱 · H 回基地", 12, C_TEXT, 4)
	_bottom_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right_vb.add_child(_bottom_hint_lbl)

func _build_toast() -> void:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", _frost_pill_style(Color(1.0, 0.99, 0.95, 0.84), 14))
	box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	box.offset_left = -225
	box.offset_right = 225
	box.offset_top = 86
	box.offset_bottom = 122
	box.visible = false
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(box)

	_toast_lbl = _label("", 13, C_TEXT)
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_toast_lbl)

# -------------------------------------------------------------------------
# Pure-White Spacious 4-Tab Base Shop Modal (Persistent Buttons -> Zero Click-Drop!)
# -------------------------------------------------------------------------
func _make_skill_card(title_txt: String, badge_txt: String, desc_txt: String, accent: Color, btn_cb: Callable) -> Dictionary:
	var card := PanelContainer.new()
	var sb := _card_style(16, Color.WHITE, C_BORDER, 1, 8)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	card.add_theme_stylebox_override("panel", sb)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	var hdr := HBoxContainer.new()
	vb.add_child(hdr)
	var ttl := _label(title_txt, 17, C_TEXT)
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(ttl)
	var pill := PanelContainer.new()
	pill.add_theme_stylebox_override("panel", _btn_style(Color(accent.r, accent.g, accent.b, 0.12), 8))
	pill.add_child(_label(badge_txt, 12, accent))
	hdr.add_child(pill)

	var desc := _label(desc_txt, 13, C_SUB)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(desc)

	var val_lbl := _label("", 14, accent)
	val_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(val_lbl)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(0, 42)
	btn.add_theme_font_size_override("font_size", 14)
	_style_button(btn, accent, Color.WHITE, 11)
	btn.pressed.connect(btn_cb)
	vb.add_child(btn)

	return {"card": card, "val": val_lbl, "btn": btn}

func select_shop_tab(idx: int) -> void:
	_shop_tab_idx = clampi(idx, 0, maxi(0, _shop_pages.size() - 1))
	for i in _shop_pages.size():
		_shop_pages[i].visible = (i == _shop_tab_idx)
	for i in _shop_tab_btns.size():
		var active := (i == _shop_tab_idx)
		if active:
			_style_button(_shop_tab_btns[i], C_BLUE, Color.WHITE, 12)
		else:
			_style_button(_shop_tab_btns[i], Color(0.95, 0.97, 1.0), C_TEXT, 12, C_BORDER)

func _build_shop_modal() -> void:
	_shop_overlay = ColorRect.new()
	_shop_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shop_overlay.color = Color(0.88, 0.94, 0.99, 0.48)
	_shop_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_shop_overlay.visible = false
	_root.add_child(_shop_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shop_overlay.add_child(center)

	var panel := PanelContainer.new()
	var panel_sb := _card_style(24, Color(1.0, 1.0, 1.0, 0.99), C_BORDER, 1, 26)
	panel_sb.content_margin_left = 22
	panel_sb.content_margin_right = 22
	panel_sb.content_margin_top = 18
	panel_sb.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", panel_sb)
	panel.custom_minimum_size = Vector2(960, 610)
	center.add_child(panel)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 14)
	panel.add_child(root_vb)

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 14)
	root_vb.add_child(hdr)
	var title := _label("头顶基地补给商店", 22, C_TEXT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)

	_shop_coins_lbl = _label("当前毛囊币：0", 18, C_GOLD)
	hdr.add_child(_shop_coins_lbl)

	var close_btn := Button.new()
	close_btn.text = "离开商店 [E]"
	close_btn.add_theme_font_size_override("font_size", 14)
	_style_button(close_btn, Color(0.94, 0.96, 0.99), C_TEXT, 10, C_BORDER)
	close_btn.pressed.connect(func(): set_shop_open(false))
	hdr.add_child(close_btn)

	# Spacious Pill Tab Bar (4 clean tabs — zero crowding!)
	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 10)
	root_vb.add_child(tab_row)
	var tab_titles := ["1. 拔发工具", "2. 背包与技能", "3. 搬运小队", "4. 已激活强化"]
	_shop_tab_btns.clear()
	for ti in tab_titles.size():
		var tb := Button.new()
		tb.text = tab_titles[ti]
		tb.custom_minimum_size = Vector2(152, 40)
		tb.add_theme_font_size_override("font_size", 14)
		var captured_ti := ti
		tb.pressed.connect(func(): select_shop_tab(captured_ti))
		tab_row.add_child(tb)
		_shop_tab_btns.append(tb)

	# Page container
	var page_bg := PanelContainer.new()
	var pbg_sb := _card_style(18, Color(0.975, 0.985, 1.0), C_BORDER, 1, 0)
	pbg_sb.content_margin_left = 18
	pbg_sb.content_margin_right = 18
	pbg_sb.content_margin_top = 16
	pbg_sb.content_margin_bottom = 16
	page_bg.add_theme_stylebox_override("panel", pbg_sb)
	page_bg.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vb.add_child(page_bg)

	var page_host := Control.new()
	page_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page_bg.add_child(page_host)
	_shop_pages.clear()

	# --- TAB 0: 拔发工具 (Spacious 2-Column Grid of 6 Tools) ---
	var p_tools := VBoxContainer.new()
	p_tools.set_anchors_preset(Control.PRESET_FULL_RECT)
	p_tools.add_theme_constant_override("separation", 12)
	page_host.add_child(p_tools)
	p_tools.add_child(_label("升级手持工具以突破更深层发林（已解锁工具按 1~6 随时秒切）", 13, C_SUB))

	var tool_grid := GridContainer.new()
	tool_grid.columns = 2
	tool_grid.add_theme_constant_override("h_separation", 14)
	tool_grid.add_theme_constant_override("v_separation", 12)
	tool_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p_tools.add_child(tool_grid)

	for t in GameData.TOOLS:
		var tid: int = t["id"]
		var row_card := PanelContainer.new()
		var rsb := _card_style(14, Color.WHITE, C_BORDER, 1, 6)
		rsb.content_margin_left = 16
		rsb.content_margin_right = 16
		rsb.content_margin_top = 12
		rsb.content_margin_bottom = 12
		row_card.add_theme_stylebox_override("panel", rsb)
		row_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tool_grid.add_child(row_card)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 8)
		row_card.add_child(vb)

		var top_r := HBoxContainer.new()
		top_r.add_theme_constant_override("separation", 8)
		vb.add_child(top_r)
		var name_l := _label("%d. %s · %s" % [tid + 1, t["name"], t["subtitle"]], 16, C_TEXT)
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_r.add_child(name_l)

		var btn := Button.new()
		btn.custom_minimum_size = Vector2(128, 36)
		btn.add_theme_font_size_override("font_size", 13)
		_style_button(btn, C_BLUE, Color.WHITE, 10)
		btn.pressed.connect(func(): tool_buy_or_equip.emit(tid))
		top_r.add_child(btn)

		var desc_l := _label(t["desc"], 13, C_SUB)
		desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(desc_l)

		_tool_rows.append({
			"id": tid,
			"card": row_card,
			"title": name_l,
			"btn": btn,
			"accent": t["accent"]
		})
	_shop_pages.append(p_tools)

	# --- TAB 1: 背包与技能 (Spacious 2x2 Grid: Power, Backpack, Auto-Pickup Magnet, Speed) ---
	var p_skills := VBoxContainer.new()
	p_skills.set_anchors_preset(Control.PRESET_FULL_RECT)
	p_skills.add_theme_constant_override("separation", 12)
	page_host.add_child(p_skills)
	p_skills.add_child(_label("强化个人手劲、扩容毛发背包、解锁磁力自动拾取与头皮移速", 13, C_SUB))

	var skill_grid := GridContainer.new()
	skill_grid.columns = 2
	skill_grid.add_theme_constant_override("h_separation", 16)
	skill_grid.add_theme_constant_override("v_separation", 16)
	skill_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p_skills.add_child(skill_grid)

	var c_pow := _make_skill_card("手劲强化", "核心拔力", "指数提升每次挥动工具的拔毛力道，更轻松扯断深区硬发。", C_BLUE, func(): buy_power_requested.emit())
	_power_val_lbl = c_pow["val"]
	_power_buy_btn = c_pow["btn"]
	skill_grid.add_child(c_pow["card"])

	var c_bag := _make_skill_card("毛发袋扩容", "十倍阶梯", "按 10 → 100 → 1,000 → 10,000 → 100,000 十倍阶梯扩容毛发袋！", C_MINT, func(): buy_bag_requested.emit())
	_bag_val_lbl = c_bag["val"]
	_bag_buy_btn = c_bag["btn"]
	skill_grid.add_child(c_bag["card"])

	var c_pick := _make_skill_card("磁力自动拾取", "中期技能", "中期核心技能！解锁后自动磁吸周围落地头发，划弧飞入毛发袋。", C_GOLD, func(): buy_pickup_requested.emit())
	_pickup_val_lbl = c_pick["val"]
	_pickup_buy_btn = c_pick["btn"]
	skill_grid.add_child(c_pick["card"])

	var c_spd := _make_skill_card("头皮跑鞋", "机动移速", "提升在头皮星球表面奔跑、冲刺与来回送货的移动速度。", C_VIOLET, func(): buy_speed_requested.emit())
	_speed_val_lbl = c_spd["val"]
	_speed_buy_btn = c_spd["btn"]
	skill_grid.add_child(c_spd["card"])

	# Late-game prestige gear: Featured full-width Jetpack strip below the 2x2 skill grid!
	var jet_card := PanelContainer.new()
	var jsb := _card_style(16, Color(0.96, 0.99, 1.0), C_BLUE, 2, 8)
	jsb.content_margin_left = 18
	jsb.content_margin_right = 18
	jsb.content_margin_top = 12
	jsb.content_margin_bottom = 12
	jet_card.add_theme_stylebox_override("panel", jsb)
	p_skills.add_child(jet_card)

	var jhb := HBoxContainer.new()
	jhb.add_theme_constant_override("separation", 16)
	jet_card.add_child(jhb)

	var jvb := VBoxContainer.new()
	jvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jvb.add_theme_constant_override("separation", 4)
	jhb.add_child(jvb)

	var jhdr := HBoxContainer.new()
	jhdr.add_theme_constant_override("separation", 8)
	jvb.add_child(jhdr)
	jhdr.add_child(_label("星顶飞行背包", 17, C_TEXT))
	var jpill := PanelContainer.new()
	jpill.add_theme_stylebox_override("panel", _btn_style(Color(0.18, 0.52, 0.94, 0.14), 8))
	jpill.add_child(_label("后期高阶装备 · 无视发林阻力", 12, C_BLUE))
	jhdr.add_child(jpill)

	_jetpack_val_lbl = _label("跳起后长按 [Space] 喷射起飞，无视茂密发林阻力高速巡航全星球！", 13, C_SUB)
	jvb.add_child(_jetpack_val_lbl)

	_jetpack_buy_btn = Button.new()
	_jetpack_buy_btn.custom_minimum_size = Vector2(220, 44)
	_jetpack_buy_btn.add_theme_font_size_override("font_size", 14)
	_style_button(_jetpack_buy_btn, C_BLUE, Color.WHITE, 11)
	_jetpack_buy_btn.pressed.connect(func(): buy_jetpack_requested.emit())
	jhb.add_child(_jetpack_buy_btn)
	_shop_pages.append(p_skills)

	# --- TAB 2: 搬运与自动小队 (Spacious Coop Showcase + 2 Large Cards) ---
	var p_helpers := VBoxContainer.new()
	p_helpers.set_anchors_preset(Control.PRESET_FULL_RECT)
	p_helpers.add_theme_constant_override("separation", 14)
	page_host.add_child(p_helpers)

	var coop_banner := PanelContainer.new()
	coop_banner.add_theme_stylebox_override("panel", _card_style(12, Color(0.92, 0.98, 0.95), Color(0.70, 0.90, 0.80), 1, 0))
	coop_banner.add_child(_label("人机协同工作流：跳蚤与无人机会优先把你拔落的头发搬回【毛发回收站】换钱；场上没有掉落时，它们会自主去拔发并运回！", 13, C_MINT))
	p_helpers.add_child(coop_banner)

	var helper_cols := HBoxContainer.new()
	helper_cols.add_theme_constant_override("separation", 18)
	helper_cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p_helpers.add_child(helper_cols)

	# Flea Squad Card
	var flea_card := PanelContainer.new()
	var fsb := _card_style(16, Color.WHITE, C_BORDER, 1, 8)
	fsb.content_margin_left = 20
	fsb.content_margin_right = 20
	fsb.content_margin_top = 18
	fsb.content_margin_bottom = 18
	flea_card.add_theme_stylebox_override("panel", fsb)
	flea_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	helper_cols.add_child(flea_card)

	var fvb := VBoxContainer.new()
	fvb.add_theme_constant_override("separation", 12)
	flea_card.add_child(fvb)
	fvb.add_child(_label("迷你小跳蚤小队", 19, C_MINT))
	_flea_info_lbl = _label("Lv.1 · 已招募 0 只", 15, C_TEXT)
	fvb.add_child(_flea_info_lbl)
	_flea_detail_lbl = _label("", 13, C_SUB)
	_flea_detail_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_flea_detail_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fvb.add_child(_flea_detail_lbl)

	_flea_buy_btn = Button.new()
	_flea_buy_btn.custom_minimum_size = Vector2(0, 44)
	_flea_buy_btn.add_theme_font_size_override("font_size", 14)
	_style_button(_flea_buy_btn, C_MINT, Color.WHITE, 11)
	_flea_buy_btn.pressed.connect(func(): buy_flea_requested.emit())
	fvb.add_child(_flea_buy_btn)

	_flea_pow_btn = Button.new()
	_flea_pow_btn.custom_minimum_size = Vector2(0, 42)
	_flea_pow_btn.add_theme_font_size_override("font_size", 14)
	_style_button(_flea_pow_btn, Color(0.93, 0.98, 0.96), C_MINT, 11, Color(0.72, 0.90, 0.82))
	_flea_pow_btn.pressed.connect(func(): buy_flea_power_requested.emit())
	fvb.add_child(_flea_pow_btn)

	# Drone Squad Card
	var drone_card := PanelContainer.new()
	var dsb := _card_style(16, Color.WHITE, C_BORDER, 1, 8)
	dsb.content_margin_left = 20
	dsb.content_margin_right = 20
	dsb.content_margin_top = 18
	dsb.content_margin_bottom = 18
	drone_card.add_theme_stylebox_override("panel", dsb)
	drone_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	helper_cols.add_child(drone_card)

	var dvb := VBoxContainer.new()
	dvb.add_theme_constant_override("separation", 12)
	drone_card.add_child(dvb)
	dvb.add_child(_label("绕头搬运无人机", 19, C_VIOLET))
	_drone_info_lbl = _label("Lv.1 · 已部署 0 架", 15, C_TEXT)
	dvb.add_child(_drone_info_lbl)
	_drone_detail_lbl = _label("", 13, C_SUB)
	_drone_detail_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_drone_detail_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dvb.add_child(_drone_detail_lbl)

	_drone_buy_btn = Button.new()
	_drone_buy_btn.custom_minimum_size = Vector2(0, 44)
	_drone_buy_btn.add_theme_font_size_override("font_size", 14)
	_style_button(_drone_buy_btn, C_VIOLET, Color.WHITE, 11)
	_drone_buy_btn.pressed.connect(func(): buy_drone_requested.emit())
	dvb.add_child(_drone_buy_btn)

	_drone_pow_btn = Button.new()
	_drone_pow_btn.custom_minimum_size = Vector2(0, 42)
	_drone_pow_btn.add_theme_font_size_override("font_size", 14)
	_style_button(_drone_pow_btn, Color(0.95, 0.93, 1.0), C_VIOLET, 11, Color(0.83, 0.77, 0.97))
	_drone_pow_btn.pressed.connect(func(): buy_drone_power_requested.emit())
	dvb.add_child(_drone_pow_btn)
	_shop_pages.append(p_helpers)

	# --- TAB 3: 已激活强化 (Full Readable Cards in Scrollable 2-Column Grid) ---
	var p_augs := VBoxContainer.new()
	p_augs.set_anchors_preset(Control.PRESET_FULL_RECT)
	p_augs.add_theme_constant_override("separation", 10)
	page_host.add_child(p_augs)
	p_augs.add_child(_label("完成左上角阶段任务自动弹出【强化】三选一，可在此随时查阅已激活效果", 13, C_SUB))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p_augs.add_child(scroll)

	_augs_grid = GridContainer.new()
	_augs_grid.columns = 2
	_augs_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_augs_grid.add_theme_constant_override("h_separation", 12)
	_augs_grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(_augs_grid)
	_shop_pages.append(p_augs)

	select_shop_tab(0)

# -------------------------------------------------------------------------
# Instant Star-Crown Stratagem (星顶奇策) 3-Choice Modal (Per-Card 1x Reroll!)
# -------------------------------------------------------------------------
func _build_hex_modal() -> void:
	_hex_overlay = ColorRect.new()
	_hex_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hex_overlay.color = Color(0.88, 0.94, 0.99, 0.56)
	_hex_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_hex_overlay.visible = false
	_root.add_child(_hex_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hex_overlay.add_child(center)

	_hex_vbox = VBoxContainer.new()
	_hex_vbox.add_theme_constant_override("separation", 18)
	_hex_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(_hex_vbox)

	var hdr_card := PanelContainer.new()
	hdr_card.add_theme_stylebox_override("panel", _card_style(18))
	_hex_vbox.add_child(hdr_card)

	var hdr_vb := VBoxContainer.new()
	hdr_vb.add_theme_constant_override("separation", 3)
	hdr_card.add_child(hdr_vb)

	_hex_header_lbl = _label("阶段任务达成！请选择 1 项【强化】", 21, C_TEXT)
	_hex_header_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr_vb.add_child(_hex_header_lbl)

	var sub_tip := _label("每张强化牌均可单独刷新 1 次，保留其余两张灵活配装！", 12, C_SUB)
	sub_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hdr_vb.add_child(sub_tip)

	_hex_cards_row = HBoxContainer.new()
	_hex_cards_row.add_theme_constant_override("separation", 20)
	_hex_cards_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_hex_vbox.add_child(_hex_cards_row)

# -------------------------------------------------------------------------
# Light-Mode Developer Sandbox Mode Modal (F1 to toggle anytime!)
# -------------------------------------------------------------------------
func _make_dev_btn(txt: String, bg: Color, fg: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.add_theme_font_size_override("font_size", 12)
	_style_button(b, bg, fg, 9, C_BORDER if bg == Color.WHITE else Color(0, 0, 0, 0))
	b.pressed.connect(cb)
	return b

func _make_dev_spin_row(parent: VBoxContainer, title_txt: String, min_v: float, max_v: float, step_v: float, action_name: String) -> SpinBox:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var lbl := _label(title_txt, 13, C_TEXT)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)
	var sp := SpinBox.new()
	sp.min_value = min_v
	sp.max_value = max_v
	sp.step = step_v
	sp.custom_minimum_size = Vector2(124, 30)
	sp.value_changed.connect(func(v: float):
		if not _dev_syncing:
			dev_action.emit(action_name, v)
	)
	row.add_child(sp)
	return sp

func _build_dev_modal() -> void:
	_dev_overlay = ColorRect.new()
	_dev_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dev_overlay.color = Color(0.88, 0.94, 0.99, 0.45)
	_dev_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_dev_overlay.visible = false
	_root.add_child(_dev_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dev_overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _card_style(22, Color(1.0, 1.0, 1.0, 0.99), C_VIOLET, 2, 24))
	panel.custom_minimum_size = Vector2(880, 560)
	center.add_child(panel)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 12)
	panel.add_child(root_vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	root_vb.add_child(hdr)
	var ttl := _label("开发者模式 · 自由调数值 & 试玩工具箱 [F1]", 19, C_VIOLET)
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(ttl)
	_dev_status_lbl = _label("实时生效 · 自动存档已开启", 12, C_MINT)
	hdr.add_child(_dev_status_lbl)
	hdr.add_child(_make_dev_btn("关闭 [F1]", Color(0.94, 0.96, 0.99), C_TEXT, func(): set_dev_open(false)))

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vb.add_child(cols)

	# Left Column: Core Multipliers & Helper Tuning
	var left_card := PanelContainer.new()
	left_card.add_theme_stylebox_override("panel", _card_style(16, Color(0.98, 0.99, 1.0), C_BORDER, 1, 0))
	left_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(left_card)

	var lvb := VBoxContainer.new()
	lvb.add_theme_constant_override("separation", 9)
	left_card.add_child(lvb)
	lvb.add_child(_label("实时数值微调（立即生效）", 15, C_TEXT))

	_dev_power_spin = _make_dev_spin_row(lvb, "手动拔力倍率", 0.1, 100000.0, 0.5, "set_power_mult")
	_dev_atk_spin = _make_dev_spin_row(lvb, "手动攻速倍率", 0.2, 20.0, 0.2, "set_atk_mult")
	_dev_speed_spin = _make_dev_spin_row(lvb, "移动速度倍率", 0.2, 10.0, 0.2, "set_speed_mult")

	_dev_nodrag_chk = CheckButton.new()
	_dev_nodrag_chk.text = "无视浓密发林减速阻力"
	_dev_nodrag_chk.add_theme_font_size_override("font_size", 13)
	_dev_nodrag_chk.add_theme_color_override("font_color", C_TEXT)
	_dev_nodrag_chk.focus_mode = Control.FOCUS_NONE
	_dev_nodrag_chk.toggled.connect(func(v: bool):
		if not _dev_syncing:
			dev_action.emit("set_no_drag", v)
	)
	lvb.add_child(_dev_nodrag_chk)

	_dev_flea_spin = _make_dev_spin_row(lvb, "跳蚤单次拔力", 1.0, 100000.0, 2.0, "set_flea_dmg")
	_dev_drone_spin = _make_dev_spin_row(lvb, "无人机单次拔力", 1.0, 500000.0, 10.0, "set_drone_dmg")

	var h_row := HBoxContainer.new()
	h_row.add_theme_constant_override("separation", 6)
	lvb.add_child(h_row)
	h_row.add_child(_make_dev_btn("+1 跳蚤", C_MINT, Color.WHITE, func(): dev_action.emit("add_fleas", 1)))
	h_row.add_child(_make_dev_btn("+5 跳蚤", C_MINT, Color.WHITE, func(): dev_action.emit("add_fleas", 5)))
	h_row.add_child(_make_dev_btn("+1 无人机", C_VIOLET, Color.WHITE, func(): dev_action.emit("add_drones", 1)))
	h_row.add_child(_make_dev_btn("清空助手", Color(0.96, 0.93, 0.93), C_CORAL, func(): dev_action.emit("clear_helpers", null)))

	lvb.add_child(_make_dev_btn("恢复所有倍率为默认 1.0", Color.WHITE, C_SUB, func(): dev_action.emit("reset_tuning", null)))

	# Right Column: Resources, Tools, Augments, Progress & Save
	var right_card := PanelContainer.new()
	right_card.add_theme_stylebox_override("panel", _card_style(16, Color(0.98, 0.99, 1.0), C_BORDER, 1, 0))
	right_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right_card)

	var rvb := VBoxContainer.new()
	rvb.add_theme_constant_override("separation", 9)
	right_card.add_child(rvb)

	rvb.add_child(_label("毛囊币 & 全工具试玩", 15, C_TEXT))
	var coin_row := HBoxContainer.new()
	coin_row.add_theme_constant_override("separation", 6)
	rvb.add_child(coin_row)
	coin_row.add_child(_make_dev_btn("+500币", C_GOLD, Color.WHITE, func(): dev_action.emit("add_coins", 500)))
	coin_row.add_child(_make_dev_btn("+5万币", C_GOLD, Color.WHITE, func(): dev_action.emit("add_coins", 50000)))
	coin_row.add_child(_make_dev_btn("+500万币", C_GOLD, Color.WHITE, func(): dev_action.emit("add_coins", 5000000)))
	coin_row.add_child(_make_dev_btn("解锁全工具", C_BLUE, Color.WHITE, func(): dev_action.emit("unlock_all_tools", null)))

	var tool_flow := HFlowContainer.new()
	tool_flow.add_theme_constant_override("h_separation", 6)
	tool_flow.add_theme_constant_override("v_separation", 6)
	rvb.add_child(tool_flow)
	for t in GameData.TOOLS:
		var tid: int = t["id"]
		tool_flow.add_child(_make_dev_btn("装备:%s" % t["name"], Color.WHITE, C_BLUE, func(): dev_action.emit("equip_tool", tid)))

	rvb.add_child(_label("立即试玩强化三选一 & 特殊事件", 15, C_TEXT))
	var aug_row := HBoxContainer.new()
	aug_row.add_theme_constant_override("separation", 6)
	rvb.add_child(aug_row)
	aug_row.add_child(_make_dev_btn("抽白银强化", Color(0.36, 0.46, 0.60), Color.WHITE, func(): dev_action.emit("trigger_aug", "silver")))
	aug_row.add_child(_make_dev_btn("抽黄金强化", C_GOLD, Color.WHITE, func(): dev_action.emit("trigger_aug", "gold")))
	aug_row.add_child(_make_dev_btn("抽虹彩强化", C_VIOLET, Color.WHITE, func(): dev_action.emit("trigger_aug", "prismatic")))
	aug_row.add_child(_make_dev_btn("刷10根金发", Color(0.96, 0.86, 0.42), C_TEXT, func(): dev_action.emit("spawn_golden", 10)))
	aug_row.add_child(_make_dev_btn("传送宝箱", C_GOLD, Color.WHITE, func(): dev_action.emit("tp_next_chest", null)))

	rvb.add_child(_label("拔发进度快进 & 自动存档管理", 15, C_TEXT))
	var prog_row := HBoxContainer.new()
	prog_row.add_theme_constant_override("separation", 6)
	rvb.add_child(prog_row)
	prog_row.add_child(_make_dev_btn("拔身边100根", Color.WHITE, C_TEXT, func(): dev_action.emit("clear_hairs", 100)))
	prog_row.add_child(_make_dev_btn("快进+5千根", Color.WHITE, C_TEXT, func(): dev_action.emit("clear_hairs", 5000)))
	prog_row.add_child(_make_dev_btn("快进+2万根", Color.WHITE, C_TEXT, func(): dev_action.emit("clear_hairs", 20000)))
	prog_row.add_child(_make_dev_btn("跳至99.9%", Color(1.0, 0.95, 0.86), C_GOLD, func(): dev_action.emit("clear_hairs", -1)))

	var save_row := HBoxContainer.new()
	save_row.add_theme_constant_override("separation", 6)
	rvb.add_child(save_row)
	save_row.add_child(_make_dev_btn("一键回收掉落", C_GOLD, Color.WHITE, func(): dev_action.emit("recycle_all", null)))
	save_row.add_child(_make_dev_btn("背包+磁吸升级", C_BLUE, Color.WHITE, func(): dev_action.emit("boost_bag_pickup", null)))
	save_row.add_child(_make_dev_btn("飞行背包+1", C_VIOLET, Color.WHITE, func(): dev_action.emit("unlock_jetpack", null)))
	save_row.add_child(_make_dev_btn("手动存档", C_MINT, Color.WHITE, func(): dev_action.emit("save_now", null)))
	save_row.add_child(_make_dev_btn("清空重开", C_CORAL, Color.WHITE, func(): dev_action.emit("reset_save", null)))

func set_dev_open(open: bool) -> void:
	if is_hex_open or is_victory_open:
		open = false
	if open and is_shop_open:
		is_shop_open = false
		_shop_overlay.visible = false
	is_dev_open = open
	_dev_overlay.visible = open
	dev_toggled.emit(open)

func refresh_dev_panel(state: Dictionary) -> void:
	_dev_syncing = true
	_dev_power_spin.value = float(state.get("dev_power_mult", 1.0))
	_dev_atk_spin.value = float(state.get("dev_atk_mult", 1.0))
	_dev_speed_spin.value = float(state.get("dev_speed_mult", 1.0))
	_dev_nodrag_chk.button_pressed = bool(state.get("dev_no_drag", false))
	_dev_flea_spin.value = float(state.get("flea_damage", 10.0))
	_dev_drone_spin.value = float(state.get("drone_damage", 80.0))
	_dev_status_lbl.text = "跳蚤 %d · 无人机 %d · 已拔 %s" % [
		int(state.get("flea_count", 0)),
		int(state.get("drone_count", 0)),
		GameData.format_int(int(state.get("plucked", 0)))
	]
	_dev_syncing = false

# -------------------------------------------------------------------------
# Victory Celebration Modal (100% Shiny Bald Egg!)
# -------------------------------------------------------------------------
func _build_victory_modal() -> void:
	_victory_overlay = ColorRect.new()
	_victory_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_victory_overlay.color = Color(0.95, 0.97, 1.0, 0.58)
	_victory_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_victory_overlay.visible = false
	_root.add_child(_victory_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_victory_overlay.add_child(center)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _card_style(24, Color.WHITE, C_GOLD, 2, 24))
	card.custom_minimum_size = Vector2(520, 0)
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	card.add_child(vb)

	var title := _label("完美大卤蛋诞生！", 28, C_GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)

	var sub := _label("你从 0.01% 一根根苦苦拔起，最终清光了整颗巨人星球上的全部 100,000 根头发！", 15, C_TEXT)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)

	_victory_stats_lbl = _label("", 14, C_SUB)
	_victory_stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(_victory_stats_lbl)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	vb.add_child(row)

	var roam_btn := Button.new()
	roam_btn.text = "继续漫游赏卤蛋"
	roam_btn.add_theme_font_size_override("font_size", 15)
	_style_button(roam_btn, C_BLUE, Color.WHITE, 12)
	roam_btn.pressed.connect(func():
		is_victory_open = false
		_victory_overlay.visible = false
		resume_requested.emit()
	)
	row.add_child(roam_btn)

	var replay_btn := Button.new()
	replay_btn.text = "重新挑战"
	replay_btn.add_theme_font_size_override("font_size", 15)
	_style_button(replay_btn, Color(0.95, 0.97, 0.99), C_TEXT, 12, C_BORDER)
	replay_btn.pressed.connect(func(): restart_requested.emit())
	row.add_child(replay_btn)

# -------------------------------------------------------------------------
# Public Update Methods
# -------------------------------------------------------------------------
func update_hud(plucked: int, coins: int, rate_per_sec: float, effective_power: float, tool_id: int, flea_count: int, drone_count: int, view_name: String, mouse_captured: bool, near_shop: bool, is_overview: bool = false, hair_speed_factor: float = 1.0, mech_badge: String = "", has_upgrade: bool = false, bag_items: int = 0, bag_cap: int = 10, bag_coins: int = 0, dropped_count: int = 0, pickup_radius: float = 0.0, near_chest_title: String = "", near_chest_tier: String = "", near_recycle: bool = false, near_drop_count: int = 0, near_chest_blocking: int = 0, jetpack_lv: int = 0, jetpack_fuel_ratio: float = 0.0, is_jetpacking: bool = false, overview_marker: Dictionary = {}) -> void:
	var pct := (float(plucked) / float(GameData.TOTAL_HAIRS)) * 100.0
	_hair_count_lbl.text = "已拔 %s / %s 根 (%.2f%%)" % [GameData.format_int(plucked), GameData.format_int(GameData.TOTAL_HAIRS), pct]
	_hair_bar.value = plucked
	_target_coins = coins
	if absf(_display_coins - float(coins)) < 1.0:
		_display_coins = float(coins)
		_coin_lbl.text = "毛囊币 %s" % GameData.format_compact(coins)
	_rate_lbl.text = "速率：%s 根/秒" % GameData.format_int(int(round(rate_per_sec)))
	var pow_txt := "单次拔力：%s" % GameData.format_compact(maxi(1, int(round(effective_power))))
	_shine_lbl.text = pow_txt if mech_badge.is_empty() else ("%s · %s" % [pow_txt, mech_badge])

	# Update bottom-left Stylized Cloth Sack HUD
	if _bag_sack:
		var fill_r := float(bag_items) / float(maxi(1, bag_cap))
		var is_full := bag_items >= bag_cap
		var bcol := C_CORAL if is_full else (C_GOLD if fill_r >= 0.80 else C_MINT)
		_bag_sack.fill_ratio = fill_r
		_bag_sack.is_full = is_full
		_bag_sack.magnet_active = pickup_radius > 0.1
		var c_short := "%s/%s" % [GameData.format_compact(bag_items), GameData.format_compact(bag_cap)]
		if _bag_sack.count_text != c_short:
			_bag_sack.count_text = c_short
			_bag_sack.queue_redraw()
		_bag_count_lbl.text = "%s / %s 根" % [GameData.format_int(bag_items), GameData.format_int(bag_cap)]
		_bag_count_lbl.add_theme_color_override("font_color", bcol)
		_bag_sub_lbl.text = "估值 %s 币 · 地上 %s 根" % [GameData.format_compact(bag_coins), GameData.format_int(dropped_count)]
		if is_full:
			_bag_hint_lbl.text = "满袋！回回收站按 [F] 交付"
			_bag_hint_lbl.add_theme_color_override("font_color", C_CORAL)
		elif pickup_radius > 0.1:
			_bag_hint_lbl.text = "磁吸开启 (%.1fm) · 回收站按 [F]" % pickup_radius
			_bag_hint_lbl.add_theme_color_override("font_color", C_MINT)
		else:
			_bag_hint_lbl.text = "停拔后按 [F] 捡起 · 回收站按 [F]"
			_bag_hint_lbl.add_theme_color_override("font_color", C_BLUE)

	if has_upgrade != _last_upgrade_ready:
		_last_upgrade_ready = has_upgrade
		if has_upgrade:
			_home_btn.text = "回基地 [H]·可升"
			_style_compact_hud_btn(_home_btn, Color(0.10, 0.65, 0.46, 0.92), Color.WHITE, 10)
		else:
			_home_btn.text = "回基地 [H]"
			_style_compact_hud_btn(_home_btn, Color(0.18, 0.54, 0.95, 0.90), Color.WHITE, 10)

	var tcfg: Dictionary = GameData.TOOLS[tool_id]
	if is_jetpacking:
		_tool_badge_lbl.text = "工具：%s · 喷射飞行中" % tcfg["name"]
		_tool_badge_lbl.add_theme_color_override("font_color", C_BLUE)
	elif hair_speed_factor < 0.90:
		_tool_badge_lbl.text = "工具：%s · 发林阻力 %d%%" % [tcfg["name"], int(round(hair_speed_factor * 100.0))]
		_tool_badge_lbl.add_theme_color_override("font_color", C_GOLD)
	else:
		_tool_badge_lbl.text = "工具：%s" % tcfg["name"]
		_tool_badge_lbl.add_theme_color_override("font_color", C_BLUE)
	_helper_badge_lbl.text = "小跳蚤 %d · 无人机 %d" % [flea_count, drone_count]
	if _bottom_hint_lbl:
		_bottom_hint_lbl.text = "WASD 跑 · 长按 Space 飞行 · F 停拔捡毛 · E 商店/宝箱 · H 回基地" if jetpack_lv > 0 else "WASD 跑 · Space 跳 · F 停拔捡毛/交货 · E 商店/宝箱 · H 回基地"
	_view_btn.text = view_name

	var any_modal := is_shop_open or is_hex_open or is_victory_open or is_dev_open
	var can_prompt := mouse_captured and (not any_modal) and (not is_overview)
	var show_chest := can_prompt and (not near_chest_title.is_empty())
	var show_recycle := can_prompt and (not show_chest) and near_recycle and bag_items > 0
	var show_shop := can_prompt and (not show_chest) and (not show_recycle) and near_shop
	var show_pickup := can_prompt and (not show_chest) and (not show_recycle) and (not show_shop) and near_drop_count > 0 and pickup_radius <= 0.1

	if _overview_pin:
		var show_pin := (not any_modal) and is_overview and bool(overview_marker.get("visible", false))
		_overview_pin.visible = show_pin
		if show_pin:
			_overview_pin.marker_pos = overview_marker.get("pos", Vector2.ZERO)
			_overview_pin.is_behind = bool(overview_marker.get("behind", false))
			_overview_pin.edge_angle = float(overview_marker.get("angle", 0.0))

	if _jetpack_hud:
		var show_jet := (not any_modal) and (not is_overview) and jetpack_lv > 0 and (is_jetpacking or jetpack_fuel_ratio < 0.99)
		_jetpack_hud.visible = show_jet
		if show_jet:
			_jetpack_bar.value = jetpack_fuel_ratio * 100.0
			_jetpack_lbl.text = "飞行背包 Lv.%d · 燃料 %d%%" % [jetpack_lv, int(round(jetpack_fuel_ratio * 100.0))]

	_capture_banner.visible = (not mouse_captured) and (not any_modal)
	_overview_banner.visible = mouse_captured and (not any_modal) and is_overview
	_chest_prompt.visible = show_chest
	if show_chest:
		var t_cn := "白银强化" if near_chest_tier == "silver" else ("黄金强化" if near_chest_tier == "gold" else "虹彩强化")
		if near_chest_blocking > 0:
			_chest_prompt_lbl.text = "【%s】发根封印中 · 拔光光圈内剩余 %d 根头发解锁！" % [near_chest_title, near_chest_blocking]
			_chest_prompt_lbl.add_theme_color_override("font_color", C_CORAL)
		else:
			_chest_prompt_lbl.text = "【%s】封印已解 (%s) · 按 [E] 开箱抽奖！" % [near_chest_title, t_cn]
			_chest_prompt_lbl.add_theme_color_override("font_color", C_GOLD)
	_recycle_prompt.visible = show_recycle
	if show_recycle:
		_recycle_prompt_lbl.text = "到达毛发回收站 · 按 [F] 交付 %s 根毛发 (+%s 币)" % [GameData.format_int(bag_items), GameData.format_compact(maxi(1, bag_coins))]
	_base_prompt.visible = show_shop
	_pickup_prompt.visible = show_pickup
	if show_pickup:
		if bag_items >= bag_cap:
			_pickup_prompt_lbl.text = "毛发袋已满 (%s/%s)！按 [H] 回基地回收站按 [F] 交付" % [GameData.format_compact(bag_items), GameData.format_compact(bag_cap)]
		else:
			_pickup_prompt_lbl.text = "地上掉落 %s 根毛发 · 按 [F] 捡入毛发袋" % GameData.format_int(near_drop_count)
	_crosshair.visible = mouse_captured and (not any_modal) and (not is_overview)

func update_quest(quest: Dictionary, current_val: int) -> void:
	if quest.is_empty():
		_quest_title.text = "终极卤蛋计划"
		_quest_desc.text = "拔光星球剩余全部头发！"
		_quest_tier_pill.text = "终极目标"
		_quest_tier_pill.add_theme_color_override("font_color", C_GOLD)
		_quest_bar.max_value = 100
		_quest_bar.value = 100
		return

	var target: int = quest["target"]
	_quest_title.text = quest["title"]
	_quest_desc.text = "%s (%s / %s)" % [quest["desc"], GameData.format_int(mini(current_val, target)), GameData.format_int(target)]
	_quest_bar.max_value = target
	_quest_bar.value = mini(current_val, target)

	var tier: String = quest["tier"]
	if tier == "silver":
		_quest_tier_pill.text = "白银强化"
		_quest_tier_pill.add_theme_color_override("font_color", Color(0.34, 0.44, 0.58))
	elif tier == "gold":
		_quest_tier_pill.text = "黄金强化"
		_quest_tier_pill.add_theme_color_override("font_color", C_GOLD)
	else:
		_quest_tier_pill.text = "虹彩强化"
		_quest_tier_pill.add_theme_color_override("font_color", C_VIOLET)

func update_hover_info(info: Dictionary, current_power: float) -> void:
	if not info.get("valid", false):
		_crosshair_arc.ring_color = Color(1.0, 1.0, 1.0, 0.88)
		_crosshair_arc.progress = 0.0
		_crosshair_arc.base_scale = 1.0
		_crosshair_arc.queue_redraw()
		_pull_hud.visible = false
		return

	var is_gold: bool = info["golden"]
	var hp: float = float(info["hp"])
	var max_hp: float = float(info["max_hp"])
	var zone_id: int = int(info.get("zone_id", 0))
	var zone_name: String = info["zone_name"]
	var pulled_ratio := clampf(1.0 - hp / maxf(0.01, max_hp), 0.0, 1.0)
	var pulled_pct := pulled_ratio * 100.0
	var hits_left := maxi(1, int(ceil(hp / maxf(0.1, current_power))))
	var is_starter_or_ready := (zone_id == 0) or (hits_left <= 18)

	_crosshair_arc.progress = pulled_ratio
	if is_gold:
		_crosshair_arc.ring_color = Color(1.0, 0.82, 0.14, 1.0)
		_crosshair_arc.arc_color = Color(1.0, 0.78, 0.10, 1.0)
		_crosshair_arc.base_scale = 1.18
	elif is_starter_or_ready:
		_crosshair_arc.ring_color = Color(0.18, 0.80, 0.54, 0.96)
		_crosshair_arc.arc_color = C_MINT
		_crosshair_arc.base_scale = 1.08
	else:
		_crosshair_arc.ring_color = Color(0.95, 0.70, 0.24, 0.95)
		_crosshair_arc.arc_color = C_GOLD
		_crosshair_arc.base_scale = 1.06
	_crosshair_arc.queue_redraw()

	_pull_hud.visible = true
	var prefix := "金色呆毛" if is_gold else zone_name
	_pull_lbl.text = "%s · 韧性 %s/%s" % [prefix, GameData.format_compact(int(ceil(hp))), GameData.format_compact(int(ceil(max_hp)))]
	_pull_lbl.add_theme_color_override("font_color", C_GOLD if is_gold else C_TEXT)
	_pull_bar.max_value = max_hp
	_pull_bar.value = maxf(0.0, max_hp - hp)
	if _pull_bar_fill:
		_pull_bar_fill.bg_color = C_GOLD if is_gold else (C_MINT if is_starter_or_ready else C_GOLD)

	# Starter Zone 0 & comfortably pluckable hairs ALWAYS display encouraging GREEN text (zero scary red text!)
	if is_starter_or_ready:
		_pull_hint_lbl.add_theme_color_override("font_color", C_MINT)
		if pulled_pct > 1.0:
			_pull_hint_lbl.text = "已松动 %.0f%% · 再拔 %d 下拔断！" % [pulled_pct, hits_left]
		elif hits_left <= 1:
			_pull_hint_lbl.text = "一拔即断！点击或按住清场"
		else:
			_pull_hint_lbl.text = "可拔起 · 连续左键约 %d 下拔断" % hits_left
		_pull_hint_lbl.visible = true
	else:
		_pull_hint_lbl.add_theme_color_override("font_color", C_GOLD if hits_left <= 45 else C_CORAL)
		_pull_hint_lbl.text = "深区硬发（约 %s 下）· 可回基地升级工具" % GameData.format_compact(hits_left)
		_pull_hint_lbl.visible = true

func set_muted_label(muted: bool) -> void:
	_mute_btn.text = "音效关" if muted else "音效开"

func show_toast(msg: String, duration: float = 2.6) -> void:
	_toast_lbl.text = msg
	_toast_lbl.get_parent().visible = true
	_toast_timer = duration

func spawn_floating_text(text: String, is_gold: bool = false) -> void:
	var lbl := _label(text, 20 if is_gold else 15, C_GOLD if is_gold else C_TEXT)
	lbl.add_theme_color_override("font_outline_color", Color.WHITE)
	lbl.add_theme_constant_override("outline_size", 5)
	var vp := get_viewport().get_visible_rect().size
	lbl.position = vp * 0.5 + Vector2(randf_range(-52.0, 52.0), randf_range(-44.0, -14.0))
	_float_layer.add_child(lbl)
	_float_items.append({
		"lbl": lbl,
		"age": 0.0,
		"life": 0.78 if is_gold else 0.52,
		"vel": Vector2(randf_range(-24.0, 24.0), -82.0 if is_gold else -60.0)
	})

func set_shop_open(open: bool) -> void:
	if is_hex_open or is_victory_open:
		open = false
	if open and is_dev_open:
		is_dev_open = false
		_dev_overlay.visible = false
	is_shop_open = open
	_shop_overlay.visible = open
	shop_toggled.emit(open)

# Updates existing persistent buttons in place -> ZERO click-dropping!
func refresh_shop(state: Dictionary) -> void:
	var coins: int = state["coins"]
	var unlocked_tools: Array = state["unlocked_tools"]
	var active_tool: int = state["active_tool"]
	var owned_augs: Array = state["owned_augs"]

	_shop_coins_lbl.text = "当前毛囊币：%s" % GameData.format_int(coins)

	for row in _tool_rows:
		var tid: int = row["id"]
		var card: PanelContainer = row["card"]
		var title_l: Label = row["title"]
		var btn: Button = row["btn"]
		var accent: Color = row["accent"]
		var is_active := (tid == active_tool)

		var sb: StyleBoxFlat = card.get_theme_stylebox("panel")
		sb.border_color = C_BLUE if is_active else C_BORDER
		sb.set_border_width_all(2 if is_active else 1)
		title_l.add_theme_color_override("font_color", accent if is_active else C_TEXT)

		if is_active:
			btn.text = "使用中"
			btn.disabled = true
			_style_button(btn, Color(0.92, 0.96, 1.0), C_BLUE, 10)
		elif unlocked_tools[tid]:
			btn.text = "切换装备"
			btn.disabled = false
			_style_button(btn, Color(0.94, 0.97, 1.0), C_BLUE, 10, Color(0.76, 0.87, 0.99))
		else:
			var cost: int = GameData.TOOLS[tid]["cost"]
			btn.text = "解锁 %s" % GameData.format_compact(cost)
			btn.disabled = coins < cost
			_style_button(btn, C_BLUE, Color.WHITE, 10)

	var plv: int = int(state["power_lv"])
	var cur_p: String = GameData.format_compact(maxi(1, int(round(float(state["cur_power"])))))
	var nxt_p: String = GameData.format_compact(maxi(1, int(round(float(state["next_power"])))))
	_power_val_lbl.text = "当前 Lv.%d · 拔力 %s → 下一级 %s" % [plv, cur_p, nxt_p]
	_power_buy_btn.text = "升级手劲至 Lv.%d（%s 币）" % [plv + 1, GameData.format_compact(int(state["power_cost"]))]
	_power_buy_btn.disabled = coins < int(state["power_cost"])

	var blv: int = int(state.get("bag_lv", 0))
	var bag_maxed: bool = bool(state.get("bag_maxed", false))
	var cur_b: int = int(state.get("cur_bag_cap", 10))
	var nxt_b: int = int(state.get("next_bag_cap", 100))
	if bag_maxed:
		_bag_val_lbl.text = "当前 Lv.%d（已满级）· 容量 %s 根" % [blv, GameData.format_int(cur_b)]
		_bag_buy_btn.text = "毛发袋已满级"
		_bag_buy_btn.disabled = true
	else:
		_bag_val_lbl.text = "当前 Lv.%d · 容量 %s 根 → 下一级 %s 根" % [blv, GameData.format_int(cur_b), GameData.format_int(nxt_b)]
		_bag_buy_btn.text = "升级毛发袋至 Lv.%d（%s 币）" % [blv + 1, GameData.format_compact(int(state.get("bag_cost", 40)))]
		_bag_buy_btn.disabled = coins < int(state.get("bag_cost", 40))

	var pklv: int = int(state.get("pickup_lv", 0))
	var cur_pr: float = float(state.get("cur_pickup_r", 0.0))
	var nxt_pr: float = float(state.get("next_pickup_r", 6.0))
	if pklv <= 0:
		_pickup_val_lbl.text = "未解锁（需按 F 手动捡起）→ 解锁 %.1fm 自动磁吸" % nxt_pr
		_pickup_buy_btn.text = "中期解锁自动拾取（%s 币）" % GameData.format_compact(int(state.get("pickup_cost", 6500)))
	else:
		_pickup_val_lbl.text = "当前 Lv.%d · 磁吸 %.1fm → 下一级 %.1fm" % [pklv, cur_pr, nxt_pr]
		_pickup_buy_btn.text = "强化磁吸至 Lv.%d（%s 币）" % [pklv + 1, GameData.format_compact(int(state.get("pickup_cost", 6500)))]
	_pickup_buy_btn.disabled = coins < int(state.get("pickup_cost", 6500))

	var slv: int = int(state["speed_lv"])
	_speed_val_lbl.text = "当前 Lv.%d · 移速 %.1f → %.1f m/s" % [slv, float(state["cur_speed"]), float(state["next_speed"])]
	_speed_buy_btn.text = "升级跑鞋至 Lv.%d（%s 币）" % [slv + 1, GameData.format_compact(int(state["speed_cost"]))]
	_speed_buy_btn.disabled = coins < int(state["speed_cost"])

	var jlv: int = int(state.get("jetpack_lv", 0))
	var jmax: bool = bool(state.get("jetpack_maxed", false))
	var jcost: int = int(state.get("jetpack_cost", 160000))
	var j_fuels := [0.0, 3.6, 6.2, 10.0]
	var j_mults := [1.0, 1.55, 2.00, 2.45]
	if jmax:
		_jetpack_val_lbl.text = "当前 Lv.%d（满级）· 续航 %.1fs · 空中巡航 %.2f×（跳起后长按 Space 喷射）" % [jlv, j_fuels[jlv], j_mults[jlv]]
		_jetpack_buy_btn.text = "飞行背包已满级"
		_jetpack_buy_btn.disabled = true
	elif jlv == 0:
		_jetpack_val_lbl.text = "未解锁 · 后期飞跃全头皮神器：解锁后续航 %.1fs、空中无视发林阻力 %.2f× 巡航" % [j_fuels[1], j_mults[1]]
		_jetpack_buy_btn.text = "解锁飞行背包（%s 币）" % GameData.format_compact(jcost)
		_jetpack_buy_btn.disabled = coins < jcost
	else:
		_jetpack_val_lbl.text = "当前 Lv.%d（续航 %.1fs / %.2f×）→ 下一级 %.1fs / %.2f× 巡航" % [jlv, j_fuels[jlv], j_mults[jlv], j_fuels[jlv + 1], j_mults[jlv + 1]]
		_jetpack_buy_btn.text = "升级飞行背包 Lv.%d（%s 币）" % [jlv + 1, GameData.format_compact(jcost)]
		_jetpack_buy_btn.disabled = coins < jcost

	var flv: int = int(state["flea_lv"])
	_flea_info_lbl.text = "等级 Lv.%d · 现役 %d 只" % [flv, int(state["flea_count"])]
	_flea_detail_lbl.text = "范围溢出拔力：%s（多余拔力自动传递周围头发！）\n满载容量：%d 根（收集满载后连跳返回回收站交付）" % [
		GameData.format_compact(maxi(1, int(round(float(state["flea_damage"]))))),
		int(state.get("flea_carry", 4))
	]
	_flea_buy_btn.text = "招募 1 只迷你跳蚤（%s 币）" % GameData.format_compact(int(state["flea_cost"]))
	_flea_buy_btn.disabled = coins < int(state["flea_cost"])
	_flea_pow_btn.text = "升至 Lv.%d · 拔力 %s / 搬运 %d 根（%s 币）" % [
		flv + 1,
		GameData.format_compact(maxi(1, int(round(float(state["flea_next_damage"]))))),
		int(state.get("flea_next_carry", 6)),
		GameData.format_compact(int(state["flea_pow_cost"]))
	]
	_flea_pow_btn.disabled = coins < int(state["flea_pow_cost"])

	var dlv: int = int(state["drone_lv"])
	_drone_info_lbl.text = "等级 Lv.%d · 现役 %d 架" % [dlv, int(state["drone_count"])]
	_drone_detail_lbl.text = "范围溢出拔力：%s（多余拔力自动横扫范围内多根头发！）\n满载容量：%d 根（装满后高速返航回收站一次交付）" % [
		GameData.format_compact(maxi(1, int(round(float(state["drone_damage"]))))),
		int(state.get("drone_carry", 18))
	]
	_drone_buy_btn.text = "部署 1 架绕头无人机（%s 币）" % GameData.format_compact(int(state["drone_cost"]))
	_drone_buy_btn.disabled = coins < int(state["drone_cost"])
	_drone_pow_btn.text = "升至 Lv.%d · 拔力 %s / 搬运 %d 根（%s 币）" % [
		dlv + 1,
		GameData.format_compact(maxi(1, int(round(float(state["drone_next_damage"]))))),
		int(state.get("drone_next_carry", 26)),
		GameData.format_compact(int(state["drone_pow_cost"]))
	]
	_drone_pow_btn.disabled = coins < int(state["drone_pow_cost"])

	if owned_augs.size() != _last_aug_count:
		_last_aug_count = owned_augs.size()
		for c in _augs_grid.get_children():
			c.queue_free()
		if owned_augs.is_empty():
			var empty_card := PanelContainer.new()
			empty_card.add_theme_stylebox_override("panel", _card_style(14, Color.WHITE, C_BORDER, 1, 0))
			empty_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			empty_card.add_child(_label("尚未激活任何强化。完成左上角阶段任务即可立即抽取白银/黄金/虹彩强化！", 13, C_SUB))
			_augs_grid.add_child(empty_card)
		else:
			for aug in owned_augs:
				var tier_str: String = aug.get("tier", "silver")
				var tier_col := _tier_color(tier_str)
				var tier_cn := "白银" if tier_str == "silver" else ("黄金" if tier_str == "gold" else "虹彩")
				var acard := PanelContainer.new()
				var asb := _card_style(14, Color.WHITE, tier_col, 1, 4)
				asb.content_margin_left = 14
				asb.content_margin_right = 14
				asb.content_margin_top = 10
				asb.content_margin_bottom = 10
				acard.add_theme_stylebox_override("panel", asb)
				acard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				var avb := VBoxContainer.new()
				avb.add_theme_constant_override("separation", 4)
				acard.add_child(avb)
				avb.add_child(_label("[%s · %s] %s" % [tier_cn, aug.get("tag", "强化"), aug["name"]], 14, tier_col))
				var adesc := _label(aug.get("desc", ""), 12, C_SUB)
				adesc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				avb.add_child(adesc)
				_augs_grid.add_child(acard)

func _tier_color(tier: String) -> Color:
	if tier == "gold":
		return C_GOLD
	if tier == "prismatic":
		return C_VIOLET
	return Color(0.32, 0.44, 0.58)

func show_hextech_modal(quest_title: String, tier: String, options: Array[Dictionary], slot_rerolled: Array[bool] = [false, false, false]) -> void:
	is_shop_open = false
	_shop_overlay.visible = false
	is_dev_open = false
	_dev_overlay.visible = false
	is_hex_open = true
	_hex_overlay.visible = true

	var tier_cn := "白银强化" if tier == "silver" else ("黄金强化" if tier == "gold" else "虹彩强化")
	_hex_header_lbl.text = "任务「%s」达成！选择 1 项【%s】" % [quest_title, tier_cn]
	_hex_header_lbl.add_theme_color_override("font_color", _tier_color(tier))

	for c in _hex_cards_row.get_children():
		c.queue_free()
	_strat_slots.clear()

	var accent := _tier_color(tier)
	for slot_idx in options.size():
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _card_style(20, Color.WHITE, accent, 2, 18))
		card.custom_minimum_size = Vector2(284, 348)
		_hex_cards_row.add_child(card)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 11)
		card.add_child(vb)

		var tag_pill := PanelContainer.new()
		tag_pill.add_theme_stylebox_override("panel", _btn_style(Color(accent.r, accent.g, accent.b, 0.12), 10))
		var tag_lbl := _label("", 12, accent)
		tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag_pill.add_child(tag_lbl)
		vb.add_child(tag_pill)

		var name_lbl := _label("", 20, C_TEXT)
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vb.add_child(name_lbl)

		var desc_lbl := _label("", 14, C_SUB)
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vb.add_child(desc_lbl)

		var pick_btn := Button.new()
		pick_btn.text = "选择此强化"
		pick_btn.custom_minimum_size = Vector2(0, 42)
		pick_btn.add_theme_font_size_override("font_size", 15)
		_style_button(pick_btn, accent, Color.WHITE, 12)
		var captured_slot := slot_idx
		pick_btn.pressed.connect(func():
			if captured_slot < _strat_slots.size():
				var chosen_aug: Dictionary = _strat_slots[captured_slot]["aug"]
				is_hex_open = false
				_hex_overlay.visible = false
				hextech_chosen.emit(chosen_aug)
		)
		vb.add_child(pick_btn)

		var reroll_btn := Button.new()
		reroll_btn.custom_minimum_size = Vector2(0, 34)
		reroll_btn.add_theme_font_size_override("font_size", 12)
		_style_button(reroll_btn, Color(0.95, 0.97, 1.0), C_BLUE, 10, Color(0.78, 0.87, 0.98))
		reroll_btn.pressed.connect(func(): stratagem_slot_reroll_requested.emit(captured_slot))
		vb.add_child(reroll_btn)

		_strat_slots.append({
			"card": card,
			"tag_lbl": tag_lbl,
			"name_lbl": name_lbl,
			"desc_lbl": desc_lbl,
			"reroll_btn": reroll_btn,
			"aug": {}
		})

		var used: bool = slot_rerolled[slot_idx] if slot_idx < slot_rerolled.size() else false
		update_stratagem_slot(slot_idx, options[slot_idx], tier, used, false)

	# Smooth indie-polish fade-in animation
	_hex_overlay.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_hex_overlay, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func update_stratagem_slot(slot_idx: int, aug: Dictionary, tier: String, already_rerolled: bool, animate: bool = true) -> void:
	if slot_idx < 0 or slot_idx >= _strat_slots.size():
		return
	var s: Dictionary = _strat_slots[slot_idx]
	var tier_short := "白银" if tier == "silver" else ("黄金" if tier == "gold" else "虹彩")
	var aug_copy := aug.duplicate()
	aug_copy["tier"] = tier
	s["aug"] = aug_copy
	s["tag_lbl"].text = "%s · %s" % [tier_short, aug["tag"]]
	s["name_lbl"].text = aug["name"]
	s["desc_lbl"].text = aug["desc"]

	var rbtn: Button = s["reroll_btn"]
	rbtn.disabled = already_rerolled
	rbtn.text = "已刷新此卡" if already_rerolled else "刷新此卡 (保留其余两张 · 1次)"

	if animate:
		var card: Control = s["card"]
		card.pivot_offset = card.size * 0.5
		card.scale = Vector2(0.93, 0.93)
		var tw := create_tween()
		tw.tween_property(card, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func show_victory(elapsed_sec: float, peak_rate: float, aug_count: int) -> void:
	is_shop_open = false
	_shop_overlay.visible = false
	is_dev_open = false
	_dev_overlay.visible = false
	is_hex_open = false
	_hex_overlay.visible = false
	is_victory_open = true
	_victory_overlay.visible = true
	var mins := int(elapsed_sec) / 60
	var secs := int(elapsed_sec) % 60
	_victory_stats_lbl.text = "总耗时 %02d:%02d · 峰值拔速 %s 根/秒 · 共激活 %d 项强化" % [mins, secs, GameData.format_int(int(round(peak_rate))), aug_count]
