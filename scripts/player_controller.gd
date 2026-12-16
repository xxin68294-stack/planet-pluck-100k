class_name PlayerController
extends Node3D

signal pluck_requested(world_pos: Vector3, pull_origin: Vector3, tool_id: int)
signal hover_info_changed(info: Dictionary)
signal overview_tool_blocked()
signal hair_rustle_step()
signal jump_performed()
signal landed_on_scalp(world_pos: Vector3)
signal sprint_trample_step(world_pos: Vector3)
signal jetpack_thrust_tick(world_pos: Vector3)

const PLANET_R: float = GameData.PLANET_RADIUS
const EYE_HEIGHT: float = 0.78
const BASE_MOVE_SPEED: float = 5.2
const SPRINT_MULT: float = 1.62
const JUMP_VELOCITY: float = 6.9
const GRAVITY: float = 17.8
const MAX_JET_HEIGHT: float = 14.5
const MOUSE_SENS: float = 0.0026
const OVERVIEW_ZOOM_THRESHOLD: float = 16.0

var planet: HairPlanet
var active_tool_id: int = 0
var speed_multiplier: float = 1.0
var attack_speed_multiplier: float = 1.0
var reach_multiplier: float = 1.0
var hair_drag_reduction: float = 0.0
var dev_ignore_hair_drag: bool = false
var bald_speed_bonus: float = 0.0
var jump_multiplier: float = 1.0
var sprint_trample_enabled: bool = false
var input_locked: bool = false
var is_near_shop: bool = false
var is_near_recycle: bool = false
var near_chest_id: int = -1
var near_chest_title: String = ""
var near_chest_tier: String = ""
var near_chest_blocking: int = 0

# Hair-forest movement drag & sprint/jump state
var hair_speed_factor: float = 1.0
var local_hair_count: int = 0
var is_sprinting: bool = false
var vertical_height: float = 0.0
var vertical_vel: float = 0.0
var _sprint_blend: float = 0.0
var _land_squash: float = 0.0
var _trample_timer: float = 0.0

# Late-game Jetpack state (Lv.0 = locked, Lv.1..3 = unlocked & upgraded)
var jetpack_lv: int = 0
var jetpack_fuel: float = 0.0
var jetpack_max_fuel: float = 3.5
var is_jetpacking: bool = false
var _space_hold_time: float = 0.0
var _jet_fx_timer: float = 0.0

# Spherical state (pole-free parallel-transport tangent frame)
var surface_pos: Vector3 = Vector3(0.4, PLANET_R, 2.2).normalized() * PLANET_R
var surface_up: Vector3 = Vector3(0.4, PLANET_R, 2.2).normalized()
var move_forward: Vector3 = Vector3(-0.35, 0.0, -0.94).normalized()
var look_pitch: float = -0.06

# Continuous zoom: 0.0 = FPS, 1.0..15.9 = 3rd-person tiny worker, >= 16.0 = Giant Planet overview (tools locked!)
var target_zoom: float = 0.0
var zoom_distance: float = 0.0
var planet_orbit_yaw: float = 0.35
var planet_orbit_pitch: float = 0.42

var camera: Camera3D
var _body_root: Node3D
var _chibi_worker: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _arm_r: Node3D
var _bag_hair_pile: Node3D
var _viewmodel_pivot: Node3D
var _tool_models: Array[Node3D] = []
var _tweezer_l: Node3D
var _tweezer_r: Node3D
var _vacuum_swirl: Node3D
var _laser_ring: Node3D
var _laser_beam: MeshInstance3D
var _laser_orb: MeshInstance3D
var _aoe_ring: MeshInstance3D
var _overview_marker: Node3D
var _overview_ring: MeshInstance3D
var _overview_arrow: MeshInstance3D
var _jetpack_node: Node3D
var _jet_flame_l: MeshInstance3D
var _jet_flame_r: MeshInstance3D

# Smooth walk phase + separate weight (NEVER rewinds _walk_cycle on stop -> ZERO camera/body stop shake!)
var _walk_cycle: float = 0.0
var _walk_weight: float = 0.0
var _hair_check_timer: float = 0.0
var _rustle_timer: float = 0.0
var _tool_recoil: float = 0.0
var _tool_cooldown: float = 0.0
var _is_firing: bool = false
var _last_aim_pos: Vector3 = Vector3.ZERO
var _has_aim_hit: bool = false

func _ready() -> void:
	_orthonormalize_frame()
	_build_camera_and_avatar()
	_build_overview_marker()
	_build_tool_viewmodels()
	_build_aoe_and_laser_fx()
	set_tool(0)
	configure_jetpack(jetpack_lv)
	_sync_transforms(0.0)

func is_overview_mode() -> bool:
	return zoom_distance >= OVERVIEW_ZOOM_THRESHOLD

func is_airborne() -> bool:
	return vertical_height > 0.06

func is_plucking() -> bool:
	return _is_firing or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or _tool_recoil > 0.40

