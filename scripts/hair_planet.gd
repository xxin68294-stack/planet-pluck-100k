class_name HairPlanet
extends Node3D

const RADIUS: float = GameData.PLANET_RADIUS
const BASE_CLEAR_R: float = GameData.BASE_CLEAR_RADIUS
const FACE_SCALE: float = RADIUS / 22.0
const TOTAL_HAIRS: int = GameData.TOTAL_HAIRS
const CHUNK_AZ: int = 6
const CHUNK_EL: int = 4
const CHUNK_COUNT: int = CHUNK_AZ * CHUNK_EL
const GRID_LAT: int = 36
const GRID_LON: int = 72
const GRID_SIZE: int = GRID_LAT * GRID_LON

var remaining_hairs: int = TOTAL_HAIRS
var plucked_hairs: int = 0
var shop_interact_pos: Vector3 = Vector3.ZERO
var recycle_interact_pos: Vector3 = Vector3.ZERO
var recycle_hopper_pos: Vector3 = Vector3.ZERO
var base_spawn_pos: Vector3 = Vector3.ZERO

var _scalp_mat: ShaderMaterial
var _hair_mat: ShaderMaterial
var _hair_mesh: Mesh
var _root_bulb_scene: PackedScene
var _drop_scene: PackedScene

# Solid shop booth & recycling station colliders (OBB in local space)
var _shop_node: Node3D
var _shop_half_extents: Vector3 = Vector3(1.66, 2.5, 0.90)
var _recycle_node: Node3D
var _recycle_half_extents: Vector3 = Vector3(1.18, 2.2, 0.96)
var _recycle_fan: Node3D
var _recycle_pad_mat: StandardMaterial3D
var _recycle_bounce: float = 0.0
var _shopkeeper: Node3D
var _shopkeeper_arm: Node3D
var _sleep_bubble: MeshInstance3D
var _shop_pad_mat: StandardMaterial3D
var _motes_root: Node3D
var _sun_motes: Array[Dictionary] = []

# Highlighted Dropped Hair Bundles on the scalp surface (picked up by Player or Helpers!)
var _drop_root: Node3D
var _drop_halo_mesh: TorusMesh
var _drop_halo_mat: StandardMaterial3D
var _drop_gold_halo_mat: StandardMaterial3D
var _drop_shadow_mesh: CylinderMesh
var _drop_shadow_mat: StandardMaterial3D
var _drop_gold_override_mat: StandardMaterial3D
var dropped_hairs: Array[Dictionary] = []
var _next_drop_id: int = 1

# 5 Hair-Forest Treasure Chests hidden across the scalp biomes (must clear surrounding hairs to unseal!)
const CHEST_SEAL_RADIUS: float = 2.25
var _chest_root: Node3D
var chests: Array[Dictionary] = []
var _chest_half_extents: Vector3 = Vector3(0.46, 0.9, 0.34)
var _chest_seal_check_cd: float = 0.0

# Per-hair parallel packed arrays (length = TOTAL_HAIRS)
var _hair_pos: PackedVector3Array
var _hair_alive: PackedByteArray
var _hair_golden: PackedByteArray
var _hair_zone: PackedByteArray
var _hair_hp: PackedFloat32Array
var _hair_max_hp: PackedFloat32Array
var _hair_chunk: PackedByteArray
var _hair_local_idx: PackedInt32Array
var _hair_cell: PackedInt32Array
var _hair_phase: PackedFloat32Array
var _hair_scale: PackedFloat32Array

var _chunks: Array[MultiMeshInstance3D] = []
var _cell_buckets: Array = []
var _non_empty_cells: Array[int] = []
var _cell_pos_in_active: PackedInt32Array

var _hovered_hair: int = -1
var _clouds_root: Node3D
var _beacon_balloon: Node3D
var _zzz_labels: Array[Node3D] = []
var _zzz_phases: PackedFloat32Array = PackedFloat32Array()

# Pooled 3D FX
var _pluck_fx_pool: Array[Dictionary] = []
var _pluck_fx_cursor: int = 0
var _puff_pool: Array[Dictionary] = []
var _puff_cursor: int = 0
var _transfer_pool: Array[Dictionary] = []
var _transfer_cursor: int = 0
var _coin_pool: Array[Dictionary] = []
var _coin_cursor: int = 0
var _rng := RandomNumberGenerator.new()

const ZERO_XFORM := Transform3D(Basis(Vector3(0.0001, 0.0, 0.0), Vector3(0.0, 0.0001, 0.0), Vector3(0.0, 0.0, 0.0001)), Vector3.ZERO)

func _ready() -> void:
	_rng.seed = 20261216
	base_spawn_pos = Vector3(0.4, RADIUS, 2.4).normalized() * RADIUS
	_build_head_planet()
	_build_sleeping_face()
	_build_base_and_shop()
	_build_forest_chests()
	_build_orbiting_clouds()
	_build_sunlit_motes()
	_hair_mesh = _create_hair_mesh()
	_hair_mat = ShaderMaterial.new()
	_hair_mat.shader = load("res://shaders/hair_strand.gdshader")
	_generate_100k_hairs()
	_build_fx_pools()

func _process(delta: float) -> void:
	var t_sec := Time.get_ticks_msec() * 0.001
	if _clouds_root:
		_clouds_root.rotate_y(delta * 0.022)
	if _beacon_balloon:
		_beacon_balloon.position.y = 14.5 + sin(t_sec * 2.1) * 0.65
		_beacon_balloon.rotate_y(delta * 0.42)
	if _shopkeeper:
		_shopkeeper.position.y = 0.72 + absf(sin(t_sec * 2.6)) * 0.035
	if _shopkeeper_arm:
		_shopkeeper_arm.rotation.z = -0.25 + sin(t_sec * 4.5) * 0.35
	if _sleep_bubble:
		var breath := 0.5 + 0.5 * sin(t_sec * 1.45)
		var bs := 0.45 + breath * 0.75
		_sleep_bubble.scale = Vector3.ONE * bs
	if _shop_pad_mat:
		_shop_pad_mat.emission_energy_multiplier = 0.28 + 0.20 * (0.5 + 0.5 * sin(t_sec * 2.6))
	if _recycle_pad_mat:
		_recycle_pad_mat.emission_energy_multiplier = 0.34 + 0.24 * (0.5 + 0.5 * sin(t_sec * 3.1 + 1.0))
	if _recycle_fan:
		_recycle_fan.rotate_y(delta * (4.2 + _recycle_bounce * 14.0))
	if _recycle_node and _recycle_bounce > 0.001:
		_recycle_bounce = maxf(0.0, _recycle_bounce - delta * 4.5)
		var b := sin(_recycle_bounce * PI) * 0.12
		_recycle_node.scale = Vector3(1.0 + b * 0.7, 1.0 - b * 0.45 + b, 1.0 + b * 0.7)
	elif _recycle_node and _recycle_node.scale != Vector3.ONE:
		_recycle_node.scale = Vector3.ONE
	_update_sun_motes(delta, t_sec)
	_update_drops(delta, t_sec)
	_update_forest_chests(delta, t_sec)
	_update_zzz(delta)
	_update_fx_pools(delta)

# -------------------------------------------------------------------------
# Solid Obstacle Collision for Base Shop Booth & Recycling Station (OBB)
# -------------------------------------------------------------------------
func _resolve_box_obb(node: Node3D, half_ext: Vector3, world_pos: Vector3, player_radius: float) -> Vector3:
	if not node or not node.is_inside_tree():
		return world_pos
	var local_p := node.to_local(world_pos)
	var hx := half_ext.x + player_radius
	var hz := half_ext.z + player_radius
	if absf(local_p.x) < hx and absf(local_p.z) < hz:
		var pen_x := hx - absf(local_p.x)
		var pen_z := hz - absf(local_p.z)
		if pen_x < pen_z:
			local_p.x = hx if local_p.x >= 0.0 else -hx
		else:
			local_p.z = hz if local_p.z >= 0.0 else -hz
		return node.to_global(local_p).normalized() * RADIUS
	return world_pos

func resolve_obstacle_collision(world_pos: Vector3, player_radius: float = 0.42) -> Vector3:
	var p := world_pos
	# Crown base buildings (Shop Booth & Recycling Station)
	if p.y >= RADIUS - 10.0:
		p = _resolve_box_obb(_shop_node, _shop_half_extents, p, player_radius)
		p = _resolve_box_obb(_recycle_node, _recycle_half_extents, p, player_radius)
	# Solid unopened Hair-Forest Treasure Chests anywhere on the scalp (opened chests disappear!)
	for ch in chests:
		if bool(ch["opened"]):
			continue
		var cpos: Vector3 = ch["pos"]
		if p.distance_squared_to(cpos) < 5.0:
			p = _resolve_box_obb(ch["node"], _chest_half_extents, p, player_radius)
	return p

# -------------------------------------------------------------------------
# Huge Sleeping Giant Head Planet (R = 48m) & Refined Stylized Face
# -------------------------------------------------------------------------
func _build_head_planet() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = RADIUS
	sphere.height = RADIUS * 2.0
	sphere.radial_segments = 84
	sphere.rings = 56

	_scalp_mat = ShaderMaterial.new()
	_scalp_mat.shader = load("res://shaders/scalp_skin.gdshader")

	var head_mesh := MeshInstance3D.new()
	head_mesh.name = "GiantHead"
	head_mesh.mesh = sphere
	head_mesh.material_override = _scalp_mat
	add_child(head_mesh)

