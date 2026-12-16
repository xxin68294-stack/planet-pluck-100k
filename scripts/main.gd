class_name GameMain
extends Node3D

var planet: HairPlanet
var player: PlayerController
var helpers: HelpersManager
var sound: SoundBank
var ui: UIManager

# Economy & 3-Hour Back-Calculated Level Progression
var coins: int = 0
var golden_plucked_total: int = 0
var unlocked_tools: Array[bool] = [true, false, false, false, false, false]
var active_tool_id: int = 0

var power_lv: int = 0
var bag_lv: int = 0
var pickup_lv: int = 0
var flea_bought_count: int = 0
var flea_power_lv: int = 0
var drone_bought_count: int = 0
var drone_power_lv: int = 0
var speed_lv: int = 0
var jetpack_lv: int = 0

# Backpack & Late-Game Jetpack Economy
const MAX_BAG_LV: int = 4
const BAG_UPGRADE_COSTS: Array[int] = [45, 900, 18000, 350000]
const MAX_JETPACK_LV: int = 3
const JETPACK_COSTS: Array[int] = [160000, 600000, 2400000]
var bag_items: int = 0
var bag_coins: int = 0
var _bag_full_toast_cd: float = 0.0

# Mechanic-First Hextech State
var hex_power_mult: float = 1.0
var hex_reach_mult: float = 1.0
var resonance_count: int = 0
var resonance_radius: float = 0.0
var resonance_dmg_ratio: float = 0.65
var bald_overdrive_rate: float = 0.0
var pluck_count_mult: float = 1.0
var golden_coin_mult: int = 6
var golden_burst_count: int = 0
var golden_spawn_interval: float = 22.0
var coin_mult: float = 1.0

# Active Combat/Movement Mechanics unlocked by Build-Tree Augments
var crit_chance: float = 0.0
var crit_mult: float = 2.4
var crit_splash: int = 0
var crit_coin_bonus: float = 0.0
var crit_execute_threshold: float = 0.0

var resonance_aftershock_chance: float = 0.0
var resonance_aftershock_count: int = 0

var hot_streak_max: int = 0
var hot_streak_per_stack: float = 0.0
var hot_streak_stacks: int = 0
var _hot_streak_timer: float = 0.0
var hot_streak_decay_mult: float = 1.0
var hot_streak_15_splash: int = 0
var fever_burst_count: int = 0

var first_tug_bonus: float = 0.0
var first_tug_splash: int = 0
var _idle_since_pluck: float = 10.0

# Reworked Follicle Treasure: 10% chance per plucked hair -> mini chest giving 1-5x zone coins!
var treasure_chance: float = 0.0
var treasure_min_mult: int = 1
var treasure_max_mult: int = 5

var run_pluck_speed: float = 0.0
var run_pluck_reach: float = 0.0
var sprint_trample_ratio: float = 0.0
var storm_pull_count: int = 0
var echo_strike_ratio: float = 0.0
var execute_threshold: float = 0.0
var execute_bonus_coin: float = 0.0
var helper_sync_enabled: bool = false

var owned_augs: Array[Dictionary] = []
var _owned_aug_ids: Dictionary = {}

# Star-Crown Stratagem (星顶奇策) Modal & Per-Card Single Reroll State
var _active_hex_title: String = ""
var _active_hex_tier: String = "silver"
var _active_strat_options: Array[Dictionary] = []
var _slot_rerolled: Array[bool] = [false, false, false]
var _seen_strat_ids: Array[String] = []

# Quest & Telemetry State
var quest_index: int = 0
var _window_events: Array[Array] = []
var _window_5s_sum: int = 0
var _elapsed_sec: float = 0.0
var _peak_rate: float = 0.0
var _golden_timer: float = 12.0
var _victory_triggered: bool = false
var _rng := RandomNumberGenerator.new()

# Auto-Save & Developer Sandbox Mode State
const DEFAULT_SAVE_PATH: String = "user://planet_pluck_save_v1.json"
var save_path: String = DEFAULT_SAVE_PATH
var autosave_enabled: bool = true
var _autosave_timer: float = 20.0
var _suppress_save_on_exit: bool = false

var dev_power_mult: float = 1.0
var dev_atk_mult: float = 1.0
var dev_speed_mult: float = 1.0
var dev_no_drag: bool = false

func _ready() -> void:
	_rng.seed = Time.get_ticks_msec()
	_build_sunny_environment()

	sound = SoundBank.new()
	sound.name = "SoundBank"
	add_child(sound)

	planet = HairPlanet.new()
	planet.name = "HairPlanet"
	add_child(planet)

	player = PlayerController.new()
	player.name = "PlayerController"
	player.planet = planet
	add_child(player)

	helpers = HelpersManager.new()
	helpers.name = "HelpersManager"
	helpers.planet = planet
	add_child(helpers)

	ui = UIManager.new()
	ui.name = "UIManager"
	add_child(ui)

	_connect_signals()
	if autosave_enabled and DisplayServer.get_name() != "headless":
		if load_game(save_path):
			ui.show_toast("已自动恢复上次进度（已拔 %s 根）" % GameData.format_int(planet.plucked_hairs), 2.8)
	_recalc_modifiers()
	_sync_all_ui()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if autosave_enabled and not _suppress_save_on_exit and DisplayServer.get_name() != "headless":
			save_game(save_path)

func _exit_tree() -> void:
	if autosave_enabled and not _suppress_save_on_exit and DisplayServer.get_name() != "headless" and planet != null:
		save_game(save_path)

func _build_sunny_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	# Clean sunny Ghibli/Nintendo daylight sky without overexposed glare
	sky_mat.sky_top_color = Color(0.18, 0.52, 0.92)
	sky_mat.sky_horizon_color = Color(0.72, 0.88, 0.98)
	sky_mat.sky_curve = 0.14
	sky_mat.ground_bottom_color = Color(0.52, 0.76, 0.94)
	sky_mat.ground_horizon_color = Color(0.76, 0.90, 0.98)
	sky_mat.sun_angle_max = 20.0
	sky_mat.sun_curve = 0.07
	sky.sky_material = sky_mat

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.72
	env.ambient_light_energy = 0.76
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.94

	# Grounding SSAO for crisp stylized material depth (zero washed-out plastic look!)
	env.ssao_enabled = true
	env.ssao_radius = 1.25
	env.ssao_intensity = 1.55
	env.ssao_light_affect = 0.30

	# Delicate daylight bloom (only kisses golden hairs & lanterns, never blows out whites)
	env.glow_enabled = true
	env.glow_intensity = 0.22
	env.glow_strength = 0.52
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.25

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = Color(0.75, 0.89, 0.98)
	env.fog_density = 0.0010
	env.fog_aerial_perspective = 0.68

	env.adjustment_enabled = true
	env.adjustment_saturation = 1.07
	env.adjustment_contrast = 1.05

	var we := WorldEnvironment.new()
	we.name = "SunnyWorldEnvironment"
	we.environment = env
	add_child(we)

	# Balanced warm sun with soft crisp shadows
	var sun := DirectionalLight3D.new()
	sun.name = "WarmSun"
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.28
	sun.shadow_enabled = true
	sun.shadow_bias = 0.04
	sun.shadow_blur = 1.6
	sun.directional_shadow_max_distance = 190.0
	sun.rotation_degrees = Vector3(-42.0, 28.0, 0.0)
	add_child(sun)

	# Cool sky fill light
	var fill := DirectionalLight3D.new()
	fill.name = "SkyFillLight"
	fill.light_color = Color(0.72, 0.86, 1.0)
	fill.light_energy = 0.32
	fill.shadow_enabled = false
	fill.rotation_degrees = Vector3(38.0, -142.0, 0.0)
	add_child(fill)

	# Soft warm peach rim bounce
	var rim := DirectionalLight3D.new()
	rim.name = "WarmRimLight"
	rim.light_color = Color(1.0, 0.84, 0.68)
	rim.light_energy = 0.22
	rim.shadow_enabled = false
	rim.rotation_degrees = Vector3(-16.0, 155.0, 0.0)
	add_child(rim)