func configure_jetpack(lv: int) -> void:
	jetpack_lv = clampi(lv, 0, 3)
	match jetpack_lv:
		1:
			jetpack_max_fuel = 3.6
		2:
			jetpack_max_fuel = 6.2
		3:
			jetpack_max_fuel = 10.0
		_:
			jetpack_max_fuel = 3.6
	if jetpack_lv > 0:
		jetpack_fuel = clampf(jetpack_fuel if jetpack_fuel > 0.05 else jetpack_max_fuel, 0.0, jetpack_max_fuel)
	else:
		jetpack_fuel = 0.0
		is_jetpacking = false
	if _jetpack_node:
		_jetpack_node.visible = jetpack_lv > 0

func get_jetpack_fuel_ratio() -> float:
	if jetpack_lv <= 0 or jetpack_max_fuel <= 0.01:
		return 0.0
	return clampf(jetpack_fuel / jetpack_max_fuel, 0.0, 1.0)

func get_overview_screen_marker() -> Dictionary:
	if not is_overview_mode() or camera == null:
		return {"visible": false}
	var vp := get_viewport().get_visible_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return {"visible": false}
	var anchor_world := surface_pos + surface_up * (vertical_height + 2.4)
	# Check if player is on the front (visible) hemisphere relative to orbit camera
	var cam_to_origin := -camera.global_position.normalized()
	var player_dir := surface_pos.normalized()
	var front_dot := player_dir.dot(-cam_to_origin)
	var is_behind := camera.is_position_behind(anchor_world) or front_dot < 0.05
	var proj := camera.unproject_position(anchor_world)
	if camera.is_position_behind(anchor_world):
		proj = vp - proj
	var margin := 42.0
	var clamped := Vector2(clampf(proj.x, margin, vp.x - margin), clampf(proj.y, margin, vp.y - margin))
	var offscreen := proj.x < margin or proj.x > vp.x - margin or proj.y < margin or proj.y > vp.y - margin
	var dir_v := (proj - vp * 0.5)
	var edge_ang := dir_v.angle() if dir_v.length_squared() > 0.01 else 0.0
	return {
		"visible": true,
		"pos": clamped if (is_behind or offscreen) else proj,
		"behind": is_behind or offscreen,
		"angle": edge_ang
	}

func try_jump() -> bool:
	if input_locked or is_overview_mode() or vertical_height > 0.03:
		return false
	# Jumping out of dense hair feels slightly heavier, jumping on bald scalp feels extra springy!
	var hair_jump_scale := lerpf(0.80, 1.0, hair_speed_factor)
	vertical_vel = JUMP_VELOCITY * jump_multiplier * hair_jump_scale
	jump_performed.emit()
	return true

func teleport_to_base() -> void:
	surface_pos = Vector3(0.4, PLANET_R, 2.2).normalized() * PLANET_R
	surface_up = surface_pos.normalized()
	move_forward = Vector3(-0.38, 0.0, -0.92).slide(surface_up).normalized()
	look_pitch = -0.06
	local_hair_count = 0
	hair_speed_factor = 1.0
	vertical_height = 0.0
	vertical_vel = 0.0
	_orthonormalize_frame()
	_sync_transforms(0.0)

func teleport_to_surface(target_pos: Vector3, standoff: float = 2.05) -> void:
	var n := target_pos.normalized()
	var ref := Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.FORWARD
	var tang := ref.cross(n).normalized()
	var stand_pos := (target_pos + tang * standoff).normalized() * PLANET_R
	surface_up = stand_pos.normalized()
	surface_pos = stand_pos
	move_forward = (target_pos - stand_pos).slide(surface_up).normalized()
	look_pitch = -0.18
	vertical_height = 0.0
	vertical_vel = 0.0
	_orthonormalize_frame()
	_sync_transforms(0.0)

func _orthonormalize_frame() -> void:
	surface_up = surface_pos.normalized()
	surface_pos = surface_up * PLANET_R
	move_forward = move_forward.slide(surface_up)
	if move_forward.length_squared() < 0.0001:
		var fallback := Vector3.FORWARD if absf(surface_up.z) < 0.9 else Vector3.RIGHT
		move_forward = fallback.slide(surface_up)
	move_forward = move_forward.normalized()

