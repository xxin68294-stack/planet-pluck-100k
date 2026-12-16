class_name HelpersManager
extends Node3D

signal auto_plucked(count: int, golden: int, world_pos: Vector3, source: String)
signal helper_delivered(count: int, coins_gained: int, source: String)

const PLANET_R: float = GameData.PLANET_RADIUS
const FLEA_HOP_DIST: float = 6.8 # Fixed surface hop stride (meters); far fleas take multiple hops home!
const FLEA_STRIKE_RADIUS: float = 2.8

var planet: HairPlanet

# Synced from GameMain so helper-plucked hair value matches current coin_mult & golden mult
var coin_mult_ref: float = 1.0
var golden_coin_mult_ref: int = 6

# Tuned so 1 base Flea cleanly plucks ~1 Zone-0 hair/sec when idle, AND prioritizes hauling player drops!
var flea_damage: float = 10.0
var flea_targets: int = 1
var flea_carry_cap: int = 4
var flea_speed_mult: float = 1.0
var flea_double_hop_chance: float = 0.0

var drone_damage: float = 80.0
var drone_targets: int = 5
var drone_carry_cap: int = 18
var drone_radius: float = 4.6
var helper_crit_chance: float = 0.0

var fleas: Array[Dictionary] = []
var drones: Array[Dictionary] = []

var _rng := RandomNumberGenerator.new()
var _flea_scene: PackedScene
var _drone_scene: PackedScene
var _drop_scene: PackedScene
var _beam_mat: StandardMaterial3D
var _next_claimer_id: int = 100

func _ready() -> void:
	_rng.seed = 9001
	_flea_scene = load("res://assets/models/flea_helper.glb")
	_drone_scene = load("res://assets/models/drone_helper.glb")
	_drop_scene = load("res://assets/models/hair_drop.glb")

	_beam_mat = StandardMaterial3D.new()
	_beam_mat.albedo_color = Color(1.0, 0.88, 0.42, 0.56)
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

func clear_all_helpers() -> void:
	for f in fleas:
		if planet:
			planet.release_drop_claim(int(f["claimer_id"]))
		if is_instance_valid(f["node"]):
			f["node"].queue_free()
	fleas.clear()
	for d in drones:
		if planet:
			planet.release_drop_claim(int(d["claimer_id"]))
		if is_instance_valid(d["node"]):
			d["node"].queue_free()
	drones.clear()

func trigger_sync_surge() -> void:
	for f in fleas:
		f["wait"] = minf(float(f["wait"]), 0.02)
	for d in drones:
		d["fire_cd"] = minf(float(d["fire_cd"]), 0.05)

func _compute_plucked_coins(base_coins: int, gold_base_coins: int) -> int:
	var raw := base_coins + gold_base_coins * golden_coin_mult_ref
	return maxi(1, int(round(float(raw) * coin_mult_ref)))

func _add_helper_cargo(h: Dictionary, count: int, coins: int, is_gold: bool, cap: int, overflow_pos: Vector3, base_vis_scale: float) -> void:
	if count <= 0:
		return
	var cur := int(h["carry_count"])
	var space := maxi(0, cap - cur)
	var take := mini(count, space)
	if take > 0:
		var take_coins := coins if take == count else maxi(1, int(round(float(coins) * (float(take) / float(count)))))
		take_coins = mini(take_coins, coins)
		h["carry_count"] = cur + take
		h["carry_coins"] = int(h["carry_coins"]) + take_coins
		h["carry_gold"] = bool(h["carry_gold"]) or is_gold
		var cvis: Node3D = h["carry_vis"]
		if is_instance_valid(cvis):
			cvis.visible = true
			var fill_r := clampf(float(int(h["carry_count"])) / float(maxi(1, cap)), 0.15, 1.0)
			cvis.scale = Vector3.ONE * (base_vis_scale * lerpf(0.65, 1.15, fill_r))
		var extra := count - take
		if extra > 0 and planet:
			var extra_coins := maxi(1, coins - take_coins)
			planet.spawn_hair_drop(overflow_pos, extra, extra_coins, is_gold)
	elif planet:
		planet.spawn_hair_drop(overflow_pos, count, coins, is_gold)

