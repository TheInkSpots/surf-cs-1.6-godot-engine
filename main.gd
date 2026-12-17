extends Node3D

## Root Game Orchestrator (main.gd):
## Manages Starting Menu, map loading (surf_sandbox_04 / surf_sandbox_01 / de_dust2),
## 4-phase GameRulesEngine, CS 1.6 EconomySystem, smart PODBot roster, ragdolls,
## 4WD Buggy vehicles, multiply surf boosters, ladder volumes, single-player
## auto-restart on death, and HUD radar/telemetry.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const BOT_SCENE: PackedScene = preload("res://features/combat/bot_actor.tscn")
const DROPPED_WEAPON_SCRIPT: GDScript = preload("res://features/weapons/dropped_weapon.gd")
const SURF_SANDBOX_05_SCRIPT: GDScript = preload("res://features/maps/surf_sandbox_05.gd")
const MEDIEVAL_KEEP_SCRIPT: GDScript = preload("res://features/maps/medieval_keep.gd")

@onready var world_container: Node3D = %WorldContainer
@onready var hud: GameHUD = %GameHUD
@onready var buy_menu: BuyMenu = %BuyMenu
@onready var pause_menu: PauseMenu = %PauseMenu
@onready var start_menu: StartMenu = %StartMenu

var current_map: MapBase = null
var player: PlayerController = null
var bots: Array[BotController] = []
var death_ragdolls: Array[RagdollActor] = []
var dropped_weapons: Array[RigidBody3D] = []
var rules: GameRulesEngine = GameRulesEngine.new()
var economy: EconomySystem = EconomySystem.new()

# --- Match Config ---
var bots_enabled: bool = false
var single_player_restart: bool = true
var medieval_mode: bool = false
var t_bot_count: int = 3
var ct_bot_count: int = 4
var bot_accuracy: float = 0.55
var player_team: int = SourceConstants.Team.TERRORIST
var _game_started: bool = false

# --- Surf Run Timer, Booster Cooldowns & Death Restart ---
var _surf_stage: int = 1
var _surf_running: bool = false
var _surf_time: float = 0.0
var _surf_pb: float = 0.0
var _prev_player_pos: Vector3 = Vector3.ZERO
var _booster_cooldowns: Dictionary = {} ## booster_id -> seconds_left
var _blast_pad_cooldown: float = 0.0
var _death_restart_timer: float = -1.0

# --- Planted C4 World Visual & Beep ---
var _planted_c4_node: Node3D = null
var _c4_beep_timer: float = 0.0
var _round_hud_accum: float = 0.0

