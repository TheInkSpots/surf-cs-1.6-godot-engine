extends Node3D

## Root Game Orchestrator (main.gd):
## Manages map loading (surf_sandbox_01 / de_dust2), 4-phase GameRulesEngine,
## CS 1.6 EconomySystem, BotController roster, planted C4 entity, continuous
## swept surf triggers & run timer, and UI modal focus.

const PLAYER_SCENE: PackedScene = preload("res://features/player/player.tscn")
const BOT_SCENE: PackedScene = preload("res://features/combat/bot_actor.tscn")

@onready var world_container: Node3D = %WorldContainer
@onready var hud: GameHUD = %GameHUD
@onready var buy_menu: BuyMenu = %BuyMenu
@onready var pause_menu: PauseMenu = %PauseMenu

var current_map: MapBase = null
var player: PlayerController = null
var bots: Array[BotController] = []
var rules: GameRulesEngine = GameRulesEngine.new()
var economy: EconomySystem = EconomySystem.new()

# --- Match Config ---
var bots_enabled: bool = false
var t_bot_count: int = 3
var ct_bot_count: int = 4
var bot_accuracy: float = 0.55
var player_team: int = SourceConstants.Team.TERRORIST

# --- Surf Run Timer & Checkpoint State ---
var _surf_stage: int = 1
var _surf_running: bool = false
var _surf_time: float = 0.0
var _surf_pb: float = 0.0
var _prev_player_pos: Vector3 = Vector3.ZERO

# --- Planted C4 World Visual & Beep ---
var _planted_c4_node: Node3D = null
var _c4_beep_timer: float = 0.0
var _round_hud_accum: float = 0.0

func _ready() -> void:
	player = PLAYER_SCENE.instantiate() as PlayerController
	player.world_root = world_container
	add_child(player)
	player.checkpoint_respawn_requested.connect(_respawn_at_surf_checkpoint)
	player.weapon_system.c4_planted.connect(_on_c4_planted)
	player.weapon_system.c4_defused.connect(_on_c4_defused)

	rules.round_reset_requested.connect(_start_next_round)
	rules.c4_detonated_requested.connect(_on_c4_detonated)

	EventBus.buy_item_requested.connect(_on_buy_item_requested)
	EventBus.map_change_requested.connect(load_map)
	EventBus.settings_changed.connect(_on_settings_changed)
	EventBus.actor_killed.connect(_on_actor_killed)
	EventBus.round_ended.connect(_on_round_ended)

	buy_menu.closed.connect(_capture_mouse)
	pause_menu.resumed.connect(_capture_mouse)

	# Boot directly into surf_sandbox_01 (switchable to de_dust2 via [ESC])
	load_map(&"surf_sandbox_01")
	_capture_mouse()

func load_map(map_id: StringName) -> void:
	_clear_bots()
	_clear_planted_c4()
	if current_map != null and is_instance_valid(current_map):
		current_map.queue_free()
		current_map = null

	match map_id:
		&"de_dust2":
			current_map = DeDust2Map.new()
		_:
			current_map = SurfSandbox01.new()

	world_container.add_child(current_map)
	current_map.build_map()

	# Apply MapType defaults: Surf = no bots + 150 airaccel; Bomb = bots ON + 10 airaccel
	bots_enabled = current_map.default_bots_enabled
	if current_map.map_type == SourceConstants.MapType.SURF:
		player.solver.sv_airaccelerate = SourceConstants.SV_AIRACCELERATE_SURF
		player.solver.sv_maxvelocity = SourceConstants.SV_MAXVELOCITY_SURF
	else:
		player.solver.sv_airaccelerate = SourceConstants.SV_AIRACCELERATE_COMP
		player.solver.sv_maxvelocity = SourceConstants.SV_MAXVELOCITY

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
	if current_map == null or player == null:
		return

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

	# Periodic match clock & surf telemetry HUD broadcast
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
				var boost_hu: Vector3 = data.get("boost_hu", Vector3.ZERO)
				player.solver.velocity_hu = boost_hu
				player.solver.on_ground = false
			&"teleport":
				_respawn_at_surf_checkpoint()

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
		world_container.add_child(bot)
		bot.setup_bot(next_id, t_names[i % t_names.size()], SourceConstants.Team.TERRORIST, bot_accuracy, player_team)
		bots.append(bot)
		next_id += 1

	for i: int in range(ct_bot_count):
		var bot := BOT_SCENE.instantiate() as BotController
		world_container.add_child(bot)
		bot.setup_bot(next_id, ct_names[i % ct_names.size()], SourceConstants.Team.COUNTER_TERRORIST, bot_accuracy, player_team)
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
		var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
		var hits: Array[Dictionary] = VPhysicsHelpers.apply_radial_explosion(
			space, _planted_c4_node.global_position, 900.0, 420.0, 2.5
		)
		for hit: Dictionary in hits:
			var actor: Node = hit["node"]
			if actor != null and actor.has_method(&"apply_blast_damage"):
				actor.apply_blast_damage(hit["damage"], hit["knockback_hu"], -1, "C4", SourceConstants.Team.TERRORIST, &"c4")
		player.play_sfx(&"explosion")
	_clear_planted_c4()

func _on_actor_killed(killer_id: int, _kname: String, _vid: int, _vname: String, wid: StringName, _hs: bool) -> void:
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

func _clear_planted_c4() -> void:
	if _planted_c4_node != null and is_instance_valid(_planted_c4_node):
		_planted_c4_node.queue_free()
	_planted_c4_node = null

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