func _connect_signals() -> void:
	player.pluck_requested.connect(_on_player_pluck)
	player.hover_info_changed.connect(func(info): ui.update_hover_info(info, get_effective_power()))
	player.overview_tool_blocked.connect(_on_overview_tool_blocked)
	player.hair_rustle_step.connect(func(): sound.play("rustle", randf_range(0.90, 1.15), -7.0, 260))
	player.jump_performed.connect(func(): sound.play("jump", randf_range(0.95, 1.12), -3.0, 120))
	player.landed_on_scalp.connect(func(pos): planet.spawn_landing_puff(pos))
	player.sprint_trample_step.connect(_on_sprint_trample)
	player.jetpack_thrust_tick.connect(func(pos):
		sound.play("jetpack", randf_range(0.94, 1.12), -5.0, 120)
		planet.spawn_jetpack_puff(pos)
	)
	helpers.auto_plucked.connect(_on_auto_pluck)
	helpers.helper_delivered.connect(_on_helper_delivered)

	ui.shop_toggled.connect(_on_shop_toggled)
	ui.tool_buy_or_equip.connect(_on_tool_buy_or_equip)
	ui.buy_power_requested.connect(_on_buy_power)
	ui.buy_bag_requested.connect(_on_buy_bag)
	ui.buy_pickup_requested.connect(_on_buy_pickup)
	ui.buy_jetpack_requested.connect(_on_buy_jetpack)
	ui.buy_flea_requested.connect(_on_buy_flea)
	ui.buy_flea_power_requested.connect(_on_buy_flea_power)
	ui.buy_drone_requested.connect(_on_buy_drone)
	ui.buy_drone_power_requested.connect(_on_buy_drone_power)
	ui.buy_speed_requested.connect(_on_buy_speed)
	ui.hextech_chosen.connect(_on_hextech_chosen)
	ui.stratagem_slot_reroll_requested.connect(reroll_stratagem_slot)
	ui.resume_requested.connect(_capture_mouse)
	ui.mute_toggled.connect(_on_mute_toggled)
	ui.view_cycle_requested.connect(func(): player.cycle_view_preset())
	ui.return_base_requested.connect(_on_return_to_base)
	ui.restart_requested.connect(_on_restart_fresh)
	ui.dev_toggled.connect(_on_dev_toggled)
	ui.dev_action.connect(_on_dev_action)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_F1 or event.keycode == KEY_QUOTELEFT):
		if not ui.is_hex_open and not ui.is_victory_open:
			ui.set_dev_open(not ui.is_dev_open)
		return
	if event.is_action_pressed("interact_shop") or event.is_action_pressed("toggle_shop"):
		if ui.is_hex_open or ui.is_victory_open or ui.is_dev_open:
			return
		if ui.is_shop_open:
			ui.set_shop_open(false)
		elif not player.is_overview_mode() and player.near_chest_id >= 0:
			try_open_near_chest(player.near_chest_id)
		elif player.is_near_shop:
			ui.set_shop_open(true)
		else:
			ui.show_toast("请先返回头顶基地商店购买（按 [H] 一键回基地）", 2.4)
	elif event.is_action_pressed("return_base"):
		if not ui.is_hex_open and not ui.is_victory_open and not ui.is_dev_open:
			_on_return_to_base()
	elif event.is_action_pressed("toggle_view"):
		if not ui.is_shop_open and not ui.is_hex_open and not ui.is_dev_open:
			player.cycle_view_preset()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F:
		if not ui.is_shop_open and not ui.is_hex_open and not ui.is_victory_open and not ui.is_dev_open and not player.is_overview_mode():
			_on_interact_f()
	elif event is InputEventKey and event.pressed and event.keycode >= KEY_1 and event.keycode <= KEY_6:
		if not ui.is_shop_open and not ui.is_hex_open and not ui.is_victory_open and not ui.is_dev_open:
			var tid := int(event.keycode - KEY_1)
			if tid < unlocked_tools.size() and unlocked_tools[tid] and tid != active_tool_id:
				active_tool_id = tid
				player.set_tool(tid)
				sound.play("buy", 0.96 + float(tid) * 0.04, -3.5, 40)
				ui.show_toast("已切换工具：%s" % GameData.TOOLS[tid]["name"], 1.4)
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if ui.is_dev_open:
			ui.set_dev_open(false)
		elif ui.is_shop_open:
			ui.set_shop_open(false)
		elif Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not ui.is_shop_open and not ui.is_hex_open and not ui.is_victory_open and not ui.is_dev_open:
			if Input.get_mouse_mode() != Input.MOUSE_MODE_CAPTURED:
				_capture_mouse()

func _on_return_to_base() -> void:
	player.teleport_to_base()
	sound.play("buy", 1.25, -1.0, 0)
	if bag_items > 0:
		ui.show_toast("已回基地！走向右侧绿色【毛发回收站】按 [F] 交付换钱，左侧按 [E] 开商店", 2.8)
	else:
		ui.show_toast("已返回头顶基地！按 [E] 打开补给商店", 2.2)

func _on_overview_tool_blocked() -> void:
	sound.play("denied", 1.0, -2.0, 180)
	ui.show_toast("全景观察视角无法使用道具 · 滚轮拉近或按 [V] 返回操作视角", 2.2)

func _capture_mouse() -> void:
	if ui.is_shop_open or ui.is_hex_open or ui.is_victory_open or ui.is_dev_open:
		return
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	player.input_locked = false

func _release_mouse() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	player.input_locked = true

func _process(delta: float) -> void:
	if not ui.is_hex_open and not ui.is_victory_open:
		_elapsed_sec += delta
		_idle_since_pluck += delta
		if hot_streak_stacks > 0:
			_hot_streak_timer -= delta * hot_streak_decay_mult
			if _hot_streak_timer <= 0.0:
				hot_streak_stacks = maxi(0, hot_streak_stacks - 2)
				_hot_streak_timer = 0.65

	var cutoff := _elapsed_sec - 5.0
	while not _window_events.is_empty() and float(_window_events[0][0]) < cutoff:
		_window_5s_sum -= int(_window_events[0][1])
		_window_events.pop_front()
	_window_5s_sum = maxi(0, _window_5s_sum)

	var rate := float(_window_5s_sum) / 5.0
	if rate > _peak_rate:
		_peak_rate = rate

	_golden_timer -= delta
	if _golden_timer <= 0.0 and planet.remaining_hairs > 0:
		_golden_timer = golden_spawn_interval
		planet.spawn_golden_hairs(2, player.surface_pos, 22.0)

	if autosave_enabled and DisplayServer.get_name() != "headless":
		_autosave_timer -= delta
		if _autosave_timer <= 0.0:
			_autosave_timer = 20.0
			save_game(save_path)

	_bag_full_toast_cd = maxf(0.0, _bag_full_toast_cd - delta)
	if not ui.is_hex_open and not ui.is_victory_open:
		_process_backpack_and_recycle(delta)

	_recalc_modifiers()
	_sync_hud(rate)

# -------------------------------------------------------------------------
# Backpack Capacity (10x Steps), Mid-Game Magnet & Recycling Station Deposit
# -------------------------------------------------------------------------
func get_bag_capacity(lv: int = -1) -> int:
	var l := clampi(bag_lv if lv < 0 else lv, 0, MAX_BAG_LV)
	return int(round(10.0 * pow(10.0, float(l))))

func get_pickup_radius(lv: int = -1) -> float:
	var l := pickup_lv if lv < 0 else lv
	if l <= 0:
		return 0.0
	return minf(34.0, 6.0 + float(l - 1) * 3.0)

func _on_interact_f() -> void:
	# Cannot press [F] to pick up or interact while actively plucking hair!
	if player.is_plucking():
		return
	player.is_near_recycle = player.surface_pos.distance_to(planet.recycle_interact_pos) <= 3.1
	# Priority 1: Standing at the Recycling Station -> F turns in all hairs in sack!
	if player.is_near_recycle and bag_items > 0:
		deposit_backpack_at_recycle()
		return
	# Priority 2: Pick up nearby dropped hairs on the scalp into sack with F!
	if _manual_scoop_drops():
		return
	if player.is_near_recycle and bag_items == 0:
		ui.show_toast("毛发袋里还没有头发，去发林拔下毛发后按 [F] 捡起再来交付！", 2.2)

func _manual_scoop_drops() -> bool:
	var cap := get_bag_capacity()
	var space := maxi(0, cap - bag_items)
	if space <= 0:
		ui.show_toast("毛发袋已满 (%s/%s)！按 [H] 回基地并在回收站按 [F] 交付换钱" % [GameData.format_int(bag_items), GameData.format_int(cap)], 2.2)
		sound.play("denied", 1.0, -1.0, 160)
		return false
	var picked := planet.collect_drops_for_player(player.surface_pos, 3.8, 0.0, space, 0.1, true)
	if int(picked["count"]) > 0:
		_apply_picked_drops(picked)
		return true
	return false

func _apply_picked_drops(picked: Dictionary) -> void:
	var cnt: int = int(picked["count"])
	var cval: int = int(picked["coins"])
	var gcnt: int = int(picked["golden"])
	if cnt <= 0:
		return
	bag_items += cnt
	bag_coins += cval
	var cap := get_bag_capacity()
	var fill_ratio := float(bag_items) / float(maxi(1, cap))
	ui.pulse_bag_sack()
	sound.play("pickup", 0.96 + minf(0.48, fill_ratio * 0.48), 2.2, 42)
	ui.spawn_floating_text("入袋 +%d根 (%s/%s)" % [cnt, GameData.format_compact(bag_items), GameData.format_compact(cap)], gcnt > 0)
	if bag_items >= cap:
		_bag_full_toast_cd = 3.2
		ui.show_toast("毛发袋已满 (%s/%s)！按 [H] 回基地并在回收站按 [F] 交付换钱" % [GameData.format_int(bag_items), GameData.format_int(cap)], 2.8)

