class_name BotController
extends CharacterBody3D

## PODBot / ZBot-style CS 1.6 AI Actor (ported from reference BotController.ts):
## - Calibrated non-linear aim cone (0-100%) + periodic aim jitter + reaction delay
## - Smooth angular approach (no instant 180-deg snapping)
## - Target memory (pursues lastKnownTargetPos) + Sound alertness (hears gunshots)
## - Burst-fire counter-strafing, range-aware spacing, obstacle unstuck crouch-jump
## - Visible bullet tracers + articulated RagdollActor handoff on death

const ARROW_SCRIPT: GDScript = preload("res://features/weapons/arrow_projectile.gd")

signal died_spawn_ragdoll(world_pos: Vector3, yaw: float, team_color: Color, vel_m: Vector3, impulse: Vector3)
signal bot_c4_planted(site: StringName, world_pos: Vector3)
signal bot_died_drop_c4(world_pos: Vector3)

enum BotState {
	PATROL = 0,
	ADVANCE_SITE = 1,
	ENGAGE = 2,
	INVESTIGATE = 3,
}

var actor_id: int = 1
var display_name: String = "Bot"
var team: int = SourceConstants.Team.COUNTER_TERRORIST
var is_alive: bool = true
var health: int = 100
var armor: int = 100
var has_helmet: bool = true
var cash: int = EconomySystem.START_CASH
var kills: int = 0
var assists: int = 0
var deaths: int = 0
var damage_dealt: int = 0
var damage_taken_by: Dictionary = {}
var has_c4: bool = false
var _bot_plant_progress: float = 0.0
var accuracy: float = 0.55
var weapon_id: StringName = &"m4a1"
var medieval_mode: bool = false
var spawn_protected_ref: bool = false
var world_root: Node3D = null

var _state: int = BotState.ADVANCE_SITE
var _solver: SourceMovementSolver = SourceMovementSolver.new()
var _yaw: float = 0.0
var _pitch: float = 0.0
var _path: Array[Vector3] = []
var _path_index: int = 0

# --- Smart Brain State ---
var _tick: int = 0
var _target_id: int = -1
var _next_fire_tick: int = 0
var _burst_shots_left: int = 0
var _aim_variance: float = 1.0
var _aim_err_yaw: float = 0.0
var _aim_err_pitch: float = 0.0
var _next_aim_jitter_tick: int = 0
var _strafe_dir: float = 1.0
var _next_strafe_tick: int = 0
var _last_known_pos: Vector3 = Vector3.ZERO
var _last_saw_tick: int = -9999
var _heard_pos: Vector3 = Vector3.ZERO
var _heard_until_tick: int = -9999
var _last_check_tick: int = 0
var _last_check_pos: Vector3 = Vector3.ZERO
var _stuck_ticks: int = 0
var _think_timer: float = 0.0
var _hit_flash_timer: float = 0.0
var _last_hit_impulse: Vector3 = Vector3.ZERO

var _hull_shape: CollisionShape3D
var _visual_root: Node3D
var _body_mat: StandardMaterial3D
var _base_color: Color = Color(0.2, 0.35, 0.65)
var _nameplate: Label3D
var _hitbox_rids: Array[RID] = []
var _shot_audio_pool: Array[AudioStreamPlayer3D] = []
var _shot_audio_idx: int = 0

func _ready() -> void:
	collision_layer = SourceConstants.LAYER_PLAYER_HULL
	collision_mask = SourceConstants.LAYER_WORLD
	_solver.sv_airaccelerate = SourceConstants.SV_AIRACCELERATE_COMP

	_hull_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	var w_m: float = SourceConstants.hu_to_m(SourceConstants.HULL_WIDTH_HU)
	var h_m: float = SourceConstants.hu_to_m(SourceConstants.HULL_STAND_HEIGHT_HU)
	box.size = Vector3(w_m, h_m, w_m)
	_hull_shape.shape = box
	_hull_shape.position = Vector3(0.0, h_m * 0.5, 0.0)
	add_child(_hull_shape)

	_build_visuals_and_hitboxes()

	for _i: int in range(2):
		var ap := AudioStreamPlayer3D.new()
		ap.position = Vector3(0.0, 1.2, 0.0)
		ap.unit_size = 7.5
		ap.max_distance = 65.0
		ap.volume_db = -2.0
		ap.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(ap)
		_shot_audio_pool.append(ap)