# -------------------------------------------------------------------------
# Spawn Cute Blender 5.3 Q-Version Mini Flea (Cooperative Hauler + Plucker!)
# -------------------------------------------------------------------------
func add_flea(spawn_near: Vector3 = Vector3(0.0, PLANET_R, 0.0)) -> void:
	var root := Node3D.new()
	root.name = "MiniFlea_%d" % fleas.size()
	root.scale = Vector3.ONE * 0.86

	if _flea_scene:
		var vis: Node3D = _flea_scene.instantiate()
		root.add_child(vis)

	var carry_vis := Node3D.new()
	carry_vis.name = "CarryBundle"
	carry_vis.position = Vector3(0.0, 0.52, -0.05)
	carry_vis.scale = Vector3.ONE * 0.65
	carry_vis.visible = false
	if _drop_scene:
		carry_vis.add_child(_drop_scene.instantiate())
	root.add_child(carry_vis)

	add_child(root)

	var dir := (spawn_near.normalized() + Vector3(_rng.randf_range(-0.14, 0.14), _rng.randf_range(-0.06, 0.14), _rng.randf_range(-0.14, 0.14))).normalized()
	var cid := _next_claimer_id
	_next_claimer_id += 1
	var flea_data := {
		"node": root,
		"carry_vis": carry_vis,
		"claimer_id": cid,
		"state": "pluck", # "seek_drop" | "return_base" | "pluck"
		"target_drop_id": -1,
		"carry_count": 0,
		"carry_coins": 0,
		"carry_gold": false,
		"start_dir": dir,
		"end_dir": dir,
		"t": 1.0,
		"hop_dur": _rng.randf_range(0.62, 0.72),
		"wait": _rng.randf_range(0.14, 0.24),
		"jump_h": _rng.randf_range(1.6, 2.6),
		"squash": 0.0
	}
	root.position = dir * PLANET_R
	fleas.append(flea_data)

# -------------------------------------------------------------------------
# Spawn Sleek Blender 5.3 Orbiting Drone Robot (Cooperative Hauler + Plucker!)
# -------------------------------------------------------------------------
func add_drone() -> void:
	var root := Node3D.new()
	root.name = "PluckDrone_%d" % drones.size()
	root.scale = Vector3.ONE * 1.42

	var rotors: Array[Node3D] = []
	if _drone_scene:
		var vis: Node3D = _drone_scene.instantiate()
		root.add_child(vis)
		for k in 4:
			var r := vis.find_child("Rotor_%d" % k, true, false) as Node3D
			if r:
				rotors.append(r)

	var carry_vis := Node3D.new()
	carry_vis.name = "CarryBundle"
	carry_vis.position = Vector3(0.0, -0.78, 0.0)
	carry_vis.scale = Vector3.ONE * 0.82
	carry_vis.visible = false
	if _drop_scene:
		carry_vis.add_child(_drop_scene.instantiate())
	root.add_child(carry_vis)

	var beam := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.18
	bm.bottom_radius = 0.95
	bm.height = 6.2
	beam.mesh = bm
	beam.material_override = _beam_mat
	beam.position = Vector3(0.0, -3.5, 0.0)
	beam.visible = false
	root.add_child(beam)

	add_child(root)

	var start_dir := Vector3(_rng.randf_range(-0.45, 0.45), 1.0, _rng.randf_range(-0.45, 0.45)).normalized()
	var alt := PLANET_R + _rng.randf_range(6.4, 8.2)
	root.position = start_dir * alt
	var cid := _next_claimer_id
	_next_claimer_id += 1

	drones.append({
		"node": root,
		"rotors": rotors,
		"beam": beam,
		"carry_vis": carry_vis,
		"claimer_id": cid,
		"state": "pluck", # "seek_drop" | "return_base" | "pluck"
		"target_drop_id": -1,
		"carry_count": 0,
		"carry_coins": 0,
		"carry_gold": false,
		"dir": start_dir,
		"target_dir": start_dir,
		"retarget_cd": 0.05,
		"alt": alt,
		"cruise_speed": _rng.randf_range(0.32, 0.42),
		"fire_cd": _rng.randf_range(0.14, 0.34),
		"beam_timer": 0.0
	})