func _process_backpack_and_recycle(delta: float) -> void:
	var cap := get_bag_capacity()
	var space := maxi(0, cap - bag_items)
	var magnet_r := get_pickup_radius()
	# ZERO automatic pickup at Lv.0! Plucked hairs stay on the ground until player presses [F]
	# (or until mid-game Magnetic Auto-Pickup skill pickup_lv >= 1 is unlocked!).
	if not player.is_overview_mode() and magnet_r > 0.1:
		if space > 0:
			var picked := planet.collect_drops_for_player(player.surface_pos, 1.35, magnet_r, space, delta, false)
			if int(picked["count"]) > 0:
				_apply_picked_drops(picked)
		elif _bag_full_toast_cd <= 0.0 and not planet.dropped_hairs.is_empty():
			for d in planet.dropped_hairs:
				if (d["pos"] as Vector3).distance_squared_to(player.surface_pos) <= 2.2 * 2.2:
					_bag_full_toast_cd = 3.5
					ui.show_toast("毛发袋已满 (%s/%s)！回回收站按 [F] 交付 [H]" % [GameData.format_int(bag_items), GameData.format_int(cap)], 2.5)
					break

	# Recycling Station requires pressing [F] to hand in hair (no silent auto-deposit!)
	player.is_near_recycle = player.surface_pos.distance_to(planet.recycle_interact_pos) <= 3.1
	player.set_bag_fill_ratio(float(bag_items) / float(maxi(1, cap)))

func try_open_near_chest(chest_id: int) -> bool:
	var blocking := planet.get_chest_blocking_hairs(chest_id)
	if blocking > 0:
		sound.play("denied", 1.0, -1.0, 160)
		ui.show_toast("宝箱被发根缠绕！需先拔光周围 %.1fm 内剩余 %d 根头发才能开启" % [HairPlanet.CHEST_SEAL_RADIUS, blocking], 2.5)
		return false
	var ch := planet.open_chest(chest_id)
	if ch.is_empty():
		return false
	var bonus := int(ch["bonus_coins"])
	coins += bonus
	player.near_chest_id = -1
	player.near_chest_title = ""
	player.near_chest_tier = ""
	player.near_chest_blocking = 0
	sound.play("chest_jackpot", 1.0, 3.6, 0)
	ui.spawn_floating_text("宝箱中奖！+%s 币！" % GameData.format_compact(bonus), true)
	ui.show_toast("开启发林宝藏【%s】！中奖 +%s 毛囊币，立刻抽取强化！" % [str(ch["title"]), GameData.format_compact(bonus)], 3.2)
	_trigger_hextech_choice("发林宝箱 · %s" % str(ch["title"]), str(ch["tier"]), false)
	_autosave_if_live()
	return true

func deposit_backpack_at_recycle() -> int:
	if bag_items <= 0:
		return 0
	var deposited_n := bag_items
	var deposited_coins := maxi(1, bag_coins)
	bag_items = 0
	bag_coins = 0
	coins += deposited_coins

	var arc_cnt := clampi(deposited_n, 2, 10)
	var start_p := player.surface_pos + player.surface_up * 0.9
	for _k in arc_cnt:
		planet.spawn_transfer_arc(start_p, planet.recycle_hopper_pos, false)
	planet.trigger_recycle_bounce()
	planet.spawn_coin_burst(planet.recycle_hopper_pos, clampi(4 + deposited_n / 3, 5, 14))
	player.set_bag_fill_ratio(0.0)

	sound.play("cashin", 1.04, 3.0, 50)
	ui.spawn_floating_text("回收 %s 根 → +%s 币！" % [GameData.format_int(deposited_n), GameData.format_compact(deposited_coins)], true)
	ui.show_toast("毛发回收成功！%s 根毛发换得 +%s 毛囊币" % [GameData.format_int(deposited_n), GameData.format_compact(deposited_coins)], 2.5)
	_autosave_if_live()
	if ui.is_shop_open:
		_refresh_shop_ui()
	return deposited_coins

# -------------------------------------------------------------------------
# Effective Manual Pluck Power (with Lv. progression + active mechanics!)
# -------------------------------------------------------------------------
func get_power_at_level(lv: int) -> float:
	var base_p: float = float(GameData.TOOLS[active_tool_id]["power"])
	var skill_mult: float = pow(1.18, float(lv))
	var bald_pct := planet.get_bald_ratio() * 100.0
	var shine_pow := 1.0 + bald_pct * bald_overdrive_rate * 0.65
	var streak_pow := 1.0 + float(hot_streak_stacks) * hot_streak_per_stack
	return base_p * skill_mult * hex_power_mult * shine_pow * streak_pow * dev_power_mult

func get_effective_power() -> float:
	return get_power_at_level(power_lv)

# -------------------------------------------------------------------------
# Multi-Tug Plucking + All Archetype & Free-Pick Augment Procs!
# -------------------------------------------------------------------------
func _on_sprint_trample(world_pos: Vector3) -> void:
	if sprint_trample_ratio <= 0.0 or planet.remaining_hairs <= 0:
		return
	var dmg := get_effective_power() * sprint_trample_ratio
	var cnt_cap := 3 + storm_pull_count
	var rad := 2.6 if storm_pull_count > 0 else 1.8
	var res := planet.damage_in_radius(world_pos, rad, cnt_cap, dmg, "clamp", world_pos + world_pos.normalized(), 3, execute_threshold)
	if int(res["count"]) > 0:
		var val := _calc_plucked_coin_value(int(res["base_coins"]), int(res["golden_base_coins"]), int(res["executed"]))
		_record_plucked(int(res["count"]), int(res["golden"]))
		planet.spawn_hair_drop(res["center"], int(res["count"]), val, int(res["golden"]) > 0)
		sound.play("tug", 1.15, -1.0, 120)