func _ready() -> void:
	player = PLAYER_SCENE.instantiate() as PlayerController
	player.world_root = world_container
	add_child(player)
	player.checkpoint_respawn_requested.connect(_respawn_at_surf_checkpoint)
	player.interact_requested.connect(_on_player_interact)
	player.damage_taken_flash.connect(hud.trigger_damage_flash)
	player.weapon_drop_requested.connect(_on_weapon_drop_requested)
	player.weapon_system.c4_planted.connect(_on_c4_planted)
	player.weapon_system.c4_defused.connect(_on_c4_defused)
	player.weapon_system.shot_fired_world.connect(_on_player_shot_world)
	player.weapon_system.prop_hit.connect(_on_prop_hit)

	rules.round_reset_requested.connect(_start_next_round)
	rules.c4_detonated_requested.connect(_on_c4_detonated)

	EventBus.buy_item_requested.connect(_on_buy_item_requested)
	EventBus.map_change_requested.connect(func(mid: StringName) -> void: load_map(mid, {}))
	EventBus.settings_changed.connect(_on_settings_changed)
	EventBus.actor_killed.connect(_on_actor_killed)
	EventBus.damage_dealt.connect(_on_damage_dealt)
	EventBus.round_ended.connect(_on_round_ended)

	buy_menu.closed.connect(_capture_mouse)
	pause_menu.resumed.connect(_capture_mouse)
	start_menu.game_launch_requested.connect(_on_start_menu_launch)

	# Load preview background map behind StartMenu, keeping cursor visible
	load_map(&"surf_sandbox_04", {})
	player.set_input_locked(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	start_menu.visible = true

func _on_start_menu_launch(cfg: Dictionary) -> void:
	_game_started = true
	player_team = cfg.get("player_team", SourceConstants.Team.TERRORIST)
	single_player_restart = cfg.get("single_player_restart", true)
	t_bot_count = cfg.get("t_bots", 3)
	ct_bot_count = cfg.get("ct_bots", 4)
	bot_accuracy = cfg.get("bot_accuracy", 0.55)
	player.mouse_sensitivity = cfg.get("sensitivity", 0.0022)
	player.base_fov = cfg.get("fov", 90.0)
	player.camera.fov = player.base_fov
	load_map(cfg.get("map_id", &"surf_sandbox_04"), cfg)
	_capture_mouse()

func load_map(map_id: StringName, overrides: Dictionary = {}) -> void:
	_clear_bots()
	_clear_death_ragdolls()
	_clear_dropped_weapons()
	_clear_planted_c4()
	_booster_cooldowns.clear()
	_death_restart_timer = -1.0

	if current_map != null and is_instance_valid(current_map):
		current_map.queue_free()
		current_map = null

	var imported: bool = false
	if overrides.has("uploaded_map"):
		var up: Dictionary = overrides["uploaded_map"]
		current_map = DualMapLoader.load_from_bytes(String(up["filename"]), up["bytes"], up["wads"])
		imported = current_map != null

	if current_map == null:
		var custom_path: String = String(overrides.get("map_path", ""))
		if custom_path.is_empty():
			var discovered: Dictionary = DualMapLoader.discover_maps_in_dir("res://features/maps")
			if discovered.has(map_id):
				custom_path = String(discovered[map_id])

		if not custom_path.is_empty():
			current_map = DualMapLoader.load_from_file(custom_path)
			imported = current_map != null

	if current_map == null:
		match map_id:
			&"de_dust2":
				current_map = DeDust2Map.new()
			&"surf_sandbox_01":
				current_map = SurfSandbox01.new()
			&"surf_sandbox_05":
				current_map = SURF_SANDBOX_05_SCRIPT.new() as MapBase
			&"medieval_keep":
				current_map = MEDIEVAL_KEEP_SCRIPT.new() as MapBase
			_:
				current_map = SurfSandbox04.new()

	world_container.add_child(current_map)
	if not imported:
		current_map.build_map()
	player.footstep_sfx_id = current_map.footstep_sfx_id

	bots_enabled = overrides.get("bots_enabled", current_map.default_bots_enabled)
	medieval_mode = overrides.get("medieval_mode", current_map.map_type == SourceConstants.MapType.MEDIEVAL) or (current_map.map_type == SourceConstants.MapType.MEDIEVAL)
	if current_map.map_type == SourceConstants.MapType.SURF:
		player.solver.sv_airaccelerate = overrides.get("sv_airaccelerate", SourceConstants.SV_AIRACCELERATE_SURF)
		player.solver.sv_maxvelocity = overrides.get("sv_maxvelocity", SourceConstants.SV_MAXVELOCITY_SURF)
	else:
		player.solver.sv_airaccelerate = overrides.get("sv_airaccelerate", SourceConstants.SV_AIRACCELERATE_COMP)
		player.solver.sv_maxvelocity = overrides.get("sv_maxvelocity", SourceConstants.SV_MAXVELOCITY)
	player.solver.sv_gravity = overrides.get("sv_gravity", SourceConstants.SV_GRAVITY)

	_surf_stage = 1
	_surf_running = false
	_surf_time = 0.0
	_surf_pb = 0.0
	player.cash = EconomySystem.START_CASH
	player.kills = 0
	player.assists = 0
	player.deaths = 0
	player.damage_dealt = 0
	player.armor = 0
	player.has_helmet = false
	player.has_defuse_kit = false

	economy.reset_match()
	rules.reset_match(current_map.map_type)
	_spawn_bots()
	_spawn_all_actors(true)
	_spawn_map_weapons()

	EventBus.map_loaded.emit(current_map.map_id, current_map.map_type)
	EventBus.toast_requested.emit("Loaded %s" % current_map.map_title, Color(0.4, 0.92, 1.0))

func _unhandled_input(event: InputEvent) -> void:
	if not _game_started:
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.physical_keycode == KEY_ESCAPE:
				if buy_menu.visible:
					buy_menu.close_menu()
				elif pause_menu.visible:
					pause_menu.close_menu()
				else:
					_open_pause_menu()
				get_viewport().set_input_as_handled()
			elif ke.physical_keycode == KEY_B and not ke.shift_pressed and not pause_menu.visible:
				if buy_menu.visible:
					buy_menu.close_menu()
				else:
					_try_open_buy_menu()
				get_viewport().set_input_as_handled()

func _physics_process(delta: float) -> void:
	if current_map == null or player == null or not _game_started:
		return

	# Handle single-player auto-restart countdown after player death
	if _death_restart_timer > 0.0:
		_death_restart_timer -= delta
		if _death_restart_timer <= 0.0:
			_death_restart_timer = -1.0
			_start_next_round()
			return

	# Tick booster & blast pad cooldowns
	for k: Variant in _booster_cooldowns.keys():
		_booster_cooldowns[k] = maxf(float(_booster_cooldowns[k]) - delta, 0.0)
	if _blast_pad_cooldown > 0.0:
		_blast_pad_cooldown = maxf(_blast_pad_cooldown - delta, 0.0)

	# Update Scoreboard on [TAB] / [F3]
	var show_board: bool = Input.is_action_pressed(&"scoreboard") and not pause_menu.visible
	if show_board:
		hud.set_scoreboard_visible(true, _build_scoreboard_data())
	else:
		hud.set_scoreboard_visible(false)

	# Step Jolt water buoyancy on dynamic props & dropped weapons + Source player water query
	current_map.step_water_buoyancy(delta, dropped_weapons)
	var hull_h_m: float = SourceConstants.hu_to_m(SourceConstants.HULL_DUCK_HEIGHT_HU if player.solver.is_ducking else SourceConstants.HULL_STAND_HEIGHT_HU)
	var wq: Dictionary = current_map.query_water_at(player.global_position, hull_h_m)
	player.water_level_ref = int(wq["level"])
	player.water_surface_y_ref = float(wq["surface_y"])
	hud.update_water_hud(player.water_level_ref)

	# Step dropped weapon / C4 ground pickups
	_step_dropped_weapon_pickups()

	# Step continuous swept triggers for player (zero tunneling at 3500+ u/s)
	_step_player_triggers(delta)

	# Step economy buy timer & round rules
	economy.step_buy_timer(delta)
	player.buy_time_left_ref = economy.buy_time_remaining
	player.spawn_protected_ref = rules.is_spawn_protected()
	player.is_c4_planted_ref = rules.is_c4_planted
	if _planted_c4_node != null and is_instance_valid(_planted_c4_node):
		player.planted_c4_pos_ref = _planted_c4_node.global_position
		_c4_beep_timer -= delta
		if _c4_beep_timer <= 0.0:
			_c4_beep_timer = clampf(rules.phase_timer / 45.0, 0.15, 1.0)
			player.play_sfx(&"c4_beep")

	# Step bots & count alive actors per team
	var alive_t: int = 1 if (player.is_alive and player_team == SourceConstants.Team.TERRORIST) else 0
	var alive_ct: int = 1 if (player.is_alive and player_team == SourceConstants.Team.COUNTER_TERRORIST) else 0
	var total_t: int = 1 if player_team == SourceConstants.Team.TERRORIST else 0
	var total_ct: int = 1 if player_team == SourceConstants.Team.COUNTER_TERRORIST else 0

	var t_enemies: Array[Node3D] = []
	var ct_enemies: Array[Node3D] = []
	if player.is_alive:
		if player_team == SourceConstants.Team.TERRORIST:
			ct_enemies.append(player)
		else:
			t_enemies.append(player)

	for b: BotController in bots:
		if b.team == SourceConstants.Team.TERRORIST:
			total_t += 1
			if b.is_alive:
				alive_t += 1
				ct_enemies.append(b)
		else:
			total_ct += 1
			if b.is_alive:
				alive_ct += 1
				t_enemies.append(b)

	var site_a: Vector3 = current_map.bomb_site_centers.get(&"A", Vector3.ZERO)
	var site_b: Vector3 = current_map.bomb_site_centers.get(&"B", Vector3.ZERO)

	for b: BotController in bots:
		b.spawn_protected_ref = rules.is_spawn_protected()
		var c4_site: StringName = &"A" if (b.actor_id % 2 == 0) else &"B"
		var obj: Vector3 = site_a if c4_site == &"A" else site_b
		if rules.is_c4_planted and _planted_c4_node != null:
			obj = _planted_c4_node.global_position
		var enemies: Array[Node3D] = t_enemies if b.team == SourceConstants.Team.TERRORIST else ct_enemies
		b.step_ai(delta, enemies, current_map.nav_graph, obj, c4_site, rules.is_c4_planted)

	rules.step_tick(delta, alive_t, alive_ct, total_t, total_ct)

	# Periodic HUD broadcast (clock, surf telemetry, vehicle HUD, tactical radar)
	_round_hud_accum += delta
	if _round_hud_accum >= 0.05:
		_round_hud_accum = 0.0
		EventBus.round_phase_changed.emit(rules.phase, rules.phase_timer, rules.t_score, rules.ct_score)
		EventBus.surf_telemetry_updated.emit(
			player.solver.get_horizontal_speed_hu(),
			player.get_strafe_sync_percent(),
			player.solver.on_surf_ramp,
			_surf_time,
			_surf_pb,
			_surf_stage
		)
		hud.update_mode_tag(player.solver.on_ladder)
		if player.active_vehicle != null:
			var cam_str: String = "COCKPIT" if player.active_vehicle.camera_view == BuggyVehicle.CameraView.COCKPIT_FIRST_PERSON else "CHASE"
			hud.update_vehicle_hud(true, player.active_vehicle.get_speed_kmh(), cam_str)
		else:
			hud.update_vehicle_hud(false)
		hud.update_radar_state(player.global_position, player.yaw, _collect_radar_blips())

func _step_player_triggers(dt: float) -> void:
	if _surf_running:
		_surf_time += dt

	var curr_pos: Vector3 = player.global_position
	var half_ext := Vector3(
		SourceConstants.hu_to_m(SourceConstants.HULL_WIDTH_HU * 0.5),
		SourceConstants.hu_to_m(SourceConstants.HULL_STAND_HEIGHT_HU * 0.5),
		SourceConstants.hu_to_m(SourceConstants.HULL_WIDTH_HU * 0.5)
	)
	var hits: Array[Dictionary] = current_map.query_swept_triggers(
		_prev_player_pos + Vector3(0.0, half_ext.y, 0.0),
		curr_pos + Vector3(0.0, half_ext.y, 0.0),
		half_ext
	)
	_prev_player_pos = curr_pos

	player.in_buy_zone = false
	player.in_bomb_site = &""
	player.in_ladder_volume = false
	player.solver.surface_friction = 1.0

	for trig: Dictionary in hits:
		var kind: StringName = trig["kind"]
		var data: Dictionary = trig["data"]
		match kind:
			&"buy_zone":
				var req_team: int = data.get("team", 0)
				if req_team == 0 or req_team == player_team:
					player.in_buy_zone = true
			&"bomb_site":
				player.in_bomb_site = data.get("site", &"A")
			&"ladder":
				var ln: Vector3 = data.get("normal", Vector3.FORWARD)
				if bool(data.get("bidirectional", false)):
					var trig_aabb: AABB = trig["aabb"]
					if (curr_pos - trig_aabb.get_center()).dot(ln) < 0.0:
						ln = -ln
				player.in_ladder_volume = true
				player.active_ladder_normal = ln
				player.active_ladder_speed = data.get("climb_speed", 210.0)
				player.active_ladder_top_y = float(data.get("top_y", 99999.0))
			&"surf_start":
				_surf_stage = 1
				_surf_running = true
				_surf_time = 0.0
			&"surf_checkpoint":
				var stg: int = data.get("stage", 1)
				if stg > _surf_stage:
					_surf_stage = stg
					player.play_sfx(&"checkpoint")
					EventBus.toast_requested.emit("Stage %d Reached! (%.2fs)" % [stg, _surf_time], Color(0.35, 0.95, 1.0))
			&"surf_finish":
				if _surf_running:
					_surf_running = false
					if _surf_pb <= 0.0 or _surf_time < _surf_pb:
						_surf_pb = _surf_time
						EventBus.toast_requested.emit("NEW PERSONAL BEST: %.2fs!" % _surf_pb, Color(0.3, 1.0, 0.45))
					else:
						EventBus.toast_requested.emit("Course Finished: %.2fs" % _surf_time, Color(1.0, 0.9, 0.35))
					player.play_sfx(&"checkpoint")
			&"booster":
				# Multiply surf booster physics with per-trigger cooldown so fast entries scale proportionally!
				var bid: StringName = data.get("id", &"boost")
				if float(_booster_cooldowns.get(bid, 0.0)) <= 0.0:
					_booster_cooldowns[bid] = 0.30
					var mult: float = float(data.get("multiplier", 1.55))
					var min_spd: float = float(data.get("min_speed_hu", 900.0))
					var add_y: float = float(data.get("add_y_hu", 220.0))
					var fallback_dir: Vector3 = data.get("dir", Vector3(0.0, 0.0, -1.0))
					var horiz := Vector3(player.solver.velocity_hu.x, 0.0, player.solver.velocity_hu.z)
					var cur_spd: float = horiz.length()
					var boost_dir: Vector3 = (horiz / cur_spd) if cur_spd > 45.0 else fallback_dir.normalized()
					var new_spd: float = maxf(cur_spd * mult, min_spd)
					new_spd = minf(new_spd, player.solver.sv_maxvelocity)
					player.solver.velocity_hu.x = boost_dir.x * new_spd
					player.solver.velocity_hu.z = boost_dir.z * new_spd
					player.solver.velocity_hu.y = maxf(player.solver.velocity_hu.y * 1.15, add_y)
					player.solver.on_ground = false
					player.play_sfx(&"boost_whoosh")
			&"slick_surface":
				player.solver.surface_friction = float(data.get("friction", 0.25))
			&"trigger_push":
				var accel_hu: Vector3 = data.get("accel_hu", Vector3(0.0, 1200.0, 0.0))
				player.solver.velocity_hu += accel_hu * dt
				if accel_hu.y > 200.0:
					player.solver.on_ground = false
			&"blast_pad":
				if _blast_pad_cooldown <= 0.0:
					_blast_pad_cooldown = 1.2
					var orig: Vector3 = data.get("origin", Vector3.ZERO)
					ExplosionVFX.spawn(world_container, orig, 1.25)
					player.play_sfx(&"explosion")
					var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
					VPhysicsHelpers.apply_radial_explosion(space, orig, data.get("radius_hu", 420.0), data.get("damage", 180.0), 1.8)
					EventBus.toast_requested.emit("RAGDOLL BLAST DETONATED!", Color(1.0, 0.45, 0.25))
			&"trigger_hurt":
				var hurt_dmg: float = float(data.get("dmg", 100.0))
				if current_map.map_type == SourceConstants.MapType.SURF and hurt_dmg >= 100.0:
					_respawn_at_surf_checkpoint()
				elif player.is_alive and hurt_dmg > 0.0:
					player.apply_blast_damage(hurt_dmg * dt * 2.0, Vector3.ZERO, -1, "World", SourceConstants.Team.SPECTATOR, &"world")
			&"teleport":
				if data.has("dest_pos"):
					player.spawn_at(data["dest_pos"], float(data.get("dest_yaw", player.yaw)), player_team, false, false)
					_prev_player_pos = player.global_position
				else:
					_respawn_at_surf_checkpoint()

func _on_player_interact() -> void:
	if current_map == null or player == null or player.active_vehicle != null:
		return
	for v: BuggyVehicle in current_map.vehicles:
		if v != null and is_instance_valid(v) and player.global_position.distance_to(v.global_position) <= 3.8:
			player.enter_vehicle(v)
			return

func _on_player_shot_world(origin: Vector3, radius_hu: float) -> void:
	for b: BotController in bots:
		if b != null and is_instance_valid(b):
			b.notify_sound_event(origin, radius_hu, player_team)

func _on_bot_spawn_ragdoll(pos: Vector3, yaw: float, col: Color, vel_m: Vector3, impulse: Vector3) -> void:
	var rag: RagdollActor = RagdollActor.spawn(world_container, pos, yaw, col, vel_m, impulse, 18.0)
	death_ragdolls.append(rag)

func _respawn_at_surf_checkpoint() -> void:
	if current_map == null:
		return
	var cp: Dictionary = current_map.checkpoints.get(_surf_stage, current_map.t_spawns[0])
	player.spawn_at(cp["pos"], cp["yaw"], player_team, false, false)
	_prev_player_pos = player.global_position
	if _surf_stage == 1:
		_surf_time = 0.0

func _spawn_bots() -> void:
	_clear_bots()
	if not bots_enabled:
		return
	var next_id: int = 1
	var t_names: Array[String] = ["Phoenix", "Leet", "Arctic", "Guerilla", "Viper", "Kobra", "Dingo"]
	var ct_names: Array[String] = ["SEAL-6", "GSG-9", "SAS", "GIGN", "Maverick", "Ranger", "Ghost"]

	for i: int in range(t_bot_count):
		var bot := BOT_SCENE.instantiate() as BotController
		bot.world_root = world_container
		world_container.add_child(bot)
		bot.setup_bot(next_id, t_names[i % t_names.size()], SourceConstants.Team.TERRORIST, bot_accuracy, player_team, medieval_mode)
		bot.died_spawn_ragdoll.connect(_on_bot_spawn_ragdoll)
		bot.bot_c4_planted.connect(_on_c4_planted)
		bot.bot_died_drop_c4.connect(_on_bot_drop_c4)
		bots.append(bot)
		next_id += 1

	for i: int in range(ct_bot_count):
		var bot := BOT_SCENE.instantiate() as BotController
		bot.world_root = world_container
		world_container.add_child(bot)
		bot.setup_bot(next_id, ct_names[i % ct_names.size()], SourceConstants.Team.COUNTER_TERRORIST, bot_accuracy, player_team, medieval_mode)
		bot.died_spawn_ragdoll.connect(_on_bot_spawn_ragdoll)
		bots.append(bot)
		next_id += 1

func _spawn_all_actors(full_reset_weapons: bool) -> void:
	if current_map == null:
		return
	var give_c4: bool = (current_map.map_type == SourceConstants.MapType.BOMB and not medieval_mode and player_team == SourceConstants.Team.TERRORIST)
	var p_spawns: Array[Dictionary] = current_map.t_spawns if player_team == SourceConstants.Team.TERRORIST else current_map.ct_spawns
	var p_sp: Dictionary = p_spawns[0]
	if full_reset_weapons or medieval_mode:
		player.weapon_system.reset_loadout(player_team, give_c4, medieval_mode)
	player.spawn_at(p_sp["pos"], p_sp["yaw"], player_team, give_c4, true)
	_prev_player_pos = player.global_position

	var t_idx: int = 1 if player_team == SourceConstants.Team.TERRORIST else 0
	var ct_idx: int = 1 if player_team == SourceConstants.Team.COUNTER_TERRORIST else 0
	var t_bots_alive: Array[BotController] = []
	for b: BotController in bots:
		if b.team == SourceConstants.Team.TERRORIST:
			var sp: Dictionary = current_map.t_spawns[t_idx % current_map.t_spawns.size()]
			b.respawn_at(sp["pos"], sp["yaw"])
			t_bots_alive.append(b)
			t_idx += 1
		else:
			var sp: Dictionary = current_map.ct_spawns[ct_idx % current_map.ct_spawns.size()]
			b.respawn_at(sp["pos"], sp["yaw"])
			ct_idx += 1
	# Single C4 per T team: when player is CT on a BOMB map, assign C4 to exactly 1 T bot
	if current_map.map_type == SourceConstants.MapType.BOMB and not medieval_mode and not give_c4 and not t_bots_alive.is_empty():
		t_bots_alive[randi() % t_bots_alive.size()].has_c4 = true

func _start_next_round() -> void:
	_clear_planted_c4()
	_clear_death_ragdolls()
	_clear_dropped_weapons()
	if current_map != null:
		current_map.reset_dynamic_props()
		_spawn_map_weapons()
	economy.start_round()
	rules.start_round()
	_spawn_all_actors(not player.is_alive)
	EventBus.bomb_status_changed.emit(&"idle", &"", 0.0, 0.0)

func _on_c4_planted(site: StringName, world_pos: Vector3) -> void:
	_clear_planted_c4()
	_planted_c4_node = Node3D.new()
	_planted_c4_node.global_position = world_pos + Vector3(0.0, 0.12, 0.0)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.28, 0.12, 0.20)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.18, 0.14)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.15, 0.10)
	mat.emission_energy_multiplier = 2.0
	bm.material = mat
	mi.mesh = bm
	_planted_c4_node.add_child(mi)
	world_container.add_child(_planted_c4_node)
	_c4_beep_timer = 0.0
	rules.on_c4_planted(site)

