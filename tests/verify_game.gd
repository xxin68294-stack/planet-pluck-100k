extends SceneTree

func _initialize() -> void:
	_run_tests.call_deferred()

func _run_tests() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	assert(packed != null, "Failed to load main.tscn")
	var main: GameMain = packed.instantiate()
	root.add_child(main)

	await process_frame
	await process_frame

	# 1. Verify 100k hairs, 8 milestones, 30 Build-Tree + Free-Pick Augments (强化) & rebalanced Zone HP!
	assert(main.planet.remaining_hairs == 100000, "Expected 100000 hairs")
	assert(GameData.QUESTS.size() == 8, "Expected 8 3-hour milestones")
	assert(GameData.AUGMENTS["silver"].size() == 9, "Expected 9 Silver augments")
	assert(GameData.AUGMENTS["gold"].size() == 12, "Expected 12 Gold augments")
	assert(GameData.AUGMENTS["prismatic"].size() == 9, "Expected 9 Prismatic augments")
	assert(float(GameData.HAIR_ZONES[4]["hp"]) >= 500000.0, "Zone 4 HP must be rebalanced high wall!")
	assert(main.ui._quest_tier_pill.text.contains("强化") and not main.ui._quest_tier_pill.text.contains("海克斯") and not main.ui._quest_tier_pill.text.contains("奇策"), "Quest badge must use '强化'!")
	var near_base := main.planet.find_nearest_hair(Vector3(0.0, GameData.PLANET_RADIUS, 0.0), GameData.BASE_CLEAR_RADIUS - 0.5)
	assert(near_base == -1, "Base clearing should have ZERO hair!")
	print("[TEST] 100k hairs + 30 Build-Tree Augments (强化) + High Zone HP + Bald Base OK!")

	# 2. Verify SOLID Base Shop Booth & Base Recycling Station collision boxes
	var shop_center := main.planet._shop_node.global_position
	var resolved := main.planet.resolve_obstacle_collision(shop_center, 0.44)
	var local_after := main.planet._shop_node.to_local(resolved)
	var outside := (absf(local_after.x) >= main.planet._shop_half_extents.x + 0.40) or (absf(local_after.z) >= main.planet._shop_half_extents.z + 0.40)
	assert(outside, "Shop collision failed to push player out of booth!")
	var rec_center := main.planet._recycle_node.global_position
	var rec_res := main.planet.resolve_obstacle_collision(rec_center, 0.44)
	var rec_local := main.planet._recycle_node.to_local(rec_res)
	var rec_out := (absf(rec_local.x) >= main.planet._recycle_half_extents.x + 0.40) or (absf(rec_local.z) >= main.planet._recycle_half_extents.z + 0.40)
	assert(rec_out, "Recycle station collision failed to push player out!")
	print("[TEST] Solid Base Shop Booth & Recycling Station OBB collision OK!")

	# 3. Verify Starter Zone-0 GREEN hint + 10-tug HP -> Plucked Hair Drops -> Backpack -> Recycle Cash-In!
	var edge_pos := main.planet.find_any_remaining_hair_near(Vector3(8.0, GameData.PLANET_RADIUS, 0.0).normalized() * GameData.PLANET_RADIUS, 10.0)
	var starter_idx := main.planet.find_nearest_hair(edge_pos, 1.5)
	main.ui.update_hover_info(main.planet.get_hair_info(starter_idx), main.get_effective_power())
	assert(main.ui._pull_hint_lbl.visible, "Starter hair hover hint should be visible!")
	assert(main.ui._pull_hint_lbl.get_theme_color("font_color").is_equal_approx(UIManager.C_MINT), "Starter hair hint MUST be green!")

	var before := main.planet.plucked_hairs
	var coins_before := main.coins
	for _t in 9:
		main._on_player_pluck(edge_pos, edge_pos + Vector3(0, 1, 0), 0)
	assert(main.planet.plucked_hairs == before, "Zone 0 hair (10 HP) should NOT pop in 9 tugs with power=1!")
	for _t in 10:
		if main.planet.plucked_hairs > before:
			break
		main._on_player_pluck(edge_pos, edge_pos + Vector3(0, 1, 0), 0)
	assert(main.planet.plucked_hairs == before + 1, "Hair should pop on tug 10+!")
	assert(main.planet.get_total_dropped_hairs() >= 1, "Plucked hair MUST spawn a highlighted drop on the scalp!")
	assert(main.coins == coins_before, "Coins should wait until picked up & deposited at Recycling Station!")

	# Freshly plucked drop MUST stay on ground with ZERO auto-pickup at Lv.0 (even after landing!)
	var drop_pos: Vector3 = main.planet.dropped_hairs[0]["pos"]
	main.player.surface_pos = drop_pos
	main._process_backpack_and_recycle(0.05)
	main.planet._update_drops(0.75, 1.0)
	var landed_pos: Vector3 = main.planet.dropped_hairs[0]["pos"]
	main.player.surface_pos = landed_pos
	main._process_backpack_and_recycle(0.05)
	assert(main.bag_items == 0 and main.planet.get_total_dropped_hairs() >= 1, "At pickup_lv==0, walking over drops MUST NOT auto-pickup (must press F)!")

	# Pressing [F] while plucking MUST BE BLOCKED! Stopping pluck allows [F] pickup!
	main.player._is_firing = true
	main._on_interact_f()
	assert(main.bag_items == 0, "Pressing [F] while actively plucking MUST NOT pick up dropped hairs!")
	main.player._is_firing = false
	main.player._tool_recoil = 0.0
	# Verify shrunk dropped hair scale (< 0.80) so dropped hairs stay neat!
	assert(float(main.planet.dropped_hairs[0]["base_scale"]) <= 0.78, "Dropped hair bundle must be shrunk cleanly!")
	main._on_interact_f()
	assert(main.bag_items >= 1 and main.bag_coins >= 1, "Pressing [F] when not plucking should pick drop into sack!")
	assert(main.planet.get_total_dropped_hairs() == 0, "Picked drop should be removed from scalp!")
	main.player.surface_pos = main.planet.recycle_interact_pos
	main._process_backpack_and_recycle(0.05)
	assert(main.bag_items >= 1 and main.coins == coins_before, "Recycling Station MUST wait for [F] key (no silent auto-deposit)!")
	main._on_interact_f()
	assert(main.bag_items == 0 and main.coins > coins_before, "Pressing [F] at Recycling Station should convert sack hairs to coins!")
	print("[TEST] Pluck -> Ground Drop (Shrunk) -> Block [F] While Plucking -> [F] Pickup & Recycle OK!")

	# 3b. Verify 10/100/1000/10000/100000 Bag Steps, Non-Overlapping Responsive Top/Bottom Bars, Mid-Game Magnet & Build Prerequisites!
	assert(main.ui._bag_sack != null and main.ui._bottom_bar_row.anchor_bottom == 1.0, "Cloth sack HUD must live inside bottom responsive bar!")
	assert(main.ui._top_bar != null and main.ui._top_bar.get_child_count() == 3, "Top HUD must use responsive 3-slot HBoxContainer to prevent overlap!")
	assert(main.get_bag_capacity(0) == 10 and main.get_bag_capacity(1) == 100 and main.get_bag_capacity(2) == 1000 and main.get_bag_capacity(3) == 10000 and main.get_bag_capacity(4) == 100000, "Bag capacity MUST scale 10 -> 100 -> 1000 -> 10000 -> 100000!")
	assert(main.get_pickup_cost() >= 10000, "Auto-pickup magnet MUST be a mid-game unlock (>=10000 coins)!")
	main.coins += 20000
	main._on_buy_bag()
	assert(main.get_bag_capacity() == 100, "Lv.1 bag capacity should be 100!")
	assert(main.get_pickup_radius() == 0.0, "Auto-pickup starts locked at Lv.0!")
	main._on_buy_pickup()
	assert(main.get_pickup_radius() >= 5.5, "Auto-pickup Lv.1 should unlock >=5.5m magnet radius!")

	# Strict Build Prerequisite Test: Without Silver Crit, Gold rolls MUST NEVER offer Crit Burst / Crit Gold!
	for _roll in 15:
		var gold_opts := main._pick_hex_options("gold", [])
		assert(gold_opts.size() == 3, "Gold draft must always return 3 options even with 0 archetypes!")
		for o in gold_opts:
			assert(not o.has("requires"), "Gold draft leaked locked archetype card '%s' without prerequisite!" % o["id"])
	print("[TEST] Build Prerequisite Gating (Zero leaked Gold Crit without Silver Crit) OK!")

	# Test magnetic pull from 3.8m away once settled on ground
	main.player.surface_pos = edge_pos
	var mag_drop_pos := (edge_pos + Vector3(3.8, 0.0, 0.0)).normalized() * GameData.PLANET_RADIUS
	main.planet.spawn_hair_drop(mag_drop_pos, 3, 9, false)
	main.planet._update_drops(0.75, 2.0)
	for _step in 14:
		main._process_backpack_and_recycle(0.1)
	assert(main.bag_items >= 3, "Auto-pickup magnet should pull settled 3.8m drop into sack!")
	main.deposit_backpack_at_recycle()

	# 3c. Verify 5 Grounded Human-Sized Forest Chests -> 3.2m Hair Seal -> Clear to Open -> Disappear!
	assert(main.planet.chests.size() == 5, "Expected 5 treasure chests in hair forest!")
	for ch in main.planet.chests:
		var cnode: Node3D = ch["node"]
		assert(absf(cnode.position.length() - GameData.PLANET_RADIUS) < 0.05, "Every chest MUST sit squarely on scalp surface (not floating!)")
	var block0 := main.planet.get_chest_blocking_hairs(0)
	assert(block0 > 0, "Forest chest 0 should start sealed by surrounding hairs!")
	assert(not main.try_open_near_chest(0), "Sealed chest MUST NOT open until surrounding hairs are cleared!")
	# Clear all hairs inside 2.25m around Chest 0 -> now it unseals & opens cleanly!
	main.planet.damage_in_radius(main.planet.chests[0]["pos"], HairPlanet.CHEST_SEAL_RADIUS + 0.1, 500, 99999.0, "tape", Vector3.ZERO, 0)
	assert(main.planet.get_chest_blocking_hairs(0) == 0, "Clearing 2.25m ring around Chest 0 should unseal it!")
	var chest_coins_before := main.coins
	assert(main.try_open_near_chest(0), "Unsealed forest chest 0 should open!")
	assert(main.coins > chest_coins_before, "Chest should grant bonus coins!")
	assert(main.ui.is_hex_open, "Opening forest chest should trigger Augment choice modal!")
	main._on_hextech_chosen(main._active_strat_options[0])
	assert(main.planet.get_opened_chest_ids().has(0), "Chest 0 should be marked opened!")
	main.planet._update_forest_chests(1.2, 5.0)
	main.planet._update_forest_chests(0.5, 5.5)
	assert(not (main.planet.chests[0]["node"] as Node3D).visible, "Opened chest MUST disappear after opening animation!")
	print("[TEST] 5 Forest Chests + 3.2m Hair Seal + Unseal Open + Disappear OK!")

	# Verify reworked Follicle Treasure (10% chance, 1-5x zone coins)
	var ft_aug := main._find_augment_by_id("s_follicle_chest")
	assert(not ft_aug.is_empty() and is_equal_approx(float(ft_aug["chance"]), 0.10) and int(ft_aug["min_mult"]) == 1 and int(ft_aug["max_mult"]) == 5, "Follicle Treasure must be 10% chance for 1-5x zone coins!")
	print("[TEST] Reworked Follicle Treasure (10% -> 1-5x zone coins) OK!")

	# 3d. Verify Overflow Area Damage (20 dmg -> 2 ordinary 10-HP hairs!)
	var ov_pos := main.planet.find_any_remaining_hair_near(Vector3(-10.0, GameData.PLANET_RADIUS, -4.0).normalized() * GameData.PLANET_RADIUS, 6.0)
	var ov_res := main.planet.damage_overflow_in_radius(ov_pos, 2.8, 20.0, "flea", Vector3.ZERO, 2, 10)
	assert(int(ov_res["count"]) >= 2, "Overflow AoE (20 dmg vs 10-HP Zone-0 hairs) MUST pluck >=2 hairs! Got %d" % int(ov_res["count"]))
	print("[TEST] Overflow Area Damage (20 dmg -> %d hairs) OK!" % int(ov_res["count"]))

	# Test 4-Tab Spacious Shop switching
	assert(main.ui._shop_pages.size() == 4, "Shop must have 4 spacious tabs!")
	for ti in 4:
		main.ui.select_shop_tab(ti)
		assert(main.ui._shop_pages[ti].visible, "Tab %d should be visible!" % ti)

	# Test Cooperative Helper: Full-Carry before Return + Multi-Hop Return from Far Away!
	var coop_drop_pos := (Vector3(4.5, GameData.PLANET_RADIUS, 4.5)).normalized() * GameData.PLANET_RADIUS
	main.planet.spawn_hair_drop(coop_drop_pos, 2, 10, false)
	main.helpers.add_flea(coop_drop_pos)
	var flea0: Dictionary = main.helpers.fleas[0]
	main.helpers._start_next_flea_hop(flea0)
	assert(flea0["state"] == "seek_drop", "Flea should prioritize hauling dropped hairs before plucking!")
	# Partially full (2 / 4 cap) MUST NOT return to base yet!
	flea0["carry_count"] = 2
	flea0["carry_coins"] = 6
	flea0["state"] = "pluck"
	main.planet.clear_all_drops()
	main.helpers._start_next_flea_hop(flea0)
	assert(flea0["state"] == "pluck", "Flea with 2/4 cargo MUST keep collecting until full (carry_cap=4)!")
	# Once FULL (4 / 4 cap) far away on opposite side of head (~45m away), multi-hops all the way back to Recycle Station!
	var far_dir := Vector3(0.0, 0.35, -0.94).normalized()
	flea0["end_dir"] = far_dir
	flea0["start_dir"] = far_dir
	flea0["carry_count"] = main.helpers.flea_carry_cap
	flea0["carry_coins"] = 40
	var coins_pre_flea := main.coins
	var hops := 0
	for _tick in 260:
		main.helpers._update_fleas(0.08)
		if int(flea0["carry_count"]) == 0:
			break
		hops += 1
	assert(int(flea0["carry_count"]) == 0 and main.coins >= coins_pre_flea + 40, "Far full Flea MUST multi-hop all the way back and deliver to Recycling Station!")
	print("[TEST] Full-Carry + Far Multi-Hop Return (%d ticks) OK!" % hops)

	# 4. Verify Per-Card 1x Reroll & clean '强化' modal naming
	main._trigger_hextech_choice("测试任务", "silver")
	assert(main.ui._hex_header_lbl.text.contains("白银强化") and not main.ui._hex_header_lbl.text.contains("奇策"), "Modal must use '白银强化'!")
	var id0: String = main._active_strat_options[0]["id"]
	var id1: String = main._active_strat_options[1]["id"]
	var id2: String = main._active_strat_options[2]["id"]
	main.reroll_stratagem_slot(1)
	assert(main._active_strat_options[0]["id"] == id0 and main._active_strat_options[2]["id"] == id2, "Slots 0 and 2 must stay preserved!")
	assert(main._active_strat_options[1]["id"] != id1, "Slot 1 must reroll to fresh card!")
	main._on_hextech_chosen(GameData.AUGMENTS["silver"][0])
	print("[TEST] Augment (强化) per-card 1x reroll OK!")

	# 5. Verify ASMR Rustle Tug + Pop-Out Confirm + Pickup + Cashin + Chest Jackpot + Jetpack SoundBank + BGM
	for sname in ["tug", "pop", "clamp", "tape", "clipper", "vacuum", "laser", "rustle", "denied", "flea", "drone", "jump", "crit", "reroll", "pickup", "cashin", "chest_jackpot", "jetpack"]:
		assert(main.sound._streams.has(sname), "Missing sound: %s" % sname)
		var wav: AudioStreamWAV = main.sound._streams[sname]
		assert(wav.mix_rate == 44100 and wav.data.size() > 2000, "Bad wav for %s" % sname)
	var p1 := main.sound.next_combo_pitch()
	var p2 := main.sound.next_combo_pitch()
	assert(p2 > p1, "Combo pop pitch should climb smoothly for addictive confirmation!")
	assert(main.sound._bgm_stream != null and main.sound._bgm_stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "Ambient BGM must loop!")
	print("[TEST] Tactile Cork-Pop/Marimba/Jetpack SFX + Combo Climb + Gentle BGM OK!")

	# 5b. Verify Late-Game Jetpack (expensive unlock >= 150k), Borderless HUD (no white HUD boxes!) & Shrunk Pluck FX!
	assert(main.get_jetpack_cost() >= 150000, "Jetpack MUST be expensive late-game gear (>=150k coins)!")
	main.coins += 200000
	main._on_buy_jetpack()
	assert(main.jetpack_lv == 1 and main.player.jetpack_lv == 1 and main.player.jetpack_fuel > 3.0, "Jetpack Lv.1 unlock failed!")
	assert(not (main.ui._top_bar.get_child(0) is PanelContainer) and not (main.ui._top_bar.get_child(1) is PanelContainer) and not (main.ui._top_bar.get_child(2) is PanelContainer), "Top HUD must be frameless (no white box panels)!")
	assert(main.ui._pull_hud.get_class() == "VBoxContainer", "Crosshair pull HUD must be frameless!")
	# Verify Hair Topple/Collapse FX (full-size tree-fall away from player, never flying at face, lands flat with dust!)
	var fx_sample_pos: Vector3 = (main.player.surface_pos.normalized() + Vector3(0.22, 0.0, 0.18)).normalized() * HairPlanet.RADIUS
	main.planet._spawn_pluck_fx(fx_sample_pos, false, "clipper", main.player.surface_pos, 1.05, 0.4)
	var last_fx_idx: int = (main.planet._pluck_fx_cursor - 1 + main.planet._pluck_fx_pool.size()) % main.planet._pluck_fx_pool.size()
	var active_fx: Dictionary = main.planet._pluck_fx_pool[last_fx_idx]
	assert(bool(active_fx["active"]), "Hair topple FX should spawn!")
	var away_dir := (fx_sample_pos - main.player.surface_pos).slide(fx_sample_pos.normalized()).normalized()
	assert((active_fx["fall_dir"] as Vector3).dot(away_dir) > 0.75, "Toppling hair MUST fall AWAY from the player, never toward face!")
	assert(float(active_fx["h_scale"]) >= 1.0, "Toppling hair should keep full scale for strong visual impact!")
	for _step in 30:
		main.planet._update_fx_pools(0.02)
	assert(bool(active_fx["landed"]) or not bool(active_fx["active"]), "Toppling hair should crash onto scalp & trigger impact dust!")
	print("[TEST] Late-Game Jetpack + Frameless HUD + Full-Scale Away-Topple Hair Collapse FX OK!")

	# 6. Verify Developer Mode live tuning, cheats & triggers!
	main.ui.set_dev_open(true)
	assert(main.ui.is_dev_open, "Dev panel should open!")
	main._on_dev_action("add_coins", 12345)
	assert(main.coins >= 12345, "Dev add_coins failed!")
	main._on_dev_action("set_power_mult", 50.0)
	assert(main.get_effective_power() >= 49.0, "Dev power_mult failed!")
	main._on_dev_action("set_no_drag", true)
	assert(main.player.dev_ignore_hair_drag, "Dev no_drag toggle failed!")
	main._on_dev_action("unlock_all_tools", null)
	assert(main.unlocked_tools[5], "Dev unlock_all_tools failed!")
	main._on_dev_action("equip_tool", 3)
	assert(main.active_tool_id == 3, "Dev equip_tool failed!")
	main._on_dev_action("add_fleas", 2)
	main._on_dev_action("add_drones", 1)
	main._on_dev_action("clear_hairs", 150)
	assert(main.planet.plucked_hairs >= 150, "Dev clear_hairs failed!")
	main.ui.set_dev_open(false)
	print("[TEST] Developer Sandbox Mode controls OK!")

	# 7. Verify Exact 100k-Hair Bitset Auto-Save & Round-Trip Restore!
	var test_save := "user://verify_roundtrip_save.json"
	var expected_coins := main.coins
	var expected_plucked := main.planet.plucked_hairs
	var expected_fleas := main.helpers.fleas.size()
	var expected_drones := main.helpers.drones.size()
	var expected_augs := main.owned_augs.size()
	var saved_ok := main.save_game(test_save)
	assert(saved_ok, "save_game failed!")

	var main2: GameMain = packed.instantiate()
	root.add_child(main2)
	await process_frame
	var loaded_ok := main2.load_game(test_save)
	assert(loaded_ok, "load_game failed!")
	assert(main2.coins == expected_coins, "Restored coins mismatch!")
	assert(main2.planet.plucked_hairs == expected_plucked, "Restored exact plucked hair count mismatch! (%d vs %d)" % [main2.planet.plucked_hairs, expected_plucked])
	assert(main2.planet.remaining_hairs == GameData.TOTAL_HAIRS - expected_plucked, "Restored remaining hair count mismatch!")
	assert(main2.helpers.fleas.size() == expected_fleas and main2.helpers.drones.size() == expected_drones, "Restored helper counts mismatch!")
	assert(main2.owned_augs.size() == expected_augs, "Restored owned augments mismatch!")
	assert(main2.active_tool_id == 3 and main2.unlocked_tools[5], "Restored tools mismatch!")
	assert(main2.bag_lv == main.bag_lv and main2.pickup_lv == main.pickup_lv and main2.jetpack_lv == main.jetpack_lv, "Restored bag/pickup/jetpack levels mismatch!")
	assert(main2.planet.get_opened_chest_ids().has(0), "Restored opened forest chests mismatch!")
	main2.clear_save(test_save)
	assert(not FileAccess.file_exists(test_save), "clear_save failed to remove file!")
	main2.queue_free()
	print("[TEST] Auto-Save & Exact 100k-Hair Bitset + Jetpack Restore round-trip OK!")

	# 8. Verify Planet Overview strictly disables tools & shows BOTH 3D Beacon + 2D Screen Player Marker!
	main.player.zoom_distance = 92.0
	main.player.target_zoom = 92.0
	main.player._sync_transforms(0.0)
	main.player._update_targeting()
	assert(main.player._overview_marker != null and main.player._overview_marker.visible, "Overview 3D player beacon MUST be visible in highest overview!")
	var pin_info := main.player.get_overview_screen_marker()
	assert(bool(pin_info.get("visible", false)), "Overview 2D screen player marker MUST be active in highest overview!")
	var before_ov := main.planet.plucked_hairs
	main.player._try_fire()
	assert(main.planet.plucked_hairs == before_ov, "Tools MUST NOT fire in Overview mode!")
	print("[TEST] Planet Overview tool lock + 3D/2D Player Location Cursor OK!")

	print("[TEST] ALL V7 CONFIRM-POP SFX, AUTO-SAVE, DEV MODE & 强化 CHECKS PASSED!")
	main.queue_free()
	await process_frame
	quit(0)