func setup_bot(id: int, bot_name: String, new_team: int, bot_accuracy: float, player_team: int, is_medieval: bool = false) -> void:
	actor_id = id
	display_name = bot_name
	team = new_team
	medieval_mode = is_medieval
	accuracy = clampf(bot_accuracy, 0.05, 1.0)
	_aim_variance = randf_range(0.88, 1.12)
	if is_medieval:
		# Knights (sword rushers) & Archers (longbow) — zero firearms in Medieval Mode
		weapon_id = &"sword" if (id % 2 == 0) else &"longbow"
	elif team == SourceConstants.Team.TERRORIST:
		weapon_id = &"awp" if (id % 5 == 0) else (&"ak47" if id % 2 == 0 else &"mp5")
	else:
		weapon_id = &"awp" if (id % 5 == 1) else (&"m4a1" if id % 2 == 0 else &"famas")
	_base_color = Color(0.76, 0.32, 0.22) if team == SourceConstants.Team.TERRORIST else Color(0.22, 0.42, 0.78)
	if _body_mat != null:
		_body_mat.albedo_color = _base_color
	if _nameplate != null:
		_nameplate.text = display_name
		_nameplate.visible = (team == player_team)
	_roll_aim_error()

func notify_sound_event(origin: Vector3, radius_hu: float, source_team: int) -> void:
	if not is_alive or source_team == team:
		return
	var dist_hu: float = SourceConstants.m_to_hu(global_position.distance_to(origin))
	if dist_hu <= radius_hu:
		_heard_pos = origin
		_heard_until_tick = _tick + 320

func respawn_at(pos: Vector3, start_yaw: float) -> void:
	global_position = pos
	_yaw = start_yaw
	_pitch = 0.0
	is_alive = true
	health = 100
	armor = 100
	has_helmet = true
	has_c4 = false
	_bot_plant_progress = 0.0
	damage_taken_by.clear()
	_state = BotState.ADVANCE_SITE
	_path.clear()
	_path_index = 0
	_target_id = -1
	_burst_shots_left = 0
	_last_saw_tick = -9999
	_heard_until_tick = -9999
	_stuck_ticks = 0
	_last_check_pos = pos
	_last_check_tick = _tick
	_solver.reset_state(start_yaw)
	visible = true
	collision_layer = SourceConstants.LAYER_PLAYER_HULL
	for child: Node in get_children():
		if child is HitboxZone:
			(child as HitboxZone).monitorable = true