func _on_c4_defused() -> void:
	_clear_planted_c4()
	EventBus.bomb_status_changed.emit(&"idle", &"", 0.0, 0.0)
	rules.on_c4_defused()

func _on_c4_detonated() -> void:
	if _planted_c4_node != null and is_instance_valid(_planted_c4_node):
		var c4_pos: Vector3 = _planted_c4_node.global_position
		ExplosionVFX.spawn(world_container, c4_pos, 2.2)
		var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
		var hits: Array[Dictionary] = VPhysicsHelpers.apply_radial_explosion(space, c4_pos, 900.0, 420.0, 2.5)
		for hit: Dictionary in hits:
			var actor: Node = hit["node"]
			if actor != null and actor.has_method(&"apply_blast_damage"):
				actor.apply_blast_damage(hit["damage"], hit["knockback_hu"], -1, "C4", SourceConstants.Team.TERRORIST, &"c4")
		player.play_sfx(&"explosion")
	_clear_planted_c4()

func _on_damage_dealt(attacker_id: int, _victim_id: int, amount: int) -> void:
	if amount <= 0:
		return
	if attacker_id == player.actor_id:
		player.damage_dealt += amount
		return
	for b: BotController in bots:
		if b != null and is_instance_valid(b) and b.actor_id == attacker_id:
			b.damage_dealt += amount
			return