func _on_player_pluck(world_pos: Vector3, pull_origin: Vector3, tool_id: int) -> void:
	var cfg: Dictionary = GameData.TOOLS[tool_id]
	var radius := float(cfg["radius"]) * player.reach_multiplier
	var max_n := int(round(float(cfg["max_pluck"]) * pluck_count_mult))
	var style: String = cfg["pull_style"]
	var dmg := get_effective_power()

	# Mechanic: First Tug Charged Pull (蓄力猛拽)
	var is_first_tug := false
	if first_tug_bonus > 0.0 and _idle_since_pluck >= 0.9:
		dmg *= (1.0 + first_tug_bonus)
		is_first_tug = true
	_idle_since_pluck = 0.0

	# Mechanic: Critical Root Pull (暴击流: 精准暴击手 / 致命发根爆裂 / 必杀发根处刑)
	var is_crit := false
	if crit_chance > 0.0 and _rng.randf() < crit_chance:
		dmg *= crit_mult
		is_crit = true
	var eff_exec := maxf(execute_threshold, crit_execute_threshold if is_crit else 0.0)

	var res := planet.damage_in_radius(world_pos, radius, max_n, dmg, style, pull_origin, mini(14, max_n), eff_exec)
	var total_n: int = int(res["count"])
	var tugged_n: int = int(res["tugged"])
	var total_gold: int = int(res["golden"])
	var total_exec: int = int(res["executed"])
	var base_coins: int = int(res["base_coins"])
	var gold_base_coins: int = int(res["golden_base_coins"])

	# Mechanic: Quantum Echo Double-Strike (量子双发回响)
	if echo_strike_ratio > 0.0 and (total_n > 0 or tugged_n > 0) and planet.remaining_hairs > 0:
		var echo := planet.damage_in_radius(world_pos, radius * 1.05, max_n, dmg * echo_strike_ratio, style, pull_origin, 6, eff_exec)
		total_n += int(echo["count"])
		tugged_n += int(echo["tugged"])
		total_gold += int(echo["golden"])
		total_exec += int(echo["executed"])
		base_coins += int(echo["base_coins"])
		gold_base_coins += int(echo["golden_base_coins"])

	if total_n <= 0 and tugged_n <= 0:
		return

	# Mechanic: Hot Streak stacks on every real tug or pluck (连击流)!
	if hot_streak_max > 0:
		hot_streak_stacks = mini(hot_streak_max, hot_streak_stacks + 1)
		_hot_streak_timer = 3.0
		if hot_streak_15_splash > 0 and hot_streak_stacks >= 15 and planet.remaining_hairs > 0:
			var st_sp := planet.damage_in_radius(res["center"], radius + 1.6, hot_streak_15_splash, dmg * 0.55, "clamp", pull_origin, 5, eff_exec)
			total_n += int(st_sp["count"])
			total_gold += int(st_sp["golden"])
			total_exec += int(st_sp["executed"])
			base_coins += int(st_sp["base_coins"])
			gold_base_coins += int(st_sp["golden_base_coins"])
		if fever_burst_count > 0 and hot_streak_stacks >= hot_streak_max and planet.remaining_hairs > 0:
			var fb := planet.damage_in_radius(res["center"], radius + 2.2, fever_burst_count, dmg * 0.75, "tape", pull_origin, 6, eff_exec)
			total_n += int(fb["count"])
			total_gold += int(fb["golden"])
			total_exec += int(fb["executed"])
			base_coins += int(fb["base_coins"])
			gold_base_coins += int(fb["golden_base_coins"])

	# First-tug splash loosens neighbors even on partial pulls
	if is_first_tug and first_tug_splash > 0 and planet.remaining_hairs > 0:
		var sp := planet.damage_in_radius(res["center"], radius + 1.4, first_tug_splash, dmg * 0.55, "clamp", pull_origin, 3, execute_threshold)
		total_n += int(sp["count"])
		total_gold += int(sp["golden"])
		base_coins += int(sp["base_coins"])
		gold_base_coins += int(sp["golden_base_coins"])

	if is_crit:
		sound.play("crit", randf_range(0.96, 1.12), 2.5, 50)

	# Partial pull feedback (louder, punchier woody-nylon tick rising smoothly as hair loosens)
	if total_n <= 0 and tugged_n > 0:
		var ratio := float(res["max_dmg_ratio"])
		ui.pulse_crosshair(is_crit)
		sound.play("tug", 0.88 + ratio * 0.44, 2.8, 24)
		if is_crit:
			ui.spawn_floating_text("暴击拉扯! (%.0f)" % dmg, true)
		elif is_first_tug:
			ui.spawn_floating_text("猛拽蓄力!", false)
		return

	# Mechanic: Crit Burst Splash on kill
	if is_crit and crit_splash > 0 and planet.remaining_hairs > 0:
		var cs := planet.damage_in_radius(res["center"], radius + 2.4, crit_splash, dmg * 0.70, "tape", pull_origin, 6, execute_threshold)
		total_n += int(cs["count"])
		total_gold += int(cs["golden"])
		total_exec += int(cs["executed"])
		base_coins += int(cs["base_coins"])
		gold_base_coins += int(cs["golden_base_coins"])

	# Mechanic: Follicle Resonance chain-damage + Aftershock (共振流)
	var res_n := 0
	if resonance_count > 0 and planet.remaining_hairs > 0:
		var chain := planet.damage_in_radius(res["center"], maxf(resonance_radius, radius + 1.5), resonance_count, dmg * resonance_dmg_ratio, "clamp", pull_origin, 6, eff_exec)
		res_n = int(chain["count"])
		total_n += res_n
		total_gold += int(chain["golden"])
		total_exec += int(chain["executed"])
		base_coins += int(chain["base_coins"])
		gold_base_coins += int(chain["golden_base_coins"])
		if res_n > 0 and resonance_aftershock_chance > 0.0 and _rng.randf() < resonance_aftershock_chance and planet.remaining_hairs > 0:
			var aft := planet.damage_in_radius(chain["center"], maxf(resonance_radius, 3.0), resonance_aftershock_count, dmg * resonance_dmg_ratio * 0.85, "clamp", pull_origin, 2, eff_exec)
			res_n += int(aft["count"])
			total_n += int(aft["count"])
			total_gold += int(aft["golden"])
			total_exec += int(aft["executed"])
			base_coins += int(aft["base_coins"])
			gold_base_coins += int(aft["golden_base_coins"])

	# Mechanic: Golden Burst
	if total_gold > 0 and golden_burst_count > 0 and planet.remaining_hairs > 0:
		var burst := planet.damage_in_radius(res["center"], 4.8, golden_burst_count * total_gold, dmg * 2.5, "tape", pull_origin, 8, eff_exec)
		total_n += int(burst["count"])
		total_gold += int(burst["golden"])
		total_exec += int(burst["executed"])
		base_coins += int(burst["base_coins"])
		gold_base_coins += int(burst["golden_base_coins"])

	# Mechanic: Helper Sync surge on manual pluck/crit
	if helper_sync_enabled and (is_crit or total_n >= 2):
		helpers.trigger_sync_surge()

	var drop_val := _calc_plucked_coin_value(base_coins, gold_base_coins, total_exec)
	if is_crit and crit_coin_bonus > 0.0:
		drop_val = int(round(float(drop_val) * (1.0 + crit_coin_bonus)))
	_record_plucked(total_n, total_gold)
	planet.spawn_hair_drop(res["center"], total_n, drop_val, total_gold > 0)

	# Reworked Follicle Treasure: 10% chance per plucked hair -> mini treasure chest giving 1-5x zone coins!
	var treasure_bonus := 0
	var chest_procs := 0
	if treasure_chance > 0.0 and total_n > 0:
		var zone_unit := maxi(1, int(round(float(base_coins + gold_base_coins) / float(maxi(1, total_n)))))
		for _h in total_n:
			if _rng.randf() < treasure_chance:
				chest_procs += 1
				var mult := _rng.randi_range(treasure_min_mult, treasure_max_mult)
				treasure_bonus += maxi(1, int(round(float(zone_unit * mult) * coin_mult)))
		if chest_procs > 0:
			coins += treasure_bonus
			planet.spawn_coin_burst(res["center"], mini(10, 3 + chest_procs * 2))
			sound.play("golden", 1.18, 2.2, 80)
			if ui.is_shop_open:
				_refresh_shop_ui()

	ui.pulse_crosshair(true)
	# Boosted, crisp, unmistakable pluck-out confirmation with pentatonic combo pitch climb!
	var combo_pitch := sound.next_combo_pitch()
	match style:
		"tweezer":
			sound.play("pop", combo_pitch, 4.8, 20)
		"clamp":
			sound.play("clamp", combo_pitch, 4.5, 28)
		"tape":
			sound.play("tape", randf_range(0.95, 1.12), 4.2, 40)
		"clipper":
			sound.play("clipper", combo_pitch, 3.6, 52)
		"vacuum":
			sound.play("vacuum", combo_pitch, 3.8, 58)
		"laser":
			sound.play("laser", combo_pitch, 4.0, 62)

	if total_gold > 0:
		sound.play("golden", 1.0, 3.2, 55)
		ui.spawn_floating_text("金色呆毛掉落! +%d根 (价值%s币)" % [total_n, GameData.format_compact(drop_val)], true)
	elif treasure_bonus > 0:
		var ctxt := ("发根小宝箱×%d! +%s币" % [chest_procs, GameData.format_compact(treasure_bonus)]) if chest_procs > 1 else ("发根小宝箱! +%s币" % GameData.format_compact(treasure_bonus))
		ui.spawn_floating_text(ctxt, true)
	elif is_crit:
		ui.spawn_floating_text("暴击拔出 +%d根" % total_n, true)
	elif res_n > 0:
		ui.spawn_floating_text("+%d根 (共振+%d)" % [total_n, res_n], false)
	elif total_n == 1:
		ui.spawn_floating_text("拔出 +1根", false)
	else:
		ui.spawn_floating_text("拔出 +%s根" % GameData.format_int(total_n), false)

func _on_auto_pluck(count: int, golden: int, _world_pos: Vector3, source: String) -> void:
	_record_plucked(count, golden)
	if source == "flea":
		sound.play("flea", randf_range(0.95, 1.25), -5.0, 140)
	elif source == "drone":
		sound.play("drone", randf_range(0.95, 1.20), -6.0, 170)
	if golden > 0:
		sound.play("golden", 1.08, -1.5, 120)

func _on_helper_delivered(count: int, coins_gained: int, source: String) -> void:
	if coins_gained <= 0:
		return
	coins += coins_gained
	if source == "drone":
		sound.play("buy", 1.16, -4.5, 180)
	else:
		sound.play("buy", 1.05, -5.5, 180)
	if player.surface_pos.distance_to(planet.recycle_interact_pos) < 16.0:
		var who := "无人机" if source == "drone" else "跳蚤"
		ui.spawn_floating_text("%s搬回 %d根 +%s币" % [who, count, GameData.format_compact(coins_gained)], false)
	if ui.is_shop_open:
		_refresh_shop_ui()

func _calc_plucked_coin_value(base_coins: int, gold_base_coins: int, executed_cnt: int = 0) -> int:
	var raw_coins := base_coins + gold_base_coins * golden_coin_mult
	var exec_mult := 1.0 + (execute_bonus_coin if executed_cnt > 0 else 0.0)
	return maxi(1, int(round(float(raw_coins) * coin_mult * exec_mult)))

func _record_plucked(count: int, golden: int) -> void:
	if count <= 0:
		return
	golden_plucked_total += golden
	_window_events.append([_elapsed_sec, count])
	_window_5s_sum += count
	_check_quests_and_victory()

# -------------------------------------------------------------------------
# Quests, Instant Mechanic Hextech 3-Choice & Reroll!
# -------------------------------------------------------------------------
func _get_quest_progress(q: Dictionary) -> int:
	match q["type"]:
		"total_plucked":
			return planet.plucked_hairs
		"golden_plucked":
			return golden_plucked_total
		"window_5s":
			return _window_5s_sum
	return 0

func _check_quests_and_victory() -> void:
	if not _victory_triggered and planet.remaining_hairs <= 0:
		_victory_triggered = true
		_release_mouse()
		sound.play("hex", 1.15, -1.0, 0)
		ui.show_victory(_elapsed_sec, _peak_rate, owned_augs.size())
		return

	if ui.is_hex_open or quest_index >= GameData.QUESTS.size():
		return

	var q: Dictionary = GameData.QUESTS[quest_index]
	if _get_quest_progress(q) >= int(q["target"]):
		quest_index += 1
		_trigger_hextech_choice(q["title"], q["tier"])

