class_name MedievalKeepMap
extends MapBase

## TF2 Medieval Mode Castle Courtyard Arena (MapType.MEDIEVAL, defaultBotsEnabled = true).
## Bans all firearms, HE grenades, and C4 — Knights (Broadswords & Shields),
## Archers (Longbows), and War Banners battle across castle battlements, gatehouse,
## 16u stone stairs, climbable watchtower ladders, and a swimmable castle moat.

func build_map() -> void:
	map_id = &"medieval_keep"
	map_title = "medieval_keep — TF2 Medieval Castle"
	map_type = SourceConstants.MapType.MEDIEVAL
	default_bots_enabled = true
	footstep_sfx_id = &"step_concrete"

	MapBuilderHelpers.add_sky_and_sun(self, Color(0.18, 0.28, 0.44), Color(0.72, 0.68, 0.60), -46.0, 38.0)

	# --- COURTYARD FLOOR & CASTLE PERIMETER WALLS (56m x 64m) ---
	MapBuilderHelpers.add_box(self, Vector3(0.0, -0.5, 0.0), Vector3(56.0, 1.0, 64.0), &"castle_floor")
	MapBuilderHelpers.add_box(self, Vector3(0.0, 4.5, -32.5), Vector3(58.0, 9.0, 1.2), &"castle_stone")
	MapBuilderHelpers.add_box(self, Vector3(0.0, 4.5, 32.5), Vector3(58.0, 9.0, 1.2), &"castle_stone")
	MapBuilderHelpers.add_box(self, Vector3(-28.5, 4.5, 0.0), Vector3(1.2, 9.0, 66.0), &"castle_stone")
	MapBuilderHelpers.add_box(self, Vector3(28.5, 4.5, 0.0), Vector3(1.2, 9.0, 66.0), &"castle_stone")

	# --- SOUTH KEEP SPAWN (RED / T) ---
	MapBuilderHelpers.add_box(self, Vector3(0.0, 0.4, 26.0), Vector3(22.0, 0.8, 10.0), &"castle_stone")
	MapBuilderHelpers.add_stairs(self, Vector3(0.0, 0.0, 18.6), Vector3(0.0, 0.0, 1.0), 8.0, 0.8, 2.4, 4, &"castle_wood")
	MapBuilderHelpers.add_world_sign(self, Vector3(0.0, 3.8, 30.8), "MEDIEVAL KEEP — MELEE / BOWS / SHIELDS / BANNERS ONLY!", 0.0, Color(1.0, 0.72, 0.32))
	MapBuilderHelpers.add_trigger_volume(self, &"buy_zone", Vector3(0.0, 2.2, 26.0), Vector3(20.0, 4.0, 9.0), {})
	t_spawns = [
		{"pos": Vector3(0.0, 0.9, 25.0), "yaw": 0.0},
		{"pos": Vector3(-4.0, 0.9, 25.0), "yaw": 0.0},
		{"pos": Vector3(4.0, 0.9, 25.0), "yaw": 0.0},
		{"pos": Vector3(-2.0, 0.9, 27.5), "yaw": 0.0},
		{"pos": Vector3(2.0, 0.9, 27.5), "yaw": 0.0},
	]

	# --- NORTH KEEP SPAWN (BLU / CT) ---
	MapBuilderHelpers.add_box(self, Vector3(0.0, 0.4, -26.0), Vector3(22.0, 0.8, 10.0), &"castle_stone")
	MapBuilderHelpers.add_stairs(self, Vector3(0.0, 0.0, -18.6), Vector3(0.0, 0.0, -1.0), 8.0, 0.8, 2.4, 4, &"castle_wood")
	MapBuilderHelpers.add_trigger_volume(self, &"buy_zone", Vector3(0.0, 2.2, -26.0), Vector3(20.0, 4.0, 9.0), {})
	ct_spawns = [
		{"pos": Vector3(0.0, 0.9, -25.0), "yaw": PI},
		{"pos": Vector3(-4.0, 0.9, -25.0), "yaw": PI},
		{"pos": Vector3(4.0, 0.9, -25.0), "yaw": PI},
		{"pos": Vector3(-2.0, 0.9, -27.5), "yaw": PI},
		{"pos": Vector3(2.0, 0.9, -27.5), "yaw": PI},
	]
	checkpoints[1] = {"pos": Vector3(0.0, 0.9, 25.0), "yaw": 0.0}

	# --- CENTRAL GATEHOUSE BRIDGE (Y = 3.2, with 16u stairs on East & West) ---
	MapBuilderHelpers.add_box(self, Vector3(0.0, 2.8, 0.0), Vector3(14.0, 0.8, 8.0), &"castle_stone")
	MapBuilderHelpers.add_box(self, Vector3(-6.4, 1.4, 0.0), Vector3(1.4, 2.8, 7.8), &"castle_stone")
	MapBuilderHelpers.add_box(self, Vector3(6.4, 1.4, 0.0), Vector3(1.4, 2.8, 7.8), &"castle_stone")
	MapBuilderHelpers.add_stairs(self, Vector3(-13.4, 0.0, 0.0), Vector3(1.0, 0.0, 0.0), 5.0, 3.2, 6.4, 11, &"castle_wood")
	MapBuilderHelpers.add_stairs(self, Vector3(13.4, 0.0, 0.0), Vector3(-1.0, 0.0, 0.0), 5.0, 3.2, 6.4, 11, &"castle_wood")
	MapBuilderHelpers.add_world_sign(self, Vector3(0.0, 5.2, 0.0), "CASTLE BRIDGE", 0.0, Color(1.0, 0.88, 0.45))

	# --- WEST & EAST ARCHER WATCHTOWERS (Y = 6.0, Climbable Ladders) ---
	MapBuilderHelpers.add_box(self, Vector3(-21.0, 3.0, 0.0), Vector3(7.0, 6.0, 7.0), &"castle_stone")
	MapBuilderHelpers.add_ladder(self, Vector3(-17.5, 0.0, 0.0), 6.0, 1.3, Vector3(1.0, 0.0, 0.0), 215.0)
	MapBuilderHelpers.add_box(self, Vector3(21.0, 3.0, 0.0), Vector3(7.0, 6.0, 7.0), &"castle_stone")
	MapBuilderHelpers.add_ladder(self, Vector3(17.5, 0.0, 0.0), 6.0, 1.3, Vector3(-1.0, 0.0, 0.0), 215.0)

	# --- DESTRUCTIBLE COURTYARD COVER (Wooden Crates & Barrels) ---
	MapBuilderHelpers.add_prop_crate(self, Vector3(-8.0, 0.5, 11.0), 0.9, 14.0)
	MapBuilderHelpers.add_prop_crate(self, Vector3(8.0, 0.5, 11.0), 0.9, 14.0)
	MapBuilderHelpers.add_prop_crate(self, Vector3(-8.0, 0.5, -11.0), 0.9, 14.0)
	MapBuilderHelpers.add_prop_crate(self, Vector3(8.0, 0.5, -11.0), 0.9, 14.0)
	MapBuilderHelpers.add_prop_barrel(self, Vector3(0.0, 3.8, 0.0))

	# --- CASTLE WATER MOAT POOL (West Courtyard) ---
	MapBuilderHelpers.add_box(self, Vector3(-20.0, -0.2, 14.0), Vector3(9.0, 0.4, 8.0), &"castle_stone")
	var w_center := Vector3(-20.0, 0.5, 14.0)
	var w_size := Vector3(8.6, 1.4, 7.6)
	MapBuilderHelpers.add_box(self, w_center, w_size, &"water", false)
	water_volumes.append({"aabb": AABB(w_center - w_size * 0.5, w_size), "surface_y": w_center.y + w_size.y * 0.5})
	MapBuilderHelpers.add_prop_crate(self, Vector3(-20.0, 1.1, 14.0), 0.78, 9.0)

	# --- NAVGRAPH FOR MEDIEVAL KNIGHTS & ARCHERS ---
	nav_graph = {
		"nodes": {
			0: Vector3(0.0, 0.9, 25.0),
			1: Vector3(-10.0, 0.1, 14.0),
			2: Vector3(10.0, 0.1, 14.0),
			3: Vector3(0.0, 0.1, 0.0),
			4: Vector3(-14.0, 0.1, 0.0),
			5: Vector3(14.0, 0.1, 0.0),
			6: Vector3(0.0, 3.3, 0.0),
			7: Vector3(-10.0, 0.1, -14.0),
			8: Vector3(10.0, 0.1, -14.0),
			9: Vector3(0.0, 0.9, -25.0),
		},
		"edges": {
			0: [1, 2],
			1: [0, 3, 4],
			2: [0, 3, 5],
			3: [1, 2, 7, 8],
			4: [1, 6, 7],
			5: [2, 6, 8],
			6: [4, 5],
			7: [3, 4, 9],
			8: [3, 5, 9],
			9: [7, 8],
		},
	}