func _credit_assist(actor_id: int) -> void:
	if actor_id < 0:
		return
	if actor_id == player.actor_id:
		player.assists += 1
		return
	for b: BotController in bots:
		if b != null and is_instance_valid(b) and b.actor_id == actor_id:
			b.assists += 1
			return

func _on_actor_killed(killer_id: int, kname: String, victim_id: int, _vname: String, wid: StringName, _hs: bool, dmg_info: Dictionary) -> void:
	if killer_id == player.actor_id:
		player.kills += 1
		var reward: int = WeaponCatalog.get_weapon(wid).kill_reward
		player.cash = EconomySystem.clamp_cash(player.cash + reward)
		player.emit_vitals()
	else:
		for b: BotController in bots:
			if b.actor_id == killer_id:
				b.kills += 1
				break

	# Credit assists for Major / Minor damage contributors (excluding final killer)
	var major_id: int = int(dmg_info.get("major_id", -1))
	var minor_id: int = int(dmg_info.get("minor_id", -1))
	if major_id >= 0 and major_id != killer_id:
		_credit_assist(major_id)
	if minor_id >= 0 and minor_id != killer_id and minor_id != major_id:
		_credit_assist(minor_id)

	# Drop C4 on player death if carrying it
	if victim_id == player.actor_id and player.weapon_system.has_c4():
		player.weapon_system.slots.erase(WeaponData.Slot.BOMB)
		_spawn_dropped_weapon(&"c4", 1, 0, player.global_position + Vector3(0.0, 0.5, 0.0), Vector3(0.0, 1.8, 0.0), -1)

	# Single-player mode: automatically restart the round when the player is killed
	if victim_id == player.actor_id and single_player_restart:
		_death_restart_timer = 2.4
		hud.show_banner("KILLED BY %s — RESTARTING..." % kname.to_upper(), Color(1.0, 0.28, 0.24), 2.3)

