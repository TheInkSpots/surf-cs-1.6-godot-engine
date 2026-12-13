class_name DeDust2Map
extends MapBase

## Authentic CS 1.6 de_dust2 Bomb Defusal Arena (MapType.BOMB, defaultBotsEnabled = true).
## Layout (Godot Y-up, meters):
##   South (+Z): T Spawn, Outside Long, Outside Tunnels
##   North (-Z): CT Spawn, Bombsite A (NE), Bombsite B (NW)
##   East  (+X): Long Doors, Long A, A Ramp, Bombsite A
##   Center:     Mid, Mid Doors, Catwalk / Short A (with 16u stairs)
##   West  (-X): B Tunnels, Bombsite B

func build_map() -> void:
	map_id = &"de_dust2"
	map_title = "de_dust2 — Bomb Defusal"
	map_type = SourceConstants.MapType.BOMB
	default_bots_enabled = true
	footstep_sfx_id = &"step_sand"

	MapBuilderHelpers.add_sky_and_sun(self, Color(0.28, 0.54, 0.84), Color(0.88, 0.80, 0.64), -52.0, -35.0)

	# --- GROUND SLAB & PERIMETER WALLS (76m x 84m) ---
	MapBuilderHelpers.add_box(self, Vector3(0.0, -0.5, 0.0), Vector3(76.0, 1.0, 84.0), &"dust_sand")
	MapBuilderHelpers.add_box(self, Vector3(0.0, 4.0, -42.5), Vector3(78.0, 9.0, 1.0), &"dust_wall")
	MapBuilderHelpers.add_box(self, Vector3(0.0, 4.0, 42.5), Vector3(78.0, 9.0, 1.0), &"dust_wall")
	MapBuilderHelpers.add_box(self, Vector3(-38.5, 4.0, 0.0), Vector3(1.0, 9.0, 86.0), &"dust_wall")
	MapBuilderHelpers.add_box(self, Vector3(38.5, 4.0, 0.0), Vector3(1.0, 9.0, 86.0), &"dust_wall")

	# --- T SPAWN (South, z = +34) ---
	MapBuilderHelpers.add_box(self, Vector3(0.0, 0.4, 34.0), Vector3(24.0, 0.8, 12.0), &"dust_sand")
	MapBuilderHelpers.add_stairs(self, Vector3(0.0, 0.0, 28.0), Vector3(0.0, 0.0, -1.0), 8.0, 0.8, 2.4, 4, &"dust_wall_dark")
	MapBuilderHelpers.add_world_sign(self, Vector3(0.0, 3.6, 40.5), "T SPAWN — BUY ZONE [B]", 0.0, Color(1.0, 0.55, 0.35))
	MapBuilderHelpers.add_trigger_volume(self, &"buy_zone", Vector3(0.0, 2.4, 34.0), Vector3(22.0, 4.0, 11.0), {"team": SourceConstants.Team.TERRORIST}, &"buy_zone")
	t_spawns = [
		{"pos": Vector3(0.0, 0.9, 34.0), "yaw": 0.0},
		{"pos": Vector3(-4.0, 0.9, 34.0), "yaw": 0.0},
		{"pos": Vector3(4.0, 0.9, 34.0), "yaw": 0.0},
		{"pos": Vector3(-2.0, 0.9, 36.5), "yaw": 0.0},
		{"pos": Vector3(2.0, 0.9, 36.5), "yaw": 0.0},
		{"pos": Vector3(-6.0, 0.9, 35.5), "yaw": 0.0},
		{"pos": Vector3(6.0, 0.9, 35.5), "yaw": 0.0},
		{"pos": Vector3(0.0, 0.9, 37.5), "yaw": 0.0},
	]

	# --- CT SPAWN (North, z = -34) ---
	MapBuilderHelpers.add_world_sign(self, Vector3(0.0, 3.6, -40.5), "CT SPAWN — BUY ZONE [B]", 180.0, Color(0.45, 0.78, 1.0))
	MapBuilderHelpers.add_trigger_volume(self, &"buy_zone", Vector3(0.0, 2.0, -34.0), Vector3(18.0, 4.0, 10.0), {"team": SourceConstants.Team.COUNTER_TERRORIST}, &"buy_zone")
	ct_spawns = [
		{"pos": Vector3(0.0, 0.1, -34.0), "yaw": PI},
		{"pos": Vector3(-3.5, 0.1, -34.0), "yaw": PI},
		{"pos": Vector3(3.5, 0.1, -34.0), "yaw": PI},
		{"pos": Vector3(-2.0, 0.1, -36.5), "yaw": PI},
		{"pos": Vector3(2.0, 0.1, -36.5), "yaw": PI},
		{"pos": Vector3(-5.5, 0.1, -35.5), "yaw": PI},
		{"pos": Vector3(5.5, 0.1, -35.5), "yaw": PI},
		{"pos": Vector3(0.0, 0.1, -37.5), "yaw": PI},
	]

	# --- BOMBSITE A (North-East, x = +24, z = -26, elevated 1.8m) ---
	MapBuilderHelpers.add_box(self, Vector3(24.0, 0.9, -26.0), Vector3(20.0, 1.8, 18.0), &"dust_wall_dark")
	MapBuilderHelpers.add_stairs(self, Vector3(24.0, 0.0, -11.0), Vector3(0.0, 0.0, -1.0), 8.0, 1.8, 6.0, 6, &"dust_sand")
	MapBuilderHelpers.add_stairs(self, Vector3(10.0, 0.0, -26.0), Vector3(1.0, 0.0, 0.0), 6.0, 1.8, 4.0, 6, &"dust_sand")
	MapBuilderHelpers.add_box(self, Vector3(23.0, 2.7, -25.0), Vector3(2.2, 1.8, 2.2), &"dust_crate")
	MapBuilderHelpers.add_box(self, Vector3(25.4, 2.4, -27.2), Vector3(1.4, 1.2, 1.4), &"dust_crate")
	MapBuilderHelpers.add_world_sign(self, Vector3(24.0, 5.2, -33.5), "BOMBSITE A", 0.0, Color(1.0, 0.35, 0.3))
	MapBuilderHelpers.add_trigger_volume(self, &"bomb_site", Vector3(24.0, 3.2, -26.0), Vector3(11.0, 2.8, 10.0), {"site": &"A"}, &"site_a_zone")
	bomb_site_centers[&"A"] = Vector3(24.0, 2.0, -26.0)

	# --- BOMBSITE B (North-West, x = -25, z = -26) ---
	MapBuilderHelpers.add_box(self, Vector3(-25.0, 0.9, -27.0), Vector3(2.4, 1.8, 2.4), &"dust_crate")
	MapBuilderHelpers.add_box(self, Vector3(-21.5, 0.7, -23.0), Vector3(1.8, 1.4, 1.8), &"dust_crate")
	MapBuilderHelpers.add_box(self, Vector3(-29.0, 0.8, -22.0), Vector3(2.0, 1.6, 2.0), &"dust_crate")
	MapBuilderHelpers.add_world_sign(self, Vector3(-25.0, 4.2, -34.0), "BOMBSITE B", 0.0, Color(0.35, 0.78, 1.0))
	MapBuilderHelpers.add_trigger_volume(self, &"bomb_site", Vector3(-25.0, 1.6, -26.0), Vector3(12.0, 3.2, 11.0), {"site": &"B"}, &"site_b_zone")
	bomb_site_centers[&"B"] = Vector3(-25.0, 0.4, -26.0)

	# --- LONG A & LONG DOORS (East, x = +16..+36) ---
	# Separating wall between Mid and Long A
	MapBuilderHelpers.add_box(self, Vector3(14.0, 3.0, 8.0), Vector3(2.0, 6.0, 26.0), &"dust_wall")
	# Long Doors house (south-east entry with doorway gap)
	MapBuilderHelpers.add_box(self, Vector3(21.0, 2.6, 18.0), Vector3(12.0, 5.2, 1.5), &"dust_wall_dark")
	MapBuilderHelpers.add_box(self, Vector3(33.5, 2.6, 18.0), Vector3(7.0, 5.2, 1.5), &"dust_wall_dark")
	MapBuilderHelpers.add_box(self, Vector3(28.5, 1.4, 17.8), Vector3(1.8, 2.8, 0.4), &"dust_door")
	MapBuilderHelpers.add_box(self, Vector3(32.0, 0.9, 4.0), Vector3(2.2, 1.8, 2.2), &"dust_crate")
	MapBuilderHelpers.add_world_sign(self, Vector3(26.0, 4.5, 17.0), "LONG A", 0.0)

	# --- MIDDLE & MID DOORS (Center, x = -12..+12) ---
	# Mid Doors wall at z = -12 with iconic center sniper gap
	MapBuilderHelpers.add_box(self, Vector3(-7.0, 2.8, -12.0), Vector3(10.0, 5.6, 1.6), &"dust_wall")
	MapBuilderHelpers.add_box(self, Vector3(7.0, 2.8, -12.0), Vector3(10.0, 5.6, 1.6), &"dust_wall")
	MapBuilderHelpers.add_box(self, Vector3(-1.3, 1.6, -12.0), Vector3(1.6, 3.2, 0.35), &"dust_door")
	MapBuilderHelpers.add_box(self, Vector3(1.3, 1.6, -12.0), Vector3(1.6, 3.2, 0.35), &"dust_door")
	# Xbox cover crate in Mid
	MapBuilderHelpers.add_box(self, Vector3(3.2, 0.85, -3.5), Vector3(1.7, 1.7, 1.7), &"dust_crate")

	# --- CATWALK / SHORT A (Elevated walkway from Mid to A) ---
	MapBuilderHelpers.add_box(self, Vector3(9.5, 0.9, -11.0), Vector3(5.0, 1.8, 16.0), &"dust_wall_dark")
	MapBuilderHelpers.add_stairs(self, Vector3(9.5, 0.0, 1.5), Vector3(0.0, 0.0, -1.0), 4.8, 1.8, 4.5, 6, &"dust_sand")
	MapBuilderHelpers.add_world_sign(self, Vector3(9.5, 4.0, -10.0), "CATWALK / SHORT A", 0.0)

	# --- B TUNNELS (West, x = -14..-36) ---
	MapBuilderHelpers.add_box(self, Vector3(-14.0, 3.0, 6.0), Vector3(2.0, 6.0, 28.0), &"dust_wall")
	# B Site dividing wall with B Tunnel exit & CT B Door
	MapBuilderHelpers.add_box(self, Vector3(-14.0, 3.0, -24.0), Vector3(2.0, 6.0, 14.0), &"dust_wall")
	MapBuilderHelpers.add_box(self, Vector3(-28.0, 2.8, -12.0), Vector3(16.0, 5.6, 1.8), &"dust_wall_dark")
	MapBuilderHelpers.add_box(self, Vector3(-17.0, 2.8, -12.0), Vector3(4.0, 5.6, 1.8), &"dust_wall_dark")
	MapBuilderHelpers.add_world_sign(self, Vector3(-23.0, 4.5, -10.5), "B TUNNELS", 0.0)

	# Dynamic physics props (barrels/crates in Mid & Long)
	MapBuilderHelpers.add_prop_barrel(self, Vector3(20.0, 0.6, 6.0))
	MapBuilderHelpers.add_prop_crate(self, Vector3(-4.0, 0.5, 10.0), 0.85, 14.0)

	# --- 24-NODE NAVGRAPH FOR BOT A* ROUTING ---
	nav_graph = {
		"nodes": {
			0: Vector3(0.0, 0.9, 34.0),    # T Spawn
			1: Vector3(0.0, 0.2, 23.0),    # Outside T Spawn
			2: Vector3(12.0, 0.2, 24.0),   # T Outside Long
			3: Vector3(27.0, 0.2, 22.0),   # Outside Long Doors
			4: Vector3(27.0, 0.2, 12.0),   # Long Doors Exit
			5: Vector3(26.0, 0.2, 0.0),    # Long A Mid
			6: Vector3(24.0, 0.2, -10.0),  # A Ramp Base
			7: Vector3(24.0, 2.0, -20.0),  # A Ramp Top
			8: Vector3(24.0, 2.0, -26.0),  # Bombsite A
			9: Vector3(12.0, 0.2, -26.0),  # CT Ramp to A
			10: Vector3(0.0, 0.2, -34.0),  # CT Spawn
			11: Vector3(0.0, 0.2, -20.0),  # CT Mid
			12: Vector3(0.0, 0.2, -12.0),  # Mid Doors
			13: Vector3(0.0, 0.2, 0.0),    # Top Mid
			14: Vector3(0.0, 0.2, 12.0),   # T Mid
			15: Vector3(9.5, 0.2, 2.0),    # Catwalk Stairs Base
			16: Vector3(9.5, 2.0, -10.0),  # Catwalk Mid
			17: Vector3(15.0, 2.0, -20.0), # Short A -> Site A
			18: Vector3(-12.0, 0.2, 24.0), # Outside B Tunnels
			19: Vector3(-24.0, 0.2, 16.0), # Upper B Tunnels South
			20: Vector3(-24.0, 0.2, 2.0),  # Upper B Tunnels North
			21: Vector3(-21.0, 0.2, -12.0),# B Tunnels Exit
			22: Vector3(-25.0, 0.2, -26.0),# Bombsite B
			23: Vector3(-14.0, 0.2, -34.0),# CT Outside B
		},
		"edges": {
			0: [1],
			1: [0, 2, 14, 18],
			2: [1, 3],
			3: [2, 4],
			4: [3, 5],
			5: [4, 6],
			6: [5, 7],
			7: [6, 8, 17],
			8: [7, 9, 17],
			9: [8, 10, 11],
			10: [9, 11, 23],
			11: [9, 10, 12, 23],
			12: [11, 13],
			13: [12, 14, 15],
			14: [1, 13],
			15: [13, 16],
			16: [15, 17],
			17: [7, 8, 16],
			18: [1, 19],
			19: [18, 20],
			20: [19, 21],
			21: [20, 22],
			22: [21, 23],
			23: [10, 11, 22],
		},
	}