func step_ai(dt: float, enemies: Array[Node3D], nav_graph: Dictionary, objective_pos: Vector3, c4_site: StringName = &"", is_c4_planted: bool = false) -> void:
	if not is_alive:
		return

	_tick += 1
	if _hit_flash_timer > 0.0:
		_hit_flash_timer -= dt
		if _hit_flash_timer <= 0.0 and _body_mat != null:
			_body_mat.emission_enabled = false

	# If carrying C4 at bomb site with no immediate enemy, stop and plant C4
	if has_c4 and team == SourceConstants.Team.TERRORIST and not is_c4_planted and c4_site != &"":
		if global_position.distance_to(objective_pos) <= 4.2:
			_bot_plant_progress += dt
			_solver.velocity_hu.x = 0.0
			_solver.velocity_hu.z = 0.0
			if _bot_plant_progress >= WeaponSystem.C4_PLANT_DURATION:
				_bot_plant_progress = 0.0
				has_c4 = false
				bot_c4_planted.emit(c4_site, global_position)
			return
		else:
			_bot_plant_progress = 0.0

	_think_timer -= dt

	var target: Node3D = _find_best_visible_enemy(enemies)
	var forward_move: float = 0.0
	var side_move: float = 0.0
	var want_jump: bool = false
	var want_duck: bool = false
	var desired_yaw: float = _yaw
	var desired_pitch: float = 0.0

	if target != null:
		_state = BotState.ENGAGE
		var tid: int = int(target.get("actor_id"))
		if _target_id != tid:
			_target_id = tid
			_burst_shots_left = 0
			_next_fire_tick = maxi(_next_fire_tick, _tick + _get_reaction_ticks())
			_roll_aim_error()
			_next_aim_jitter_tick = _tick + 24
		elif _tick >= _next_aim_jitter_tick:
			_roll_aim_error()
			_next_aim_jitter_tick = _tick + 20 + int((1.0 - accuracy) * 24.0)

		var aim_h: float = lerpf(0.95, 1.24, accuracy)
		var aim_pos: Vector3 = target.global_position + Vector3(0.0, aim_h, 0.0)
		_last_known_pos = target.global_position
		_last_saw_tick = _tick

		var eye: Vector3 = global_position + Vector3(0.0, 1.22, 0.0)
		var to_t: Vector3 = aim_pos - eye
		var horiz_d: float = maxf(0.1, Vector2(to_t.x, to_t.z).length())
		var dist: float = to_t.length()

		desired_yaw = wrapf(atan2(-to_t.x, -to_t.z) + _aim_err_yaw, -PI, PI)
		desired_pitch = clampf(atan2(to_t.y, horiz_d) + _aim_err_pitch, -1.2, 1.2)

		if _tick >= _next_strafe_tick:
			var choices: Array[float] = [-1.0, 1.0, -1.0, 1.0, 0.0]
			_strafe_dir = choices[(actor_id + (_tick / 35)) % choices.size()]
			_next_strafe_tick = _tick + 32 + ((actor_id * 11) % 38)

		# Tactical spacing: Medieval Knights rush straight into melee range!
		if weapon_id == &"sword":
			forward_move = 1.0 if dist > 2.2 else 0.15
			side_move = _strafe_dir * 0.35
		elif dist > 12.0:
			forward_move = 0.92
			side_move = _strafe_dir * 0.55
		elif dist < 3.6:
			forward_move = -0.55
			side_move = _strafe_dir * 0.78
		else:
			if _burst_shots_left > 0:
				forward_move = 0.0
				side_move = _strafe_dir * 0.18
				want_duck = accuracy > 0.55 and dist > 7.5
			else:
				forward_move = 0.25
				side_move = _strafe_dir * 0.80
	else:
		_target_id = -1
		_burst_shots_left = 0

		# Pursue last known enemy position or heard gunshot before falling back to objective
		var goal: Vector3 = objective_pos
		if _tick - _last_saw_tick < 450 and global_position.distance_to(_last_known_pos) > 1.4:
			_state = BotState.INVESTIGATE
			goal = _last_known_pos
		elif _tick < _heard_until_tick and global_position.distance_to(_heard_pos) > 2.0:
			_state = BotState.INVESTIGATE
			goal = _heard_pos
		else:
			_state = BotState.ADVANCE_SITE

		if _think_timer <= 0.0 or _path_index >= _path.size():
			_think_timer = 1.1 + randf() * 0.5
			_path = _compute_astar_path(nav_graph, global_position, goal)
			_path_index = 0

		if _path_index < _path.size():
			var wp: Vector3 = _path[_path_index]
			var to_wp := Vector3(wp.x - global_position.x, 0.0, wp.z - global_position.z)
			if to_wp.length() < 1.25:
				_path_index += 1
			else:
				desired_yaw = atan2(-to_wp.x, -to_wp.z)
				forward_move = 1.0

	# Obstacle & ledge unstuck recovery (crouch-jump + lateral sidestep)
	if _tick - _last_check_tick >= 24:
		var moved: float = Vector2(global_position.x - _last_check_pos.x, global_position.z - _last_check_pos.z).length()
		if absf(forward_move) > 0.2 and moved < 0.35:
			_stuck_ticks += 24
			_strafe_dir = -1.0 if _strafe_dir >= 0.0 else 1.0
			_path.clear()
		else:
			_stuck_ticks = 0
		_last_check_tick = _tick
		_last_check_pos = global_position

	if _stuck_ticks >= 24:
		want_jump = true
		want_duck = true
		side_move = _strafe_dir * 0.9

	# Smooth angular rotation scaled by bot skill
	var turn_rate: float = (0.045 + accuracy * 0.155) if target != null else (0.065 + accuracy * 0.05)
	_yaw = _approach_angle(_yaw, desired_yaw, turn_rate)
	_pitch = lerpf(_pitch, desired_pitch, minf(1.0, 0.14 + accuracy * 0.32))

	# Fire once reaction delay elapsed and enemy is inside engagement cone
	if target != null and _tick >= _next_fire_tick and not spawn_protected_ref:
		var yaw_err: float = absf(wrapf(desired_yaw - _yaw, -PI, PI))
		var max_cone: float = 0.28 - accuracy * 0.14
		if weapon_id == &"sword":
			if global_position.distance_to(target.global_position) <= 3.1 and yaw_err <= 0.55:
				_fire_at_target()
		elif yaw_err <= max_cone:
			_fire_at_target()

	var wdata: WeaponData = WeaponCatalog.get_weapon(weapon_id)
	_solver.step_movement(
		self,
		_hull_shape,
		_yaw,
		forward_move,
		side_move,
		wdata.max_speed_hu * 0.88,
		want_jump,
		want_jump,
		want_duck,
		false,
		dt
	)

	if _visual_root != null:
		_visual_root.rotation.y = _yaw