func _on_round_ended(winner_team: int, reason: StringName, _t_score: int, _ct_score: int) -> void:
	var payouts: Dictionary = economy.compute_round_payouts(winner_team, reason)
	player.cash = EconomySystem.clamp_cash(player.cash + int(payouts.get(player_team, 0)))
	player.emit_vitals()

func _on_buy_item_requested(item_id: StringName) -> void:
	var is_surf: bool = current_map != null and current_map.map_type == SourceConstants.MapType.SURF
	if not economy.can_buy(player.in_buy_zone, is_surf):
		EventBus.toast_requested.emit("Must be in Buy Zone within 25s buy window!", Color(1.0, 0.35, 0.3))
		return

	match item_id:
		&"kevlar":
			if player.cash >= EconomySystem.PRICE_KEVLAR:
				player.cash -= EconomySystem.PRICE_KEVLAR
				player.armor = 100
				player.play_sfx(&"cash")
		&"kevlar_helmet":
			var cost: int = EconomySystem.PRICE_HELMET_UPGRADE if player.armor >= 100 else EconomySystem.PRICE_KEVLAR_HELMET
			if player.cash >= cost:
				player.cash -= cost
				player.armor = 100
				player.has_helmet = true
				player.play_sfx(&"cash")
		&"defuse_kit":
			if player_team == SourceConstants.Team.COUNTER_TERRORIST and not player.has_defuse_kit and player.cash >= EconomySystem.PRICE_DEFUSE_KIT:
				player.cash -= EconomySystem.PRICE_DEFUSE_KIT
				player.has_defuse_kit = true
				player.play_sfx(&"cash")
		_:
			var w: WeaponData = WeaponCatalog.get_weapon(item_id)
			if medieval_mode and w.category != &"medieval":
				EventBus.toast_requested.emit("Medieval Mode: firearms & explosives are banned!", Color(1.0, 0.45, 0.25))
				return
			if w.team_restriction != 0 and w.team_restriction != player_team and not is_surf:
				EventBus.toast_requested.emit("%s is restricted to the other team!" % w.display_name, Color(1.0, 0.45, 0.3))
				return
			if player.cash >= w.price:
				player.cash -= w.price
				player.weapon_system.give_weapon(w.weapon_id, true)
				player.viewmodel.set_weapon(player.weapon_system.active_weapon, player.weapon_system.silenced, player.weapon_system.has_shield())
				player.play_sfx(&"cash")
			else:
				EventBus.toast_requested.emit("Insufficient funds for %s ($%d)" % [w.display_name, w.price], Color(1.0, 0.4, 0.35))
	player.emit_vitals()