func _make_simple_mat(color: Color, roughness: float = 0.45, emission_energy: float = 0.0, metallic: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission_energy
	return m

func _place_on_surface(node: Node3D, dir: Vector3, offset: float = 0.0) -> void:
	var n := dir.normalized()
	node.position = n * (RADIUS + offset)
	var ref := Vector3.UP if absf(n.y) < 0.95 else Vector3.RIGHT
	var right := ref.cross(n).normalized()
	var fwd := n.cross(right).normalized()
	node.basis = Basis(right, n, fwd)

func _build_sleeping_face() -> void:
	var face_root := Node3D.new()
	face_root.name = "SleepingFace"
	add_child(face_root)

	var skin_mat := _make_simple_mat(Color(0.99, 0.84, 0.72), 0.48)
	var ear_inner_mat := _make_simple_mat(Color(0.97, 0.68, 0.62), 0.52)
	var brow_mat := _make_simple_mat(Color(0.18, 0.14, 0.13), 0.42)
	var mouth_mat := _make_simple_mat(Color(0.84, 0.42, 0.40), 0.36)

	# Sculpted stylized nose (Blender GLB)
	var nose_scene: PackedScene = load("res://assets/models/giant_nose.glb")
	if nose_scene:
		var nose: Node3D = nose_scene.instantiate()
		nose.scale = Vector3.ONE * (1.85 * FACE_SCALE)
		_place_on_surface(nose, Vector3(0.0, -0.22, 0.975), 0.10 * FACE_SCALE)
		face_root.add_child(nose)
	else:
		var nose := MeshInstance3D.new()
		var nose_mesh := SphereMesh.new()
		nose_mesh.radius = 2.05 * FACE_SCALE
		nose_mesh.height = 3.2 * FACE_SCALE
		nose.mesh = nose_mesh
		nose.material_override = skin_mat
		_place_on_surface(nose, Vector3(0.0, -0.22, 0.975), 0.35 * FACE_SCALE)
		face_root.add_child(nose)

	# Adorable translucent breathing sleep bubble (鼻涕泡) at right nostril!
	_sleep_bubble = MeshInstance3D.new()
	var bub_m := SphereMesh.new()
	bub_m.radius = 1.9 * FACE_SCALE
	bub_m.height = 3.8 * FACE_SCALE
	_sleep_bubble.mesh = bub_m
	var bub_mat := StandardMaterial3D.new()
	bub_mat.albedo_color = Color(0.84, 0.95, 1.0, 0.46)
	bub_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bub_mat.roughness = 0.06
	bub_mat.metallic_specular = 0.95
	bub_mat.clearcoat = 1.0
	bub_mat.clearcoat_roughness = 0.04
	_sleep_bubble.material_override = bub_mat
	_place_on_surface(_sleep_bubble, Vector3(0.075, -0.28, 0.96), 2.1 * FACE_SCALE)
	face_root.add_child(_sleep_bubble)

	# Closed curved sleeping eyelids + cute eyelashes + eyebrows
	for side in [-1.0, 1.0]:
		var eye_anchor := Node3D.new()
		_place_on_surface(eye_anchor, Vector3(side * 0.34, -0.09, 0.935), 0.12 * FACE_SCALE)
		face_root.add_child(eye_anchor)

		for seg in range(-2, 3):
			var t := float(seg) * 0.55
			var lid := MeshInstance3D.new()
			var pill := CapsuleMesh.new()
			pill.radius = 0.24 * FACE_SCALE
			pill.height = 1.15 * FACE_SCALE
			lid.mesh = pill
			lid.material_override = brow_mat
			lid.position = Vector3(t * 1.15 * FACE_SCALE, 0.0, (t * t) * 0.22 * FACE_SCALE)
			lid.rotation = Vector3(0.0, -t * 0.28, PI * 0.5)
			eye_anchor.add_child(lid)

		# Cute little lashes on outer edge of sleeping eyelids
		for l_i in 2:
			var lash := MeshInstance3D.new()
			var lm := CapsuleMesh.new()
			lm.radius = 0.14 * FACE_SCALE
			lm.height = 0.85 * FACE_SCALE
			lash.mesh = lm
			lash.material_override = brow_mat
			lash.position = Vector3(side * (1.35 + float(l_i) * 0.35) * FACE_SCALE, 0.0, (0.38 + float(l_i) * 0.15) * FACE_SCALE)
			lash.rotation = Vector3(0.0, side * (0.45 + float(l_i) * 0.2), PI * 0.5)
			eye_anchor.add_child(lash)

		var brow := MeshInstance3D.new()
		var brow_mesh := CapsuleMesh.new()
		brow_mesh.radius = 0.30 * FACE_SCALE
		brow_mesh.height = 3.1 * FACE_SCALE
		brow.mesh = brow_mesh
		brow.material_override = brow_mat
		_place_on_surface(brow, Vector3(side * 0.34, 0.05, 0.94), 0.18 * FACE_SCALE)
		brow.rotate_object_local(Vector3.FORWARD, PI * 0.5 + side * 0.10)
		face_root.add_child(brow)

	# Peaceful sleeping mouth
	var mouth := MeshInstance3D.new()
	var mouth_mesh := CapsuleMesh.new()
	mouth_mesh.radius = 0.45 * FACE_SCALE
	mouth_mesh.height = 2.3 * FACE_SCALE
	mouth.mesh = mouth_mesh
	mouth.material_override = mouth_mat
	_place_on_surface(mouth, Vector3(0.0, -0.43, 0.90), 0.05 * FACE_SCALE)
	mouth.rotate_object_local(Vector3.FORWARD, PI * 0.5)
	face_root.add_child(mouth)

	# Two sculpted stylized ears (Blender GLB)
	var ear_scene: PackedScene = load("res://assets/models/giant_ear.glb")
	for side in [-1.0, 1.0]:
		if ear_scene:
			var ear: Node3D = ear_scene.instantiate()
			ear.scale = Vector3(2.45 * FACE_SCALE, 2.45 * FACE_SCALE, 2.45 * FACE_SCALE)
			_place_on_surface(ear, Vector3(side * 0.985, -0.10, 0.08), 0.05 * FACE_SCALE)
			face_root.add_child(ear)
		else:
			var ear := MeshInstance3D.new()
			var ear_mesh := SphereMesh.new()
			ear_mesh.radius = 2.65 * FACE_SCALE
			ear_mesh.height = 4.6 * FACE_SCALE
			ear.mesh = ear_mesh
			ear.scale = Vector3(1.0, 0.55, 1.0)
			ear.material_override = skin_mat
			_place_on_surface(ear, Vector3(side * 0.985, -0.10, 0.08), 0.15 * FACE_SCALE)
			face_root.add_child(ear)

			var inner := MeshInstance3D.new()
			var inner_mesh := SphereMesh.new()
			inner_mesh.radius = 1.6 * FACE_SCALE
			inner_mesh.height = 2.9 * FACE_SCALE
			inner.mesh = inner_mesh
			inner.scale = Vector3(1.0, 0.55, 1.0)
			inner.material_override = ear_inner_mat
			_place_on_surface(inner, Vector3(side * 0.985, -0.10, 0.11), 0.38 * FACE_SCALE)
			face_root.add_child(inner)

	# Floating sleepy Zzz bubbles
	for i in 3:
		var z_lbl := Label3D.new()
		z_lbl.text = "Z" if i < 2 else "z"
		z_lbl.font_size = int((96 - i * 16) * 1.4)
		z_lbl.modulate = Color(0.96, 0.98, 1.0, 0.88)
		z_lbl.outline_modulate = Color(0.32, 0.58, 0.88, 0.78)
		z_lbl.outline_size = 18
		z_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		face_root.add_child(z_lbl)
		_zzz_labels.append(z_lbl)
		_zzz_phases.append(float(i) * 0.33)

func _update_zzz(delta: float) -> void:
	var mouth_dir := Vector3(0.08, -0.40, 0.91).normalized()
	for i in _zzz_labels.size():
		_zzz_phases[i] = fmod(_zzz_phases[i] + delta * 0.20, 1.0)
		var t := _zzz_phases[i]
		var z_lbl := _zzz_labels[i]
		var drift := mouth_dir * (RADIUS + (2.4 + t * 8.5) * FACE_SCALE) + Vector3(sin(t * TAU) * 2.5, t * 8.0, 0.0)
		z_lbl.position = drift
		var s := sin(t * PI)
		z_lbl.scale = Vector3.ONE * (0.6 + s * 1.35)

# -------------------------------------------------------------------------
# Cozy Crown Base Plaza + Solid 3D Supply Shop Booth + Cute NPC Shopkeeper
# -------------------------------------------------------------------------
func _build_base_and_shop() -> void:
	var base_root := Node3D.new()
	base_root.name = "BaseCamp"
	base_root.position = Vector3(0.0, RADIUS, 0.0)
	add_child(base_root)

	var stone_mat := _make_simple_mat(Color(0.96, 0.95, 0.92), 0.62)
	var deck_mat := _make_simple_mat(Color(0.92, 0.81, 0.66), 0.56)
	var wood_mat := _make_simple_mat(Color(0.80, 0.62, 0.44), 0.48)
	var white_mat := _make_simple_mat(Color(1.0, 1.0, 1.0), 0.28)
	var blue_mat := _make_simple_mat(Color(0.22, 0.58, 0.96), 0.30)
	var mint_mat := _make_simple_mat(Color(0.24, 0.74, 0.52), 0.42)
	var gold_mat := _make_simple_mat(Color(1.0, 0.80, 0.18), 0.22, 0.25, 0.45)
	var skin_mat := _make_simple_mat(Color(1.0, 0.88, 0.78), 0.44)
	var eye_mat := _make_simple_mat(Color(0.10, 0.12, 0.18), 0.12)

	# Cozy circular light-oak plaza deck embedded cleanly into crown scalp
	var deck := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = BASE_CLEAR_R - 0.85
	dm.bottom_radius = BASE_CLEAR_R - 0.55
	dm.height = 0.55
	dm.radial_segments = 48
	deck.mesh = dm
	deck.material_override = deck_mat
	deck.position = Vector3(0.0, -0.34, 0.0)
	base_root.add_child(deck)

	# Smooth pale-stone outer curb ring around base clearing
	var rim := MeshInstance3D.new()
	var rim_m := TorusMesh.new()
	rim_m.inner_radius = BASE_CLEAR_R - 0.82
	rim_m.outer_radius = BASE_CLEAR_R - 0.36
	rim_m.rings = 48
	rim.mesh = rim_m
	rim.material_override = stone_mat
	rim.position = Vector3(0.0, -0.32, 0.0)
	base_root.add_child(rim)

	# Cute perimeter lantern bollards marking the path out into the hair forest
	var post_m := CylinderMesh.new()
	post_m.top_radius = 0.11
	post_m.bottom_radius = 0.13
	post_m.height = 0.72
	var cap_m := SphereMesh.new()
	cap_m.radius = 0.14
	cap_m.height = 0.28
	for k in 8:
		var ang := float(k) * (TAU / 8.0) + 0.35
		var pr := BASE_CLEAR_R - 0.62
		var p_pos := Vector3(cos(ang) * pr, -0.15, sin(ang) * pr)
		var post := MeshInstance3D.new()
		post.mesh = post_m
		post.material_override = wood_mat
		post.position = p_pos
		base_root.add_child(post)

		var lamp := MeshInstance3D.new()
		lamp.mesh = cap_m
		lamp.material_override = _make_simple_mat(Color(1.0, 0.95, 0.78), 0.20, 0.45)
		lamp.position = p_pos + Vector3(0.0, 0.42, 0.0)
		base_root.add_child(lamp)

	# Physical 3D Base Supply Shop Booth (WITH SOLID COLLISION!)
	var shop := Node3D.new()
	shop.name = "BaseShopBooth"
	shop.position = Vector3(-1.8, -0.08, -1.8)
	shop.rotation.y = 0.55
	base_root.add_child(shop)
	_shop_node = shop

	# Attach real Godot StaticBody3D + BoxShape3D matching _shop_half_extents
	var sb := StaticBody3D.new()
	sb.name = "ShopCollider"
	var cs := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = _shop_half_extents * 2.0
	cs.shape = box_shape
	cs.position = Vector3(0.0, _shop_half_extents.y * 0.5, 0.0)
	sb.add_child(cs)
	shop.add_child(sb)

	# Load sculpted Blender 5.3 Base Supply Shop Booth & Waving Shopkeeper NPC!
	var booth_scene: PackedScene = load("res://assets/models/shop_booth.glb")
	if booth_scene:
		var booth_vis: Node3D = booth_scene.instantiate()
		shop.add_child(booth_vis)

	var sk_scene: PackedScene = load("res://assets/models/shopkeeper_npc.glb")
	if sk_scene:
		_shopkeeper = sk_scene.instantiate()
		_shopkeeper.position = Vector3(0.0, 0.72, -0.18)
		shop.add_child(_shopkeeper)
		var wave_n := _shopkeeper.find_child("WaveArm", true, false)
		if wave_n is Node3D:
			_shopkeeper_arm = wave_n

	var sign_lbl := Label3D.new()
	sign_lbl.text = "基地补给商店 [E]"
	sign_lbl.font_size = 56
	sign_lbl.pixel_size = 0.0045
	sign_lbl.modulate = Color(0.10, 0.16, 0.28)
	sign_lbl.outline_modulate = Color.WHITE
	sign_lbl.outline_size = 8
	sign_lbl.position = Vector3(0.0, 3.22, 0.40)
	shop.add_child(sign_lbl)

	# Soft sky-blue interactive standing pad right in front of the counter
	var pad := MeshInstance3D.new()
	var pad_m := TorusMesh.new()
	pad_m.inner_radius = 1.05
	pad_m.outer_radius = 1.26
	pad.mesh = pad_m
	_shop_pad_mat = _make_simple_mat(Color(0.28, 0.66, 1.0), 0.26, 0.38)
	pad.material_override = _shop_pad_mat
	pad.position = Vector3(0.0, 0.02, 1.56)
	shop.add_child(pad)

	shop_interact_pos = (base_root.position + Vector3(-1.0, 0.0, -0.4)).normalized() * RADIUS

	# Decorative stone stepping tiles linking Shop Booth & Recycling Station + soft contact shadows
	var shadow_mat := StandardMaterial3D.new()
	shadow_mat.albedo_color = Color(0.16, 0.11, 0.08, 0.22)
	shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var shop_sh := MeshInstance3D.new()
	var ssm := CylinderMesh.new()
	ssm.top_radius = 1.95
	ssm.bottom_radius = 1.95
	ssm.height = 0.02
	shop_sh.mesh = ssm
	shop_sh.material_override = shadow_mat
	shop_sh.position = Vector3(-1.8, -0.05, -1.8)
	base_root.add_child(shop_sh)

	var inner_ring := MeshInstance3D.new()
	var irm := TorusMesh.new()
	irm.inner_radius = 3.25
	irm.outer_radius = 3.42
	irm.rings = 40
	inner_ring.mesh = irm
	inner_ring.material_override = wood_mat
	inner_ring.position = Vector3(0.0, -0.06, 0.0)
	base_root.add_child(inner_ring)

	var tile_m := CylinderMesh.new()
	tile_m.top_radius = 0.42
	tile_m.bottom_radius = 0.46
	tile_m.height = 0.06
	for ti in 4:
		var frac := float(ti) / 3.0
		var tile := MeshInstance3D.new()
		tile.mesh = tile_m
		tile.material_override = stone_mat
		tile.position = Vector3(lerpf(-0.9, 1.8, frac), -0.06, lerpf(0.0, 0.35, frac) + sin(frac * PI) * 0.45)
		base_root.add_child(tile)

	# Physical 3D Base Hair Recycling Station (WITH SOLID COLLISION & AUTO-DEPOSIT PAD!)
	var rec := Node3D.new()
	rec.name = "BaseRecycleStation"
	rec.position = Vector3(2.35, -0.08, -1.25)
	rec.rotation.y = -0.52
	base_root.add_child(rec)
	_recycle_node = rec

	var rec_sh := MeshInstance3D.new()
	var rsm := CylinderMesh.new()
	rsm.top_radius = 1.48
	rsm.bottom_radius = 1.48
	rsm.height = 0.02
	rec_sh.mesh = rsm
	rec_sh.material_override = shadow_mat
	rec_sh.position = Vector3(2.35, -0.05, -1.25)
	base_root.add_child(rec_sh)

	var rsb := StaticBody3D.new()
	rsb.name = "RecycleCollider"
	var rcs := CollisionShape3D.new()
	var rbox := BoxShape3D.new()
	rbox.size = _recycle_half_extents * 2.0
	rcs.shape = rbox
	rcs.position = Vector3(0.0, _recycle_half_extents.y * 0.5, 0.0)
	rsb.add_child(rcs)
	rec.add_child(rsb)

	var rec_scene: PackedScene = load("res://assets/models/recycle_station.glb")
	if rec_scene:
		var rec_vis: Node3D = rec_scene.instantiate()
		rec.add_child(rec_vis)
		var fan_n := rec_vis.find_child("ChuteFan", true, false)
		if fan_n is Node3D:
			_recycle_fan = fan_n

	var rec_lbl := Label3D.new()
	rec_lbl.text = "毛发回收站 · 按 [F] 交付换钱"
	rec_lbl.font_size = 54
	rec_lbl.pixel_size = 0.0044
	rec_lbl.modulate = Color(0.06, 0.42, 0.28)
	rec_lbl.outline_modulate = Color.WHITE
	rec_lbl.outline_size = 8
	rec_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	rec_lbl.position = Vector3(0.0, 2.72, 0.0)
	rec.add_child(rec_lbl)

	var rec_pad := MeshInstance3D.new()
	var rpm := TorusMesh.new()
	rpm.inner_radius = 1.12
	rpm.outer_radius = 1.36
	rec_pad.mesh = rpm
	_recycle_pad_mat = _make_simple_mat(Color(0.18, 0.80, 0.56), 0.24, 0.44)
	rec_pad.material_override = _recycle_pad_mat
	rec_pad.position = Vector3(0.0, 0.02, 1.62)
	rec.add_child(rec_pad)

	var pad_world_offset := rec.position + (Basis(Vector3.UP, rec.rotation.y) * Vector3(0.0, 0.0, 1.62))
	recycle_interact_pos = (base_root.position + pad_world_offset).normalized() * RADIUS
	recycle_hopper_pos = (base_root.position + rec.position + Vector3(0.0, 1.98, 0.0))

	# Sky-visible sunny-gold Base Beacon Balloon floating above the hair forest
	var tether := MeshInstance3D.new()
	var t_mesh := CylinderMesh.new()
	t_mesh.top_radius = 0.03
	t_mesh.bottom_radius = 0.03
	t_mesh.height = 12.0
	tether.mesh = t_mesh
	tether.material_override = white_mat
	tether.position = Vector3(-1.8, 8.6, -1.8)
	base_root.add_child(tether)

	_beacon_balloon = Node3D.new()
	_beacon_balloon.position = Vector3(-1.8, 14.5, -1.8)
	base_root.add_child(_beacon_balloon)

	var bal := MeshInstance3D.new()
	var bal_m := SphereMesh.new()
	bal_m.radius = 1.38
	bal_m.height = 2.95
	bal.mesh = bal_m
	bal.material_override = gold_mat
	_beacon_balloon.add_child(bal)

	var bal_band := MeshInstance3D.new()
	var bb_m := TorusMesh.new()
	bb_m.inner_radius = 1.15
	bb_m.outer_radius = 1.44
	bal_band.mesh = bb_m
	bal_band.material_override = white_mat
	_beacon_balloon.add_child(bal_band)

	var beacon_lbl := Label3D.new()
	beacon_lbl.text = "基地商店"
	beacon_lbl.font_size = 76
	beacon_lbl.pixel_size = 0.012
	beacon_lbl.modulate = Color(0.10, 0.16, 0.28)
	beacon_lbl.outline_modulate = Color.WHITE
	beacon_lbl.outline_size = 16
	beacon_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	beacon_lbl.position = Vector3(0.0, 2.25, 0.0)
	_beacon_balloon.add_child(beacon_lbl)

func _build_orbiting_clouds() -> void:
	_clouds_root = Node3D.new()
	_clouds_root.name = "OrbitingClouds"
	add_child(_clouds_root)

	var cloud_mat := _make_simple_mat(Color(0.995, 0.998, 1.0), 0.90, 0.28)
	var puff_mesh := SphereMesh.new()
	puff_mesh.radius = 1.0
	puff_mesh.height = 1.60
	puff_mesh.radial_segments = 16
	puff_mesh.rings = 10

	for i in 24:
		var cloud := Node3D.new()
		var theta := _rng.randf() * TAU
		var phi := _rng.randf_range(-0.35, 0.88)
		var alt := RADIUS + _rng.randf_range(26.0, 60.0)
		var dir := Vector3(cos(phi) * cos(theta), sin(phi), cos(phi) * sin(theta)).normalized()
		cloud.look_at_from_position(dir * alt, Vector3.ZERO, Vector3.UP)

		var base_scale := _rng.randf_range(3.2, 6.4)
		for j in 5:
			var p := MeshInstance3D.new()
			p.mesh = puff_mesh
			p.material_override = cloud_mat
			p.position = Vector3((j - 2.0) * 1.02 * base_scale, _rng.randf_range(-0.25, 0.50) * base_scale, _rng.randf_range(-0.45, 0.45) * base_scale)
			var r := base_scale * (1.20 if (j == 2) else (0.98 if (j == 1 or j == 3) else 0.72))
			p.scale = Vector3(r * 1.25, r * 0.82, r)
			cloud.add_child(p)
		_clouds_root.add_child(cloud)

func _build_sunlit_motes() -> void:
	_motes_root = Node3D.new()
	_motes_root.name = "SunlitMotes"
	add_child(_motes_root)

	var mote_mesh := SphereMesh.new()
	mote_mesh.radius = 0.055
	mote_mesh.height = 0.11
	mote_mesh.radial_segments = 6
	mote_mesh.rings = 4
	var mote_mat := _make_simple_mat(Color(1.0, 0.96, 0.78), 0.25, 0.85)
	mote_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mote_mat.albedo_color = Color(1.0, 0.96, 0.80, 0.72)

	for i in 36:
		var mi := MeshInstance3D.new()
		mi.mesh = mote_mesh
		mi.material_override = mote_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ang := _rng.randf() * TAU
		var arc := _rng.randf_range(0.04, 0.72)
		var base_dir := Vector3(sin(arc) * cos(ang), cos(arc), sin(arc) * sin(ang)).normalized()
		var alt := RADIUS + _rng.randf_range(1.2, 5.4)
		mi.position = base_dir * alt
		_motes_root.add_child(mi)
		_sun_motes.append({
			"node": mi,
			"dir": base_dir,
			"alt": alt,
			"phase": _rng.randf() * TAU,
			"speed": _rng.randf_range(0.45, 0.95),
			"drift": _rng.randf_range(0.35, 0.85)
		})

func _update_sun_motes(_delta: float, t_sec: float) -> void:
	for m in _sun_motes:
		var node: MeshInstance3D = m["node"]
		var ph: float = float(m["phase"]) + t_sec * float(m["speed"])
		var dir: Vector3 = m["dir"]
		var ref := Vector3.RIGHT if absf(dir.x) < 0.9 else Vector3.FORWARD
		var t1 := ref.cross(dir).normalized()
		var t2 := dir.cross(t1).normalized()
		var sway := (t1 * sin(ph) + t2 * cos(ph * 0.77)) * float(m["drift"])
		var bob := sin(ph * 1.3) * 0.45
		node.position = dir * (float(m["alt"]) + bob) + sway
		var s := 0.72 + 0.38 * (0.5 + 0.5 * sin(ph * 1.9))
		node.scale = Vector3.ONE * s

func spawn_landing_puff(world_pos: Vector3) -> void:
	_spawn_puff_fx(world_pos, false, 0.56)

func spawn_jetpack_puff(world_pos: Vector3) -> void:
	_spawn_puff_fx(world_pos, true, 0.42)

func trigger_recycle_bounce() -> void:
	_recycle_bounce = 1.0

# -------------------------------------------------------------------------
# 5 Hair-Forest Treasure Chests (Hidden across hair zones -> Augment rewards!)
# -------------------------------------------------------------------------
func _build_forest_chests() -> void:
	_chest_root = Node3D.new()
	_chest_root.name = "ForestChests"
	add_child(_chest_root)
	chests.clear()

	var chest_scene: PackedScene = load("res://assets/models/treasure_chest.glb")
	# 5 well-spaced exploration spots across Zone 0, Zone 1, and Zone 2 (sealed until 3.2m ring is cleared!)
	var specs := [
		{"id": 0, "arc": 13.5, "az": 0.55,  "tier": "silver",    "title": "浅林银箱",     "coins": 25},
		{"id": 1, "arc": 16.2, "az": -2.35, "tier": "silver",    "title": "西缘银箱",     "coins": 45},
		{"id": 2, "arc": 27.0, "az": 2.05,  "tier": "gold",      "title": "深林金箱",     "coins": 150},
		{"id": 3, "arc": 31.5, "az": -0.95, "tier": "gold",      "title": "北冠金箱",     "coins": 240},
		{"id": 4, "arc": 44.0, "az": -1.58, "tier": "prismatic", "title": "铁原虹彩宝箱", "coins": 800}
	]

	var beam_mesh := CylinderMesh.new()
	beam_mesh.top_radius = 0.11
	beam_mesh.bottom_radius = 0.30
	beam_mesh.height = 2.6
	beam_mesh.radial_segments = 14

	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.28
	ring_mesh.outer_radius = 0.35
	ring_mesh.rings = 20
	ring_mesh.ring_segments = 8

	var seal_ring_mesh := TorusMesh.new()
	seal_ring_mesh.inner_radius = CHEST_SEAL_RADIUS - 0.08
	seal_ring_mesh.outer_radius = CHEST_SEAL_RADIUS + 0.05
	seal_ring_mesh.rings = 40
	seal_ring_mesh.ring_segments = 8

	for spec in specs:
		var theta := float(spec["arc"]) / RADIUS
		var az := float(spec["az"])
		var dir := Vector3(sin(theta) * cos(az), cos(theta), sin(theta) * sin(az)).normalized()
		var surf_p := dir * RADIUS

		var croot := Node3D.new()
		croot.name = "ForestChest_%d" % int(spec["id"])
		_chest_root.add_child(croot)
		# Plant chest squarely on the scalp surface (offset = 0.0!) and rotate around local UP!
		_place_on_surface(croot, surf_p, 0.0)
		croot.rotate_object_local(Vector3.UP, az + PI * 0.5)

		var lid_node: Node3D = null
		if chest_scene:
			var vis: Node3D = chest_scene.instantiate()
			# Scaled to ~0.83m wide x 0.74m tall (right around the 0.95m player worker's size!)
			vis.scale = Vector3.ONE * 0.68
			croot.add_child(vis)
			var found_lid := vis.find_child("ChestLid", true, false)
			if found_lid is Node3D:
				lid_node = found_lid

		var tier: String = spec["tier"]
		var glow_col := Color(0.76, 0.88, 1.0) if tier == "silver" else (Color(1.0, 0.84, 0.24) if tier == "gold" else Color(0.82, 0.52, 1.0))

		var beam_mat := StandardMaterial3D.new()
		beam_mat.albedo_color = Color(glow_col.r, glow_col.g, glow_col.b, 0.26)
		beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		beam_mat.emission_enabled = true
		beam_mat.emission = glow_col
		beam_mat.emission_energy_multiplier = 1.15
		beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

		var beam := MeshInstance3D.new()
		beam.mesh = beam_mesh
		beam.material_override = beam_mat
		beam.position = Vector3(0.0, 1.45, 0.0)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		croot.add_child(beam)

		var halo := MeshInstance3D.new()
		halo.mesh = ring_mesh
		halo.material_override = beam_mat
		halo.position = Vector3(0.0, 1.02, 0.0)
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		croot.add_child(halo)

		# Visible 3.2m ground seal ring showing the exact circle of hairs to pluck to unseal the chest!
		var seal_mat := StandardMaterial3D.new()
		seal_mat.albedo_color = Color(0.96, 0.48, 0.26, 0.62)
		seal_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		seal_mat.emission_enabled = true
		seal_mat.emission = Color(0.96, 0.52, 0.24)
		seal_mat.emission_energy_multiplier = 0.85
		seal_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

		var seal_ring := MeshInstance3D.new()
		seal_ring.mesh = seal_ring_mesh
		seal_ring.material_override = seal_mat
		seal_ring.position = Vector3(0.0, 0.06, 0.0)
		seal_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		croot.add_child(seal_ring)

		chests.append({
			"id": int(spec["id"]),
			"tier": tier,
			"title": str(spec["title"]),
			"bonus_coins": int(spec["coins"]),
			"pos": surf_p,
			"node": croot,
			"lid": lid_node,
			"beam": beam,
			"halo": halo,
			"beam_mat": beam_mat,
			"seal_ring": seal_ring,
			"seal_mat": seal_mat,
			"opened": false,
			"open_anim": 0.0,
			"phase": float(spec["id"]) * 1.27
		})

func _update_forest_chests(delta: float, t_sec: float) -> void:
	_chest_seal_check_cd -= delta
	var refresh_seal := _chest_seal_check_cd <= 0.0
	if refresh_seal:
		_chest_seal_check_cd = 0.25

	for ch in chests:
		var opened: bool = bool(ch["opened"])
		var anim: float = float(ch["open_anim"])
		var lid: Node3D = ch["lid"]
		var beam: MeshInstance3D = ch["beam"]
		var halo: MeshInstance3D = ch["halo"]
		var sring: MeshInstance3D = ch["seal_ring"]
		var smat: StandardMaterial3D = ch["seal_mat"]
		var bmat: StandardMaterial3D = ch["beam_mat"]
		var ph: float = float(ch["phase"])

		if opened:
			var cnode: Node3D = ch["node"]
			if is_instance_valid(beam):
				beam.visible = false
			if is_instance_valid(halo):
				halo.visible = false
			if is_instance_valid(sring):
				sring.visible = false
			if anim < 1.45:
				anim = minf(1.45, anim + delta * 2.4)
				ch["open_anim"] = anim
				var lid_t := clampf(anim / 0.75, 0.0, 1.0)
				var eased := 1.0 - pow(1.0 - lid_t, 3.0)
				if is_instance_valid(lid):
					lid.rotation.x = -1.85 * eased
				if anim > 0.85 and is_instance_valid(cnode):
					var vanish_t := clampf((anim - 0.85) / 0.60, 0.0, 1.0)
					var s := maxf(0.001, 1.0 - vanish_t * vanish_t)
					cnode.scale = Vector3.ONE * s
			elif is_instance_valid(cnode):
				cnode.visible = false
		else:
			var pulse := 0.5 + 0.5 * sin(t_sec * 2.8 + ph)
			if is_instance_valid(halo):
				halo.position.y = 1.00 + sin(t_sec * 2.4 + ph) * 0.16
				halo.rotation.y = t_sec * 1.1 + ph
			if bmat:
				bmat.albedo_color.a = 0.18 + 0.14 * pulse
				bmat.emission_energy_multiplier = 0.95 + 0.55 * pulse
			if refresh_seal and is_instance_valid(sring) and smat:
				var blocking := get_chest_blocking_hairs(int(ch["id"]))
				if blocking > 0:
					sring.visible = true
					smat.albedo_color = Color(0.96, 0.48, 0.26, 0.48 + 0.20 * pulse)
					smat.emission = Color(0.96, 0.52, 0.24)
				else:
					# Unsealed! Ring turns gleaming emerald-gold to celebrate unlock!
					sring.visible = true
					smat.albedo_color = Color(0.18, 0.88, 0.56, 0.60 + 0.25 * pulse)
					smat.emission = Color(0.24, 0.95, 0.64)

func get_chest_blocking_hairs(chest_id: int) -> int:
	for ch in chests:
		if int(ch["id"]) == chest_id:
			if bool(ch["opened"]):
				return 0
			return count_hairs_near(ch["pos"], CHEST_SEAL_RADIUS, 999)
	return 0

func find_nearest_unopened_chest(world_pos: Vector3, max_dist: float = 3.8) -> Dictionary:
	var best_idx := -1
	var best_d2 := max_dist * max_dist
	for i in chests.size():
		var ch: Dictionary = chests[i]
		if bool(ch["opened"]):
			continue
		var d2 := (ch["pos"] as Vector3).distance_squared_to(world_pos)
		if d2 < best_d2:
			best_d2 = d2
			best_idx = i
	if best_idx < 0:
		return {}
	return chests[best_idx]

func open_chest(chest_id: int, force: bool = false) -> Dictionary:
	for ch in chests:
		if int(ch["id"]) == chest_id:
			if bool(ch["opened"]):
				return {}
			if not force and count_hairs_near(ch["pos"], CHEST_SEAL_RADIUS, 999) > 0:
				return {}
			ch["opened"] = true
			ch["open_anim"] = 0.0
			var cpos: Vector3 = ch["pos"]
			var n := cpos.normalized()
			spawn_coin_burst(cpos + n * 1.05, 16)
			_spawn_puff_fx(cpos + n * 0.85, true, 1.35)
			return ch
	return {}

func get_opened_chest_ids() -> Array[int]:
	var out: Array[int] = []
	for ch in chests:
		if bool(ch["opened"]):
			out.append(int(ch["id"]))
	return out

func get_unopened_chest_count() -> int:
	var n := 0
	for ch in chests:
		if not bool(ch["opened"]):
			n += 1
	return n

func get_next_unopened_chest_pos() -> Vector3:
	for ch in chests:
		if not bool(ch["opened"]):
			return ch["pos"]
	return Vector3.ZERO

func restore_opened_chests(ids: Array) -> void:
	var id_set := {}
	for v in ids:
		id_set[int(v)] = true
	for ch in chests:
		var is_open := id_set.has(int(ch["id"]))
		ch["opened"] = is_open
		ch["open_anim"] = 1.45 if is_open else 0.0
		var cnode: Node3D = ch["node"]
		if is_instance_valid(cnode):
			cnode.visible = not is_open
			cnode.scale = Vector3.ONE
		var lid: Node3D = ch["lid"]
		if is_instance_valid(lid):
			lid.rotation.x = -1.85 if is_open else 0.0
		if is_instance_valid(ch["beam"]):
			ch["beam"].visible = not is_open
		if is_instance_valid(ch["halo"]):
			ch["halo"].visible = not is_open
		if is_instance_valid(ch["seal_ring"]):
			ch["seal_ring"].visible = not is_open

# -------------------------------------------------------------------------
# Highlighted Dropped Hair Bundles (Pickable by Player OR Hauled by Helpers!)
# -------------------------------------------------------------------------
func _ensure_drop_resources() -> void:
	if _drop_root != null:
		return
	_drop_root = Node3D.new()
	_drop_root.name = "DroppedHairs"
	add_child(_drop_root)

	_drop_scene = load("res://assets/models/hair_drop.glb")
	_drop_halo_mesh = TorusMesh.new()
	_drop_halo_mesh.inner_radius = 0.16
	_drop_halo_mesh.outer_radius = 0.22
	_drop_halo_mesh.rings = 16
	_drop_halo_mesh.ring_segments = 6

	_drop_halo_mat = StandardMaterial3D.new()
	_drop_halo_mat.albedo_color = Color(1.0, 0.94, 0.72, 0.72)
	_drop_halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_drop_halo_mat.emission_enabled = true
	_drop_halo_mat.emission = Color(1.0, 0.92, 0.64)
	_drop_halo_mat.emission_energy_multiplier = 0.65
	_drop_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_drop_gold_halo_mat = StandardMaterial3D.new()
	_drop_gold_halo_mat.albedo_color = Color(1.0, 0.84, 0.22, 0.88)
	_drop_gold_halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_drop_gold_halo_mat.emission_enabled = true
	_drop_gold_halo_mat.emission = Color(1.0, 0.82, 0.18)
	_drop_gold_halo_mat.emission_energy_multiplier = 1.25
	_drop_gold_halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_drop_shadow_mesh = CylinderMesh.new()
	_drop_shadow_mesh.top_radius = 0.16
	_drop_shadow_mesh.bottom_radius = 0.16
	_drop_shadow_mesh.height = 0.015
	_drop_shadow_mat = StandardMaterial3D.new()
	_drop_shadow_mat.albedo_color = Color(0.14, 0.09, 0.06, 0.26)
	_drop_shadow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_drop_shadow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_drop_gold_override_mat = _make_simple_mat(Color(1.0, 0.84, 0.22), 0.18, 0.65, 0.45)

func _apply_gold_override(n: Node, mat: Material) -> void:
	if n is MeshInstance3D:
		n.material_override = mat
	for ch in n.get_children():
		_apply_gold_override(ch, mat)

func _orient_drop_node(node: Node3D, surf_pos: Vector3, spin_angle: float, bob_h: float, sc: float) -> void:
	var n := surf_pos.normalized()
	var ref := Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.FORWARD
	var rx := ref.cross(n).normalized()
	var rz := n.cross(rx).normalized()
	var b := Basis(rx, n, rz) * Basis(Vector3.UP, spin_angle)
	node.position = n * (RADIUS + 0.08 + bob_h)
	node.basis = b
	node.scale = Vector3.ONE * sc

func spawn_hair_drop(world_pos: Vector3, count: int, coin_value: int, is_gold: bool = false) -> int:
	if count <= 0:
		return -1
	_ensure_drop_resources()
	var origin_surf := world_pos.normalized() * RADIUS
	# Pop visibly outward along a random tangent onto the scalp so player ALWAYS sees hair land on the ground!
	var n := origin_surf.normalized()
	var ref := Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.FORWARD
	var tx := ref.cross(n).normalized()
	var tz := n.cross(tx).normalized()
	var ang := _rng.randf() * TAU
	var hop_dist := _rng.randf_range(0.62, 1.28)
	var surf_pos := (origin_surf + (tx * cos(ang) + tz * sin(ang)) * hop_dist).normalized() * RADIUS

	# Smart nearby merge keeps FPS butter-smooth during big AoE sweeps & creates chunky loot bundles!
	var merge_r2 := 1.75 * 1.75
	var force_merge := dropped_hairs.size() >= 180
	var best_idx := -1
	var best_d2 := INF if force_merge else merge_r2
	for i in dropped_hairs.size():
		var d: Dictionary = dropped_hairs[i]
		if bool(d["is_gold"]) != is_gold:
			continue
		var d2 := (d["pos"] as Vector3).distance_squared_to(surf_pos)
		if d2 < best_d2:
			best_d2 = d2
			best_idx = i
	if best_idx >= 0:
		var existing: Dictionary = dropped_hairs[best_idx]
		existing["count"] = int(existing["count"]) + count
		existing["coins"] = int(existing["coins"]) + coin_value
		existing["base_scale"] = 0.46 + clampf(log(float(maxi(1, int(existing["count"])))) * 0.085, 0.0, 0.28)
		existing["pickup_delay"] = maxf(float(existing.get("pickup_delay", 0.0)), 0.38)
		existing["pop_bump"] = 0.30
		return int(existing["id"])

	var root := Node3D.new()
	if _drop_scene:
		var vis: Node3D = _drop_scene.instantiate()
		if is_gold:
			_apply_gold_override(vis, _drop_gold_override_mat)
		root.add_child(vis)

	# Subtle warm highlight ground ring so plucked hairs stand out softly against black hair forest
	var halo := MeshInstance3D.new()
	halo.mesh = _drop_halo_mesh
	halo.material_override = _drop_gold_halo_mat if is_gold else _drop_halo_mat
	halo.position = Vector3(0.0, 0.03, 0.0)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(halo)

	var sh := MeshInstance3D.new()
	sh.mesh = _drop_shadow_mesh
	sh.material_override = _drop_shadow_mat
	sh.position = Vector3(0.0, -0.05, 0.0)
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sh)

	_drop_root.add_child(root)
	var drop_id := _next_drop_id
	_next_drop_id += 1
	var base_sc := 0.46 + clampf(log(float(maxi(1, count))) * 0.085, 0.0, 0.28)
	var ph := _rng.randf() * TAU
	_orient_drop_node(root, origin_surf, ph, 0.12, base_sc)

	dropped_hairs.append({
		"id": drop_id,
		"node": root,
		"start_pos": origin_surf,
		"land_pos": surf_pos,
		"pos": origin_surf,
		"arc_t": 0.0,
		"pickup_delay": 0.65,
		"pop_bump": 0.0,
		"count": count,
		"coins": coin_value,
		"is_gold": is_gold,
		"claimed_by": -1,
		"phase": ph,
		"base_scale": base_sc
	})
	return drop_id