func _aug_meets_prereqs(aug: Dictionary) -> bool:
	if not aug.has("requires"):
		return true
	var reqs: Array = aug["requires"]
	if reqs.is_empty():
		return true
	for rid in reqs:
		if _owned_aug_ids.has(str(rid)):
			return true
	return false

func _pick_hex_options(tier: String, avoid_ids: Array[String]) -> Array[Dictionary]:
	var all_pool: Array = GameData.AUGMENTS.get(tier, GameData.AUGMENTS["silver"])
	var arch_pref: Array[Dictionary] = []
	var free_pref: Array[Dictionary] = []
	var fallback: Array[Dictionary] = []

	for aug in all_pool:
		if not _aug_meets_prereqs(aug):
			continue
		var aid: String = aug["id"]
		if _owned_aug_ids.has(aid):
			continue
		if avoid_ids.has(aid):
			fallback.append(aug)
		elif aug.has("requires"):
			arch_pref.append(aug)
		else:
			free_pref.append(aug)

	arch_pref.shuffle()
	free_pref.shuffle()
	fallback.shuffle()

	# Balanced Roguelike Draft: when player unlocked archetype upgrades, offer up to 2 synergy cards + 1 free-pick!
	var picks: Array[Dictionary] = []
	if not arch_pref.is_empty():
		var want_arch := mini(2, arch_pref.size())
		if free_pref.is_empty():
			want_arch = mini(3, arch_pref.size())
		for i in want_arch:
			picks.append(arch_pref[i])
	for aug in free_pref:
		if picks.size() >= 3:
			break
		picks.append(aug)
	for aug in arch_pref:
		if picks.size() >= 3:
			break
		if not picks.has(aug):
			picks.append(aug)
	for aug in fallback:
		if picks.size() >= 3:
			break
		if not picks.has(aug):
			picks.append(aug)
	if picks.size() < 3:
		var eligible_all: Array[Dictionary] = []
		for aug in all_pool:
			if _aug_meets_prereqs(aug):
				eligible_all.append(aug)
		eligible_all.shuffle()
		for aug in eligible_all:
			if picks.size() >= 3:
				break
			if not picks.has(aug):
				picks.append(aug)
	picks.shuffle()
	return picks

func _pick_single_stratagem(tier: String, exclude_ids: Array[String], kept_ids: Array[String]) -> Dictionary:
	var all_pool: Array = GameData.AUGMENTS.get(tier, GameData.AUGMENTS["silver"])
	var preferred: Array[Dictionary] = []
	var fallback: Array[Dictionary] = []
	for aug in all_pool:
		if not _aug_meets_prereqs(aug):
			continue
		var aid: String = aug["id"]
		if kept_ids.has(aid):
			continue
		if _owned_aug_ids.has(aid):
			continue
		if exclude_ids.has(aid):
			fallback.append(aug)
		else:
			preferred.append(aug)
	if not preferred.is_empty():
		preferred.shuffle()
		return preferred[0]
	if not fallback.is_empty():
		fallback.shuffle()
		return fallback[0]
	for aug in all_pool:
		if _aug_meets_prereqs(aug) and not kept_ids.has(aug["id"]):
			return aug
	return all_pool[0]

func _trigger_hextech_choice(quest_title: String, tier: String, play_sfx: bool = true) -> void:
	_active_hex_title = quest_title
	_active_hex_tier = tier
	_slot_rerolled = [false, false, false]
	_seen_strat_ids.clear()

	_active_strat_options = _pick_hex_options(tier, _seen_strat_ids)
	for p in _active_strat_options:
		_seen_strat_ids.append(p["id"])

	_release_mouse()
	if play_sfx:
		sound.play("hex", 1.0, -2.0, 0)
	ui.show_hextech_modal(quest_title, tier, _active_strat_options, _slot_rerolled)

func reroll_stratagem_slot(slot_idx: int) -> void:
	if not ui.is_hex_open or slot_idx < 0 or slot_idx >= _active_strat_options.size():
		return
	if _slot_rerolled[slot_idx]:
		return

	var kept_ids: Array[String] = []
	for i in _active_strat_options.size():
		if i != slot_idx:
			kept_ids.append(_active_strat_options[i]["id"])

	var exclude := _seen_strat_ids.duplicate()
	for kid in kept_ids:
		if not exclude.has(kid):
			exclude.append(kid)

	var fresh := _pick_single_stratagem(_active_hex_tier, exclude, kept_ids)
	_active_strat_options[slot_idx] = fresh
	_slot_rerolled[slot_idx] = true
	if not _seen_strat_ids.has(fresh["id"]):
		_seen_strat_ids.append(fresh["id"])

	sound.play("reroll", 1.06, -1.5, 0)
	ui.update_stratagem_slot(slot_idx, fresh, _active_hex_tier, true)

func _on_hextech_chosen(aug: Dictionary) -> void:
	ui.is_hex_open = false
	ui._hex_overlay.visible = false
	owned_augs.append(aug)
	_owned_aug_ids[aug["id"]] = true
	sound.play("buy", 1.12, -1.5, 0)
	_apply_augment_effects(aug, true)
	_recalc_modifiers()
	ui.show_toast("已激活强化：%s！" % aug["name"], 3.0)
	if autosave_enabled and DisplayServer.get_name() != "headless":
		save_game(save_path)
	_capture_mouse()
	_check_quests_and_victory()

func _apply_augment_effects(aug: Dictionary, spawn_entities: bool) -> void:
	match aug["effect"]:
		"resonance":
			resonance_count += int(aug["value"])
			resonance_radius = maxf(resonance_radius, float(aug.get("radius", 2.4)))
			resonance_dmg_ratio = maxf(resonance_dmg_ratio, float(aug.get("dmg_ratio", 0.65)))
			if aug.has("power_mult"):
				hex_power_mult *= float(aug["power_mult"])
		"crit":
			crit_chance = minf(0.85, crit_chance + float(aug.get("chance", 0.20)))
			crit_mult = maxf(crit_mult, float(aug.get("mult", 2.4)))
			crit_splash += int(aug.get("crit_splash", 0))
		"crit_gold":
			crit_chance = minf(0.85, crit_chance + float(aug.get("chance", 0.08)))
			crit_coin_bonus += float(aug.get("coin_bonus", 1.5))
		"crit_overlord":
			crit_chance = minf(0.90, crit_chance + float(aug.get("chance", 0.18)))
			crit_mult = maxf(crit_mult, float(aug.get("mult", 4.2)))
			crit_execute_threshold = maxf(crit_execute_threshold, float(aug.get("crit_execute", 0.40)))
		"resonance_aftershock":
			resonance_aftershock_chance = minf(0.85, resonance_aftershock_chance + float(aug.get("chance", 0.45)))
			resonance_aftershock_count += int(aug.get("count", 3))
		"hot_streak":
			hot_streak_max = maxi(hot_streak_max, int(aug.get("max_stacks", 15)))
			hot_streak_per_stack = maxf(hot_streak_per_stack, float(aug.get("per_stack", 0.022)))
			if aug.has("decay_mult"):
				hot_streak_decay_mult = minf(hot_streak_decay_mult, float(aug["decay_mult"]))
			hot_streak_15_splash += int(aug.get("splash_at_15", 0))
			fever_burst_count += int(aug.get("fever_burst", 0))
		"first_tug":
			first_tug_bonus += float(aug.get("bonus", 1.0))
			first_tug_splash += int(aug.get("splash", 2))
		"golden_surge":
			var spawn_n := int(aug["value"])
			golden_coin_mult = maxi(golden_coin_mult, int(aug.get("mult", 8)))
			golden_burst_count += int(aug.get("burst", 0))
			golden_spawn_interval = maxf(8.0, golden_spawn_interval * 0.78)
			if spawn_entities:
				planet.spawn_golden_hairs(spawn_n, player.surface_pos, 26.0)
		"mobility":
			player.hair_drag_reduction = minf(1.0, player.hair_drag_reduction + float(aug.get("drag_reduce", 0.30)))
			player.jump_multiplier += float(aug.get("jump_bonus", 0.22))
			player.bald_speed_bonus += float(aug.get("bald_speed", 0.18))
		"treasure_chance":
			treasure_chance = minf(0.50, treasure_chance + float(aug.get("chance", 0.10)))
			treasure_min_mult = int(aug.get("min_mult", 1))
			treasure_max_mult = maxi(treasure_max_mult, int(aug.get("max_mult", 5)))
		"flea_combo":
			helpers.flea_double_hop_chance = minf(0.85, helpers.flea_double_hop_chance + float(aug.get("double_chance", 0.35)))
			if spawn_entities:
				for _i in int(aug.get("count", 2)):
					helpers.add_flea(player.surface_pos)
		"helper_boost":
			var dm := float(aug.get("dmg_mult", 1.45))
			var cm := float(aug.get("carry_mult", 1.40))
			if spawn_entities:
				helpers.flea_damage *= dm
				helpers.drone_damage *= dm
				helpers.flea_carry_cap = maxi(helpers.flea_carry_cap + 2, int(round(float(helpers.flea_carry_cap) * cm)))
				helpers.drone_carry_cap = maxi(helpers.drone_carry_cap + 6, int(round(float(helpers.drone_carry_cap) * cm)))
				for _i in int(aug.get("fleas", 2)):
					helpers.add_flea(player.surface_pos)
		"bald_overdrive":
			bald_overdrive_rate += float(aug["value"])
			if aug.has("power_mult"):
				hex_power_mult *= float(aug["power_mult"])
			if aug.has("pluck_mult"):
				pluck_count_mult *= float(aug["pluck_mult"])
		"run_pluck":
			run_pluck_speed += float(aug.get("speed_bonus", 0.30))
			run_pluck_reach += float(aug.get("reach_bonus", 0.25))
		"wide_sweep":
			hex_reach_mult *= float(aug.get("reach_mult", 1.22))
			pluck_count_mult *= float(aug.get("pluck_mult", 1.25))
		"power_coin":
			hex_power_mult *= float(aug.get("power_mult", 1.22))
			coin_mult += float(aug.get("coin_mult", 0.30))
		"sprint_trample":
			player.hair_drag_reduction = minf(1.0, player.hair_drag_reduction + float(aug.get("drag_reduce", 0.45)))
			player.sprint_trample_enabled = true
			sprint_trample_ratio += float(aug.get("trample_ratio", 0.45))
		"storm_stride":
			player.hair_drag_reduction = 1.0
			player.sprint_trample_enabled = true
			sprint_trample_ratio = maxf(sprint_trample_ratio * 2.0, float(aug.get("trample_ratio", 0.90)))
			storm_pull_count += int(aug.get("storm_pull", 5))
		"echo_strike":
			echo_strike_ratio += float(aug.get("echo_ratio", 1.0))
		"execute":
			execute_threshold = maxf(execute_threshold, float(aug.get("threshold", 0.35)))
			execute_bonus_coin += float(aug.get("bonus_coin", 0.50))
		"helper_sync":
			helper_sync_enabled = true
			helpers.helper_crit_chance = minf(0.75, helpers.helper_crit_chance + float(aug.get("helper_crit", 0.30)))
			if spawn_entities:
				for _i in int(aug.get("drones", 1)):
					helpers.add_drone()
				for _i in int(aug.get("fleas", 2)):
					helpers.add_flea(player.surface_pos)