func apply_hit_damage(
	base_damage: float,
	armor_ratio: float,
	hit_group: int,
	attacker_id: int,
	attacker_name: String,
	attacker_team: int,
	w_id: StringName,
	wallbang: bool = false
) -> Dictionary:
	if not is_alive or spawn_protected_ref:
		return {"hit": false, "headshot": false, "killed": false}
	if attacker_team == team:
		return {"hit": false, "headshot": false, "killed": false}

	var dmg: float = base_damage * SourceConstants.hitgroup_multiplier(hit_group)
	var is_hs: bool = hit_group == SourceConstants.HitGroup.HEAD
	var armored: bool = (hit_group == SourceConstants.HitGroup.CHEST or hit_group == SourceConstants.HitGroup.STOMACH or (is_hs and has_helmet))

	if armor > 0 and armored:
		var new_dmg: float = dmg * armor_ratio
		armor = maxi(armor - int(ceil((dmg - new_dmg) * 0.5)), 0)
		dmg = new_dmg

	var actual_dmg: int = mini(health, int(round(dmg)))
	health = maxi(health - actual_dmg, 0)
	if actual_dmg > 0 and attacker_id != actor_id:
		var rec: Dictionary = damage_taken_by.get(attacker_id, {"name": attacker_name, "dmg": 0})
		rec["dmg"] = int(rec["dmg"]) + actual_dmg
		rec["name"] = attacker_name
		damage_taken_by[attacker_id] = rec
		EventBus.damage_dealt.emit(attacker_id, actor_id, actual_dmg)
	if _body_mat != null:
		_body_mat.emission_enabled = true
		_body_mat.emission = Color(1.0, 0.15, 0.12)
		_body_mat.emission_energy_multiplier = 1.8
		_hit_flash_timer = 0.12

	var killed: bool = health <= 0
	if killed:
		is_alive = false
		deaths += 1
		visible = false
		collision_layer = 0
		for child: Node in get_children():
			if child is HitboxZone:
				(child as HitboxZone).monitorable = false
		if has_c4:
			has_c4 = false
			_bot_plant_progress = 0.0
			bot_died_drop_c4.emit(global_position + Vector3(0.0, 0.45, 0.0))
		var vel_m: Vector3 = SourceConstants.hu_vec_to_m(_solver.velocity_hu)
		var imp: Vector3 = _last_hit_impulse if _last_hit_impulse.length_squared() > 1.0 else Vector3(randf_range(-40, 40), 55.0, randf_range(-40, 40))
		_last_hit_impulse = Vector3.ZERO
		died_spawn_ragdoll.emit(global_position, _yaw, _base_color, vel_m, imp)
		var summary: Dictionary = EventBus.summarize_damage_ledger(damage_taken_by, attacker_team, team)
		summary["wallbang"] = wallbang
		EventBus.actor_killed.emit(attacker_id, attacker_name, actor_id, display_name, w_id, is_hs, summary)

	return {"hit": true, "headshot": is_hs, "killed": killed}

func apply_blast_damage(
	dmg: float,
	knockback_hu: Vector3,
	attacker_id: int,
	attacker_name: String,
	attacker_team: int,
	w_id: StringName
) -> void:
	_solver.velocity_hu += knockback_hu
	_solver.on_ground = false
	_last_hit_impulse = SourceConstants.hu_vec_to_m(knockback_hu) * 28.0
	apply_hit_damage(dmg, 0.6, SourceConstants.HitGroup.CHEST, attacker_id, attacker_name, attacker_team, w_id)

func _get_reaction_ticks() -> int:
	return int(round(65.0 - accuracy * 53.0))

