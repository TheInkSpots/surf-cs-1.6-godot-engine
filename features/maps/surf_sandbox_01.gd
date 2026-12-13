class_name SurfSandbox01
extends MapBase

## CS 1.6 Surf Sandbox 01 (MapType.SURF, defaultBotsEnabled = false)
## 3-stage surf course with 50°-52° smooth wedge ramps, speed boosters,
## run timer start/checkpoint/finish triggers, fail-floor teleporter,
## and a Jolt VPhysics prop & water buoyancy sandbox bay.

func build_map() -> void:
	map_id = &"surf_sandbox_01"
	map_title = "surf_sandbox_01 — Skill Surf & VPhysics"
	map_type = SourceConstants.MapType.SURF
	default_bots_enabled = false

	MapBuilderHelpers.add_sky_and_sun(self, Color(0.14, 0.32, 0.62), Color(0.56, 0.78, 0.94), -42.0, 28.0)

	# --- START PLATFORM (Stage 1) ---
	MapBuilderHelpers.add_box(self, Vector3(0.0, 12.0, 4.0), Vector3(14.0, 1.0, 12.0), &"dev_floor")
	MapBuilderHelpers.add_world_sign(self, Vector3(0.0, 15.2, -1.5), "SURF SANDBOX 01\nDrop onto the ramp -> Hold A/D into slope!", 0.0)
	t_spawns = [
		{"pos": Vector3(0.0, 12.6, 6.0), "yaw": 0.0},
		{"pos": Vector3(-2.5, 12.6, 6.0), "yaw": 0.0},
		{"pos": Vector3(2.5, 12.6, 6.0), "yaw": 0.0},
	]
	ct_spawns = [
		{"pos": Vector3(0.0, 12.6, 8.0), "yaw": 0.0},
		{"pos": Vector3(-2.5, 12.6, 8.0), "yaw": 0.0},
		{"pos": Vector3(2.5, 12.6, 8.0), "yaw": 0.0},
	]
	checkpoints[1] = {"pos": Vector3(0.0, 12.6, 6.0), "yaw": 0.0}

	# Buy zone on start platform + surf start trigger at lip
	MapBuilderHelpers.add_trigger_volume(self, &"buy_zone", Vector3(0.0, 13.8, 4.5), Vector3(13.0, 3.0, 10.0), {})
	MapBuilderHelpers.add_trigger_volume(self, &"surf_start", Vector3(0.0, 13.8, -1.6), Vector3(12.0, 3.2, 1.2), {"stage": 1}, &"buy_zone")

	# --- STAGE 1: Wide 50-degree Surf Ramp (z: -6 to -42) ---
	# half_width = 3.2m, height = 3.85m -> slope = atan2(3.85, 3.2) = 50.3 deg (n_y = 0.639 < 0.7)
	MapBuilderHelpers.add_surf_ramp(self, Vector3(0.0, 8.5, -24.0), 6.4, 3.85, 36.0, 0.0, &"surf_ramp")

	# Mid-air multiply surf booster at end of Ramp 1 (1.55x speed multiplier!)
	MapBuilderHelpers.add_trigger_volume(
		self,
		&"booster",
		Vector3(0.0, 8.5, -44.5),
		Vector3(9.0, 5.5, 3.0),
		{"id": &"s1_boost", "multiplier": 1.55, "min_speed_hu": 1050.0, "add_y_hu": 240.0, "dir": Vector3(0.0, 0.0, -1.0)},
		&"surf_booster"
	)

	# --- STAGE 2 CHECKPOINT PLATFORM (z: -56 to -66) ---
	MapBuilderHelpers.add_box(self, Vector3(0.0, 7.5, -61.0), Vector3(12.0, 1.0, 10.0), &"dev_floor")
	MapBuilderHelpers.add_world_sign(self, Vector3(0.0, 10.4, -65.5), "STAGE 2 — TWIN STRAFE RAMPS", 0.0, Color(0.4, 0.95, 1.0))
	checkpoints[2] = {"pos": Vector3(0.0, 8.1, -60.0), "yaw": 0.0}
	MapBuilderHelpers.add_trigger_volume(self, &"surf_checkpoint", Vector3(0.0, 9.2, -61.0), Vector3(11.0, 3.0, 9.0), {"stage": 2}, &"site_b_zone")

	# --- STAGE 2: Alternating Left & Right 52-degree Surf Ramps ---
	MapBuilderHelpers.add_surf_ramp(self, Vector3(-5.5, 4.6, -84.0), 5.6, 3.6, 30.0, -7.0, &"surf_ramp")
	MapBuilderHelpers.add_surf_ramp(self, Vector3(5.5, 3.4, -118.0), 5.6, 3.6, 32.0, 7.0, &"surf_ramp")

	# --- STAGE 3 CHECKPOINT PLATFORM (z: -145) ---
	MapBuilderHelpers.add_box(self, Vector3(0.0, 2.5, -146.0), Vector3(12.0, 1.0, 10.0), &"dev_floor")
	MapBuilderHelpers.add_world_sign(self, Vector3(0.0, 5.4, -150.5), "STAGE 3 — FINAL LAUNCH", 0.0, Color(1.0, 0.85, 0.3))
	checkpoints[3] = {"pos": Vector3(0.0, 3.1, -145.0), "yaw": 0.0}
	MapBuilderHelpers.add_trigger_volume(self, &"surf_checkpoint", Vector3(0.0, 4.2, -146.0), Vector3(11.0, 3.0, 9.0), {"stage": 3}, &"site_b_zone")

	# --- STAGE 3: Gold High-Speed Ramp + Launch Booster + Finish Platform ---
	MapBuilderHelpers.add_surf_ramp(self, Vector3(0.0, 0.2, -172.0), 6.2, 3.8, 36.0, 0.0, &"surf_ramp_gold")
	# Stage 3 Multiply Surf Booster (1.65x speed multiplier + launch lift!)
	MapBuilderHelpers.add_trigger_volume(
		self,
		&"booster",
		Vector3(0.0, 1.4, -193.0),
		Vector3(9.5, 5.5, 3.5),
		{"id": &"s3_boost", "multiplier": 1.65, "min_speed_hu": 1250.0, "add_y_hu": 480.0, "dir": Vector3(0.0, 0.0, -1.0)},
		&"surf_booster"
	)

	# Finish Platform
	MapBuilderHelpers.add_box(self, Vector3(0.0, 5.0, -214.0), Vector3(14.0, 1.0, 14.0), &"surf_ramp_gold")
	MapBuilderHelpers.add_world_sign(self, Vector3(0.0, 8.2, -220.0), "COURSE COMPLETE!\nPress [Shift+B] or [ESC] to switch maps", 0.0, Color(0.35, 1.0, 0.55))
	MapBuilderHelpers.add_trigger_volume(self, &"surf_finish", Vector3(0.0, 6.8, -214.0), Vector3(13.0, 3.5, 13.0), {}, &"buy_zone")

	# --- JOLT VPHYSICS SANDBOX BAY (East of Start Platform, x: +14) ---
	MapBuilderHelpers.add_box(self, Vector3(15.0, 12.0, 4.0), Vector3(14.0, 1.0, 12.0), &"dev_wall")
	MapBuilderHelpers.add_world_sign(self, Vector3(15.0, 15.2, -1.5), "VPHYSICS BAY\nPress [4] Gravity Gun or [5] HE Grenade", 0.0, Color(1.0, 0.68, 0.25))
	# Stack of Jolt crates & barrels
	MapBuilderHelpers.add_prop_crate(self, Vector3(13.5, 13.0, 2.5), 0.85, 12.0)
	MapBuilderHelpers.add_prop_crate(self, Vector3(13.5, 13.9, 2.5), 0.85, 12.0)
	MapBuilderHelpers.add_prop_crate(self, Vector3(14.6, 13.0, 2.5), 0.85, 12.0)
	MapBuilderHelpers.add_prop_barrel(self, Vector3(16.2, 13.1, 2.5))
	MapBuilderHelpers.add_prop_barrel(self, Vector3(17.1, 13.1, 3.2))

	# Water buoyancy basin
	MapBuilderHelpers.add_box(self, Vector3(15.5, 11.4, 7.5), Vector3(5.0, 0.4, 4.0), &"dev_floor")
	var water_center := Vector3(15.5, 12.3, 7.5)
	var water_size := Vector3(4.8, 1.4, 3.8)
	MapBuilderHelpers.add_box(self, water_center, water_size, &"water", false)
	water_volumes.append({
		"aabb": AABB(water_center - water_size * 0.5, water_size),
		"surface_y": water_center.y + water_size.y * 0.5,
	})
	MapBuilderHelpers.add_prop_crate(self, Vector3(15.5, 13.0, 7.5), 0.72, 8.0)

	# --- FAIL FLOOR (Swept Teleport Trigger below all ramps) ---
	MapBuilderHelpers.add_box(self, Vector3(0.0, -7.5, -108.0), Vector3(68.0, 0.6, 250.0), &"surf_fail")
	MapBuilderHelpers.add_trigger_volume(self, &"teleport", Vector3(0.0, -5.8, -108.0), Vector3(68.0, 2.8, 250.0), {})

	# Basic NavGraph if user toggles bots on surf
	nav_graph = {
		"nodes": {
			0: Vector3(0.0, 12.6, 4.0),
			1: Vector3(14.0, 12.6, 4.0),
		},
		"edges": {
			0: [1],
			1: [0],
		},
	}