func _update_drops(delta: float, t_sec: float) -> void:
	for d in dropped_hairs:
		var node: Node3D = d["node"]
		if not is_instance_valid(node):
			continue
		var pdelay: float = maxf(0.0, float(d.get("pickup_delay", 0.0)) - delta)
		d["pickup_delay"] = pdelay
		var ph: float = float(d["phase"])
		var arc_t: float = float(d.get("arc_t", 1.0))
		var bob := 0.0
		if arc_t < 1.0:
			arc_t = minf(1.0, arc_t + delta / 0.40)
			d["arc_t"] = arc_t
			var sp: Vector3 = d["start_pos"]
			var lp: Vector3 = d["land_pos"]
			d["pos"] = sp.lerp(lp, arc_t).normalized() * RADIUS
			bob = sin(arc_t * PI) * 0.44
		else:
			var pb: float = maxf(0.0, float(d.get("pop_bump", 0.0)) - delta * 2.4)
			d["pop_bump"] = pb
			bob = 0.03 + 0.03 * sin(t_sec * 3.4 + ph) + sin(pb * PI) * 0.20
		var sc: float = float(d["base_scale"]) * (1.0 + 0.05 * sin(t_sec * 4.2 + ph))
		_orient_drop_node(node, d["pos"], ph + t_sec * 0.95, bob, sc)