func _process(delta: float) -> void:
	if not planet:
		return
	_update_fleas(delta)
	_update_drones(delta)

func _update_fleas(delta: float) -> void:
	var rec_pos := planet.recycle_interact_pos
	for f in fleas:
		var node: Node3D = f["node"]
		f["squash"] = maxf(0.0, float(f["squash"]) - delta * 6.0)
		var sq: float = float(f["squash"])
		node.scale = Vector3(1.0 + sq * 0.35, 1.0 - sq * 0.32, 1.0 + sq * 0.35) * 0.86

		if float(f["wait"]) > 0.0:
			f["wait"] = float(f["wait"]) - delta * flea_speed_mult
			if float(f["wait"]) <= 0.0:
				_start_next_flea_hop(f)
			continue

		f["t"] = float(f["t"]) + (delta * flea_speed_mult) / float(f["hop_dur"])
		var t := clampf(float(f["t"]), 0.0, 1.0)
		var start_d: Vector3 = f["start_dir"]
		var end_d: Vector3 = f["end_dir"]
		var dir: Vector3 = start_d.lerp(end_d, t).normalized()
		var arc_h: float = sin(t * PI) * float(f["jump_h"])
		node.position = dir * (PLANET_R + arc_h)

		var move_tan: Vector3 = (end_d - start_d).slide(dir)
		if move_tan.length_squared() > 0.0001:
			var fwd: Vector3 = move_tan.normalized()
			var right: Vector3 = fwd.cross(dir).normalized()
			node.basis = Basis(right, dir, -fwd)

		if t >= 1.0:
			f["squash"] = 1.0
			var land_pos: Vector3 = end_d * PLANET_R
			var state: String = str(f["state"])

			if state == "return_base":
				if land_pos.distance_to(rec_pos) <= 3.8:
					var cnt: int = int(f["carry_count"])
					var cval: int = int(f["carry_coins"])
					var is_g: bool = bool(f["carry_gold"])
					f["carry_count"] = 0
					f["carry_coins"] = 0
					f["carry_gold"] = false
					f["state"] = "pluck"
					(f["carry_vis"] as Node3D).visible = false
					if cnt > 0:
						planet.spawn_transfer_arc(land_pos + end_d * 0.7, planet.recycle_hopper_pos, is_g)
						planet.trigger_recycle_bounce()
						planet.spawn_coin_burst(planet.recycle_hopper_pos, mini(6, 2 + cnt))
						helper_delivered.emit(cnt, cval, "flea")
					f["wait"] = 0.12
				else:
					# Still en route from far away -> chain another hop right away!
					f["wait"] = 0.03
			elif state == "seek_drop":
				var did: int = int(f["target_drop_id"])
				var dpos := planet.get_drop_pos(did)
				if dpos.length_squared() < 1.0:
					# Drop was already picked up by player or another helper
					f["target_drop_id"] = -1
					f["wait"] = 0.05
				elif land_pos.distance_to(dpos) <= 3.2:
					var space := maxi(1, flea_carry_cap - int(f["carry_count"]))
					var taken := planet.take_from_drop(did, space)
					f["target_drop_id"] = -1
					if int(taken["count"]) > 0:
						_add_helper_cargo(f, int(taken["count"]), int(taken["coins"]), bool(taken["is_gold"]), flea_carry_cap, taken["pos"], 0.65)
						var empty_world := planet.remaining_hairs == 0 and planet.dropped_hairs.is_empty()
						if int(f["carry_count"]) >= flea_carry_cap or empty_world:
							f["state"] = "return_base"
						f["wait"] = 0.08
					else:
						f["wait"] = 0.05
				else:
					# Multi-hop toward far drop
					f["wait"] = 0.04
			else:
				# Overflow AoE pluck: leftover damage cascades onto neighboring hairs (e.g. 20 dmg = 2x 10-HP hairs!)
				var dmg := flea_damage * (2.0 if (helper_crit_chance > 0.0 and _rng.randf() < helper_crit_chance) else 1.0)
				var res := planet.damage_overflow_in_radius(land_pos, FLEA_STRIKE_RADIUS, dmg, "flea", Vector3.ZERO, 3, 24)
				if int(res["count"]) > 0:
					auto_plucked.emit(res["count"], res["golden"], res["center"], "flea")
					var gained := _compute_plucked_coins(int(res["base_coins"]), int(res["golden_base_coins"]))
					_add_helper_cargo(f, int(res["count"]), gained, int(res["golden"]) > 0, flea_carry_cap, res["center"], 0.65)
					var empty_world := planet.remaining_hairs == 0 and planet.dropped_hairs.is_empty()
					if int(f["carry_count"]) >= flea_carry_cap or empty_world:
						f["state"] = "return_base"
					if flea_double_hop_chance > 0.0 and _rng.randf() < flea_double_hop_chance:
						f["wait"] = 0.04
					else:
						f["wait"] = _rng.randf_range(0.12, 0.20)
				else:
					f["wait"] = _rng.randf_range(0.16, 0.24)

