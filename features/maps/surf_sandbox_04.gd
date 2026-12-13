class_name SurfSandbox04
extends MapBase

## Surf Sandbox 04 — Full Feature Testing Lab (MapType.SURF, defaultBotsEnabled = false)
## Dedicated proving ground for all subsystems:
## - Central Hub Deck (Buy Zone + directional bay signs)
## - Bay 1 (+X): Gravity Gun multi-mass props (8kg / 24kg / 60kg) & Water Buoyancy Tank + Exit Ladder
## - Bay 2 (-Z): Articulated Ragdoll Stage & Remote Explosion Blast Pad
## - Bay 3 (+Z): 4-Wheel Raycast Buggy Proving Track ([E] Drive, [V] Camera Switch, washboard & jump kicker)
## - Bay 4 (-X): 3-Tier Climbable Ladder Tower + Multiply Surf Booster (1.65x) + 52° Surf Return Ramp

func build_map() -> void:
	map_id = &"surf_sandbox_04"
	map_title = "surf_sandbox_04 — Feature Testing Lab"
	map_type = SourceConstants.MapType.SURF
	default_bots_enabled = false
	footstep_sfx_id = &"step_concrete"

	MapBuilderHelpers.add_sky_and_sun(self, Color(0.12, 0.28, 0.56), Color(0.55, 0.76, 0.92), -45.0, 32.0)

	# =========================================================================
	# CENTRAL HUB DECK (Y = 4.0)
	# =========================================================================
	MapBuilderHelpers.add_box(self, Vector3(0.0, 3.5, 0.0), Vector3(20.0, 1.0, 20.0), &"dev_floor")
	MapBuilderHelpers.add_trigger_volume(self, &"buy_zone", Vector3(0.0, 5.5, 0.0), Vector3(18.0, 3.0, 18.0), {})

	t_spawns = [
		{"pos": Vector3(0.0, 4.1, 0.0), "yaw": -PI * 0.5},
		{"pos": Vector3(-2.5, 4.1, 2.0), "yaw": -PI * 0.5},
		{"pos": Vector3(2.5, 4.1, -2.0), "yaw": -PI * 0.5},
	]
	ct_spawns = [
		{"pos": Vector3(0.0, 4.1, -18.0), "yaw": 0.0},
		{"pos": Vector3(-4.0, 4.1, -18.0), "yaw": 0.0},
		{"pos": Vector3(4.0, 4.1, -18.0), "yaw": 0.0},
	]
	checkpoints[1] = {"pos": Vector3(0.0, 4.1, 0.0), "yaw": -PI * 0.5}

	MapBuilderHelpers.add_world_sign(self, Vector3(9.4, 6.6, 0.0), "BAY 1 (+X)\nGRAVITY GUN [4] • PROPS • BUOYANCY POOL", -90.0, Color(0.22, 0.88, 0.98))
	MapBuilderHelpers.add_world_sign(self, Vector3(0.0, 6.6, -9.4), "BAY 2 (-Z)\nRAGDOLLS • EXPLOSION BLAST PAD • COMBAT", 0.0, Color(1.0, 0.42, 0.38))
	MapBuilderHelpers.add_world_sign(self, Vector3(0.0, 6.6, 9.4), "BAY 3 (+Z)\n4WD RAYCAST BUGGY TRACK [E DRIVE / V CAM]", 180.0, Color(1.0, 0.80, 0.25))
	MapBuilderHelpers.add_world_sign(self, Vector3(-9.4, 6.6, 0.0), "BAY 4 (-X)\nLADDER TOWER • MULTIPLY BOOSTER • 52° SURF", 90.0, Color(0.32, 0.96, 0.55))

	# =========================================================================
	# BAY 1 (+X): GRAVITY GUN, MULTI-MASS PROPS & BUOYANCY POOL
	# =========================================================================
	MapBuilderHelpers.add_box(self, Vector3(17.0, 3.5, 0.0), Vector3(14.0, 1.0, 18.0), &"dev_wall")
	# Bench & multi-mass crates/barrels
	MapBuilderHelpers.add_box(self, Vector3(15.5, 4.3, -5.5), Vector3(6.0, 0.6, 2.0), &"dev_floor")
	MapBuilderHelpers.add_world_sign(self, Vector3(15.5, 5.8, -6.4), "MASS BENCH: 6kg FOAM  •  18kg WOOD  •  45kg STEEL", 0.0, Color(0.4, 0.92, 1.0))
	MapBuilderHelpers.add_prop_crate(self, Vector3(13.5, 5.1, -5.5), 0.72, 6.0)
	MapBuilderHelpers.add_prop_crate(self, Vector3(15.5, 5.1, -5.5), 0.85, 18.0)
	MapBuilderHelpers.add_prop_crate(self, Vector3(17.5, 5.1, -5.5), 0.95, 45.0)
	MapBuilderHelpers.add_prop_barrel(self, Vector3(14.0, 4.6, 4.5))
	MapBuilderHelpers.add_prop_barrel(self, Vector3(15.2, 4.6, 4.5))
	MapBuilderHelpers.add_prop_barrel(self, Vector3(14.6, 5.6, 4.5))

	# Recessed Water Buoyancy Tank (X: 24..34, Z: -6..+6)
	MapBuilderHelpers.add_box(self, Vector3(29.0, 1.0, 0.0), Vector3(10.0, 0.6, 12.0), &"dev_floor")
	MapBuilderHelpers.add_box(self, Vector3(29.0, 2.5, -6.5), Vector3(11.0, 3.0, 1.0), &"dev_wall")
	MapBuilderHelpers.add_box(self, Vector3(29.0, 2.5, 6.5), Vector3(11.0, 3.0, 1.0), &"dev_wall")
	MapBuilderHelpers.add_box(self, Vector3(34.5, 2.5, 0.0), Vector3(1.0, 3.0, 14.0), &"dev_wall")
	var w_center := Vector3(29.0, 2.5, 0.0)
	var w_size := Vector3(9.8, 2.4, 11.8)
	MapBuilderHelpers.add_box(self, w_center, w_size, &"water", false)
	water_volumes.append({"aabb": AABB(w_center - w_size * 0.5, w_size), "surface_y": w_center.y + w_size.y * 0.5})
	MapBuilderHelpers.add_prop_crate(self, Vector3(28.0, 3.8, -1.5), 0.85, 9.0)
	MapBuilderHelpers.add_prop_crate(self, Vector3(30.5, 3.8, 1.5), 0.85, 9.0)
	MapBuilderHelpers.add_prop_barrel(self, Vector3(29.0, 3.8, 0.0))
	# Pool exit ladder on West basin wall (normal +X into pool)
	MapBuilderHelpers.add_ladder(self, Vector3(24.0, 1.3, 0.0), 2.7, 1.1, Vector3(1.0, 0.0, 0.0))

	# =========================================================================
	# BAY 2 (-Z): ARTICULATED RAGDOLLS & EXPLOSION BLAST STAGE
	# =========================================================================
	MapBuilderHelpers.add_box(self, Vector3(0.0, 3.5, -20.0), Vector3(20.0, 1.0, 20.0), &"dev_wall")
	MapBuilderHelpers.add_box(self, Vector3(0.0, 6.5, -30.5), Vector3(20.0, 7.0, 1.0), &"dev_wall")
	# Elevated 16u step-up blast stage
	MapBuilderHelpers.add_box(self, Vector3(0.0, 4.15, -21.0), Vector3(9.0, 0.3, 8.0), &"dev_floor")
	# Red Remote Blast Pad
	MapBuilderHelpers.add_box(self, Vector3(-7.0, 4.1, -18.0), Vector3(2.4, 0.2, 2.4), &"surf_fail")
	MapBuilderHelpers.add_world_sign(self, Vector3(-7.0, 5.6, -18.0), "STEP ON RED PAD\nDETONATE RAGDOLL BLAST", 90.0, Color(1.0, 0.35, 0.3))
	MapBuilderHelpers.add_trigger_volume(
		self,
		&"blast_pad",
		Vector3(-7.0, 5.0, -18.0),
		Vector3(2.4, 1.8, 2.4),
		{"origin": Vector3(0.0, 4.5, -21.0), "radius_hu": 420.0, "damage": 180.0}
	)
	ragdoll_spawns = [
		{"pos": Vector3(-1.8, 4.35, -21.0), "yaw": 0.0, "color": Color(0.82, 0.30, 0.22)},
		{"pos": Vector3(0.0, 4.35, -21.5), "yaw": 0.2, "color": Color(0.24, 0.48, 0.85)},
		{"pos": Vector3(1.8, 4.35, -21.0), "yaw": -0.2, "color": Color(0.82, 0.30, 0.22)},
	]
	reset_sandbox_ragdolls()

	# =========================================================================
	# BAY 3 (+Z): 4-WHEEL RAYCAST VEHICLE PROVING TRACK
	# =========================================================================
	MapBuilderHelpers.add_box(self, Vector3(0.0, 3.5, 32.0), Vector3(44.0, 1.0, 44.0), &"dev_floor")
	# Perimeter retaining curbs
	MapBuilderHelpers.add_box(self, Vector3(0.0, 4.6, 54.5), Vector3(46.0, 2.2, 1.0), &"dust_wall_dark")
	MapBuilderHelpers.add_box(self, Vector3(-22.5, 4.6, 32.0), Vector3(1.0, 2.2, 45.0), &"dust_wall_dark")
	MapBuilderHelpers.add_box(self, Vector3(22.5, 4.6, 32.0), Vector3(1.0, 2.2, 45.0), &"dust_wall_dark")
	# Washboard suspension test ribs
	for i: int in range(5):
		MapBuilderHelpers.add_box(self, Vector3(8.0 + float(i) * 2.2, 4.1, 24.0), Vector3(0.55, 0.18, 7.0), &"surf_ramp_gold")
	# Smooth vehicle jump kicker ramp
	MapBuilderHelpers.add_surf_ramp(self, Vector3(-6.0, 4.55, 36.0), 8.0, 1.35, 6.0, 90.0, &"surf_ramp_gold")
	# Spawn 4WD Buggy
	MapBuilderHelpers.add_buggy(self, Vector3(0.0, 5.0, 18.0), PI)
	MapBuilderHelpers.add_world_sign(self, Vector3(0.0, 6.2, 16.0), "4WD BUGGY — WALK UP & PRESS [E] TO DRIVE\n[V] SWITCH CHASE / COCKPIT CAMERA", 180.0, Color(1.0, 0.85, 0.3))

	# =========================================================================
	# BAY 4 (-X): 3-TIER LADDER TOWER & MULTIPLY BOOSTER + 52° SURF RAMP
	# =========================================================================
	MapBuilderHelpers.add_box(self, Vector3(-18.0, 3.5, 0.0), Vector3(16.0, 1.0, 18.0), &"dev_wall")
	# Ladder Tower column + 2 elevated landings
	MapBuilderHelpers.add_box(self, Vector3(-22.0, 8.0, -4.0), Vector3(4.0, 8.0, 4.0), &"dev_wall")
	MapBuilderHelpers.add_ladder(self, Vector3(-20.0, 4.0, -4.0), 8.0, 1.2, Vector3(1.0, 0.0, 0.0))
	MapBuilderHelpers.add_world_sign(self, Vector3(-19.5, 7.2, -1.5), "CLIMB LADDER\n(LOOK UP + HOLD W)", 90.0, Color(0.35, 1.0, 0.55))

	# Top Launch Deck (Y = 12.0) with Multiply Surf Booster (1.65x)
	MapBuilderHelpers.add_box(self, Vector3(-22.0, 11.75, 2.0), Vector3(8.0, 0.5, 16.0), &"dev_floor")
	MapBuilderHelpers.add_trigger_volume(
		self,
		&"booster",
		Vector3(-22.0, 13.4, 8.5),
		Vector3(6.5, 2.8, 2.4),
		{"id": &"lab_boost", "multiplier": 1.65, "min_speed_hu": 950.0, "add_y_hu": 180.0, "dir": Vector3(1.0, 0.0, 0.0)},
		&"surf_booster"
	)
	MapBuilderHelpers.add_world_sign(self, Vector3(-22.0, 14.8, 8.5), "1.65x MULTIPLY SURF BOOSTER ->", 90.0, Color(0.25, 1.0, 0.55))

	# 52-degree Surf Return Ramp gliding back toward Central Hub
	MapBuilderHelpers.add_surf_ramp(self, Vector3(-10.0, 7.6, 8.5), 5.6, 3.6, 18.0, 90.0, &"surf_ramp")

	# Fail safety floor below Bay 4
	MapBuilderHelpers.add_box(self, Vector3(0.0, -6.0, 0.0), Vector3(120.0, 0.6, 140.0), &"surf_fail")
	MapBuilderHelpers.add_trigger_volume(self, &"teleport", Vector3(0.0, -4.5, 0.0), Vector3(120.0, 2.5, 140.0), {})

	nav_graph = {
		"nodes": {
			0: Vector3(0.0, 4.1, 0.0),
			1: Vector3(0.0, 4.1, -15.0),
			2: Vector3(-5.0, 4.1, -18.0),
			3: Vector3(5.0, 4.1, -18.0),
			4: Vector3(14.0, 4.1, 0.0),
			5: Vector3(-14.0, 4.1, 0.0),
		},
		"edges": {
			0: [1, 4, 5],
			1: [0, 2, 3],
			2: [1, 3],
			3: [1, 2],
			4: [0],
			5: [0],
		},
	}