# -------------------------------------------------------------------------
# Camera + Stylized Blender 5.3 Q-Version Yellow-Helmet Mini Worker Avatar
# -------------------------------------------------------------------------
func _build_camera_and_avatar() -> void:
	_body_root = Node3D.new()
	_body_root.name = "PlayerBody"
	add_child(_body_root)

	camera = Camera3D.new()
	camera.name = "MainCamera"
	camera.fov = 74.0
	camera.near = 0.03
	camera.far = 480.0
	camera.current = true
	add_child(camera)

	var worker_scene: PackedScene = load("res://assets/models/player_worker.glb")
	if worker_scene:
		_chibi_worker = worker_scene.instantiate()
		_chibi_worker.name = "ChibiWorker"
		_chibi_worker.scale = Vector3.ONE * 0.52
		_body_root.add_child(_chibi_worker)
		_leg_l = _chibi_worker.find_child("LegL", true, false) as Node3D
		_leg_r = _chibi_worker.find_child("LegR", true, false) as Node3D
		_arm_r = _chibi_worker.find_child("ArmR", true, false) as Node3D
		_bag_hair_pile = _chibi_worker.find_child("BagHairPile", true, false) as Node3D
		if _bag_hair_pile:
			_bag_hair_pile.visible = false
	else:
		_chibi_worker = Node3D.new()
		_chibi_worker.name = "ChibiWorker"
		_body_root.add_child(_chibi_worker)

	# Stylized compact twin-thruster Jetpack on the chibi worker's back (visible when unlocked!)
	_jetpack_node = Node3D.new()
	_jetpack_node.name = "JetpackUnit"
	_jetpack_node.position = Vector3(0.0, 0.96, 0.42)
	_jetpack_node.visible = false
	_chibi_worker.add_child(_jetpack_node)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.95, 0.97, 1.0)
	body_mat.roughness = 0.28
	body_mat.metallic = 0.22
	var accent_mat := StandardMaterial3D.new()
	accent_mat.albedo_color = Color(0.18, 0.62, 0.98)
	accent_mat.roughness = 0.25
	accent_mat.metallic = 0.35
	var flame_mat := StandardMaterial3D.new()
	flame_mat.albedo_color = Color(1.0, 0.84, 0.28, 0.90)
	flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flame_mat.emission_enabled = true
	flame_mat.emission = Color(1.0, 0.72, 0.18)
	flame_mat.emission_energy_multiplier = 2.0
	flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var tank_m := CapsuleMesh.new()
	tank_m.radius = 0.14
	tank_m.height = 0.56
	var nozzle_m := CylinderMesh.new()
	nozzle_m.top_radius = 0.10
	nozzle_m.bottom_radius = 0.14
	nozzle_m.height = 0.14
	var flame_m := CylinderMesh.new()
	flame_m.top_radius = 0.11
	flame_m.bottom_radius = 0.01
	flame_m.height = 0.52

	for side_i in 2:
		var sx := -0.18 if side_i == 0 else 0.18
		var tank := MeshInstance3D.new()
		tank.mesh = tank_m
		tank.material_override = body_mat
		tank.position = Vector3(sx, 0.0, 0.0)
		_jetpack_node.add_child(tank)

		var noz := MeshInstance3D.new()
		noz.mesh = nozzle_m
		noz.material_override = accent_mat
		noz.position = Vector3(sx, -0.32, 0.0)
		_jetpack_node.add_child(noz)

		var fl := MeshInstance3D.new()
		fl.mesh = flame_m
		fl.material_override = flame_mat
		fl.position = Vector3(sx, -0.62, 0.0)
		fl.visible = false
		fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_jetpack_node.add_child(fl)
		if side_i == 0:
			_jet_flame_l = fl
		else:
			_jet_flame_r = fl

func _build_overview_marker() -> void:
	# High-visibility 3D Planet Overview Player Beacon (only visible when zoomed far out!)
	_overview_marker = Node3D.new()
	_overview_marker.name = "OverviewPlayerBeacon"
	_overview_marker.visible = false
	_body_root.add_child(_overview_marker)

	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(0.14, 0.68, 1.0, 0.95)
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(0.24, 0.78, 1.0)
	ring_mat.emission_energy_multiplier = 2.2
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.no_depth_test = true

	var arrow_mat := StandardMaterial3D.new()
	arrow_mat.albedo_color = Color(1.0, 0.80, 0.16, 0.98)
	arrow_mat.emission_enabled = true
	arrow_mat.emission = Color(1.0, 0.76, 0.14)
	arrow_mat.emission_energy_multiplier = 2.0
	arrow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	arrow_mat.no_depth_test = true

	var shaft_mat := StandardMaterial3D.new()
	shaft_mat.albedo_color = Color(0.32, 0.82, 1.0, 0.42)
	shaft_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shaft_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shaft_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	_overview_ring = MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 1.15
	rm.outer_radius = 1.55
	rm.rings = 28
	_overview_ring.mesh = rm
	_overview_ring.material_override = ring_mat
	_overview_ring.position = Vector3(0.0, 0.45, 0.0)
	_overview_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_overview_marker.add_child(_overview_ring)

	var shaft := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.14
	sm.bottom_radius = 0.28
	sm.height = 5.4
	shaft.mesh = sm
	shaft.material_override = shaft_mat
	shaft.position = Vector3(0.0, 2.9, 0.0)
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_overview_marker.add_child(shaft)

	_overview_arrow = MeshInstance3D.new()
	var am := CylinderMesh.new()
	am.top_radius = 0.95
	am.bottom_radius = 0.03
	am.height = 1.95
	_overview_arrow.mesh = am
	_overview_arrow.material_override = arrow_mat
	_overview_arrow.position = Vector3(0.0, 5.8, 0.0)
	_overview_arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_overview_marker.add_child(_overview_arrow)