func _roll_aim_error() -> void:
	var inacc: float = 1.0 - accuracy
	var cone: float = (0.0015 + pow(inacc, 2.05) * 0.1335) * _aim_variance
	_aim_err_yaw = randf_range(-cone, cone)
	_aim_err_pitch = randf_range(-cone * 0.6, cone * 0.6)

static func _approach_angle(curr: float, target: float, max_step: float) -> float:
	var diff: float = wrapf(target - curr, -PI, PI)
	if absf(diff) <= max_step:
		return wrapf(target, -PI, PI)
	return wrapf(curr + signf(diff) * max_step, -PI, PI)

func _find_best_visible_enemy(enemies: Array[Node3D]) -> Node3D:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var eye: Vector3 = global_position + Vector3(0.0, 1.22, 0.0)
	var fwd := Vector3(-sin(_yaw), 0.0, -cos(_yaw))
	var best: Node3D = null
	var best_score: float = 1e9

	for e: Node3D in enemies:
		if e == null or not is_instance_valid(e) or not e.get("is_alive"):
			continue
		var target_eye: Vector3 = e.global_position + Vector3(0.0, 1.12, 0.0)
		var delta: Vector3 = target_eye - eye
		var dist: float = delta.length()
		if dist > 62.0 or dist < 0.2:
			continue
		var horiz := Vector3(delta.x, 0.0, delta.z).normalized()
		var facing_dot: float = horiz.dot(fwd)
		# 360-deg close-range awareness (< 6.5m), forward FOV cone beyond
		if dist > 6.5 and facing_dot < -0.25:
			continue
		var q := PhysicsRayQueryParameters3D.create(eye, target_eye)
		q.collision_mask = SourceConstants.LAYER_WORLD
		q.exclude = [get_rid()]
		if space.intersect_ray(q).is_empty():
			var score: float = dist * (1.35 - maxf(0.0, facing_dot) * 0.35)
			if score < best_score:
				best_score = score
				best = e
	return best