func collect_drops_for_player(player_pos: Vector3, pickup_radius: float, magnet_radius: float, bag_space: int, delta: float, ignore_delay: bool = false) -> Dictionary:
	var out := {"count": 0, "coins": 0, "golden": 0, "pulled": false}
	if bag_space <= 0 or dropped_hairs.is_empty():
		return out
	var pr2 := pickup_radius * pickup_radius
	var mr2 := maxf(pickup_radius, magnet_radius) * maxf(pickup_radius, magnet_radius)
	var remaining_space := bag_space
	var pull_speed := 13.0 + magnet_radius * 0.65

	var i := dropped_hairs.size() - 1
	while i >= 0 and remaining_space > 0:
		var d: Dictionary = dropped_hairs[i]
		# Let freshly plucked hair visibly hop & land on the ground before auto/touch pickup!
		if not ignore_delay and float(d.get("pickup_delay", 0.0)) > 0.0:
			i -= 1
			continue
		var dpos: Vector3 = d["pos"]
		var d2 := dpos.distance_squared_to(player_pos)
		if magnet_radius > 0.1 and d2 <= mr2 and d2 > pr2:
			# Magnetic auto-pickup (unlocked mid-game!) pulls settled glowing bundles into the sack!
			var to_p := player_pos - dpos
			var step := minf(to_p.length(), pull_speed * delta)
			dpos = (dpos + to_p.normalized() * step).normalized() * RADIUS
			d["pos"] = dpos
			d["land_pos"] = dpos
			d["arc_t"] = 1.0
			d["claimed_by"] = -1
			d2 = dpos.distance_squared_to(player_pos)
			out["pulled"] = true

		if d2 <= pr2:
			var cnt: int = int(d["count"])
			var cval: int = int(d["coins"])
			var is_g: bool = bool(d["is_gold"])
			if cnt <= remaining_space:
				out["count"] += cnt
				out["coins"] += cval
				if is_g:
					out["golden"] += cnt
				remaining_space -= cnt
				_spawn_puff_fx(dpos, is_g, 0.55)
				if is_instance_valid(d["node"]):
					d["node"].queue_free()
				dropped_hairs.remove_at(i)
			else:
				var take_c := maxi(1, int(round(float(cval) * (float(remaining_space) / float(cnt)))))
				take_c = mini(take_c, cval)
				out["count"] += remaining_space
				out["coins"] += take_c
				if is_g:
					out["golden"] += remaining_space
				d["count"] = cnt - remaining_space
				d["coins"] = maxi(1, cval - take_c)
				d["base_scale"] = 0.46 + clampf(log(float(maxi(1, int(d["count"])))) * 0.085, 0.0, 0.28)
				_spawn_puff_fx(dpos, is_g, 0.42)
				remaining_space = 0
		i -= 1
	return out

