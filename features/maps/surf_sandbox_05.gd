class_name SurfSandbox05
extends MapBase

## Surf Sandbox 05 — Grand 5-Stage CS 1.6 Surf Gauntlet & Summit Arena (MapType.SURF)
## Designed following classic CS surf level design (spatial flow, verticality, speed pacing):
## - Stage 1: Launch Plaza (Buy Zone, Deagle/MP5 pickups, slick ice apron, downhill 50° ramp + 1.55x booster)
## - Stage 2: Vertical Stair & Ladder Tower (16u stairs, 6.4m ladder, AK/M4 pickups, optional surf shortcut + updraft)
## - Stage 3: Water Canyon (flanking 51° surf ramps over swimmable water canal + floating props + continuous updraft tunnel)
## - Stage 4: High-Speed S-Curve & Gold Uphill Launch Ramp (+5° pitch + 1.65x launch booster)
## - Stage 5: Summit Combat Arena & 4WD Buggy Loop (finish, Buy Zone, stairs bridge, ladder AWP tower, destructible cover, buggy track)

func build_map() -> void:
	map_id = &"surf_sandbox_05"
	map_title = "surf_sandbox_05 — Grand 5-Stage Surf & Summit"
	map_type = SourceConstants.MapType.SURF
	default_bots_enabled = false
	footstep_sfx_id = &"step_concrete"

	MapBuilderHelpers.add_sky_and_sun(self, Color(0.10, 0.24, 0.54), Color(0.62, 0.78, 0.94), -40.0, 26.0)

	# =========================================================================
	# STAGE 1: LAUNCH PLAZA (Y = 26.0, Z = +12 .. -72)
	# =========================================================================
	MapBuilderHelpers.add_box(self, Vector3(0.0, 25.5, 4.0), Vector3(18.0, 1.0, 16.0), &"dev_floor")
	MapBuilderHelpers.add_world_sign(self, Vector3(0.0, 29.2, -3.5), "SURF SANDBOX 05 — 5-STAGE GRAND GAUNTLET\nSlide the Ice Apron -> Surf Downhill -> Climb & Conquer!", 0.0, Color(0.42, 0.95, 1.0))
	t_spawns = [
		{"pos": Vector3(0.0, 26.1, 7.0), "yaw": 0.0},
		{"pos": Vector3(-3.0, 26.1, 7.0), "yaw": 0.0},
		{"pos": Vector3(3.0, 26.1, 7.0), "yaw": 0.0},
	]
	ct_spawns = [
		{"pos": Vector3(0.0, 26.1, 9.5), "yaw": 0.0},
		{"pos": Vector3(-3.0, 26.1, 9.5), "yaw": 0.0},
		{"pos": Vector3(3.0, 26.1, 9.5), "yaw": 0.0},
	]
	checkpoints[1] = {"pos": Vector3(0.0, 26.1, 7.0), "yaw": 0.0}
	MapBuilderHelpers.add_trigger_volume(self, &"buy_zone", Vector3(0.0, 27.5, 5.0), Vector3(16.0, 3.0, 12.0), {})
	weapon_spawns.append({"weapon_id": &"deagle", "pos": Vector3(-5.0, 26.5, 2.0)})
	weapon_spawns.append({"weapon_id": &"mp5", "pos": Vector3(5.0, 26.5, 2.0)})

	# Slick Ice Slide-In Apron (low surface friction mu = 0.22)
	MapBuilderHelpers.add_box(self, Vector3(0.0, 25.5, -7.0), Vector3(14.0, 1.0, 6.0), &"surf_ice")
	MapBuilderHelpers.add_trigger_volume(self, &"slick_surface", Vector3(0.0, 26.8, -7.0), Vector3(14.0, 2.2, 6.0), {"friction": 0.22})
	MapBuilderHelpers.add_trigger_volume(self, &"surf_start", Vector3(0.0, 27.4, -9.4), Vector3(13.0, 3.2, 1.2), {"stage": 1}, &"buy_zone")

	# Downhill 50° Surf Ramp (-4° pitch) + 1.55x Multiply Booster
	MapBuilderHelpers.add_surf_ramp(self, Vector3(0.0, 20.5, -36.0), 6.8, 4.1, 44.0, 0.0, &"surf_ramp", -4.0)
	MapBuilderHelpers.add_trigger_volume(
		self,
		&"booster",
		Vector3(0.0, 19.5, -62.0),
		Vector3(10.0, 6.0, 3.5),
		{"id": &"m5_s1_boost", "multiplier": 1.55, "min_speed_hu": 1050.0, "add_y_hu": 240.0, "dir": Vector3(0.0, 0.0, -1.0)},
		&"surf_booster"
	)

	# =========================================================================
	# STAGE 2: VERTICAL STAIR & LADDER TOWER (Y = 18.0 -> 28.0, Z = -72 .. -124)
	# =========================================================================
	MapBuilderHelpers.add_box(self, Vector3(0.0, 17.5, -80.0), Vector3(18.0, 1.0, 16.0), &"dev_floor")
	checkpoints[2] = {"pos": Vector3(0.0, 18.1, -78.0), "yaw": 0.0}
	MapBuilderHelpers.add_trigger_volume(self, &"surf_checkpoint", Vector3(0.0, 19.4, -80.0), Vector3(16.0, 3.2, 14.0), {"stage": 2}, &"site_b_zone")
	MapBuilderHelpers.add_world_sign(self, Vector3(0.0, 21.0, -87.0), "STAGE 2 — STAIR & LADDER TOWER\nClimb Stairs + Ladder (or take East Surf Shortcut!)", 0.0, Color(1.0, 0.86, 0.32))

	# 16u Stairs ascending from Y=18.0 (Z=-88) to Y=21.6 (Z=-96)
	MapBuilderHelpers.add_stairs(self, Vector3(0.0, 18.0, -88.0), Vector3(0.0, 0.0, -1.0), 6.0, 3.6, 8.0, 12, &"dust_wall_dark")
	# Mid-Tier Industrial Deck (Y=21.6, Z=-96..-112)
	MapBuilderHelpers.add_box(self, Vector3(0.0, 21.1, -104.0), Vector3(18.0, 1.0, 16.0), &"dev_wall")
	MapBuilderHelpers.add_prop_crate(self, Vector3(-5.0, 22.1, -103.0), 0.85, 14.0)
	MapBuilderHelpers.add_prop_crate(self, Vector3(5.0, 22.1, -103.0), 0.85, 14.0)
	MapBuilderHelpers.add_prop_barrel(self, Vector3(0.0, 22.1, -105.0))

	# Upper Sniper Tower (Y=28.0, Z=-112..-124) + 6.4m Climbable Ladder on South Face (+Z normal)
	MapBuilderHelpers.add_box(self, Vector3(0.0, 24.5, -118.0), Vector3(14.0, 7.0, 12.0), &"dev_wall")
	MapBuilderHelpers.add_ladder(self, Vector3(0.0, 21.6, -112.0), 6.4, 1.4, Vector3(0.0, 0.0, 1.0), 220.0)
	MapBuilderHelpers.add_world_sign(self, Vector3(0.0, 24.8, -111.5), "CLIMB LADDER TO STAGE 3 LAUNCH", 0.0, Color(0.35, 1.0, 0.55))
	weapon_spawns.append({"weapon_id": &"ak47", "pos": Vector3(-4.0, 28.5, -117.0)})
	weapon_spawns.append({"weapon_id": &"m4a1", "pos": Vector3(4.0, 28.5, -117.0)})

	# Optional East Surf Shortcut + Continuous Updraft Wind Tunnel
	MapBuilderHelpers.add_surf_ramp(self, Vector3(14.0, 19.5, -100.0), 5.6, 3.6, 30.0, 0.0, &"surf_ramp_gold")
	MapBuilderHelpers.add_trigger_volume(
		self,
		&"trigger_push",
		Vector3(14.0, 24.0, -118.0),
		Vector3(6.5, 10.0, 6.5),
		{"accel_hu": Vector3(-380.0, 1450.0, 0.0)},
		&"wind_push"
	)

	# =========================================================================
	# STAGE 3: WATER CANYON & UPDRAFT CHANNEL (Y = 28 -> 14, Z = -124 .. -224)
	# =========================================================================
	checkpoints[3] = {"pos": Vector3(0.0, 28.1, -120.0), "yaw": 0.0}
	MapBuilderHelpers.add_trigger_volume(self, &"surf_checkpoint", Vector3(0.0, 29.5, -121.0), Vector3(13.0, 3.0, 5.0), {"stage": 3}, &"site_b_zone")
	MapBuilderHelpers.add_world_sign(self, Vector3(0.0, 31.4, -123.5), "STAGE 3 — WATER CANYON\nSurf the Twin Ramps (or Swim & Ride the Updraft!)", 0.0, Color(0.35, 0.92, 1.0))

	# Twin Flanking 51° Surf Ramps above the Water Canyon
	MapBuilderHelpers.add_surf_ramp(self, Vector3(-8.0, 22.0, -156.0), 5.8, 3.65, 46.0, -4.0, &"surf_ramp", -3.0)
	MapBuilderHelpers.add_surf_ramp(self, Vector3(8.0, 22.0, -156.0), 5.8, 3.65, 46.0, 4.0, &"surf_ramp", -3.0)
	# Airborne Canyon Booster for surf players
	MapBuilderHelpers.add_trigger_volume(
		self,
		&"booster",
		Vector3(0.0, 20.5, -192.0),
		Vector3(14.0, 6.5, 3.5),
		{"id": &"m5_s3_boost", "multiplier": 1.65, "min_speed_hu": 1150.0, "add_y_hu": 260.0, "dir": Vector3(0.0, 0.0, -1.0)},
		&"surf_booster"
	)

	# Recessed Swimmable Water Canyon (X: -12..+12, Z: -130..-212, surface Y=14.0)
	MapBuilderHelpers.add_box(self, Vector3(0.0, 10.5, -171.0), Vector3(26.0, 1.0, 84.0), &"dev_floor")
	MapBuilderHelpers.add_box(self, Vector3(-13.5, 13.0, -171.0), Vector3(1.0, 6.0, 84.0), &"dev_wall")
	MapBuilderHelpers.add_box(self, Vector3(13.5, 13.0, -171.0), Vector3(1.0, 6.0, 84.0), &"dev_wall")
	var w_center := Vector3(0.0, 12.5, -171.0)
	var w_size := Vector3(25.8, 3.0, 82.0)
	MapBuilderHelpers.add_box(self, w_center, w_size, &"water", false)
	water_volumes.append({"aabb": AABB(w_center - w_size * 0.5, w_size), "surface_y": w_center.y + w_size.y * 0.5})
	MapBuilderHelpers.add_prop_crate(self, Vector3(-3.0, 14.2, -155.0), 0.85, 9.0)
	MapBuilderHelpers.add_prop_crate(self, Vector3(3.5, 14.2, -172.0), 0.85, 9.0)
	MapBuilderHelpers.add_prop_barrel(self, Vector3(0.0, 14.2, -188.0))

	# Canyon North Recovery Deck (Y=14.2) + Ladders + Updraft Wind Tunnel to Stage 4
	MapBuilderHelpers.add_box(self, Vector3(0.0, 13.7, -217.0), Vector3(26.0, 1.0, 10.0), &"dev_floor")
	MapBuilderHelpers.add_ladder(self, Vector3(-5.0, 11.0, -212.0), 3.2, 1.2, Vector3(0.0, 0.0, 1.0))
	MapBuilderHelpers.add_ladder(self, Vector3(5.0, 11.0, -212.0), 3.2, 1.2, Vector3(0.0, 0.0, 1.0))
	MapBuilderHelpers.add_trigger_volume(
		self,
		&"trigger_push",
		Vector3(0.0, 18.0, -217.0),
		Vector3(10.0, 8.0, 6.0),
		{"accel_hu": Vector3(0.0, 1400.0, -420.0)},
		&"wind_push"
	)

	# =========================================================================
	# STAGE 4: HIGH-SPEED S-CURVE & GOLD UPHILL LAUNCH (Z = -223 .. -355)
	# =========================================================================
	MapBuilderHelpers.add_box(self, Vector3(0.0, 18.5, -230.0), Vector3(16.0, 1.0, 14.0), &"dev_floor")
	checkpoints[4] = {"pos": Vector3(0.0, 19.1, -229.0), "yaw": 0.0}
	MapBuilderHelpers.add_trigger_volume(self, &"surf_checkpoint", Vector3(0.0, 20.4, -230.0), Vector3(14.0, 3.2, 12.0), {"stage": 4}, &"site_b_zone")
	MapBuilderHelpers.add_world_sign(self, Vector3(0.0, 22.0, -236.5), "STAGE 4 — S-CURVE & UPHILL LAUNCH", 0.0, Color(1.0, 0.78, 0.28))

	# Alternating 52° S-Curve Ramps + Gold Uphill Launch Ramp (+5° pitch)
	MapBuilderHelpers.add_surf_ramp(self, Vector3(-7.0, 15.2, -260.0), 5.8, 3.7, 34.0, -9.0, &"surf_ramp")
	MapBuilderHelpers.add_surf_ramp(self, Vector3(7.0, 13.0, -296.0), 5.8, 3.7, 34.0, 9.0, &"surf_ramp")
	MapBuilderHelpers.add_surf_ramp(self, Vector3(0.0, 12.6, -330.0), 6.4, 3.9, 32.0, 0.0, &"surf_ramp_gold", 5.0)
	MapBuilderHelpers.add_trigger_volume(
		self,
		&"booster",
		Vector3(0.0, 15.5, -350.0),
		Vector3(11.0, 6.5, 3.8),
		{"id": &"m5_s4_boost", "multiplier": 1.65, "min_speed_hu": 1300.0, "add_y_hu": 490.0, "dir": Vector3(0.0, 0.0, -1.0)},
		&"surf_booster"
	)

	# =========================================================================
	# STAGE 5: SUMMIT COMBAT ARENA & 4WD BUGGY LOOP (Y = 18.0, Z = -362 .. -432)
	# =========================================================================
	MapBuilderHelpers.add_box(self, Vector3(0.0, 17.5, -397.0), Vector3(54.0, 1.0, 70.0), &"dev_floor")
	# Perimeter retaining curbs for Buggy
	MapBuilderHelpers.add_box(self, Vector3(0.0, 18.6, -432.5), Vector3(56.0, 2.2, 1.0), &"dust_wall_dark")
	MapBuilderHelpers.add_box(self, Vector3(-27.5, 18.6, -397.0), Vector3(1.0, 2.2, 71.0), &"dust_wall_dark")
	MapBuilderHelpers.add_box(self, Vector3(27.5, 18.6, -397.0), Vector3(1.0, 2.2, 71.0), &"dust_wall_dark")

	checkpoints[5] = {"pos": Vector3(0.0, 18.1, -368.0), "yaw": 0.0}
	MapBuilderHelpers.add_trigger_volume(self, &"surf_finish", Vector3(0.0, 19.6, -368.0), Vector3(16.0, 3.4, 10.0), {}, &"buy_zone")
	MapBuilderHelpers.add_trigger_volume(self, &"buy_zone", Vector3(0.0, 19.6, -368.0), Vector3(16.0, 3.4, 10.0), {})
	MapBuilderHelpers.add_world_sign(self, Vector3(0.0, 21.8, -372.5), "STAGE 5 SUMMIT — COURSE COMPLETE!\nCombat Arena  •  Ladder Sniper Tower  •  4WD Buggy Track", 0.0, Color(0.35, 1.0, 0.55))

	# Central Elevated Bridge (Y=21.0) with 16u Stairs on South & North Sides
	MapBuilderHelpers.add_box(self, Vector3(0.0, 20.6, -397.0), Vector3(14.0, 0.8, 12.0), &"dust_wall_dark")
	MapBuilderHelpers.add_stairs(self, Vector3(0.0, 18.0, -385.0), Vector3(0.0, 0.0, -1.0), 6.0, 3.0, 6.0, 10, &"dust_sand")
	MapBuilderHelpers.add_stairs(self, Vector3(0.0, 18.0, -409.0), Vector3(0.0, 0.0, 1.0), 6.0, 3.0, 6.0, 10, &"dust_sand")
	MapBuilderHelpers.add_prop_crate(self, Vector3(-4.0, 21.5, -397.0), 0.85, 14.0)
	MapBuilderHelpers.add_prop_barrel(self, Vector3(4.0, 21.5, -397.0))

	# West Sniper Watchtower (Y=25.0) with 7m Climbable Ladder + AWP/Scout Pickups
	MapBuilderHelpers.add_box(self, Vector3(-19.0, 21.5, -402.0), Vector3(7.0, 7.0, 7.0), &"dev_wall")
	MapBuilderHelpers.add_ladder(self, Vector3(-15.5, 18.0, -402.0), 7.0, 1.3, Vector3(1.0, 0.0, 0.0), 220.0)
	weapon_spawns.append({"weapon_id": &"awp", "pos": Vector3(-19.0, 25.5, -400.5)})
	weapon_spawns.append({"weapon_id": &"scout", "pos": Vector3(-19.0, 25.5, -403.5)})

	# East 4WD Buggy Track + Jump Kicker Ramp + Destructible Barrels
	MapBuilderHelpers.add_buggy(self, Vector3(16.0, 19.0, -380.0), 0.0)
	MapBuilderHelpers.add_surf_ramp(self, Vector3(16.0, 18.9, -408.0), 7.5, 1.3, 6.0, 0.0, &"surf_ramp_gold")
	MapBuilderHelpers.add_prop_barrel(self, Vector3(14.5, 18.6, -422.0))
	MapBuilderHelpers.add_prop_barrel(self, Vector3(16.0, 18.6, -422.0))
	MapBuilderHelpers.add_prop_barrel(self, Vector3(17.5, 18.6, -422.0))

	# =========================================================================
	# FAIL FLOOR TELEPORTER BELOW STAGES 1–4 (Returns to Current Checkpoint)
	# =========================================================================
	MapBuilderHelpers.add_box(self, Vector3(0.0, -8.0, -190.0), Vector3(90.0, 0.6, 420.0), &"surf_fail")
	MapBuilderHelpers.add_trigger_volume(self, &"teleport", Vector3(0.0, -6.2, -190.0), Vector3(90.0, 2.8, 420.0), {})

	# NavGraph for optional bots on Start & Summit Arena
	nav_graph = {
		"nodes": {
			0: Vector3(0.0, 26.1, 4.0),
			1: Vector3(-5.0, 26.1, 2.0),
			2: Vector3(5.0, 26.1, 2.0),
			3: Vector3(0.0, 18.1, -370.0),
			4: Vector3(0.0, 21.1, -397.0),
			5: Vector3(-12.0, 18.1, -397.0),
			6: Vector3(12.0, 18.1, -397.0),
		},
		"edges": {
			0: [1, 2],
			1: [0, 2],
			2: [0, 1],
			3: [4, 5, 6],
			4: [3, 5, 6],
			5: [3, 4],
			6: [3, 4],
		},
	}