func _fire_at_target() -> void:
	var wdata: WeaponData = WeaponCatalog.get_weapon(weapon_id)
	if not _shot_audio_pool.is_empty():
		var ap: AudioStreamPlayer3D = _shot_audio_pool[_shot_audio_idx]
		_shot_audio_idx = (_shot_audio_idx + 1) % _shot_audio_pool.size()
		ap.stream = ProceduralAudio.get_sfx(wdata.sfx_id)
		ap.pitch_scale = randf_range(0.94, 1.06)
		ap.play()
	if _burst_shots_left <= 0:
		_burst_shots_left = 1 if not wdata.automatic else randi_range(2, 4)
	_burst_shots_left -= 1

	var ticks_between: int = maxi(8, int(round(wdata.fire_interval * 100.0)))
	if _burst_shots_left <= 0:
		_next_fire_tick = _tick + ticks_between + int(round((1.0 - accuracy) * 28.0)) + randi_range(8, 18)
	else:
		_next_fire_tick = _tick + ticks_between

	var eye: Vector3 = global_position + Vector3(0.0, 1.22, 0.0)
	var dir := Vector3(-sin(_yaw) * cos(_pitch), sin(_pitch), -cos(_yaw) * cos(_pitch)).normalized()
	var spread: float = lerpf(0.055, 0.006, accuracy)
	dir = (dir + Vector3(randf_range(-spread, spread), randf_range(-spread, spread), randf_range(-spread, spread))).normalized()

	# Medieval Archer: fires gravity-arced ArrowProjectile
	if weapon_id == &"longbow" and world_root != null:
		var excl_b: Array[RID] = [get_rid()]
		excl_b.append_array(_hitbox_rids)
		var arc_dir: Vector3 = (dir + Vector3(0.0, 0.09, 0.0)).normalized()
		ARROW_SCRIPT.spawn(world_root, eye + arc_dir * 0.55, arc_dir, 42.0, 68.0, actor_id, display_name, team, excl_b)
		_next_fire_tick = _tick + 110 + randi_range(15, 40)
		return

	# Medieval Knight: close-range Broadsword cleave
	if weapon_id == &"sword":
		var excl_s: Array[RID] = [get_rid()]
		excl_s.append_array(_hitbox_rids)
		var q_s := PhysicsRayQueryParameters3D.create(eye, eye + dir * 3.1)
		q_s.collision_mask = SourceConstants.LAYER_PLAYER_HULL | SourceConstants.LAYER_HITBOX
		q_s.collide_with_areas = true
		q_s.collide_with_bodies = true
		q_s.exclude = excl_s
		var res_s: Dictionary = get_world_3d().direct_space_state.intersect_ray(q_s)
		if not res_s.is_empty():
			var col_s: Object = res_s.get("collider")
			if col_s != null and col_s.has_method(&"receive_hitbox_shot"):
				col_s.receive_hitbox_shot(48.0, 0.9, actor_id, display_name, team, &"sword")
			elif col_s != null and col_s.has_method(&"apply_hit_damage"):
				col_s.apply_hit_damage(42.0, 0.9, SourceConstants.HitGroup.CHEST, actor_id, display_name, team, &"sword")
		_next_fire_tick = _tick + 68 + randi_range(8, 22)
		return

	var end_pos: Vector3 = eye + dir * 70.0
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var excl: Array[RID] = [get_rid()]
	excl.append_array(_hitbox_rids)
	var cur_origin: Vector3 = eye
	var cur_dmg: float = wdata.damage
	var pen_left: int = wdata.penetration_count
	var penetrated: bool = false
	var final_pt: Vector3 = end_pos
	var final_n: Vector3 = Vector3.ZERO

	for _seg: int in range(pen_left + 1):
		var q := PhysicsRayQueryParameters3D.create(cur_origin, end_pos)
		q.collision_mask = SourceConstants.LAYER_WORLD | SourceConstants.LAYER_PLAYER_HULL | SourceConstants.LAYER_HITBOX | SourceConstants.LAYER_PROPS
		q.collide_with_areas = true
		q.collide_with_bodies = true
		q.exclude = excl
		var res: Dictionary = space.intersect_ray(q)
		if res.is_empty():
			final_pt = end_pos
			final_n = Vector3.ZERO
			break
		var hit_pt: Vector3 = res["position"]
		var hit_n: Vector3 = res.get("normal", Vector3.ZERO)
		final_pt = hit_pt
		final_n = hit_n
		var col: Object = res.get("collider")
		if col == null:
			break
		if col.has_method(&"receive_hitbox_shot"):
			col.receive_hitbox_shot(cur_dmg * 0.72, wdata.armor_ratio, actor_id, display_name, team, weapon_id, penetrated)
			break
		elif col.has_method(&"apply_hit_damage"):
			var hg: int = SourceConstants.HitGroup.HEAD if randf() < accuracy * 0.22 else SourceConstants.HitGroup.CHEST
			col.apply_hit_damage(cur_dmg * 0.65, wdata.armor_ratio, hg, actor_id, display_name, team, weapon_id, penetrated)
			break
		if world_root != null:
			BulletTracer.spawn_bullet_hole(col as Node3D if col is RigidBody3D else world_root, hit_pt, hit_n)
		if pen_left <= 0 or wdata.penetration_max_thickness_m <= 0.0:
			break
		var exit_info: Dictionary = WeaponSystem.trace_penetration_exit(
			space, col, hit_pt, dir, wdata.penetration_max_thickness_m, SourceConstants.LAYER_WORLD | SourceConstants.LAYER_PROPS
		)
		if not bool(exit_info.get("ok", false)):
			break
		var exit_pos: Vector3 = exit_info["exit_pos"]
		if world_root != null:
			BulletTracer.spawn_bullet_hole(col as Node3D if col is RigidBody3D else world_root, exit_pos, exit_info["exit_normal"])
		cur_dmg *= wdata.penetration_damage_retain
		penetrated = true
		pen_left -= 1
		cur_origin = exit_pos + dir * 0.03

	if world_root != null:
		var t_col: Color = Color(1.0, 0.45, 0.25) if team == SourceConstants.Team.TERRORIST else Color(0.45, 0.85, 1.0)
		BulletTracer.spawn(world_root, eye + dir * 0.45, final_pt, t_col, final_n)

