extends Node3D

## Root Game Orchestrator (main.gd):
## Manages Starting Menu, map loading (surf_sandbox_04 / surf_sandbox_01 / de_dust2),
## 4-phase GameRulesEngine, CS 1.6 EconomySystem, smart PODBot roster, ragdolls,
## 4WD Buggy vehicles, multiply surf boosters, ladder volumes, single-player
## auto-restart on death, and HUD radar/telemetry.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const BOT_SCENE: PackedScene = preload("res://features/combat/bot_actor.tscn")

@onready var world_container: Node3D = %WorldContainer
@onready var hud: GameHUD = %GameHUD
@onready var buy_menu: BuyMenu = %BuyMenu
@onready var pause_menu: PauseMenu = %PauseMenu
@onready var start_menu: StartMenu = %StartMenu

var current_map: MapBase = null
var player: PlayerController = null
var bots: Array[BotController] = []
var death_ragdolls: Array[RagdollActor] = []
var rules: GameRulesEngine = GameRulesEngine.new()
var economy: EconomySystem = EconomySystem.new()

# --- Match Config ---
var bots_enabled: bool = false
var single_player_restart: bool = true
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
	player.weapon_system.c4_planted.connect(_on_c4_planted)
	player.weapon_system.c4_defused.connect(_on_c4_defused)
	player.weapon_system.shot_fired_world.connect(_on_player_shot_world)

	rules.round_reset_requested.connect(_start_next_round)
	rules.c4_detonated_requested.connect(_on_c4_detonated)

	EventBus.buy_item_requested.connect(_on_buy_item_requested)
	EventBus.map_change_requested.connect(func(mid: StringName) -> void: load_map(mid, {}))
	EventBus.settings_changed.connect(_on_settings_changed)
	EventBus.actor_killed.connect(_on_actor_killed)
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
	_clear_planted_c4()
	_booster_cooldowns.clear()
	_death_restart_timer = -1.0

	if current_map != null and is_instance_valid(current_map):
		current_map.queue_free()
		current_map = null

	match map_id:
		&"de_dust2":
			current_map = DeDust2Map.new()
		&"surf_sandbox_01":
			current_map = SurfSandbox01.new()
		_:
			current_map = SurfSandbox04.new()

	world_container.add_child(current_map)
	current_map.build_map()
	player.footstep_sfx_id = current_map.footstep_sfx_id

	bots_enabled = overrides.get("bots_enabled", current_map.default_bots_enabled)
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
	player.deaths = 0
	player.armor = 0
	player.has_helmet = false
	player.has_defuse_kit = false

	economy.reset_match()
	rules.reset_match(current_map.map_type)
	_spawn_bots()
	_spawn_all_actors(true)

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
		hud.set_scoreboard_visible(true, _build_scoreboard_text())
	else:
		hud.set_scoreboard_visible(false)

	# Step Jolt water buoyancy on dynamic props
	current_map.step_water_buoyancy()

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
		var obj: Vector3 = site_a if (b.actor_id % 2 == 0) else site_b
		if rules.is_c4_planted and _planted_c4_node != null:
			obj = _planted_c4_node.global_position
		var enemies: Array[Node3D] = t_enemies if b.team == SourceConstants.Team.TERRORIST else ct_enemies
		b.step_ai(delta, enemies, current_map.nav_graph, obj)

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
				player.in_ladder_volume = true
				player.active_ladder_normal = data.get("normal", Vector3.FORWARD)
				player.active_ladder_speed = data.get("climb_speed", 210.0)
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
			&"blast_pad":
				if _blast_pad_cooldown <= 0.0:
					_blast_pad_cooldown = 1.2
					var orig: Vector3 = data.get("origin", Vector3.ZERO)
					ExplosionVFX.spawn(world_container, orig, 1.25)
					player.play_sfx(&"explosion")
					var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
					VPhysicsHelpers.apply_radial_explosion(space, orig, data.get("radius_hu", 420.0), data.get("damage", 180.0), 1.8)
					EventBus.toast_requested.emit("RAGDOLL BLAST DETONATED!", Color(1.0, 0.45, 0.25))
			&"teleport":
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
		bot.setup_bot(next_id, t_names[i % t_names.size()], SourceConstants.Team.TERRORIST, bot_accuracy, player_team)
		bot.died_spawn_ragdoll.connect(_on_bot_spawn_ragdoll)
		bots.append(bot)
		next_id += 1

	for i: int in range(ct_bot_count):
		var bot := BOT_SCENE.instantiate() as BotController
		bot.world_root = world_container
		world_container.add_child(bot)
		bot.setup_bot(next_id, ct_names[i % ct_names.size()], SourceConstants.Team.COUNTER_TERRORIST, bot_accuracy, player_team)
		bot.died_spawn_ragdoll.connect(_on_bot_spawn_ragdoll)
		bots.append(bot)
		next_id += 1