func release_drop_claim(claimer_id: int) -> void:
	for d in dropped_hairs:
		if int(d["claimed_by"]) == claimer_id:
			d["claimed_by"] = -1

func find_best_drop_for_helper(from_pos: Vector3, claimer_id: int) -> Dictionary:
	release_drop_claim(claimer_id)
	if dropped_hairs.is_empty():
		return {"found": false}
	var best_idx := -1
	var best_d2 := INF
	var fallback_idx := -1
	var fallback_d2 := INF
	for i in dropped_hairs.size():
		var d: Dictionary = dropped_hairs[i]
		var d2 := (d["pos"] as Vector3).distance_squared_to(from_pos)
		if int(d["claimed_by"]) == -1:
			if d2 < best_d2:
				best_d2 = d2
				best_idx = i
		elif int(d["count"]) > 2 and d2 < fallback_d2:
			fallback_d2 = d2
			fallback_idx = i
	var chosen := best_idx if best_idx >= 0 else fallback_idx
	if chosen < 0:
		return {"found": false}
	if best_idx >= 0:
		dropped_hairs[chosen]["claimed_by"] = claimer_id
	return {"found": true, "id": int(dropped_hairs[chosen]["id"]), "pos": dropped_hairs[chosen]["pos"]}

func get_drop_pos(drop_id: int) -> Vector3:
	for d in dropped_hairs:
		if int(d["id"]) == drop_id:
			return d["pos"]
	return Vector3.ZERO

func take_from_drop(drop_id: int, max_count: int) -> Dictionary:
	for i in dropped_hairs.size():
		var d: Dictionary = dropped_hairs[i]
		if int(d["id"]) != drop_id:
			continue
		var cnt: int = int(d["count"])
		var cval: int = int(d["coins"])
		var is_g: bool = bool(d["is_gold"])
		var pos: Vector3 = d["pos"]
		if cnt <= max_count:
			if is_instance_valid(d["node"]):
				d["node"].queue_free()
			dropped_hairs.remove_at(i)
			return {"count": cnt, "coins": cval, "is_gold": is_g, "pos": pos}
		else:
			var take_c := maxi(1, int(round(float(cval) * (float(max_count) / float(cnt)))))
			take_c = mini(take_c, cval)
			d["count"] = cnt - max_count
			d["coins"] = maxi(1, cval - take_c)
			d["claimed_by"] = -1
			d["base_scale"] = 0.46 + clampf(log(float(maxi(1, int(d["count"])))) * 0.085, 0.0, 0.28)
			return {"count": max_count, "coins": take_c, "is_gold": is_g, "pos": pos}
	return {"count": 0, "coins": 0, "is_gold": false, "pos": Vector3.ZERO}

func get_total_dropped_hairs() -> int:
	var s := 0
	for d in dropped_hairs:
		s += int(d["count"])
	return s

func count_drops_near(world_pos: Vector3, radius: float) -> int:
	var r2 := radius * radius
	var s := 0
	for d in dropped_hairs:
		if (d["pos"] as Vector3).distance_squared_to(world_pos) <= r2:
			s += int(d["count"])
	return s

func clear_all_drops() -> void:
	for d in dropped_hairs:
		if is_instance_valid(d["node"]):
			d["node"].queue_free()
	dropped_hairs.clear()

func collect_all_drops_instant() -> Dictionary:
	var total_n := 0
	var total_c := 0
	for d in dropped_hairs:
		total_n += int(d["count"])
		total_c += int(d["coins"])
		if is_instance_valid(d["node"]):
			d["node"].queue_free()
	dropped_hairs.clear()
	return {"count": total_n, "coins": total_c}

# -------------------------------------------------------------------------
# Compact 100,000-Hair Bitset Save / Load (12.5 KB raw -> ~16 KB Base64!)
# Restores the exact bald paths & spots you carved on the planet in <15ms.
# -------------------------------------------------------------------------
func export_plucked_bitset_b64() -> String:
	var byte_len := (TOTAL_HAIRS + 7) >> 3
	var bytes := PackedByteArray()
	bytes.resize(byte_len)
	for i in TOTAL_HAIRS:
		if _hair_alive[i] == 0:
			bytes[i >> 3] |= (1 << (i & 7))
	return Marshalls.raw_to_base64(bytes)

func import_plucked_bitset_b64(b64: String) -> int:
	if b64.is_empty():
		return 0
	var bytes := Marshalls.base64_to_raw(b64)
	var expected := (TOTAL_HAIRS + 7) >> 3
	if bytes.size() != expected:
		return 0
	var restored_plucked := 0
	for i in TOTAL_HAIRS:
		var plucked := (bytes[i >> 3] & (1 << (i & 7))) != 0
		if plucked and _hair_alive[i] == 1:
			_remove_hair(i)
			restored_plucked += 1
	return restored_plucked

# Dev-mode fast progress skip (cleanly plucks N hairs nearest to a target or globally)
func dev_clear_hairs(count: int, near_pos: Vector3 = Vector3.ZERO) -> int:
	var cleared := 0
	if count <= 0 or remaining_hairs <= 0:
		return 0
	if near_pos.length_squared() > 1.0 and count <= 500:
		var res := damage_in_radius(near_pos, 32.0, count, 1e9, "tape", near_pos + near_pos.normalized(), 10)
		return int(res["count"])
	for i in TOTAL_HAIRS:
		if cleared >= count or remaining_hairs <= 0:
			break
		if _hair_alive[i] == 1:
			_remove_hair(i)
			cleared += 1
	return cleared

# -------------------------------------------------------------------------
# Load Sculpted 6-Sided Organic S-Curve Hair Lock from Blender 5.3 GLB
# -------------------------------------------------------------------------
func _extract_first_mesh(node: Node) -> Mesh:
	if node is MeshInstance3D and node.mesh != null:
		return node.mesh
	for child in node.get_children():
		var found := _extract_first_mesh(child)
		if found != null:
			return found
	return null

func _create_hair_mesh() -> Mesh:
	var hair_scene: PackedScene = load("res://assets/models/hair_strand.glb")
	if hair_scene:
		var inst := hair_scene.instantiate()
		var extracted := _extract_first_mesh(inst)
		inst.free()
		if extracted != null:
			return extracted

	# Fallback procedural mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var heights := [0.0, 0.82, 1.75, 2.68, 3.35]
	var radii := [0.112, 0.098, 0.074, 0.038, 0.004]
	var bends := [0.0, 0.06, 0.22, 0.50, 0.82]
	var uvs := [0.0, 0.24, 0.52, 0.80, 1.0]
	var sides := 4

	var rings: Array = []
	for r_i in 5:
		var ring: Array[Vector3] = []
		var h: float = heights[r_i]
		var rad: float = radii[r_i]
		var bend: float = bends[r_i]
		for k in sides:
			var ang := float(k) * (TAU / float(sides)) + PI * 0.25
			ring.append(Vector3(cos(ang) * rad, h, sin(ang) * rad + bend))
		rings.append(ring)

	for seg in 3:
		var r0: Array = rings[seg]
		var r1: Array = rings[seg + 1]
		var v0: float = uvs[seg]
		var v1: float = uvs[seg + 1]
		for k in sides:
			var kn := (k + 1) % sides
			var a: Vector3 = r0[k]
			var b: Vector3 = r0[kn]
			var c: Vector3 = r1[kn]
			var d: Vector3 = r1[k]
			st.set_uv(Vector2(0.0, v0)); st.add_vertex(a)
			st.set_uv(Vector2(1.0, v0)); st.add_vertex(b)
			st.set_uv(Vector2(1.0, v1)); st.add_vertex(c)

			st.set_uv(Vector2(0.0, v0)); st.add_vertex(a)
			st.set_uv(Vector2(1.0, v1)); st.add_vertex(c)
			st.set_uv(Vector2(0.0, v1)); st.add_vertex(d)

	var tip := Vector3(0.0, heights[4], bends[4])
	var r3: Array = rings[3]
	for k in sides:
		var kn := (k + 1) % sides
		st.set_uv(Vector2(0.0, uvs[3])); st.add_vertex(r3[k])
		st.set_uv(Vector2(1.0, uvs[3])); st.add_vertex(r3[kn])
		st.set_uv(Vector2(0.5, 1.0)); st.add_vertex(tip)

	st.generate_normals()
	return st.commit()

# -------------------------------------------------------------------------
# Generate 100,000 Real Individual Hairs with Bald Base Clearing & Zone HP
# -------------------------------------------------------------------------
func _is_scalp_hair_zone(n: Vector3) -> bool:
	var crown_arc := Vector3.UP.angle_to(n) * RADIUS
	if crown_arc < BASE_CLEAR_R:
		return false

	var hairline := n.y - n.z * 0.48
	if hairline < -0.05:
		return false

	var left_ear := Vector3(-0.985, -0.10, 0.08).normalized()
	var right_ear := Vector3(0.985, -0.10, 0.08).normalized()
	if n.dot(left_ear) > 0.945 or n.dot(right_ear) > 0.945:
		return false

	# Keep a clean 1.45m nest around each chest so it is clearly visible in First-Person!
	var surf_p := n * RADIUS
	for ch in chests:
		if surf_p.distance_squared_to(ch["pos"]) < 1.45 * 1.45:
			return false
	return true

func _dir_to_cell(n: Vector3) -> int:
	var lat := clampf((asin(clampf(n.y, -1.0, 1.0)) / PI) + 0.5, 0.0, 0.9999)
	var lon := fposmod(atan2(n.z, n.x) / TAU + 1.0, 0.9999)
	var r := int(lat * float(GRID_LAT))
	var c := int(lon * float(GRID_LON))
	return r * GRID_LON + c

func _dir_to_chunk(n: Vector3) -> int:
	var lat := clampf((asin(clampf(n.y, -1.0, 1.0)) / PI) + 0.5, 0.0, 0.9999)
	var lon := fposmod(atan2(n.z, n.x) / TAU + 1.0, 0.9999)
	var az := int(lon * float(CHUNK_AZ))
	var el := int(lat * float(CHUNK_EL))
	return el * CHUNK_AZ + az