func _compute_astar_path(nav_graph: Dictionary, start_pos: Vector3, goal_pos: Vector3) -> Array[Vector3]:
	if nav_graph.is_empty():
		return [goal_pos]
	var nodes: Dictionary = nav_graph.get("nodes", {})
	var edges: Dictionary = nav_graph.get("edges", {})
	if nodes.is_empty():
		return [goal_pos]

	var start_id: int = _nearest_node(nodes, start_pos)
	var goal_id: int = _nearest_node(nodes, goal_pos)
	if start_id == -1 or goal_id == -1:
		return [goal_pos]

	var open_set: Array[int] = [start_id]
	var came_from: Dictionary = {}
	var g_score: Dictionary = {start_id: 0.0}
	var f_score: Dictionary = {start_id: (nodes[start_id] as Vector3).distance_to(nodes[goal_id] as Vector3)}

	while not open_set.is_empty():
		var current: int = open_set[0]
		var best_f: float = f_score.get(current, 1e9)
		for nid: int in open_set:
			var nf: float = f_score.get(nid, 1e9)
			if nf < best_f:
				best_f = nf
				current = nid

		if current == goal_id:
			var out: Array[Vector3] = [goal_pos]
			var cur: int = current
			while came_from.has(cur):
				out.push_front(nodes[cur] as Vector3)
				cur = came_from[cur]
			return out

		open_set.erase(current)
		var neighbors: Array = edges.get(current, [])
		for nb: int in neighbors:
			var tentative_g: float = g_score.get(current, 1e9) + (nodes[current] as Vector3).distance_to(nodes[nb] as Vector3)
			if tentative_g < g_score.get(nb, 1e9):
				came_from[nb] = current
				g_score[nb] = tentative_g
				f_score[nb] = tentative_g + (nodes[nb] as Vector3).distance_to(nodes[goal_id] as Vector3)
				if not open_set.has(nb):
					open_set.append(nb)

	return [goal_pos]

func _nearest_node(nodes: Dictionary, pos: Vector3) -> int:
	var best_id: int = -1
	var best_d: float = 1e9
	for key: Variant in nodes.keys():
		var d: float = (nodes[key] as Vector3).distance_to(pos)
		if d < best_d:
			best_d = d
			best_id = int(key)
	return best_id

func _build_visuals_and_hitboxes() -> void:
	_visual_root = Node3D.new()
	add_child(_visual_root)

	_body_mat = StandardMaterial3D.new()
	_body_mat.albedo_color = _base_color
	_body_mat.roughness = 0.72

	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.16, 0.17, 0.20)
	dark_mat.roughness = 0.8

	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.84, 0.68, 0.56)
	skin_mat.roughness = 0.75

	_add_visual_box(Vector3(0.18, 0.55, 0.20), Vector3(-0.12, 0.28, 0.0), dark_mat)
	_add_visual_box(Vector3(0.18, 0.55, 0.20), Vector3(0.12, 0.28, 0.0), dark_mat)
	_add_visual_box(Vector3(0.44, 0.54, 0.26), Vector3(0.0, 0.84, 0.0), _body_mat)
	_add_visual_box(Vector3(0.24, 0.24, 0.24), Vector3(0.0, 1.24, 0.0), skin_mat)
	_add_visual_box(Vector3(0.26, 0.11, 0.26), Vector3(0.0, 1.33, 0.0), _body_mat)
	_add_visual_box(Vector3(0.06, 0.08, 0.58), Vector3(0.22, 0.94, -0.26), dark_mat)

	_nameplate = Label3D.new()
	_nameplate.text = display_name
	_nameplate.position = Vector3(0.0, 1.62, 0.0)
	_nameplate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_nameplate.modulate = Color(0.29, 0.87, 0.50)
	_nameplate.font_size = 28
	_nameplate.outline_size = 6
	add_child(_nameplate)

	_add_hitbox(SourceConstants.HitGroup.HEAD, Vector3(0.28, 0.28, 0.28), Vector3(0.0, 1.25, 0.0))
	_add_hitbox(SourceConstants.HitGroup.CHEST, Vector3(0.48, 0.34, 0.30), Vector3(0.0, 0.96, 0.0))
	_add_hitbox(SourceConstants.HitGroup.STOMACH, Vector3(0.44, 0.24, 0.28), Vector3(0.0, 0.68, 0.0))
	_add_hitbox(SourceConstants.HitGroup.LEGS, Vector3(0.44, 0.56, 0.28), Vector3(0.0, 0.28, 0.0))

func _add_visual_box(sz: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	mi.position = pos
	_visual_root.add_child(mi)

func _add_hitbox(group: int, sz: Vector3, pos: Vector3) -> void:
	var hz := HitboxZone.new()
	hz.hit_group = group
	hz.owner_actor = self
	hz.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	hz.add_child(cs)
	add_child(hz)
	_hitbox_rids.append(hz.get_rid())