func _on_settings_changed(cfg: Dictionary) -> void:
	bots_enabled = cfg.get("bots_enabled", bots_enabled)
	single_player_restart = cfg.get("single_player_restart", single_player_restart)
	var prev_medieval: bool = medieval_mode
	if cfg.has("medieval_mode"):
		medieval_mode = bool(cfg["medieval_mode"]) or (current_map != null and current_map.map_type == SourceConstants.MapType.MEDIEVAL)
	t_bot_count = cfg.get("t_bots", t_bot_count)
	ct_bot_count = cfg.get("ct_bots", ct_bot_count)
	bot_accuracy = cfg.get("bot_accuracy", bot_accuracy)
	player.solver.sv_airaccelerate = cfg.get("sv_airaccelerate", player.solver.sv_airaccelerate)
	player.mouse_sensitivity = cfg.get("sensitivity", player.mouse_sensitivity)
	player.base_fov = cfg.get("fov", player.base_fov)
	player.camera.fov = player.base_fov

	if cfg.has("player_team"):
		player_team = cfg["player_team"]
		_spawn_bots()
		_spawn_all_actors(true)
	elif cfg.get("respawn_bots", false) or prev_medieval != medieval_mode:
		_spawn_bots()
		_spawn_all_actors(prev_medieval != medieval_mode)