# -------------------------------------------------------------------------
# 3-Hour Back-Calculated Level-Based Base Shop Upgrades
# -------------------------------------------------------------------------
func get_power_cost() -> int:
	return int(round(18.0 * pow(1.92, float(power_lv))))

func get_bag_cost() -> int:
	if bag_lv >= MAX_BAG_LV:
		return 0
	return BAG_UPGRADE_COSTS[bag_lv]

func get_pickup_cost() -> int:
	# Mid-game core convenience unlock (sits cleanly between Super Tape 3.2K and Electric Clipper 48K!)
	return int(round(12000.0 * pow(2.8, float(pickup_lv))))

func get_flea_cost() -> int:
	return int(round(60.0 * pow(1.55, float(flea_bought_count))))

func get_flea_power_cost() -> int:
	return int(round(180.0 * pow(2.00, float(flea_power_lv))))

func get_drone_cost() -> int:
	return int(round(4500.0 * pow(1.95, float(drone_bought_count))))

func get_drone_power_cost() -> int:
	return int(round(9000.0 * pow(2.15, float(drone_power_lv))))

func get_speed_cost() -> int:
	return int(round(65.0 * pow(1.68, float(speed_lv))))

func get_jetpack_cost() -> int:
	if jetpack_lv >= MAX_JETPACK_LV:
		return 0
	return JETPACK_COSTS[jetpack_lv]

func _on_shop_toggled(open: bool) -> void:
	if open:
		_release_mouse()
		_refresh_shop_ui()
	else:
		_capture_mouse()

func _on_tool_buy_or_equip(tool_id: int) -> void:
	if tool_id < 0 or tool_id >= GameData.TOOLS.size():
		return
	if unlocked_tools[tool_id]:
		active_tool_id = tool_id
		player.set_tool(tool_id)
		sound.play("buy", 0.95, -2.0, 0)
		ui.show_toast("已切换工具：%s" % GameData.TOOLS[tool_id]["name"], 1.8)
	else:
		var cost: int = GameData.TOOLS[tool_id]["cost"]
		if coins < cost:
			return
		coins -= cost
		unlocked_tools[tool_id] = true
		active_tool_id = tool_id
		player.set_tool(tool_id)
		sound.play("hex", 1.15, -1.5, 0)
		ui.show_toast("解锁并装备：%s！" % GameData.TOOLS[tool_id]["name"], 2.4)
		_autosave_if_live()
	_refresh_shop_ui()

func _on_buy_power() -> void:
	var cost := get_power_cost()
	if coins < cost:
		return
	coins -= cost
	power_lv += 1
	sound.play("buy", 1.12, -1.0, 0)
	_autosave_if_live()
	_refresh_shop_ui()

func _on_buy_bag() -> void:
	if bag_lv >= MAX_BAG_LV:
		return
	var cost := get_bag_cost()
	if coins < cost:
		return
	coins -= cost
	bag_lv += 1
	sound.play("buy", 1.16, -1.0, 0)
	ui.show_toast("毛发袋扩容至 Lv.%d（容量 %s 根）！" % [bag_lv, GameData.format_int(get_bag_capacity())], 2.0)
	_autosave_if_live()
	_refresh_shop_ui()

func _on_buy_pickup() -> void:
	var cost := get_pickup_cost()
	if coins < cost:
		return
	coins -= cost
	pickup_lv += 1
	sound.play("hex", 1.08, -1.0, 0)
	ui.show_toast("磁力自动拾取升至 Lv.%d（吸附半径 %.1fm）！" % [pickup_lv, get_pickup_radius()], 2.2)
	_autosave_if_live()
	_refresh_shop_ui()

func _on_buy_flea() -> void:
	var cost := get_flea_cost()
	if coins < cost:
		return
	coins -= cost
	flea_bought_count += 1
	helpers.add_flea(player.surface_pos)
	sound.play("buy", 1.1, -1.0, 0)
	_autosave_if_live()
	_refresh_shop_ui()

func _on_buy_flea_power() -> void:
	var cost := get_flea_power_cost()
	if coins < cost:
		return
	coins -= cost
	flea_power_lv += 1
	helpers.flea_damage *= 1.32
	helpers.flea_carry_cap += 2
	if flea_power_lv % 3 == 0:
		helpers.flea_targets += 1
	sound.play("buy", 1.18, -1.0, 0)
	_autosave_if_live()
	_refresh_shop_ui()

func _on_buy_drone() -> void:
	var cost := get_drone_cost()
	if coins < cost:
		return
	coins -= cost
	drone_bought_count += 1
	helpers.add_drone()
	sound.play("hex", 1.05, -1.0, 0)
	_autosave_if_live()
	_refresh_shop_ui()

func _on_buy_drone_power() -> void:
	var cost := get_drone_power_cost()
	if coins < cost:
		return
	coins -= cost
	drone_power_lv += 1
	helpers.drone_damage *= 1.35
	helpers.drone_carry_cap += 8
	if drone_power_lv % 2 == 0:
		helpers.drone_targets += 1
	helpers.drone_radius = minf(9.5, helpers.drone_radius + 0.25)
	sound.play("buy", 1.22, -1.0, 0)
	_autosave_if_live()
	_refresh_shop_ui()

func _on_buy_speed() -> void:
	var cost := get_speed_cost()
	if coins < cost:
		return
	coins -= cost
	speed_lv += 1
	_recalc_modifiers()
	sound.play("buy", 1.15, -1.5, 0)
	_autosave_if_live()
	_refresh_shop_ui()

func _on_buy_jetpack() -> void:
	if jetpack_lv >= MAX_JETPACK_LV:
		return
	var cost := get_jetpack_cost()
	if coins < cost:
		return
	coins -= cost
	jetpack_lv += 1
	player.configure_jetpack(jetpack_lv)
	player.jetpack_fuel = player.jetpack_max_fuel
	sound.play("hex", 1.18, -1.0, 0)
	ui.show_toast("星顶飞行背包升至 Lv.%d！跳跃后长按 [Space] 腾空飞跃发林！" % jetpack_lv, 2.8)
	_autosave_if_live()
	_refresh_shop_ui()

func _on_mute_toggled() -> void:
	sound.set_muted(not sound.muted)
	ui.set_muted_label(sound.muted)