func _generate_100k_hairs() -> void:
	_hair_pos.resize(TOTAL_HAIRS)
	_hair_alive.resize(TOTAL_HAIRS)
	_hair_golden.resize(TOTAL_HAIRS)
	_hair_zone.resize(TOTAL_HAIRS)
	_hair_hp.resize(TOTAL_HAIRS)
	_hair_max_hp.resize(TOTAL_HAIRS)
	_hair_chunk.resize(TOTAL_HAIRS)
	_hair_local_idx.resize(TOTAL_HAIRS)
	_hair_cell.resize(TOTAL_HAIRS)
	_hair_phase.resize(TOTAL_HAIRS)
	_hair_scale.resize(TOTAL_HAIRS)

	_cell_buckets.resize(GRID_SIZE)
	_cell_pos_in_active.resize(GRID_SIZE)
	for i in GRID_SIZE:
		_cell_pos_in_active[i] = -1

	var cell_temp: Array = []
	cell_temp.resize(GRID_SIZE)
	for i in GRID_SIZE:
		cell_temp[i] = []
	var chunk_temp: Array = []
	chunk_temp.resize(CHUNK_COUNT)
	for i in CHUNK_COUNT:
		chunk_temp[i] = []

	var golden_angle := PI * (3.0 - sqrt(5.0))
	var candidates := 230000
	var idx := 0

	for k in candidates:
		if idx >= TOTAL_HAIRS:
			break
		var y := 1.0 - (float(k) + 0.5) * (2.0 / float(candidates))
		var r_xy := sqrt(maxf(0.0, 1.0 - y * y))
		var theta := golden_angle * float(k)
		var n := Vector3(cos(theta) * r_xy, y, sin(theta) * r_xy)
		n = (n + Vector3(_rng.randf_range(-0.0035, 0.0035), _rng.randf_range(-0.0035, 0.0035), _rng.randf_range(-0.0035, 0.0035))).normalized()
		if not _is_scalp_hair_zone(n):
			continue
		_assign_hair(idx, n, chunk_temp, cell_temp)
		idx += 1

	while idx < TOTAL_HAIRS:
		var n := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-0.1, 1.0), _rng.randf_range(-1.0, 0.6)).normalized()
		if not _is_scalp_hair_zone(n):
			continue
		_assign_hair(idx, n, chunk_temp, cell_temp)
		idx += 1

	_cell_buckets = cell_temp
	for c in GRID_SIZE:
		if _cell_buckets[c].size() > 0:
			_cell_pos_in_active[c] = _non_empty_cells.size()
			_non_empty_cells.append(c)

	var hair_root := Node3D.new()
	hair_root.name = "HairChunks"
	add_child(hair_root)

	for ch in CHUNK_COUNT:
		var list: Array = chunk_temp[ch]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _hair_mesh
		mm.instance_count = list.size()

		var aabb_min := Vector3(INF, INF, INF)
		var aabb_max := Vector3(-INF, -INF, -INF)

		for local_i in list.size():
			var h_idx: int = list[local_i]
			var pos := _hair_pos[h_idx]
			var n := pos.normalized()
			var xf := _make_hair_transform(pos, n, _hair_scale[h_idx], _hair_phase[h_idx], false)
			mm.set_instance_transform(local_i, xf)
			var type_code := float(_hair_zone[h_idx]) * 0.1
			mm.set_instance_custom_data(local_i, Color(type_code, _hair_phase[h_idx], 0.0, 0.0))

			var tip := pos + n * 6.0
			aabb_min = aabb_min.min(pos).min(tip)
			aabb_max = aabb_max.max(pos).max(tip)

		var mmi := MultiMeshInstance3D.new()
		mmi.name = "HairChunk_%d" % ch
		mmi.multimesh = mm
		mmi.material_override = _hair_mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if list.size() > 0:
			mmi.custom_aabb = AABB(aabb_min - Vector3.ONE * 2.0, (aabb_max - aabb_min) + Vector3.ONE * 4.0)
		hair_root.add_child(mmi)
		_chunks.append(mmi)

	# Spawn rare gleaming Golden Hairs around outer clearing & across the planet
	spawn_golden_hairs(4, Vector3(0.0, RADIUS, 0.0), 16.0)
	spawn_golden_hairs(14, Vector3.ZERO, 999.0)

func _assign_hair(idx: int, n: Vector3, chunk_temp: Array, cell_temp: Array) -> void:
	var arc_dist := Vector3.UP.angle_to(n) * RADIUS
	var zone_cfg := GameData.get_zone_for_arc_dist(arc_dist)
	var zid: int = zone_cfg["id"]
	var hp: float = float(zone_cfg["hp"])

	_hair_pos[idx] = n * RADIUS
	_hair_alive[idx] = 1
	_hair_golden[idx] = 0
	_hair_zone[idx] = zid
	_hair_hp[idx] = hp
	_hair_max_hp[idx] = hp

	var ch := _dir_to_chunk(n)
	var cell := _dir_to_cell(n)
	_hair_chunk[idx] = ch
	_hair_local_idx[idx] = chunk_temp[ch].size()
	_hair_cell[idx] = cell
	_hair_phase[idx] = _rng.randf() * TAU
	var zone_size_boost := 1.0 + float(zid) * 0.09
	_hair_scale[idx] = _rng.randf_range(0.84, 1.24) * zone_size_boost

	chunk_temp[ch].append(idx)
	cell_temp[cell].append(idx)

func _make_hair_transform(pos: Vector3, normal: Vector3, h_scale: float, yaw: float, is_golden: bool) -> Transform3D:
	var ref := Vector3.RIGHT if absf(normal.x) < 0.9 else Vector3.FORWARD
	var t1 := ref.cross(normal).normalized()
	var t2 := normal.cross(t1).normalized()
	var ca := cos(yaw)
	var sa := sin(yaw)
	var rx := t1 * ca + t2 * sa
	var rz := -t1 * sa + t2 * ca
	var width_s := h_scale * (1.35 if is_golden else 1.0)
	var height_s := h_scale * (1.58 if is_golden else 1.0)
	var b := Basis(rx * width_s, normal * height_s, rz * width_s)
	return Transform3D(b, pos - normal * 0.12)

func _sync_hair_custom(h_idx: int) -> void:
	var ch := _hair_chunk[h_idx]
	var li := _hair_local_idx[h_idx]
	var type_code := 1.0 if _hair_golden[h_idx] == 1 else float(_hair_zone[h_idx]) * 0.1
	var dmg_ratio := clampf(1.0 - (_hair_hp[h_idx] / maxf(0.01, _hair_max_hp[h_idx])), 0.0, 0.99)
	var hl := 1.0 if h_idx == _hovered_hair else 0.0
	_chunks[ch].multimesh.set_instance_custom_data(li, Color(type_code, _hair_phase[h_idx], dmg_ratio, hl))

# -------------------------------------------------------------------------
# Golden Hair Spawning & Scalp Baldness Polish
# -------------------------------------------------------------------------
func spawn_golden_hairs(count: int, near_pos: Vector3 = Vector3.ZERO, max_dist: float = 999.0) -> int:
	if _non_empty_cells.is_empty():
		return 0
	var spawned := 0
	var attempts := count * 16
	var search_near := near_pos.length_squared() > 1.0 and max_dist < 80.0
	var candidates: Array[int] = []
	if search_near:
		candidates = _query_cells_near(near_pos, max_dist)

	for _i in attempts:
		if spawned >= count:
			break
		var h_idx := -1
		if search_near and candidates.size() > 0:
			var cell: int = candidates[_rng.randi() % candidates.size()]
			var bucket: Array = _cell_buckets[cell]
			if bucket.is_empty():
				continue
			h_idx = bucket[_rng.randi() % bucket.size()]
		else:
			if _non_empty_cells.is_empty():
				break
			var cell: int = _non_empty_cells[_rng.randi() % _non_empty_cells.size()]
			var bucket: Array = _cell_buckets[cell]
			if bucket.is_empty():
				continue
			h_idx = bucket[_rng.randi() % bucket.size()]

		if h_idx < 0 or _hair_alive[h_idx] == 0 or _hair_golden[h_idx] == 1:
			continue
		if search_near and _hair_pos[h_idx].distance_to(near_pos) > max_dist:
			continue

		_hair_golden[h_idx] = 1
		_hair_max_hp[h_idx] *= 2.4
		_hair_hp[h_idx] = _hair_max_hp[h_idx]
		var ch := _hair_chunk[h_idx]
		var local_i := _hair_local_idx[h_idx]
		var mm := _chunks[ch].multimesh
		var pos := _hair_pos[h_idx]
		mm.set_instance_transform(local_i, _make_hair_transform(pos, pos.normalized(), _hair_scale[h_idx], _hair_phase[h_idx], true))
		_sync_hair_custom(h_idx)
		spawned += 1
	return spawned

func set_scalp_shine(bald_ratio: float, extra_shine: float) -> void:
	if _scalp_mat:
		_scalp_mat.set_shader_parameter("bald_ratio", clampf(bald_ratio, 0.0, 1.0))
		_scalp_mat.set_shader_parameter("shine_boost", clampf(extra_shine, 0.0, 2.0))

func get_bald_ratio() -> float:
	return float(plucked_hairs) / float(TOTAL_HAIRS)

# -------------------------------------------------------------------------
# Fast Spatial Queries & Multi-Tug HP Plucking
# -------------------------------------------------------------------------
func _query_cells_near(world_pos: Vector3, radius: float) -> Array[int]:
	var n := world_pos.normalized()
	var center_lat := clampf((asin(clampf(n.y, -1.0, 1.0)) / PI) + 0.5, 0.0, 0.9999)
	var center_lon := fposmod(atan2(n.z, n.x) / TAU + 1.0, 0.9999)
	var r0 := int(center_lat * float(GRID_LAT))
	var c0 := int(center_lon * float(GRID_LON))

	var ang_rad := clampf(radius / RADIUS, 0.02, 1.45)
	var lat_span := maxi(1, int(ceil(ang_rad / (PI / float(GRID_LAT)))))
	var cos_lat := maxf(0.15, sqrt(maxf(0.0, 1.0 - n.y * n.y)))
	var lon_span := mini(GRID_LON / 2, maxi(1, int(ceil((ang_rad / cos_lat) / (TAU / float(GRID_LON))))))

	var cells: Array[int] = []
	for dr in range(-lat_span, lat_span + 1):
		var rr := r0 + dr
		if rr < 0 or rr >= GRID_LAT:
			continue
		if lon_span >= GRID_LON / 2:
			for cc in GRID_LON:
				var cid := rr * GRID_LON + cc
				if _cell_buckets[cid].size() > 0:
					cells.append(cid)
		else:
			for dc in range(-lon_span, lon_span + 1):
				var cc := posmod(c0 + dc, GRID_LON)
				var cid := rr * GRID_LON + cc
				if _cell_buckets[cid].size() > 0:
					cells.append(cid)
	return cells

func find_nearest_hair(world_pos: Vector3, max_radius: float) -> int:
	var cells := _query_cells_near(world_pos, max_radius)
	var best_idx := -1
	var best_d2 := max_radius * max_radius
	for cid in cells:
		var bucket: Array = _cell_buckets[cid]
		for h_idx in bucket:
			var d2 := _hair_pos[h_idx].distance_squared_to(world_pos)
			if d2 < best_d2:
				best_d2 = d2
				best_idx = h_idx
	return best_idx

func count_hairs_near(world_pos: Vector3, radius: float = 1.75, cap: int = 24) -> int:
	var cells := _query_cells_near(world_pos, radius)
	var r2 := radius * radius
	var cnt := 0
	for cid in cells:
		var bucket: Array = _cell_buckets[cid]
		for h_idx in bucket:
			if _hair_pos[h_idx].distance_squared_to(world_pos) <= r2:
				cnt += 1
				if cnt >= cap:
					return cnt
	return cnt

func find_target_hair_for_helper(world_pos: Vector3, prefer_radius: float, max_comfortable_hp: float) -> Vector3:
	if _non_empty_cells.is_empty():
		return Vector3.ZERO
	# 1. Search nearby cells for a hair within comfortable killing HP
	var near_cells := _query_cells_near(world_pos, prefer_radius)
	var best_pos := Vector3.ZERO
	var best_score := INF
	for cid in near_cells:
		var bucket: Array = _cell_buckets[cid]
		if bucket.is_empty():
			continue
		var step := maxi(1, bucket.size() / 6)
		for bi in range(0, bucket.size(), step):
			var h_idx: int = bucket[bi]
			var hp := _hair_max_hp[h_idx]
			var d := _hair_pos[h_idx].distance_to(world_pos)
			var penalty := 0.0 if hp <= max_comfortable_hp else (hp / maxf(1.0, max_comfortable_hp)) * 22.0
			var score := d + penalty
			if score < best_score:
				best_score = score
				best_pos = _hair_pos[h_idx]
	if best_pos.length_squared() > 1.0 and best_score < prefer_radius + 18.0:
		return best_pos

	# 2. Sample active cells across the planet preferring lowest-HP frontier hairs!
	var samples := mini(48, _non_empty_cells.size())
	var global_pos := Vector3.ZERO
	var global_score := INF
	for _i in samples:
		var cid: int = _non_empty_cells[_rng.randi() % _non_empty_cells.size()]
		var bucket: Array = _cell_buckets[cid]
		if bucket.is_empty():
			continue
		var h_idx: int = bucket[_rng.randi() % bucket.size()]
		var hp := _hair_max_hp[h_idx]
		var d := _hair_pos[h_idx].distance_to(world_pos)
		var penalty := 0.0 if hp <= max_comfortable_hp else (hp / maxf(1.0, max_comfortable_hp)) * 60.0
		var score := d * 0.45 + penalty
		if score < global_score:
			global_score = score
			global_pos = _hair_pos[h_idx]
	return global_pos if global_pos.length_squared() > 1.0 else find_any_remaining_hair_near(world_pos, prefer_radius)