# -------------------------------------------------------------------------
# 6 Distinct Blender 5.3 First-Person Tools
# -------------------------------------------------------------------------
func _build_tool_viewmodels() -> void:
	_viewmodel_pivot = Node3D.new()
	_viewmodel_pivot.name = "FPSViewmodel"
	_viewmodel_pivot.position = Vector3(0.22, -0.18, -0.38)
	_viewmodel_pivot.scale = Vector3.ONE * 0.68
	camera.add_child(_viewmodel_pivot)

	var paths: Array[String] = [
		"res://assets/models/tool_0_tweezers.glb",
		"res://assets/models/tool_1_clamp.glb",
		"res://assets/models/tool_2_tape.glb",
		"res://assets/models/tool_3_clipper.glb",
		"res://assets/models/tool_4_vacuum.glb",
		"res://assets/models/tool_5_laser.glb"
	]

	for i in paths.size():
		var holder := Node3D.new()
		holder.name = "ToolModel_%d" % i
		var scene: PackedScene = load(paths[i])
		if scene:
			var inst: Node3D = scene.instantiate()
			holder.add_child(inst)
			if i == 0:
				_tweezer_l = inst.find_child("ProngL", true, false) as Node3D
				_tweezer_r = inst.find_child("ProngR", true, false) as Node3D
			elif i == 4:
				_vacuum_swirl = inst.find_child("SwirlRing", true, false) as Node3D
			elif i == 5:
				_laser_ring = inst.find_child("GoldRing", true, false) as Node3D
		_viewmodel_pivot.add_child(holder)
		_tool_models.append(holder)

func _build_aoe_and_laser_fx() -> void:
	_aoe_ring = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.92
	ring.outer_radius = 1.0
	ring.rings = 28
	ring.ring_segments = 8
	_aoe_ring.mesh = ring
	var ring_mat := StandardMaterial3D.new()
	ring_mat.albedo_color = Color(1.0, 0.95, 0.65, 0.72)
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_aoe_ring.material_override = ring_mat
	_aoe_ring.visible = false
	add_child(_aoe_ring)

	_laser_beam = MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.12
	bm.bottom_radius = 0.28
	bm.height = 1.0
	_laser_beam.mesh = bm
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(1.0, 0.88, 0.36, 0.72)
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_laser_beam.material_override = bmat
	_laser_beam.visible = false
	add_child(_laser_beam)

	_laser_orb = MeshInstance3D.new()
	var om := SphereMesh.new()
	om.radius = 1.05
	om.height = 2.1
	_laser_orb.mesh = om
	var omat := StandardMaterial3D.new()
	omat.albedo_color = Color(0.52, 0.36, 0.95, 0.65)
	omat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	omat.emission_enabled = true
	omat.emission = Color(0.85, 0.72, 1.0)
	omat.emission_energy_multiplier = 1.2
	_laser_orb.material_override = omat
	_laser_orb.visible = false
	add_child(_laser_orb)

func set_tool(tool_id: int) -> void:
	active_tool_id = clampi(tool_id, 0, GameData.TOOLS.size() - 1)
	for i in _tool_models.size():
		_tool_models[i].visible = (i == active_tool_id)
	var accent: Color = GameData.TOOLS[active_tool_id]["accent"]
	var rmat: StandardMaterial3D = _aoe_ring.material_override
	rmat.albedo_color = Color(accent.r, accent.g, accent.b, 0.68)

func set_bag_fill_ratio(ratio: float) -> void:
	if not _bag_hair_pile:
		return
	var r := clampf(ratio, 0.0, 1.0)
	_bag_hair_pile.visible = r > 0.01
	if r > 0.01:
		var sc := lerpf(0.38, 1.25, r)
		_bag_hair_pile.scale = Vector3(sc, sc, sc)

func get_view_mode_name() -> String:
	if zoom_distance < 0.95:
		return "第一人称"
	elif zoom_distance < OVERVIEW_ZOOM_THRESHOLD:
		return "第三人称"
	return "星球全景"

func cycle_view_preset() -> void:
	if target_zoom < 1.2:
		target_zoom = 3.8
	elif target_zoom < 18.0:
		target_zoom = 92.0
	else:
		target_zoom = 0.0

func _unhandled_input(event: InputEvent) -> void:
	if input_locked:
		_is_firing = false
		return

	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		var rel: Vector2 = event.relative
		if is_overview_mode():
			planet_orbit_yaw -= rel.x * MOUSE_SENS
			planet_orbit_pitch = clampf(planet_orbit_pitch + rel.y * MOUSE_SENS, -1.25, 1.25)
		else:
			var yaw_q := Quaternion(surface_up, -rel.x * MOUSE_SENS)
			move_forward = (yaw_q * move_forward).slide(surface_up).normalized()
			look_pitch = clampf(look_pitch - rel.y * MOUSE_SENS, -1.38, 1.38)

	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			var step := 1.2 if target_zoom < 12.0 else 9.0
			target_zoom = maxf(0.0, target_zoom - step)
			if target_zoom < 0.65:
				target_zoom = 0.0
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			var step := 1.5 if target_zoom < 12.0 else 10.0
			target_zoom = minf(115.0, target_zoom + step)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
				if is_overview_mode():
					_is_firing = false
					if event.pressed:
						overview_tool_blocked.emit()
					return
				_is_firing = event.pressed
				if event.pressed and _tool_cooldown <= 0.0:
					_try_fire()