func _hop_toward(f: Dictionary, start_d: Vector3, target_pos: Vector3, max_hop_meters: float, dur_min: float, dur_max: float) -> void:
	var target_dir := target_pos.normalized()
	var ang := start_d.angle_to(target_dir)
	var max_step := max_hop_meters / PLANET_R
	if ang <= max_step or ang < 1e-4:
		f["end_dir"] = target_dir
	else:
		# Rock-solid geodesic quaternion rotation (never stalls even from opposite pole of planet!)
		var axis := start_d.cross(target_dir)
		if axis.length_squared() < 1e-8:
			var ref := Vector3.RIGHT if absf(start_d.x) < 0.9 else Vector3.FORWARD
			axis = start_d.cross(ref)
		axis = axis.normalized()
		f["end_dir"] = (Quaternion(axis, max_step) * start_d).normalized()
	f["t"] = 0.0
	var frac := clampf(minf(ang, max_step) / maxf(0.01, max_step), 0.45, 1.0)
	f["hop_dur"] = _rng.randf_range(dur_min, dur_max) * frac

func _start_next_flea_hop(f: Dictionary) -> void:
	var start_d: Vector3 = f["end_dir"]
	f["start_dir"] = start_d
	var cur_pos: Vector3 = start_d * PLANET_R
	var cid: int = int(f["claimer_id"])
	var carry := int(f["carry_count"])
	var empty_world := planet.remaining_hairs == 0 and planet.dropped_hairs.is_empty()

	# Priority 0: Return to Base Recycling Station ONLY once full (or planet cleared), multi-hopping cleanly from ANY distance!
	if str(f["state"]) == "return_base" or carry >= flea_carry_cap or (carry > 0 and empty_world):
		f["state"] = "return_base"
		f["target_drop_id"] = -1
		planet.release_drop_claim(cid)
		_hop_toward(f, start_d, planet.recycle_interact_pos, FLEA_HOP_DIST, 0.34, 0.42)
		return

	# Priority 1: Check for dropped hairs on the scalp to fill remaining capacity!
	var drop_hit := planet.find_best_drop_for_helper(cur_pos, cid)
	if bool(drop_hit.get("found", false)):
		f["state"] = "seek_drop"
		f["target_drop_id"] = int(drop_hit["id"])
		_hop_toward(f, start_d, drop_hit["pos"], FLEA_HOP_DIST, 0.40, 0.48)
		return

	# Priority 2: No drops left -> autonomously pluck standing hair until full!
	f["state"] = "pluck"
	f["target_drop_id"] = -1
	var target_pos := planet.find_target_hair_for_helper(cur_pos, 18.0, flea_damage * 2.2)
	if target_pos.length_squared() < 1.0:
		var rand_step: Vector3 = (start_d + Vector3(_rng.randf_range(-0.14, 0.14), _rng.randf_range(-0.08, 0.14), _rng.randf_range(-0.14, 0.14))).normalized()
		f["end_dir"] = rand_step
		f["t"] = 0.0
		f["hop_dur"] = _rng.randf_range(0.50, 0.62)
	else:
		_hop_toward(f, start_d, target_pos, FLEA_HOP_DIST, 0.48, 0.58)