func find_any_remaining_hair_near(world_pos: Vector3, prefer_radius: float = 16.0) -> Vector3:
	if _non_empty_cells.is_empty():
		return Vector3.ZERO
	var near_idx := find_nearest_hair(world_pos, prefer_radius)
	if near_idx >= 0:
		return _hair_pos[near_idx]
	var best_pos := Vector3.ZERO
	var best_d2 := INF
	var samples := mini(28, _non_empty_cells.size())
	for _i in samples:
		var cid: int = _non_empty_cells[_rng.randi() % _non_empty_cells.size()]
		var bucket: Array = _cell_buckets[cid]
		if bucket.is_empty():
			continue
		var p := _hair_pos[bucket[0]]
		var d2 := p.distance_squared_to(world_pos)
		if d2 < best_d2:
			best_d2 = d2
			best_pos = p
	return best_pos

func set_hovered_hair(h_idx: int) -> void:
	if h_idx == _hovered_hair:
		return
	var prev := _hovered_hair
	_hovered_hair = h_idx
	if prev >= 0 and _hair_alive[prev] == 1:
		_sync_hair_custom(prev)
	if _hovered_hair >= 0 and _hair_alive[_hovered_hair] == 1:
		_sync_hair_custom(_hovered_hair)

func get_hair_info(h_idx: int) -> Dictionary:
	if h_idx < 0 or h_idx >= TOTAL_HAIRS or _hair_alive[h_idx] == 0:
		return {"valid": false}
	var zid: int = _hair_zone[h_idx]
	return {
		"valid": true,
		"hp": _hair_hp[h_idx],
		"max_hp": _hair_max_hp[h_idx],
		"golden": _hair_golden[h_idx] == 1,
		"zone_id": zid,
		"zone_name": GameData.HAIR_ZONES[zid]["name"]
	}

func is_hair_golden(h_idx: int) -> bool:
	return h_idx >= 0 and h_idx < TOTAL_HAIRS and _hair_golden[h_idx] == 1

func get_hair_pos(h_idx: int) -> Vector3:
	return _hair_pos[h_idx]

func damage_in_radius(center_pos: Vector3, radius: float, max_count: int, damage: float, style: String = "tweezer", pull_target: Vector3 = Vector3.ZERO, fx_budget: int = 8, execute_threshold: float = 0.0) -> Dictionary:
	var result := {
		"count": 0,
		"tugged": 0,
		"golden": 0,
		"executed": 0,
		"base_coins": 0,
		"golden_base_coins": 0,
		"center": center_pos,
		"max_dmg_ratio": 0.0
	}
	if max_count <= 0 or damage <= 0.0 or remaining_hairs <= 0:
		return result

	var cells := _query_cells_near(center_pos, radius)
	if cells.is_empty():
		return result

	var r2 := radius * radius
	var chosen: Array[int] = []

	if max_count == 1:
		var best := -1
		var best_d2 := r2
		for cid in cells:
			var bucket: Array = _cell_buckets[cid]
			for h_idx in bucket:
				var d2 := _hair_pos[h_idx].distance_squared_to(center_pos)
				if d2 < best_d2:
					best_d2 = d2
					best = h_idx
		if best >= 0:
			chosen.append(best)
	else:
		var candidates: Array = []
		for cid in cells:
			var bucket: Array = _cell_buckets[cid]
			for h_idx in bucket:
				var d2 := _hair_pos[h_idx].distance_squared_to(center_pos)
				if d2 <= r2:
					candidates.append([d2 - float(_hair_golden[h_idx]) * 100.0, h_idx])
		if candidates.size() > max_count:
			candidates.sort_custom(func(a, b): return a[0] < b[0])
		var take := mini(max_count, candidates.size())
		for i in take:
			chosen.append(candidates[i][1])

	var fx_spawned := 0
	var avg_pos := Vector3.ZERO
	var touched := 0

	for h_idx in chosen:
		if _hair_alive[h_idx] == 0:
			continue
		var pos := _hair_pos[h_idx]
		var is_gold := _hair_golden[h_idx] == 1
		var z_coin: int = GameData.HAIR_ZONES[_hair_zone[h_idx]]["coin"]

		_hair_hp[h_idx] -= damage
		avg_pos += pos
		touched += 1

		var did_execute := false
		if execute_threshold > 0.0 and _hair_hp[h_idx] > 0.001 and (_hair_hp[h_idx] / maxf(0.01, _hair_max_hp[h_idx])) <= execute_threshold:
			_hair_hp[h_idx] = 0.0
			did_execute = true

		if _hair_hp[h_idx] <= 0.001:
			_remove_hair(h_idx)
			result["count"] += 1
			if did_execute:
				result["executed"] += 1
			if is_gold:
				result["golden"] += 1
				result["golden_base_coins"] += z_coin
			else:
				result["base_coins"] += z_coin
			if fx_spawned < fx_budget or is_gold:
				_spawn_pluck_fx(pos, is_gold, style, pull_target, _hair_scale[h_idx], _hair_phase[h_idx])
				_spawn_puff_fx(pos, is_gold, 0.68)
				fx_spawned += 1
		else:
			result["tugged"] += 1
			var ratio := clampf(1.0 - (_hair_hp[h_idx] / maxf(0.01, _hair_max_hp[h_idx])), 0.0, 0.99)
			result["max_dmg_ratio"] = maxf(float(result["max_dmg_ratio"]), ratio)
			_sync_hair_custom(h_idx)
			if fx_spawned < mini(4, fx_budget):
				_spawn_puff_fx(pos, is_gold, 0.52)
				fx_spawned += 1

	if touched > 0:
		result["center"] = avg_pos / float(touched)
	return result

# Overflow Area Damage: spends a total damage pool across nearest hairs in radius!
# E.g. 20 damage vs 10-HP hairs plucks 2 full hairs (10 + 10); 25 damage plucks 2 and deals 5 to a 3rd!
func damage_overflow_in_radius(center_pos: Vector3, radius: float, total_damage: float, style: String = "flea", pull_target: Vector3 = Vector3.ZERO, fx_budget: int = 4, max_targets: int = 48) -> Dictionary:
	var result := {
		"count": 0,
		"tugged": 0,
		"golden": 0,
		"executed": 0,
		"base_coins": 0,
		"golden_base_coins": 0,
		"center": center_pos,
		"max_dmg_ratio": 0.0
	}
	if total_damage <= 0.0 or remaining_hairs <= 0 or max_targets <= 0:
		return result

	var cells := _query_cells_near(center_pos, radius)
	if cells.is_empty():
		return result

	var r2 := radius * radius
	var candidates: Array = []
	for cid in cells:
		var bucket: Array = _cell_buckets[cid]
		for h_idx in bucket:
			var d2 := _hair_pos[h_idx].distance_squared_to(center_pos)
			if d2 <= r2:
				var gold_prio := -100.0 if (_hair_golden[h_idx] == 1 and _hair_hp[h_idx] <= total_damage) else 0.0
				candidates.append([d2 + gold_prio, h_idx])
	if candidates.is_empty():
		return result
	candidates.sort_custom(func(a, b): return a[0] < b[0])

	var rem_dmg := total_damage
	var fx_spawned := 0
	var avg_pos := Vector3.ZERO
	var touched := 0
	var limit := mini(max_targets, candidates.size())

	for i in limit:
		if rem_dmg <= 0.001:
			break
		var h_idx: int = candidates[i][1]
		if _hair_alive[h_idx] == 0:
			continue
		var pos := _hair_pos[h_idx]
		var is_gold := _hair_golden[h_idx] == 1
		var z_coin: int = GameData.HAIR_ZONES[_hair_zone[h_idx]]["coin"]
		var cur_hp := _hair_hp[h_idx]

		avg_pos += pos
		touched += 1

		if rem_dmg + 0.001 >= cur_hp:
			# Full kill with leftover damage overflowing cleanly to the next nearest hair!
			rem_dmg = maxf(0.0, rem_dmg - cur_hp)
			_hair_hp[h_idx] = 0.0
			_remove_hair(h_idx)
			result["count"] += 1
			if is_gold:
				result["golden"] += 1
				result["golden_base_coins"] += z_coin
			else:
				result["base_coins"] += z_coin
			if fx_spawned < fx_budget or is_gold:
				_spawn_pluck_fx(pos, is_gold, style, pull_target, _hair_scale[h_idx], _hair_phase[h_idx])
				_spawn_puff_fx(pos, is_gold, 0.65)
				fx_spawned += 1
		else:
			# Remaining overflow damage partially loosens this hair and exhausts the pool
			_hair_hp[h_idx] = cur_hp - rem_dmg
			rem_dmg = 0.0
			result["tugged"] += 1
			var ratio := clampf(1.0 - (_hair_hp[h_idx] / maxf(0.01, _hair_max_hp[h_idx])), 0.0, 0.99)
			result["max_dmg_ratio"] = maxf(float(result["max_dmg_ratio"]), ratio)
			_sync_hair_custom(h_idx)
			if fx_spawned < mini(3, fx_budget):
				_spawn_puff_fx(pos, is_gold, 0.50)
				fx_spawned += 1
			break

	if touched > 0:
		result["center"] = avg_pos / float(touched)
	return result

func _remove_hair(h_idx: int) -> void:
	if _hovered_hair == h_idx:
		_hovered_hair = -1
	_hair_alive[h_idx] = 0
	remaining_hairs -= 1
	plucked_hairs += 1

	var ch := _hair_chunk[h_idx]
	var local_i := _hair_local_idx[h_idx]
	_chunks[ch].multimesh.set_instance_transform(local_i, ZERO_XFORM)

	var cid := _hair_cell[h_idx]
	var bucket: Array = _cell_buckets[cid]
	var pos_in_bucket := bucket.find(h_idx)
	if pos_in_bucket >= 0:
		var last_i := bucket.size() - 1
		if pos_in_bucket != last_i:
			bucket[pos_in_bucket] = bucket[last_i]
		bucket.pop_back()
		if bucket.is_empty():
			var act_i := _cell_pos_in_active[cid]
			if act_i >= 0:
				var last_act := _non_empty_cells.size() - 1
				var moved_cid: int = _non_empty_cells[last_act]
				_non_empty_cells[act_i] = moved_cid
				_cell_pos_in_active[moved_cid] = act_i
				_non_empty_cells.pop_back()
				_cell_pos_in_active[cid] = -1