func _recalc_modifiers() -> void:
	var bald_ratio := planet.get_bald_ratio()
	var bald_pct := bald_ratio * 100.0
	var shine_bonus := bald_pct * bald_overdrive_rate
	var streak_atk := float(hot_streak_stacks) * hot_streak_per_stack
	var active_run := (player.is_sprinting or player.is_airborne())
	var run_atk := run_pluck_speed if active_run else 0.0
	var run_rch := run_pluck_reach if active_run else 0.0

	player.attack_speed_multiplier = (1.0 + shine_bonus + streak_atk + run_atk) * dev_atk_mult
	player.reach_multiplier = hex_reach_mult * (1.0 + run_rch)
	player.speed_multiplier = (1.0 + float(speed_lv) * 0.105) * (1.0 + shine_bonus * 0.22) * dev_speed_mult
	player.dev_ignore_hair_drag = dev_no_drag
	helpers.coin_mult_ref = coin_mult
	helpers.golden_coin_mult_ref = golden_coin_mult
	planet.set_scalp_shine(bald_ratio, minf(2.0, shine_bonus * 1.4))

# -------------------------------------------------------------------------
# Compact Auto-Save & Restore (Exact 100k-Hair Bitset + Full Economy)
# -------------------------------------------------------------------------
func _autosave_if_live() -> void:
	if autosave_enabled and DisplayServer.get_name() != "headless":
		save_game(save_path)

func save_game(path: String = DEFAULT_SAVE_PATH) -> bool:
	if planet == null or player == null or helpers == null:
		return false
	var owned_list: Array[Dictionary] = []
	for aug in owned_augs:
		owned_list.append({"id": aug["id"], "tier": aug.get("tier", "silver")})
	var data := {
		"version": 1,
		"coins": coins,
		"golden_plucked_total": golden_plucked_total,
		"unlocked_tools": unlocked_tools,
		"active_tool_id": active_tool_id,
		"power_lv": power_lv,
		"bag_lv": bag_lv,
		"pickup_lv": pickup_lv,
		"bag_items": bag_items,
		"bag_coins": bag_coins,
		"flea_bought_count": flea_bought_count,
		"flea_power_lv": flea_power_lv,
		"flea_count": helpers.fleas.size(),
		"flea_damage": helpers.flea_damage,
		"flea_targets": helpers.flea_targets,
		"flea_carry_cap": helpers.flea_carry_cap,
		"drone_bought_count": drone_bought_count,
		"drone_power_lv": drone_power_lv,
		"drone_count": helpers.drones.size(),
		"drone_damage": helpers.drone_damage,
		"drone_targets": helpers.drone_targets,
		"drone_carry_cap": helpers.drone_carry_cap,
		"drone_radius": helpers.drone_radius,
		"speed_lv": speed_lv,
		"jetpack_lv": jetpack_lv,
		"quest_index": quest_index,
		"owned_augs": owned_list,
		"elapsed_sec": _elapsed_sec,
		"peak_rate": _peak_rate,
		"surface_pos": [player.surface_pos.x, player.surface_pos.y, player.surface_pos.z],
		"move_forward": [player.move_forward.x, player.move_forward.y, player.move_forward.z],
		"opened_chests": planet.get_opened_chest_ids(),
		"hairs_b64": planet.export_plucked_bitset_b64()
	}
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data))
	f.close()
	return true

func _find_augment_by_id(aid: String) -> Dictionary:
	for tier_key in GameData.AUGMENTS.keys():
		var pool: Array = GameData.AUGMENTS[tier_key]
		for aug in pool:
			if aug is Dictionary and aug["id"] == aid:
				var copy: Dictionary = (aug as Dictionary).duplicate()
				copy["tier"] = tier_key
				return copy
	return {}