func _update_drones(delta: float) -> void:
	var rec_dir := planet.recycle_interact_pos.normalized()
	for d in drones:
		var node: Node3D = d["node"]
		var cur_dir: Vector3 = d["dir"]
		var target_dir: Vector3 = d["target_dir"]
		var cid: int = int(d["claimer_id"])
		var state: String = str(d["state"])

		# Retarget logic: Priority 0 return ONLY when FULL (or planet cleared) -> Priority 1 haul drops -> Priority 2 pluck!
		d["retarget_cd"] = float(d["retarget_cd"]) - delta
		var ang_to_target := cur_dir.angle_to(target_dir)
		var empty_world := planet.remaining_hairs == 0 and planet.dropped_hairs.is_empty()

		if int(d["carry_count"]) >= drone_carry_cap or (int(d["carry_count"]) > 0 and (state == "return_base" or empty_world)):
			state = "return_base"
			d["state"] = "return_base"
			target_dir = rec_dir
			d["target_dir"] = target_dir
			ang_to_target = cur_dir.angle_to(target_dir)
		elif float(d["retarget_cd"]) <= 0.0 or ang_to_target < 0.04:
			var drop_hit := planet.find_best_drop_for_helper(cur_dir * PLANET_R, cid)
			if bool(drop_hit.get("found", false)):
				state = "seek_drop"
				d["state"] = "seek_drop"
				d["target_drop_id"] = int(drop_hit["id"])
				target_dir = (drop_hit["pos"] as Vector3).normalized()
				d["target_dir"] = target_dir
				d["retarget_cd"] = 0.8
			else:
				state = "pluck"
				d["state"] = "pluck"
				d["target_drop_id"] = -1
				var patch := planet.find_target_hair_for_helper(cur_dir * PLANET_R, 26.0, drone_damage * 4.5)
				if patch.length_squared() > 1.0:
					target_dir = patch.normalized()
					d["target_dir"] = target_dir
				d["retarget_cd"] = 1.2
			ang_to_target = cur_dir.angle_to(target_dir)

		var speed_boost := 1.45 if (state == "return_base" or state == "seek_drop") else 1.0
		var step_ang: float = float(d["cruise_speed"]) * speed_boost * delta
		var next_dir: Vector3 = cur_dir
		if ang_to_target > 0.005:
			var frac := minf(1.0, step_ang / ang_to_target)
			next_dir = cur_dir.slerp(target_dir, frac).normalized()
		d["dir"] = next_dir

		var alt: float = float(d["alt"])
		var hover_bob := sin(Time.get_ticks_msec() * 0.004 + alt) * 0.25
		node.position = next_dir * (alt + hover_bob)

		var tan_vel: Vector3 = (target_dir - next_dir).slide(next_dir)
		var fwd: Vector3 = tan_vel.normalized() if tan_vel.length_squared() > 0.0001 else Vector3.FORWARD.slide(next_dir).normalized()
		if fwd.length_squared() < 0.0001:
			fwd = Vector3.RIGHT.slide(next_dir).normalized()
		var right: Vector3 = fwd.cross(next_dir).normalized()
		node.basis = Basis(right, next_dir, -fwd)

		for rotor in d["rotors"]:
			rotor.rotate_y(delta * 28.0)

		if float(d["beam_timer"]) > 0.0:
			d["beam_timer"] = float(d["beam_timer"]) - delta
			d["beam"].visible = float(d["beam_timer"]) > 0.0

		if state == "return_base":
			if next_dir.angle_to(rec_dir) <= 0.09:
				var cnt: int = int(d["carry_count"])
				var cval: int = int(d["carry_coins"])
				var is_g: bool = bool(d["carry_gold"])
				d["carry_count"] = 0
				d["carry_coins"] = 0
				d["carry_gold"] = false
				(d["carry_vis"] as Node3D).visible = false
				d["beam_timer"] = 0.22
				d["beam"].visible = true
				d["state"] = "pluck"
				d["retarget_cd"] = 0.05
				if cnt > 0:
					planet.spawn_transfer_arc(node.position, planet.recycle_hopper_pos, is_g)
					planet.trigger_recycle_bounce()
					planet.spawn_coin_burst(planet.recycle_hopper_pos, mini(10, 3 + cnt / 2))
					helper_delivered.emit(cnt, cval, "drone")
			continue

		if state == "seek_drop":
			var did: int = int(d["target_drop_id"])
			var dpos := planet.get_drop_pos(did)
			if dpos.length_squared() < 1.0:
				d["target_drop_id"] = -1
				d["retarget_cd"] = 0.02
				continue
			if next_dir.angle_to(dpos.normalized()) <= 0.085:
				var space := maxi(1, drone_carry_cap - int(d["carry_count"]))
				var taken := planet.take_from_drop(did, space)
				d["target_drop_id"] = -1
				if int(taken["count"]) > 0:
					_add_helper_cargo(d, int(taken["count"]), int(taken["coins"]), bool(taken["is_gold"]), drone_carry_cap, taken["pos"], 0.82)
					d["beam_timer"] = 0.22
					d["beam"].visible = true
					planet.spawn_transfer_arc(taken["pos"], node.position, bool(taken["is_gold"]))
					if int(d["carry_count"]) >= drone_carry_cap or (planet.remaining_hairs == 0 and planet.dropped_hairs.is_empty()):
						d["state"] = "return_base"
						d["target_dir"] = rec_dir
					else:
						d["retarget_cd"] = 0.04
				else:
					d["retarget_cd"] = 0.02
			continue

		# State == "pluck": Overflow AoE plucking until Drone cargo is FULL!
		d["fire_cd"] = float(d["fire_cd"]) - delta
		if float(d["fire_cd"]) <= 0.0:
			d["fire_cd"] = 0.36
			var ground_pos := next_dir * PLANET_R
			var dmg := drone_damage * (2.0 if (helper_crit_chance > 0.0 and _rng.randf() < helper_crit_chance) else 1.0)
			var res := planet.damage_overflow_in_radius(ground_pos, drone_radius, dmg, "laser", node.position, 4, 48)
			if int(res["count"]) == 0 and int(res["tugged"]) == 0 and planet.remaining_hairs > 0:
				var fallback := planet.find_target_hair_for_helper(ground_pos, 26.0, drone_damage * 4.5)
				if fallback.length_squared() > 1.0:
					d["target_dir"] = fallback.normalized()
					res = planet.damage_overflow_in_radius(fallback, drone_radius, dmg, "laser", node.position, 3, 48)
			if int(res["count"]) > 0 or int(res["tugged"]) > 0:
				d["beam_timer"] = 0.20
				d["beam"].visible = true
			if int(res["count"]) > 0:
				auto_plucked.emit(res["count"], res["golden"], res["center"], "drone")
				var gained := _compute_plucked_coins(int(res["base_coins"]), int(res["golden_base_coins"]))
				_add_helper_cargo(d, int(res["count"]), gained, int(res["golden"]) > 0, drone_carry_cap, res["center"], 0.82)
				if int(d["carry_count"]) >= drone_carry_cap or (planet.remaining_hairs == 0 and planet.dropped_hairs.is_empty()):
					d["state"] = "return_base"
					d["target_dir"] = rec_dir