func _process(delta: float) -> void:
	zoom_distance = lerpf(zoom_distance, target_zoom, clampf(delta * 8.5, 0.0, 1.0))

	if is_overview_mode():
		_is_firing = false

	_update_hair_drag(delta)
	if not input_locked:
		_process_spherical_movement(delta)
	_sync_transforms(delta)

	if planet:
		is_near_shop = surface_pos.distance_to(planet.shop_interact_pos) <= 4.4
		is_near_recycle = surface_pos.distance_to(planet.recycle_interact_pos) <= 3.1
		var ch := planet.find_nearest_unopened_chest(surface_pos, 3.8)
		if ch.is_empty():
			near_chest_id = -1
			near_chest_title = ""
			near_chest_tier = ""
			near_chest_blocking = 0
		else:
			near_chest_id = int(ch["id"])
			near_chest_title = str(ch["title"])
			near_chest_tier = str(ch["tier"])
			near_chest_blocking = planet.get_chest_blocking_hairs(near_chest_id)

	_update_targeting()

	_tool_cooldown = maxf(0.0, _tool_cooldown - delta)
	if _is_firing and not input_locked and not is_overview_mode() and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		if _tool_cooldown <= 0.0:
			_try_fire()
	else:
		_laser_beam.visible = false
		_laser_orb.visible = false

	_animate_viewmodel(delta)

func _update_hair_drag(delta: float) -> void:
	if not planet:
		hair_speed_factor = 1.0
		local_hair_count = 0
		return
	_hair_check_timer -= delta
	if _hair_check_timer <= 0.0:
		_hair_check_timer = 0.06
		local_hair_count = planet.count_hairs_near(surface_pos, 1.35)
	# 0 hairs = 100% full speed; dense hair forest = 32% base speed (mitigated by drag reduction or Dev toggle)
	if dev_ignore_hair_drag:
		hair_speed_factor = 1.0
		return
	var raw_penalty := clampf(float(local_hair_count) * 0.058, 0.0, 0.68)
	var eff_penalty := raw_penalty * (1.0 - clampf(hair_drag_reduction, 0.0, 1.0))
	var target_drag := 1.0 - eff_penalty
	hair_speed_factor = lerpf(hair_speed_factor, target_drag, clampf(delta * 7.5, 0.0, 1.0))