func _spawn_all_actors(full_reset_weapons: bool) -> void:
	if current_map == null:
		return
	var give_c4: bool = (current_map.map_type == SourceConstants.MapType.BOMB and player_team == SourceConstants.Team.TERRORIST)
	var p_spawns: Array[Dictionary] = current_map.t_spawns if player_team == SourceConstants.Team.TERRORIST else current_map.ct_spawns
	var p_sp: Dictionary = p_spawns[0]
	if full_reset_weapons:
		player.weapon_system.reset_loadout(player_team, give_c4)
	player.spawn_at(p_sp["pos"], p_sp["yaw"], player_team, give_c4, true)
	_prev_player_pos = player.global_position

	var t_idx: int = 1 if player_team == SourceConstants.Team.TERRORIST else 0
	var ct_idx: int = 1 if player_team == SourceConstants.Team.COUNTER_TERRORIST else 0
	for b: BotController in bots:
		if b.team == SourceConstants.Team.TERRORIST:
			var sp: Dictionary = current_map.t_spawns[t_idx % current_map.t_spawns.size()]
			b.respawn_at(sp["pos"], sp["yaw"])
			t_idx += 1
		else:
			var sp: Dictionary = current_map.ct_spawns[ct_idx % current_map.ct_spawns.size()]
			b.respawn_at(sp["pos"], sp["yaw"])
			ct_idx += 1

func _start_next_round() -> void:
	_clear_planted_c4()
	_clear_death_ragdolls()
	if current_map != null:
		current_map.reset_dynamic_props()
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

func _on_actor_killed(killer_id: int, kname: String, victim_id: int, _vname: String, wid: StringName, _hs: bool) -> void:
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
			if w.team_restriction != 0 and w.team_restriction != player_team and not is_surf:
				EventBus.toast_requested.emit("%s is restricted to the other team!" % w.display_name, Color(1.0, 0.45, 0.3))
				return
			if player.cash >= w.price:
				player.cash -= w.price
				player.weapon_system.give_weapon(w.weapon_id, true)
				player.viewmodel.set_weapon(player.weapon_system.active_weapon, player.weapon_system.silenced)
				player.play_sfx(&"cash")
			else:
				EventBus.toast_requested.emit("Insufficient funds for %s ($%d)" % [w.display_name, w.price], Color(1.0, 0.4, 0.35))
	player.emit_vitals()

func _on_settings_changed(cfg: Dictionary) -> void:
	bots_enabled = cfg.get("bots_enabled", bots_enabled)
	single_player_restart = cfg.get("single_player_restart", single_player_restart)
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
	elif cfg.get("respawn_bots", false):
		_spawn_bots()
		_spawn_all_actors(false)

func _try_open_buy_menu() -> void:
	var is_surf: bool = current_map != null and current_map.map_type == SourceConstants.MapType.SURF
	if not economy.can_buy(player.in_buy_zone, is_surf):
		EventBus.toast_requested.emit("You are not in a Buy Zone (or 25s buy time expired)!", Color(1.0, 0.45, 0.3))
		return
	player.set_input_locked(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	buy_menu.open_menu()

func _open_pause_menu() -> void:
	player.set_input_locked(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	pause_menu.open_menu({
		"bots_enabled": bots_enabled,
		"single_player_restart": single_player_restart,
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

func _build_scoreboard_text() -> String:
	var lines: PackedStringArray = PackedStringArray()
	lines.append("SCOREBOARD — %s  (T %d : CT %d)" % [current_map.map_title, rules.t_score, rules.ct_score])
	lines.append("------------------------------------------------------")
	lines.append("TEAM  | NAME            | KILLS | DEATHS | STATUS")
	lines.append("------------------------------------------------------")
	var p_team_str: String = "T " if player_team == SourceConstants.Team.TERRORIST else "CT"
	lines.append("%s    | %-15s | %5d | %6d | %s" % [p_team_str, player.display_name, player.kills, player.deaths, "ALIVE" if player.is_alive else "DEAD"])
	for b: BotController in bots:
		var ts: String = "T " if b.team == SourceConstants.Team.TERRORIST else "CT"
		lines.append("%s    | %-15s | %5d | %6d | %s" % [ts, b.display_name, b.kills, b.deaths, "ALIVE" if b.is_alive else "DEAD"])
	return "\n".join(lines)