# -------------------------------------------------------------------------
# Pooled Plucked Hair (with Chunky White Root Bulb) & Cartoon White Smoke Bubbles
# -------------------------------------------------------------------------
func _build_fx_pools() -> void:
	var fx_root := Node3D.new()
	fx_root.name = "PluckFX"
	add_child(fx_root)

	var dark_hair_mat := _make_simple_mat(Color(0.035, 0.032, 0.040), 0.26)
	var gold_hair_mat := _make_simple_mat(Color(1.0, 0.84, 0.22), 0.20, 0.45, 0.45)
	var bulb_mat := _make_simple_mat(Color(0.98, 0.96, 0.92), 0.20, 0.20)

	_root_bulb_scene = load("res://assets/models/hair_root_bulb.glb")
	var bulb_mesh := SphereMesh.new()
	bulb_mesh.radius = 0.19
	bulb_mesh.height = 0.44
	bulb_mesh.radial_segments = 12
	bulb_mesh.rings = 8

	for _i in 110:
		var pivot := Node3D.new()
		pivot.visible = false

		var strand := MeshInstance3D.new()
		strand.mesh = _hair_mesh
		strand.material_override = dark_hair_mat
		pivot.add_child(strand)

		if _root_bulb_scene:
			var bulb_node: Node3D = _root_bulb_scene.instantiate()
			bulb_node.scale = Vector3.ONE * 0.95
			pivot.add_child(bulb_node)
		else:
			var bulb := MeshInstance3D.new()
			bulb.mesh = bulb_mesh
			bulb.material_override = bulb_mat
			bulb.position = Vector3(0.0, -0.06, 0.0)
			bulb.scale = Vector3.ONE * 0.85
			pivot.add_child(bulb)

		fx_root.add_child(pivot)
		_pluck_fx_pool.append({
			"node": pivot,
			"strand": strand,
			"dark_mat": dark_hair_mat,
			"gold_mat": gold_hair_mat,
			"active": false,
			"age": 0.0,
			"life": 0.64,
			"origin": Vector3.ZERO,
			"normal": Vector3.UP,
			"base_basis": Basis.IDENTITY,
			"fall_dir": Vector3.FORWARD,
			"hinge_axis": Vector3.RIGHT,
			"lift_h": 0.36,
			"slide_dist": 0.30,
			"h_scale": 1.0,
			"is_gold": false,
			"landed": false,
			"style": "tweezer"
		})

	var puff_mat := _make_simple_mat(Color(1.0, 1.0, 1.0), 0.94, 0.36)
	var gold_puff_mat := _make_simple_mat(Color(1.0, 0.94, 0.60), 0.84, 0.55)

	var puff_sphere := SphereMesh.new()
	puff_sphere.radius = 0.18
	puff_sphere.height = 0.36
	puff_sphere.radial_segments = 10
	puff_sphere.rings = 6

	for _i in 128:
		var cluster := Node3D.new()
		cluster.visible = false
		var subs: Array[MeshInstance3D] = []
		for k in 3:
			var b := MeshInstance3D.new()
			b.mesh = puff_sphere
			b.material_override = puff_mat
			var ang := float(k) * (TAU / 3.0)
			b.position = Vector3(cos(ang) * 0.16, float(k) * 0.07, sin(ang) * 0.16)
			b.scale = Vector3.ONE * (0.85 + float(k) * 0.14)
			cluster.add_child(b)
			subs.append(b)
		fx_root.add_child(cluster)
		_puff_pool.append({
			"node": cluster,
			"subs": subs,
			"white_mat": puff_mat,
			"gold_mat": gold_puff_mat,
			"active": false,
			"age": 0.0,
			"life": 0.42,
			"vel": Vector3.ZERO,
			"size_mult": 1.0
		})

	# Pooled curving 3D hair-transfer arcs (backpack -> recycling hopper!)
	_ensure_drop_resources()
	for _i in 24:
		var tnode := Node3D.new()
		tnode.visible = false
		if _drop_scene:
			tnode.add_child(_drop_scene.instantiate())
		fx_root.add_child(tnode)
		_transfer_pool.append({
			"node": tnode,
			"active": false,
			"age": 0.0,
			"life": 0.36,
			"from": Vector3.ZERO,
			"to": Vector3.ZERO,
			"arc_h": 1.4
		})

	# Pooled gleaming golden coins erupting out of the Recycling Station on cash-in!
	var coin_mesh := CylinderMesh.new()
	coin_mesh.top_radius = 0.14
	coin_mesh.bottom_radius = 0.14
	coin_mesh.height = 0.045
	coin_mesh.radial_segments = 14
	var coin_mat := _make_simple_mat(Color(1.0, 0.82, 0.18), 0.18, 0.65, 0.78)
	for _i in 32:
		var cmi := MeshInstance3D.new()
		cmi.mesh = coin_mesh
		cmi.material_override = coin_mat
		cmi.visible = false
		cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fx_root.add_child(cmi)
		_coin_pool.append({
			"node": cmi,
			"active": false,
			"age": 0.0,
			"life": 0.72,
			"vel": Vector3.ZERO,
			"normal": Vector3.UP
		})

func spawn_transfer_arc(from_pos: Vector3, to_pos: Vector3, _is_gold: bool = false) -> void:
	if _transfer_pool.is_empty():
		return
	var item: Dictionary = _transfer_pool[_transfer_cursor]
	_transfer_cursor = (_transfer_cursor + 1) % _transfer_pool.size()
	var node: Node3D = item["node"]
	node.visible = true
	node.position = from_pos
	node.scale = Vector3.ONE * 0.85
	item["active"] = true
	item["age"] = 0.0
	item["life"] = _rng.randf_range(0.28, 0.42)
	item["from"] = from_pos
	item["to"] = to_pos
	item["arc_h"] = _rng.randf_range(1.1, 2.0)

func spawn_coin_burst(world_pos: Vector3, burst_count: int = 8) -> void:
	if _coin_pool.is_empty():
		return
	var n := world_pos.normalized()
	var n_spawn := clampi(burst_count, 1, 14)
	for _k in n_spawn:
		var item: Dictionary = _coin_pool[_coin_cursor]
		_coin_cursor = (_coin_cursor + 1) % _coin_pool.size()
		var node: MeshInstance3D = item["node"]
		node.visible = true
		node.position = world_pos + Vector3(_rng.randf_range(-0.25, 0.25), _rng.randf_range(0.0, 0.25), _rng.randf_range(-0.25, 0.25))
		node.rotation = Vector3(_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU)
		node.scale = Vector3.ONE
		var tan_v := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)).slide(n).normalized()
		item["active"] = true
		item["age"] = 0.0
		item["life"] = _rng.randf_range(0.56, 0.82)
		item["normal"] = n
		item["vel"] = n * _rng.randf_range(4.2, 6.8) + tan_v * _rng.randf_range(0.8, 2.6)

func _spawn_pluck_fx(pos: Vector3, is_gold: bool, style: String, pull_target: Vector3, h_scale: float = 1.0, yaw: float = 0.0) -> void:
	var item: Dictionary = _pluck_fx_pool[_pluck_fx_cursor]
	_pluck_fx_cursor = (_pluck_fx_cursor + 1) % _pluck_fx_pool.size()

	var node: Node3D = item["node"]
	var strand: MeshInstance3D = item["strand"]
	strand.material_override = item["gold_mat"] if is_gold else item["dark_mat"]

	var n := pos.normalized()
	# Always topple strictly AWAY from the player (within a +-35 deg fan) so tall hairs crash to the ground
	# like felled trees with huge visual impact, and NEVER fly into the player's face!
	var fall_dir := (Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0)).slide(n)).normalized()
	if pull_target.length_squared() > 1.0:
		var away := (pos - pull_target).slide(n)
		if away.length_squared() > 0.002:
			var spread := _rng.randf_range(-0.60, 0.60)
			fall_dir = away.normalized().rotated(n, spread).normalized()
	if fall_dir.length_squared() < 0.01:
		var fallback := Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.FORWARD
		fall_dir = fallback.cross(n).normalized()

	# Right-hand rule: rotating +n around (n x fall_dir) by +theta tips the hair cleanly toward +fall_dir!
	var hinge_axis := n.cross(fall_dir).normalized()
	var exact_basis := _make_hair_transform(pos, n, h_scale, yaw, is_gold).basis

	node.visible = true
	node.position = pos - n * 0.10
	node.basis = exact_basis

	item["active"] = true
	item["age"] = 0.0
	item["origin"] = pos
	item["normal"] = n
	item["base_basis"] = exact_basis
	item["fall_dir"] = fall_dir
	item["hinge_axis"] = hinge_axis
	item["h_scale"] = h_scale
	item["is_gold"] = is_gold
	item["landed"] = false
	item["style"] = style

	if style == "vacuum" or style == "laser":
		item["life"] = _rng.randf_range(0.46, 0.56)
		item["lift_h"] = _rng.randf_range(0.20, 0.30)
		item["slide_dist"] = _rng.randf_range(0.42, 0.68)
	elif style == "tape" or style == "clipper":
		item["life"] = _rng.randf_range(0.50, 0.60)
		item["lift_h"] = _rng.randf_range(0.24, 0.34)
		item["slide_dist"] = _rng.randf_range(0.32, 0.52)
	else:
		item["life"] = _rng.randf_range(0.60, 0.72)
		item["lift_h"] = _rng.randf_range(0.36, 0.48)
		item["slide_dist"] = _rng.randf_range(0.18, 0.34)

func _spawn_puff_fx(pos: Vector3, is_gold: bool, size_mult: float = 1.0, lateral_vel: Vector3 = Vector3.ZERO) -> void:
	var item: Dictionary = _puff_pool[_puff_cursor]
	_puff_cursor = (_puff_cursor + 1) % _puff_pool.size()

	var node: Node3D = item["node"]
	var n := pos.normalized()
	node.visible = true
	node.position = pos + n * 0.20
	node.scale = Vector3.ONE * 0.25
	node.rotation = Vector3(_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU)

	var mat: Material = item["gold_mat"] if is_gold else item["white_mat"]
	for b in item["subs"]:
		b.material_override = mat

	item["active"] = true
	item["age"] = 0.0
	item["life"] = 0.32 if size_mult < 0.8 else 0.44
	item["vel"] = n * _rng.randf_range(1.4, 2.6) + lateral_vel
	item["size_mult"] = size_mult

func _update_fx_pools(delta: float) -> void:
	for item in _pluck_fx_pool:
		if not item["active"]:
			continue
		item["age"] += delta
		var t: float = item["age"] / item["life"]
		var node: Node3D = item["node"]
		if t >= 1.0:
			item["active"] = false
			node.visible = false
			continue

		var origin: Vector3 = item["origin"]
		var n: Vector3 = item["normal"]
		var fall_dir: Vector3 = item["fall_dir"]
		var hinge_axis: Vector3 = item["hinge_axis"]
		var base_basis: Basis = item["base_basis"]
		var lift_h: float = float(item["lift_h"])
		var slide_dist: float = float(item["slide_dist"])
		var h_scale: float = float(item["h_scale"])

		var tilt := 0.0
		var height_off := 0.0
		var slide_off := 0.0
		var scale_vec := Vector3.ONE

		if t < 0.14:
			# Phase 1: Crisp uproot yank exposing the white follicle bulb + losing balance away from player
			var u := t / 0.14
			var ease_u := 1.0 - pow(1.0 - u, 2.0)
			tilt = deg_to_rad(12.0) * u
			height_off = lerpf(-0.10, lift_h, ease_u)
			slide_off = slide_dist * 0.12 * u
		elif t < 0.62:
			# Phase 2: Gravity-accelerated tree-fall crash onto the curved scalp surface!
			var u := (t - 0.14) / 0.48
			var fall_curve := pow(u, 2.15)
			tilt = lerpf(deg_to_rad(12.0), deg_to_rad(92.0), fall_curve)
			height_off = lerpf(lift_h, 0.13, pow(u, 1.45))
			slide_off = slide_dist * (0.12 + 0.74 * u)
		elif t < 0.80:
			# Phase 3: Heavy ground impact dust wave + elastic rebound bounce!
			if not item["landed"]:
				item["landed"] = true
				var impact_dist := 1.35 * h_scale * (1.35 if item["is_gold"] else 1.0)
				var impact_pos := (origin + fall_dir * impact_dist).normalized() * RADIUS
				_spawn_puff_fx(impact_pos, item["is_gold"], 1.18 if item["is_gold"] else 0.98, fall_dir * 2.4)
			var u := (t - 0.62) / 0.18
			var bounce := sin(u * PI) * deg_to_rad(7.5) * (1.0 - u * 0.45)
			tilt = deg_to_rad(91.5) - bounce
			height_off = 0.13 + sin(u * PI) * 0.07
			slide_off = slide_dist * (0.86 + 0.14 * u)
		else:
			# Phase 4: Flatten & melt cleanly into the scalp so fallen strands never clutter vision
			var u := (t - 0.80) / 0.20
			tilt = deg_to_rad(91.8)
			height_off = lerpf(0.13, 0.02, u)
			slide_off = slide_dist
			var thin := maxf(0.02, 1.0 - u * u)
			var len_s := maxf(0.05, 1.0 - u * 0.82)
			scale_vec = Vector3(thin, len_s, thin)

		var collapsed_basis := Basis(hinge_axis, tilt) * base_basis
		if scale_vec != Vector3.ONE:
			collapsed_basis = collapsed_basis * Basis.from_scale(scale_vec)
		node.basis = collapsed_basis
		node.position = origin + n * height_off + fall_dir * slide_off

	for item in _puff_pool:
		if not item["active"]:
			continue
		item["age"] += delta
		var t: float = item["age"] / item["life"]
		var node: Node3D = item["node"]
		if t >= 1.0:
			item["active"] = false
			node.visible = false
			continue
		node.position += item["vel"] * delta
		item["vel"] *= pow(0.18, delta)
		var s := sin(pow(t, 0.55) * PI) * 1.35 * float(item["size_mult"])
		node.scale = Vector3.ONE * maxf(0.01, s)

	for item in _transfer_pool:
		if not item["active"]:
			continue
		item["age"] += delta
		var t: float = item["age"] / item["life"]
		var node: Node3D = item["node"]
		if t >= 1.0:
			item["active"] = false
			node.visible = false
			continue
		var p_from: Vector3 = item["from"]
		var p_to: Vector3 = item["to"]
		var mid_up := ((p_from + p_to) * 0.5).normalized()
		node.position = p_from.lerp(p_to, t) + mid_up * (sin(t * PI) * float(item["arc_h"]))
		node.rotate_y(delta * 10.0)
		node.rotate_x(delta * 7.0)
		var sc := lerpf(0.55, 0.26, t)
		node.scale = Vector3.ONE * sc

	for item in _coin_pool:
		if not item["active"]:
			continue
		item["age"] += delta
		var t: float = item["age"] / item["life"]
		var node: MeshInstance3D = item["node"]
		if t >= 1.0:
			item["active"] = false
			node.visible = false
			continue
		item["vel"] -= (item["normal"] as Vector3) * (11.5 * delta)
		node.position += (item["vel"] as Vector3) * delta
		node.rotate_y(delta * 14.0)
		node.rotate_x(delta * 6.0)
		var sc := 1.0 - smoothstep(0.65, 1.0, t)
		node.scale = Vector3.ONE * maxf(0.01, sc)