func _process_spherical_movement(delta: float) -> void:
	# Spherical jump + late-game Jetpack flight (hold Space in air!)
	var space_pressed := Input.is_action_pressed("jump") and (not is_overview_mode())
	if Input.is_action_just_pressed("jump"):
		try_jump()
		_space_hold_time = 0.0
	if space_pressed:
		_space_hold_time += delta
	else:
		_space_hold_time = 0.0

	is_jetpacking = false
	if jetpack_lv > 0 and space_pressed and jetpack_fuel > 0.02 and (vertical_height > 0.14 or _space_hold_time > 0.17):
		is_jetpacking = true
		jetpack_fuel = maxf(0.0, jetpack_fuel - delta)
		var climb_acc := 24.0 + float(jetpack_lv) * 2.8
		var max_up_v := 6.6 + float(jetpack_lv) * 1.1
		if vertical_height < MAX_JET_HEIGHT:
			vertical_vel = minf(max_up_v, vertical_vel + climb_acc * delta)
		else:
			vertical_vel = lerpf(vertical_vel, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		_jet_fx_timer -= delta
		if _jet_fx_timer <= 0.0:
			_jet_fx_timer = 0.11
			jetpack_thrust_tick.emit(surface_pos + surface_up * maxf(0.25, vertical_height))
	elif jetpack_lv > 0:
		var recharge_rate := (jetpack_max_fuel / 1.75) if vertical_height <= 0.05 else (jetpack_max_fuel * 0.14)
		jetpack_fuel = minf(jetpack_max_fuel, jetpack_fuel + recharge_rate * delta)

	if vertical_height > 0.0 or vertical_vel > 0.0 or is_jetpacking:
		var was_high := vertical_height > 0.22
		vertical_height += vertical_vel * delta
		if not is_jetpacking:
			var eff_grav := GRAVITY * (0.68 if (jetpack_lv > 0 and vertical_vel < 0.0 and space_pressed) else 1.0)
			vertical_vel -= eff_grav * delta
		if vertical_height > MAX_JET_HEIGHT:
			vertical_height = MAX_JET_HEIGHT
			if vertical_vel > 0.0:
				vertical_vel = 0.0
		if vertical_height <= 0.0:
			vertical_height = 0.0
			vertical_vel = 0.0
			_land_squash = 1.0
			if was_high:
				landed_on_scalp.emit(surface_pos)
	_land_squash = maxf(0.0, _land_squash - delta * 6.5)

	var in_vec := Vector2.ZERO
	if Input.is_action_pressed("move_forward"):
		in_vec.y += 1.0
	if Input.is_action_pressed("move_back"):
		in_vec.y -= 1.0
	if Input.is_action_pressed("move_right"):
		in_vec.x += 1.0
	if Input.is_action_pressed("move_left"):
		in_vec.x -= 1.0

	var is_moving := in_vec.length_squared() > 0.01
	is_sprinting = is_moving and Input.is_action_pressed("sprint") and (not is_overview_mode())
	_sprint_blend = lerpf(_sprint_blend, 1.0 if is_sprinting else 0.0, clampf(delta * 9.0, 0.0, 1.0))

	if is_moving:
		in_vec = in_vec.normalized()
		var right := move_forward.cross(surface_up).normalized()
		var move_dir := (move_forward * in_vec.y + right * in_vec.x).normalized()
		var flying_above_hair := jetpack_lv > 0 and vertical_height > 0.35
		var eff_hair_drag := 1.0 if flying_above_hair else hair_speed_factor
		var jet_boost := (1.0 + 0.55 + float(jetpack_lv - 1) * 0.45) if flying_above_hair else 1.0
		var bald_boost := (1.0 + bald_speed_bonus) if (local_hair_count == 0 or flying_above_hair) else 1.0
		var sprint_factor := lerpf(1.0, SPRINT_MULT, _sprint_blend)
		var speed := BASE_MOVE_SPEED * speed_multiplier * eff_hair_drag * bald_boost * sprint_factor * jet_boost
		move_on_sphere(move_dir * speed * delta)

		var stride_rate := 10.5 * clampf(speed_multiplier * hair_speed_factor * sprint_factor, 0.45, 2.8)
		if vertical_height <= 0.06:
			_walk_cycle = fmod(_walk_cycle + delta * stride_rate, TAU)
		_walk_weight = lerpf(_walk_weight, 1.0 if vertical_height <= 0.06 else 0.35, clampf(delta * 10.0, 0.0, 1.0))

		if local_hair_count >= 2 and vertical_height <= 0.25:
			_rustle_timer -= delta
			if _rustle_timer <= 0.0:
				_rustle_timer = 0.28 if is_sprinting else 0.38
				hair_rustle_step.emit()

		if sprint_trample_enabled and is_sprinting and local_hair_count >= 1:
			_trample_timer -= delta
			if _trample_timer <= 0.0:
				_trample_timer = 0.24
				sprint_trample_step.emit(surface_pos)
	else:
		# Keep _walk_cycle frozen and fade _walk_weight smoothly to 0 -> ZERO stop-shake!
		_walk_weight = lerpf(_walk_weight, 0.0, clampf(delta * 10.0, 0.0, 1.0))

func move_on_sphere(tangent_step: Vector3) -> void:
	if tangent_step.length_squared() < 1e-10:
		return
	var old_up := surface_up
	var proposed := (surface_pos + tangent_step).normalized() * PLANET_R
	if planet:
		proposed = planet.resolve_obstacle_collision(proposed, 0.44)
	var new_up := proposed.normalized()
	var transport := Quaternion(old_up, new_up)
	surface_up = new_up
	surface_pos = new_up * PLANET_R
	move_forward = (transport * move_forward).slide(surface_up).normalized()

func _sync_transforms(delta: float) -> void:
	var right := move_forward.cross(surface_up).normalized()
	var player_basis := Basis(right, surface_up, -move_forward)
	var elevated_pos := surface_pos + surface_up * vertical_height

	_body_root.position = elevated_pos
	_body_root.basis = player_basis
	var sq := _land_squash * 0.16
	var stretch := clampf(vertical_vel * 0.025, -0.08, 0.14) if vertical_height > 0.05 else 0.0
	_chibi_worker.scale = Vector3(1.0 + sq - stretch * 0.5, 1.0 - sq + stretch, 1.0 + sq - stretch * 0.5) * 0.52

	var swing := sin(_walk_cycle) * (0.55 + _sprint_blend * 0.25) * _walk_weight
	if _leg_l:
		_leg_l.rotation.x = swing
	if _leg_r:
		_leg_r.rotation.x = -swing
	if _arm_r:
		_arm_r.rotation.x = -0.15 - _tool_recoil * 0.85

	var in_fps := zoom_distance < 0.85
	var in_planet := is_overview_mode()
	_chibi_worker.visible = not in_fps
	_viewmodel_pivot.visible = in_fps

	if _jet_flame_l and _jet_flame_r:
		var show_flame := is_jetpacking and (not in_fps)
		_jet_flame_l.visible = show_flame
		_jet_flame_r.visible = show_flame
		if show_flame:
			var fl_s := 0.85 + 0.35 * sin(Time.get_ticks_msec() * 0.045)
			_jet_flame_l.scale = Vector3(1.0, fl_s, 1.0)
			_jet_flame_r.scale = Vector3(1.0, 1.7 - fl_s, 1.0)

	if _overview_marker:
		_overview_marker.visible = in_planet
		if in_planet:
			var t_s := Time.get_ticks_msec() * 0.001
			var m_scale := clampf(zoom_distance / 42.0, 0.95, 2.65)
			_overview_marker.scale = Vector3.ONE * m_scale
			if _overview_ring:
				var rp := 1.0 + 0.14 * sin(t_s * 4.5)
				_overview_ring.scale = Vector3(rp, 1.0, rp)
			if _overview_arrow:
				_overview_arrow.position.y = 5.7 + sin(t_s * 5.2) * 0.65
				_overview_arrow.rotation.y = t_s * 2.4

	# Subtle crisp FOV boost while sprinting or jetpacking in FPS/3rd-person
	var jet_fov := 7.0 if (is_jetpacking and not in_planet) else 0.0
	var target_fov := 74.0 + (_sprint_blend * 5.0 if not in_planet else 0.0) + jet_fov
	camera.fov = lerpf(camera.fov, target_fov, clampf(delta * 8.0, 0.0, 1.0)) if delta > 0.0 else 74.0

	# Rock-steady camera height riding smoothly with spherical jump (ZERO walk-bob stop shake!)
	var eye_pos := elevated_pos + surface_up * EYE_HEIGHT

	if in_fps:
		var look_basis := player_basis * Basis(Vector3.RIGHT, look_pitch)
		camera.global_position = eye_pos
		camera.global_basis = look_basis
	elif not in_planet:
		var t_cam := clampf((zoom_distance - 0.85) / (OVERVIEW_ZOOM_THRESHOLD - 0.85), 0.0, 1.0)
		var back_dist := lerpf(1.6, 13.5, t_cam)
		var up_dist := lerpf(0.9, 8.8, t_cam)
		var cam_pos := eye_pos - move_forward * back_dist + surface_up * up_dist
		var look_target := elevated_pos + surface_up * 0.72 + move_forward * (1.8 - t_cam * 1.0)
		camera.global_position = cam_pos
		camera.look_at(look_target, surface_up)
	else:
		var orbit_r := PLANET_R + zoom_distance * 1.05
		var cp := cos(planet_orbit_pitch)
		var cam_dir := Vector3(cp * sin(planet_orbit_yaw), sin(planet_orbit_pitch), cp * cos(planet_orbit_yaw)).normalized()
		var target_pos := cam_dir * orbit_r
		camera.global_position = camera.global_position.lerp(target_pos, clampf(delta * 9.0, 0.0, 1.0)) if delta > 0.0 else target_pos
		camera.look_at(Vector3.ZERO, Vector3.UP)

func _raycast_scalp(max_dist: float) -> Dictionary:
	var ro := camera.global_position
	var rd := -camera.global_basis.z.normalized()
	var hit := _intersect_sphere(ro, rd, PLANET_R)
	if hit["hit"] and hit["t"] <= max_dist:
		return hit
	# Catch towering 3m hair trunks when looking horizontally forward in FPS
	if zoom_distance < 1.0:
		for canopy_h in [0.85, 1.75]:
			var canopy := _intersect_sphere(ro, rd, PLANET_R + canopy_h)
			if canopy["hit"] and canopy["t"] <= max_dist:
				canopy["pos"] = canopy["pos"].normalized() * PLANET_R
				return canopy
		var sample_p := (ro + rd * minf(2.6, max_dist)).normalized() * PLANET_R
		if sample_p.distance_to(surface_pos) <= max_dist + 1.2:
			return {"hit": true, "pos": sample_p, "t": 2.6}
	return {"hit": false, "pos": Vector3.ZERO, "t": INF}

func _intersect_sphere(ro: Vector3, rd: Vector3, r: float) -> Dictionary:
	var b := ro.dot(rd)
	var c := ro.dot(ro) - r * r
	var disc := b * b - c
	if disc < 0.0:
		return {"hit": false, "pos": Vector3.ZERO, "t": INF}
	var sqrt_d := sqrt(disc)
	var t := -b - sqrt_d
	if t < 0.12:
		t = -b + sqrt_d
	if t < 0.12:
		return {"hit": false, "pos": Vector3.ZERO, "t": INF}
	return {"hit": true, "pos": ro + rd * t, "t": t}

func _update_targeting() -> void:
	if not planet:
		return

	# Highest Planet Overview mode: strictly NO tool targeting or plucking!
	if is_overview_mode():
		_has_aim_hit = false
		planet.set_hovered_hair(-1)
		_aoe_ring.visible = false
		_laser_beam.visible = false
		_laser_orb.visible = false
		hover_info_changed.emit({"valid": false, "overview": true})
		return

	var tool_cfg: Dictionary = GameData.TOOLS[active_tool_id]
	var max_range: float = float(tool_cfg["range"]) * (1.0 + (reach_multiplier - 1.0) * 0.45)
	if zoom_distance >= 0.95:
		max_range += zoom_distance

	var hit := _raycast_scalp(max_range)
	_has_aim_hit = hit["hit"]
	if not _has_aim_hit:
		planet.set_hovered_hair(-1)
		_aoe_ring.visible = false
		hover_info_changed.emit({"valid": false, "overview": false})
		return

	_last_aim_pos = hit["pos"]
	var eff_radius: float = float(tool_cfg["radius"]) * reach_multiplier

	var nearest := planet.find_nearest_hair(_last_aim_pos, maxf(eff_radius, 0.95))
	planet.set_hovered_hair(nearest)
	var info := planet.get_hair_info(nearest)
	info["overview"] = false
	hover_info_changed.emit(info)

	if active_tool_id >= 1 and not input_locked:
		var n := _last_aim_pos.normalized()
		var ref := Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.FORWARD
		var rx := ref.cross(n).normalized()
		var rz := n.cross(rx).normalized()
		_aoe_ring.visible = true
		_aoe_ring.global_position = _last_aim_pos + n * 0.10
		_aoe_ring.global_basis = Basis(rx, n, rz)
		_aoe_ring.scale = Vector3(eff_radius, 1.0, eff_radius)
	else:
		_aoe_ring.visible = false

func _try_fire() -> void:
	if is_overview_mode():
		_is_firing = false
		return

	if not _has_aim_hit:
		if active_tool_id >= 3:
			_last_aim_pos = (surface_pos + move_forward * 2.8).normalized() * PLANET_R
			_has_aim_hit = true
		else:
			return

	var tool_cfg: Dictionary = GameData.TOOLS[active_tool_id]
	var base_cd: float = float(tool_cfg["cooldown"])
	_tool_cooldown = maxf(0.04, base_cd / maxf(0.5, attack_speed_multiplier))
	_tool_recoil = 1.0

	var pull_origin := surface_pos + surface_up * (vertical_height + 0.42)
	pluck_requested.emit(_last_aim_pos, pull_origin, active_tool_id)

	if active_tool_id == 5:
		var beam_from := _viewmodel_pivot.global_position if zoom_distance < 0.85 else pull_origin
		_update_laser_fx(beam_from, _last_aim_pos)

func _update_laser_fx(from_pos: Vector3, to_pos: Vector3) -> void:
	var diff := to_pos - from_pos
	var dist := diff.length()
	if dist < 0.2:
		return
	_laser_beam.visible = true
	_laser_beam.global_position = from_pos + diff * 0.5
	var up_dir := diff.normalized()
	var ref := Vector3.UP if absf(up_dir.y) < 0.95 else Vector3.RIGHT
	var rx := ref.cross(up_dir).normalized()
	var rz := up_dir.cross(rx).normalized()
	_laser_beam.global_basis = Basis(rx, up_dir, rz)
	_laser_beam.scale = Vector3(1.0, dist, 1.0)

	_laser_orb.visible = true
	_laser_orb.global_position = to_pos + to_pos.normalized() * 0.85

func _animate_viewmodel(delta: float) -> void:
	_tool_recoil = lerpf(_tool_recoil, 0.0, clampf(delta * 13.0, 0.0, 1.0))
	var base_pos := Vector3(0.22, -0.18, -0.38)
	var sway_x := cos(_walk_cycle) * 0.008 * _walk_weight
	var sway_y := absf(sin(_walk_cycle)) * 0.010 * _walk_weight
	var offset := Vector3(sway_x, -sway_y, 0.0)
	var rot := Vector3.ZERO

	match active_tool_id:
		0:
			offset.z += _tool_recoil * 0.10
			offset.y += _tool_recoil * 0.045
			rot.x = _tool_recoil * 0.22
			var pinch := _tool_recoil * 0.14
			if _tweezer_l:
				_tweezer_l.rotation.y = -pinch
			if _tweezer_r:
				_tweezer_r.rotation.y = pinch
		1:
			offset.z += _tool_recoil * 0.12
			offset.y += _tool_recoil * 0.07
			rot.x = _tool_recoil * 0.34
		2:
			offset.y += sin(_tool_recoil * PI) * 0.12
			rot.x = _tool_recoil * 0.45
		3:
			if _is_firing:
				var vib := sin(Time.get_ticks_msec() * 0.085) * 0.010
				offset.x += vib
				offset.y += cos(Time.get_ticks_msec() * 0.095) * 0.008
				offset.z -= 0.035
		4:
			if _vacuum_swirl:
				if _is_firing:
					offset.z -= 0.04 + sin(Time.get_ticks_msec() * 0.04) * 0.012
					_vacuum_swirl.rotate_z(delta * 16.0)
					_vacuum_swirl.scale = Vector3.ONE * (1.15 + 0.18 * sin(Time.get_ticks_msec() * 0.03))
				else:
					_vacuum_swirl.rotate_z(delta * 3.0)
					_vacuum_swirl.scale = Vector3.ONE * 0.85
		5:
			offset.z += _tool_recoil * 0.06
			if _laser_ring:
				_laser_ring.rotate_z(delta * (10.0 if _is_firing else 2.2))
			if _is_firing:
				_laser_orb.rotate_y(delta * 9.0)
				_laser_orb.scale = Vector3.ONE * (1.0 + 0.25 * sin(Time.get_ticks_msec() * 0.025))

	_viewmodel_pivot.position = base_pos + offset
	_viewmodel_pivot.rotation = rot