func load_game(path: String = DEFAULT_SAVE_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return false
	var d: Dictionary = parsed
	if int(d.get("version", 0)) != 1:
		return false

	coins = int(d.get("coins", 0))
	golden_plucked_total = int(d.get("golden_plucked_total", 0))
	var ut: Array = d.get("unlocked_tools", [])
	for i in mini(ut.size(), unlocked_tools.size()):
		unlocked_tools[i] = bool(ut[i])
	unlocked_tools[0] = true
	active_tool_id = clampi(int(d.get("active_tool_id", 0)), 0, GameData.TOOLS.size() - 1)
	if not unlocked_tools[active_tool_id]:
		active_tool_id = 0
	player.set_tool(active_tool_id)

	power_lv = int(d.get("power_lv", 0))
	bag_lv = int(d.get("bag_lv", 0))
	pickup_lv = int(d.get("pickup_lv", 0))
	bag_items = int(d.get("bag_items", 0))
	bag_coins = int(d.get("bag_coins", 0))
	flea_bought_count = int(d.get("flea_bought_count", 0))
	flea_power_lv = int(d.get("flea_power_lv", 0))
	drone_bought_count = int(d.get("drone_bought_count", 0))
	drone_power_lv = int(d.get("drone_power_lv", 0))
	speed_lv = int(d.get("speed_lv", 0))
	jetpack_lv = clampi(int(d.get("jetpack_lv", 0)), 0, MAX_JETPACK_LV)
	player.configure_jetpack(jetpack_lv)
	quest_index = clampi(int(d.get("quest_index", 0)), 0, GameData.QUESTS.size())
	_elapsed_sec = float(d.get("elapsed_sec", 0.0))
	_peak_rate = float(d.get("peak_rate", 0.0))

	helpers.clear_all_helpers()
	helpers.flea_damage = float(d.get("flea_damage", 10.0))
	helpers.flea_targets = int(d.get("flea_targets", 1))
	helpers.flea_carry_cap = int(d.get("flea_carry_cap", 4 + flea_power_lv * 2))
	helpers.drone_damage = float(d.get("drone_damage", 80.0))
	helpers.drone_targets = int(d.get("drone_targets", 5))
	helpers.drone_carry_cap = int(d.get("drone_carry_cap", 18 + drone_power_lv * 8))
	helpers.drone_radius = float(d.get("drone_radius", 4.6))
	for _i in int(d.get("flea_count", 0)):
		helpers.add_flea(player.surface_pos)
	for _i in int(d.get("drone_count", 0)):
		helpers.add_drone()

	owned_augs.clear()
	_owned_aug_ids.clear()
	var saved_augs: Array = d.get("owned_augs", [])
	for item in saved_augs:
		if item is Dictionary:
			var aug := _find_augment_by_id(str(item.get("id", "")))
			if not aug.is_empty():
				owned_augs.append(aug)
				_owned_aug_ids[aug["id"]] = true
				_apply_augment_effects(aug, false)

	var sp: Array = d.get("surface_pos", [])
	if sp.size() == 3:
		player.surface_pos = Vector3(float(sp[0]), float(sp[1]), float(sp[2])).normalized() * GameData.PLANET_RADIUS
	var mf: Array = d.get("move_forward", [])
	if mf.size() == 3:
		player.move_forward = Vector3(float(mf[0]), float(mf[1]), float(mf[2]))
	player._orthonormalize_frame()
	player._sync_transforms(0.0)

	var hairs_b64: String = str(d.get("hairs_b64", ""))
	if not hairs_b64.is_empty():
		planet.import_plucked_bitset_b64(hairs_b64)
	planet.restore_opened_chests(d.get("opened_chests", []))

	_recalc_modifiers()
	_sync_all_ui()
	return true

func clear_save(path: String = DEFAULT_SAVE_PATH) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _on_restart_fresh() -> void:
	_suppress_save_on_exit = true
	clear_save(save_path)
	get_tree().reload_current_scene()

# -------------------------------------------------------------------------
# Developer Sandbox Mode Controls (F1)
# -------------------------------------------------------------------------
func _on_dev_toggled(open: bool) -> void:
	if open:
		_release_mouse()
		_refresh_dev_ui()
	else:
		_capture_mouse()

func _refresh_dev_ui() -> void:
	ui.refresh_dev_panel({
		"dev_power_mult": dev_power_mult,
		"dev_atk_mult": dev_atk_mult,
		"dev_speed_mult": dev_speed_mult,
		"dev_no_drag": dev_no_drag,
		"flea_damage": helpers.flea_damage,
		"drone_damage": helpers.drone_damage,
		"flea_count": helpers.fleas.size(),
		"drone_count": helpers.drones.size(),
		"plucked": planet.plucked_hairs
	})

func _on_dev_action(action: String, val: Variant) -> void:
	match action:
		"add_coins":
			coins += int(val)
			sound.play("buy", 1.15, -2.0, 0)
			ui.show_toast("开发者：+%s 毛囊币" % GameData.format_compact(int(val)), 1.6)
		"unlock_all_tools":
			for i in unlocked_tools.size():
				unlocked_tools[i] = true
			sound.play("hex", 1.1, -2.0, 0)
			ui.show_toast("开发者：已解锁全部 6 阶工具（按 1-6 秒切）！", 2.0)
		"equip_tool":
			var tid := clampi(int(val), 0, GameData.TOOLS.size() - 1)
			unlocked_tools[tid] = true
			active_tool_id = tid
			player.set_tool(tid)
			sound.play("buy", 1.05, -2.0, 0)
			ui.show_toast("开发者：已装备【%s】" % GameData.TOOLS[tid]["name"], 1.6)
		"set_power_mult":
			dev_power_mult = maxf(0.1, float(val))
		"set_atk_mult":
			dev_atk_mult = maxf(0.2, float(val))
		"set_speed_mult":
			dev_speed_mult = maxf(0.2, float(val))
		"set_no_drag":
			dev_no_drag = bool(val)
		"set_flea_dmg":
			helpers.flea_damage = maxf(1.0, float(val))
		"set_drone_dmg":
			helpers.drone_damage = maxf(1.0, float(val))
		"add_fleas":
			for _i in int(val):
				helpers.add_flea(player.surface_pos)
			sound.play("buy", 1.1, -2.0, 0)
		"add_drones":
			for _i in int(val):
				helpers.add_drone()
			sound.play("hex", 1.05, -2.0, 0)
		"clear_helpers":
			helpers.clear_all_helpers()
			ui.show_toast("开发者：已清空全部小跳蚤与无人机", 1.6)
		"reset_tuning":
			dev_power_mult = 1.0
			dev_atk_mult = 1.0
			dev_speed_mult = 1.0
			dev_no_drag = false
			helpers.flea_damage = 10.0 * pow(1.32, float(flea_power_lv))
			helpers.drone_damage = 80.0 * pow(1.35, float(drone_power_lv))
			ui.show_toast("开发者：已恢复默认数值倍率", 1.6)
		"trigger_aug":
			ui.set_dev_open(false)
			_trigger_hextech_choice("开发者试抽", str(val))
			return
		"spawn_golden":
			var got := planet.spawn_golden_hairs(int(val), player.surface_pos, 22.0)
			sound.play("golden", 1.08, -2.0, 0)
			ui.show_toast("开发者：已在身边刷出 %d 根金色呆毛！" % got, 1.8)
		"clear_hairs":
			var req := int(val)
			var cleared := 0
			if req < 0:
				var to_clear := maxi(0, planet.remaining_hairs - 100)
				cleared = planet.dev_clear_hairs(to_clear)
			elif req <= 500:
				cleared = planet.dev_clear_hairs(req, player.surface_pos)
			else:
				cleared = planet.dev_clear_hairs(req)
			sound.play("tape", 1.05, -1.0, 0)
			ui.show_toast("开发者：已快进拔除 %s 根头发！" % GameData.format_int(cleared), 1.8)
			_check_quests_and_victory()
		"save_now":
			if save_game(save_path):
				sound.play("buy", 1.2, -2.0, 0)
				ui.show_toast("已手动保存当前全部进度与头皮状态！", 2.0)
		"recycle_all":
			var got_drops := planet.collect_all_drops_instant()
			var tot_n := bag_items + int(got_drops["count"])
			var tot_c := bag_coins + int(got_drops["coins"])
			bag_items = 0
			bag_coins = 0
			coins += tot_c
			player.set_bag_fill_ratio(0.0)
			sound.play("cashin", 1.05, 2.5, 0)
			ui.show_toast("开发者：一键回收 %d 根掉落/背包毛发 → +%s 币！" % [tot_n, GameData.format_compact(tot_c)], 2.0)
		"boost_bag_pickup":
			bag_lv = mini(MAX_BAG_LV, bag_lv + 1)
			pickup_lv += 1
			sound.play("hex", 1.1, -1.0, 0)
			ui.show_toast("开发者：毛发袋升至 Lv.%d（%s根），磁吸升至 Lv.%d（%.1fm）" % [bag_lv, GameData.format_int(get_bag_capacity()), pickup_lv, get_pickup_radius()], 2.2)
		"unlock_jetpack":
			jetpack_lv = mini(MAX_JETPACK_LV, jetpack_lv + 1)
			player.configure_jetpack(jetpack_lv)
			player.jetpack_fuel = player.jetpack_max_fuel
			sound.play("hex", 1.18, -1.0, 0)
			ui.show_toast("开发者：飞行背包升至 Lv.%d！跳起后长按 [Space] 喷射飞行" % jetpack_lv, 2.2)
		"tp_next_chest":
			var cpos := planet.get_next_unopened_chest_pos()
			if cpos == Vector3.ZERO:
				ui.show_toast("发林中全部 5 个宝箱均已开启！", 2.0)
			else:
				player.teleport_to_surface(cpos, 2.05)
				ui.set_dev_open(false)
				sound.play("buy", 1.18, -1.5, 0)
				ui.show_toast("已传送至发林宝箱旁！按 [E] 开启抽奖", 2.4)
				return
		"reset_save":
			_on_restart_fresh()
			return
	_recalc_modifiers()
	_refresh_shop_ui()
	_refresh_dev_ui()

func _refresh_shop_ui() -> void:
	var cur_speed := PlayerController.BASE_MOVE_SPEED * (1.0 + float(speed_lv) * 0.105)
	var next_speed := PlayerController.BASE_MOVE_SPEED * (1.0 + float(speed_lv + 1) * 0.105)
	ui.refresh_shop({
		"coins": coins,
		"unlocked_tools": unlocked_tools,
		"active_tool": active_tool_id,
		"power_lv": power_lv,
		"cur_power": get_power_at_level(power_lv),
		"next_power": get_power_at_level(power_lv + 1),
		"power_cost": get_power_cost(),
		"bag_lv": bag_lv,
		"bag_maxed": bag_lv >= MAX_BAG_LV,
		"cur_bag_cap": get_bag_capacity(bag_lv),
		"next_bag_cap": get_bag_capacity(mini(MAX_BAG_LV, bag_lv + 1)),
		"bag_cost": get_bag_cost(),
		"pickup_lv": pickup_lv,
		"cur_pickup_r": get_pickup_radius(pickup_lv),
		"next_pickup_r": get_pickup_radius(pickup_lv + 1),
		"pickup_cost": get_pickup_cost(),
		"flea_count": helpers.fleas.size(),
		"flea_lv": flea_power_lv + 1,
		"flea_damage": helpers.flea_damage,
		"flea_next_damage": helpers.flea_damage * 1.32,
		"flea_targets": helpers.flea_targets,
		"flea_carry": helpers.flea_carry_cap,
		"flea_next_carry": helpers.flea_carry_cap + 2,
		"flea_cost": get_flea_cost(),
		"flea_pow_cost": get_flea_power_cost(),
		"drone_count": helpers.drones.size(),
		"drone_lv": drone_power_lv + 1,
		"drone_damage": helpers.drone_damage,
		"drone_next_damage": helpers.drone_damage * 1.35,
		"drone_targets": helpers.drone_targets,
		"drone_carry": helpers.drone_carry_cap,
		"drone_next_carry": helpers.drone_carry_cap + 8,
		"drone_cost": get_drone_cost(),
		"drone_pow_cost": get_drone_power_cost(),
		"speed_lv": speed_lv,
		"cur_speed": cur_speed,
		"next_speed": next_speed,
		"speed_cost": get_speed_cost(),
		"jetpack_lv": jetpack_lv,
		"jetpack_maxed": jetpack_lv >= MAX_JETPACK_LV,
		"jetpack_cost": get_jetpack_cost(),
		"owned_augs": owned_augs
	})

func _get_mechanic_badge() -> String:
	var parts: Array[String] = []
	if hot_streak_stacks > 0:
		parts.append("热手 %d层" % hot_streak_stacks)
	if first_tug_bonus > 0.0 and _idle_since_pluck >= 0.9:
		parts.append("蓄力就绪")
	return " · ".join(parts)

func _has_affordable_upgrade() -> bool:
	if coins >= get_power_cost() or (bag_lv < MAX_BAG_LV and coins >= get_bag_cost()) or coins >= get_pickup_cost() or (jetpack_lv < MAX_JETPACK_LV and coins >= get_jetpack_cost()):
		return true
	for i in unlocked_tools.size():
		if not unlocked_tools[i] and coins >= int(GameData.TOOLS[i]["cost"]):
			return true
	if coins >= get_flea_cost() and helpers.fleas.size() < 4:
		return true
	return false

func _sync_hud(rate_per_sec: float) -> void:
	ui.update_hud(
		planet.plucked_hairs,
		coins,
		rate_per_sec,
		get_effective_power(),
		active_tool_id,
		helpers.fleas.size(),
		helpers.drones.size(),
		player.get_view_mode_name(),
		Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED,
		player.is_near_shop,
		player.is_overview_mode(),
		player.hair_speed_factor,
		_get_mechanic_badge(),
		_has_affordable_upgrade(),
		bag_items,
		get_bag_capacity(),
		bag_coins,
		planet.get_total_dropped_hairs(),
		get_pickup_radius(),
		player.near_chest_title,
		player.near_chest_tier,
		player.is_near_recycle,
		0 if player.is_plucking() else planet.count_drops_near(player.surface_pos, 3.8),
		player.near_chest_blocking,
		jetpack_lv,
		player.get_jetpack_fuel_ratio(),
		player.is_jetpacking,
		player.get_overview_screen_marker()
	)
	if quest_index < GameData.QUESTS.size():
		var q: Dictionary = GameData.QUESTS[quest_index]
		ui.update_quest(q, _get_quest_progress(q))
	else:
		ui.update_quest({}, 0)

func _sync_all_ui() -> void:
	_sync_hud(0.0)
	_refresh_shop_ui()