func _try_open_buy_menu() -> void:
	var is_surf: bool = current_map != null and current_map.map_type == SourceConstants.MapType.SURF
	if not economy.can_buy(player.in_buy_zone, is_surf):
		EventBus.toast_requested.emit("You are not in a Buy Zone (or 25s buy time expired)!", Color(1.0, 0.45, 0.3))
		return
	player.set_input_locked(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var owned: Array = []
	for wid: Variant in player.weapon_system.slots.values():
		owned.append(wid)
	buy_menu.open_menu({
		"cash": player.cash,
		"team": player_team,
		"is_surf": is_surf,
		"medieval_mode": medieval_mode,
		"owned_weapons": owned,
		"armor": player.armor,
		"has_helmet": player.has_helmet,
		"has_defuse_kit": player.has_defuse_kit,
	})

func _open_pause_menu() -> void:
	player.set_input_locked(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	pause_menu.open_menu({
		"bots_enabled": bots_enabled,
		"single_player_restart": single_player_restart,
		"medieval_mode": medieval_mode,
		"t_bots": t_bot_count,
		"ct_bots": ct_bot_count,
		"bot_accuracy": bot_accuracy,
		"sv_airaccelerate": player.solver.sv_airaccelerate,
		"sensitivity": player.mouse_sensitivity,
		"fov": player.base_fov,
	})

func _capture_mouse() -> void:
	player.set_input_locked(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _clear_bots() -> void:
	for b: BotController in bots:
		if b != null and is_instance_valid(b):
			b.queue_free()
	bots.clear()

func _clear_death_ragdolls() -> void:
	for r: RagdollActor in death_ragdolls:
		if r != null and is_instance_valid(r):
			r.queue_free()
	death_ragdolls.clear()

func _clear_planted_c4() -> void:
	if _planted_c4_node != null and is_instance_valid(_planted_c4_node):
		_planted_c4_node.queue_free()
	_planted_c4_node = null

func _clear_dropped_weapons() -> void:
	for dw: RigidBody3D in dropped_weapons:
		if dw != null and is_instance_valid(dw):
			dw.queue_free()
	dropped_weapons.clear()

func _spawn_dropped_weapon(wid: StringName, clip_amt: int, reserve_amt: int, origin: Vector3, throw_vel: Vector3, from_id: int) -> void:
	var dw: RigidBody3D = DROPPED_WEAPON_SCRIPT.spawn(world_container, wid, clip_amt, reserve_amt, origin, throw_vel, from_id)
	dropped_weapons.append(dw)

func _spawn_map_weapons() -> void:
	if current_map == null or current_map.weapon_spawns.is_empty() or medieval_mode:
		return
	for ws: Dictionary in current_map.weapon_spawns:
		var wid: StringName = ws.get("weapon_id", &"ak47")
		var wdata: WeaponData = WeaponCatalog.get_weapon(wid)
		_spawn_dropped_weapon(wid, wdata.clip_size, wdata.max_reserve, ws["pos"], Vector3.ZERO, -1)

func _on_weapon_drop_requested(drop_info: Dictionary, origin: Vector3, throw_vel: Vector3) -> void:
	var wid: StringName = drop_info.get("weapon_id", &"")
	if wid == &"":
		return
	_spawn_dropped_weapon(wid, int(drop_info.get("clip", 0)), int(drop_info.get("reserve", 0)), origin, throw_vel, player.actor_id)
	EventBus.toast_requested.emit("Dropped %s" % WeaponCatalog.get_weapon(wid).display_name, Color(0.85, 0.90, 0.96))

func _on_bot_drop_c4(world_pos: Vector3) -> void:
	_spawn_dropped_weapon(&"c4", 1, 0, world_pos, Vector3(0.0, 1.5, 0.0), -1)
	EventBus.toast_requested.emit("The C4 bomb has been dropped!", Color(1.0, 0.55, 0.30))

func _step_dropped_weapon_pickups() -> void:
	if dropped_weapons.is_empty():
		return
	for i: int in range(dropped_weapons.size() - 1, -1, -1):
		var dw: RigidBody3D = dropped_weapons[i]
		if dw == null or not is_instance_valid(dw):
			dropped_weapons.remove_at(i)
			continue
		var dw_wid: StringName = dw.get(&"weapon_id")
		var dw_clip: int = int(dw.get(&"clip"))
		var dw_reserve: int = int(dw.get(&"reserve"))
		# Player step-on pickup
		if player.is_alive and player.active_vehicle == null and dw.call(&"can_actor_pick_up", player.actor_id):
			var p_center: Vector3 = player.global_position + Vector3(0.0, 0.6, 0.0)
			if p_center.distance_to(dw.global_position) <= 1.25:
				if player.weapon_system.try_pickup_weapon(dw_wid, dw_clip, dw_reserve):
					EventBus.toast_requested.emit("Picked up %s" % WeaponCatalog.get_weapon(dw_wid).display_name, Color(0.45, 0.98, 0.55))
					dw.queue_free()
					dropped_weapons.remove_at(i)
					continue
		# T bots can pick up dropped C4
		if dw_wid == &"c4" and not rules.is_c4_planted:
			for b: BotController in bots:
				if b != null and is_instance_valid(b) and b.is_alive and b.team == SourceConstants.Team.TERRORIST and not b.has_c4:
					if b.global_position.distance_to(dw.global_position) <= 1.5:
						b.has_c4 = true
						dw.queue_free()
						dropped_weapons.remove_at(i)
						EventBus.toast_requested.emit("%s picked up the C4!" % b.display_name, Color(1.0, 0.65, 0.30))
						break

func _on_prop_hit(rb: RigidBody3D, dmg: float, hit_pos: Vector3, impulse_dir: Vector3) -> void:
	if current_map == null:
		return
	var res: StringName = current_map.damage_prop(rb, dmg, hit_pos, impulse_dir)
	if res == &"crate_broken":
		player.play_sfx(&"prop_break")
	elif res == &"barrel_exploded":
		ExplosionVFX.spawn(world_container, hit_pos, 1.35)
		player.play_sfx(&"explosion")
		var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
		var hits: Array[Dictionary] = VPhysicsHelpers.apply_radial_explosion(space, hit_pos, 320.0, 120.0, 1.5)
		for hit: Dictionary in hits:
			var actor: Node = hit["node"]
			if actor != null and actor.has_method(&"apply_blast_damage"):
				actor.apply_blast_damage(hit["damage"], hit["knockback_hu"], player.actor_id, player.display_name, player_team, &"hegrenade")

func _collect_radar_blips() -> Array[Dictionary]:
	var blips: Array[Dictionary] = []
	for b: BotController in bots:
		if b != null and is_instance_valid(b) and b.is_alive:
			var col: Color = Color(0.28, 0.92, 0.45) if b.team == player_team else Color(1.0, 0.28, 0.24)
			blips.append({"pos": b.global_position, "color": col, "size": 3.5})
	if current_map != null:
		for k: Variant in current_map.bomb_site_centers.keys():
			blips.append({"pos": current_map.bomb_site_centers[k], "color": Color(1.0, 0.85, 0.25), "size": 4.2})
		for v: BuggyVehicle in current_map.vehicles:
			if v != null and is_instance_valid(v):
				blips.append({"pos": v.global_position, "color": Color(0.35, 0.90, 1.0), "size": 4.0})
	if _planted_c4_node != null and is_instance_valid(_planted_c4_node):
		blips.append({"pos": _planted_c4_node.global_position, "color": Color(1.0, 0.15, 0.10), "size": 5.0})
	return blips

func _build_scoreboard_data() -> Dictionary:
	var ct_rows: Array[Dictionary] = []
	var t_rows: Array[Dictionary] = []

	var p_row := {
		"name": player.display_name,
		"kills": player.kills,
		"assists": player.assists,
		"deaths": player.deaths,
		"damage": player.damage_dealt,
		"cash": player.cash,
		"alive": player.is_alive,
		"has_c4": player.weapon_system.has_c4(),
		"is_local": true,
	}
	if player_team == SourceConstants.Team.COUNTER_TERRORIST:
		ct_rows.append(p_row)
	else:
		t_rows.append(p_row)

	for b: BotController in bots:
		if b == null or not is_instance_valid(b):
			continue
		var row := {
			"name": b.display_name,
			"kills": b.kills,
			"assists": b.assists,
			"deaths": b.deaths,
			"damage": b.damage_dealt,
			"cash": b.cash,
			"alive": b.is_alive,
			"has_c4": b.has_c4,
			"is_local": false,
		}
		if b.team == SourceConstants.Team.COUNTER_TERRORIST:
			ct_rows.append(row)
		else:
			t_rows.append(row)

	var sort_fn := func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["kills"]) != int(b["kills"]):
			return int(a["kills"]) > int(b["kills"])
		return int(a["damage"]) > int(b["damage"])
	ct_rows.sort_custom(sort_fn)
	t_rows.sort_custom(sort_fn)

	return {
		"map_title": current_map.map_title,
		"ct_score": rules.ct_score,
		"t_score": rules.t_score,
		"ct_rows": ct_rows,
		"t_rows": t_rows,
	}
