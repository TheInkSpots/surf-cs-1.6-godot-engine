class_name BotController
extends CharacterBody3D

## PODBot / ZBot-style CS 1.6 AI Actor with:
## - 4-zone segmented HitboxZone Area3Ds (Head 4x, Chest 1x, Stomach 1.25x, Legs 0.75x)
## - Articulated procedural T/CT visual rig with hit-flash & green teammate nameplate
## - 5-state FSM (PATROL, ADVANCE_SITE, ENGAGE, PLANT_DEFUSE, RETREAT)
## - A* waypoint routing over map NavGraph + accuracy-scaled direct_space_state shooting

enum BotState {
	PATROL = 0,
	ADVANCE_SITE = 1,
	ENGAGE = 2,
	PLANT_DEFUSE = 3,
	RETREAT = 4,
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
var deaths: int = 0
var accuracy: float = 0.55 ## 0.0..1.0 scaled aim cone
var weapon_id: StringName = &"m4a1"
var spawn_protected_ref: bool = false

var _state: int = BotState.ADVANCE_SITE
var _solver: SourceMovementSolver = SourceMovementSolver.new()
var _yaw: float = 0.0
var _path: Array[Vector3] = []
var _path_index: int = 0
var _fire_cooldown: float = 0.0
var _think_timer: float = 0.0
var _hit_flash_timer: float = 0.0

var _hull_shape: CollisionShape3D
var _visual_root: Node3D
var _body_mat: StandardMaterial3D
var _base_color: Color = Color(0.2, 0.35, 0.65)
var _nameplate: Label3D
var _hitbox_rids: Array[RID] = []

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

func setup_bot(id: int, bot_name: String, new_team: int, bot_accuracy: float, player_team: int) -> void:
	actor_id = id
	display_name = bot_name
	team = new_team
	accuracy = clampf(bot_accuracy, 0.05, 1.0)
	weapon_id = &"ak47" if team == SourceConstants.Team.TERRORIST else &"m4a1"
	_base_color = Color(0.76, 0.32, 0.22) if team == SourceConstants.Team.TERRORIST else Color(0.22, 0.42, 0.78)
	if _body_mat != null:
		_body_mat.albedo_color = _base_color
	if _nameplate != null:
		_nameplate.text = display_name
		_nameplate.visible = (team == player_team)

func respawn_at(pos: Vector3, start_yaw: float) -> void:
	global_position = pos
	_yaw = start_yaw
	is_alive = true
	health = 100
	armor = 100
	has_helmet = true
	_state = BotState.ADVANCE_SITE
	_path.clear()
	_path_index = 0
	_solver.reset_state(start_yaw)
	visible = true
	collision_layer = SourceConstants.LAYER_PLAYER_HULL
	for child: Node in get_children():
		if child is HitboxZone:
			(child as HitboxZone).monitorable = true

func step_ai(dt: float, enemies: Array[Node3D], nav_graph: Dictionary, objective_pos: Vector3) -> void:
	if not is_alive:
		return

	if _hit_flash_timer > 0.0:
		_hit_flash_timer -= dt
		if _hit_flash_timer <= 0.0 and _body_mat != null:
			_body_mat.emission_enabled = false

	_fire_cooldown = maxf(_fire_cooldown - dt, 0.0)
	_think_timer -= dt

	var target: Node3D = _find_visible_enemy(enemies)
	var forward_move: float = 0.0
	var side_move: float = 0.0

	if target != null:
		_state = BotState.ENGAGE
		var to_target: Vector3 = target.global_position - global_position
		var dist: float = to_target.length()
		_yaw = atan2(-to_target.x, -to_target.z)
		if dist > 10.0:
			forward_move = 0.85
		elif dist < 5.0:
			forward_move = -0.5
		side_move = sin(Time.get_ticks_msec() * 0.004 + float(actor_id)) * 0.65
		if _fire_cooldown <= 0.0 and not spawn_protected_ref:
			_fire_at_target(target)
	else:
		_state = BotState.ADVANCE_SITE
		if _think_timer <= 0.0 or _path_index >= _path.size():
			_think_timer = 1.4 + randf() * 0.6
			_path = _compute_astar_path(nav_graph, global_position, objective_pos)
			_path_index = 0

		if _path_index < _path.size():
			var wp: Vector3 = _path[_path_index]
			var to_wp := Vector3(wp.x - global_position.x, 0.0, wp.z - global_position.z)
			if to_wp.length() < 1.2:
				_path_index += 1
			else:
				_yaw = atan2(-to_wp.x, -to_wp.z)
				forward_move = 1.0

	var wdata: WeaponData = WeaponCatalog.get_weapon(weapon_id)
	_solver.step_movement(
		self,
		_hull_shape,
		_yaw,
		forward_move,
		side_move,
		wdata.max_speed_hu * 0.82,
		false,
		false,
		false,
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
	w_id: StringName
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

	health = maxi(health - int(round(dmg)), 0)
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
		EventBus.actor_killed.emit(attacker_id, attacker_name, actor_id, display_name, w_id, is_hs)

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
	apply_hit_damage(dmg, 0.6, SourceConstants.HitGroup.CHEST, attacker_id, attacker_name, attacker_team, w_id)

func _find_visible_enemy(enemies: Array[Node3D]) -> Node3D:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var eye: Vector3 = global_position + Vector3(0.0, 1.22, 0.0)
	var best: Node3D = null
	var best_dist: float = 48.0

	for e: Node3D in enemies:
		if e == null or not is_instance_valid(e) or not e.get("is_alive"):
			continue
		var target_eye: Vector3 = e.global_position + Vector3(0.0, 1.1, 0.0)
		var dist: float = eye.distance_to(target_eye)
		if dist > best_dist:
			continue
		var q := PhysicsRayQueryParameters3D.create(eye, target_eye)
		q.collision_mask = SourceConstants.LAYER_WORLD
		q.exclude = [get_rid()]
		var res: Dictionary = space.intersect_ray(q)
		if res.is_empty():
			best_dist = dist
			best = e
	return best

func _fire_at_target(target: Node3D) -> void:
	var wdata: WeaponData = WeaponCatalog.get_weapon(weapon_id)
	_fire_cooldown = wdata.fire_interval * (2.6 - accuracy * 1.2)
	var eye: Vector3 = global_position + Vector3(0.0, 1.22, 0.0)
	var aim_pos: Vector3 = target.global_position + Vector3(0.0, 1.05, 0.0)
	var cone: float = lerpf(0.14, 0.025, accuracy)
	var dir: Vector3 = (aim_pos - eye).normalized()
	dir = (dir + Vector3(randf_range(-cone, cone), randf_range(-cone, cone), randf_range(-cone, cone))).normalized()

	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(eye, eye + dir * 60.0)
	q.collision_mask = SourceConstants.LAYER_WORLD | SourceConstants.LAYER_PLAYER_HULL | SourceConstants.LAYER_HITBOX
	q.collide_with_areas = true
	q.collide_with_bodies = true
	var excl: Array[RID] = [get_rid()]
	excl.append_array(_hitbox_rids)
	q.exclude = excl

	var res: Dictionary = space.intersect_ray(q)
	if res.is_empty():
		return
	var col: Object = res["collider"]
	if col != null:
		if col.has_method(&"receive_hitbox_shot"):
			col.receive_hitbox_shot(wdata.damage * 0.72, wdata.armor_ratio, actor_id, display_name, team, weapon_id)
		elif col.has_method(&"apply_hit_damage"):
			var hg: int = SourceConstants.HitGroup.HEAD if randf() < accuracy * 0.25 else SourceConstants.HitGroup.CHEST
			col.apply_hit_damage(wdata.damage * 0.65, wdata.armor_ratio, hg, actor_id, display_name, team, weapon_id)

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

	# Legs
	_add_visual_box(Vector3(0.18, 0.55, 0.20), Vector3(-0.12, 0.28, 0.0), dark_mat)
	_add_visual_box(Vector3(0.18, 0.55, 0.20), Vector3(0.12, 0.28, 0.0), dark_mat)
	# Torso
	_add_visual_box(Vector3(0.44, 0.54, 0.26), Vector3(0.0, 0.84, 0.0), _body_mat)
	# Head + helmet
	_add_visual_box(Vector3(0.24, 0.24, 0.24), Vector3(0.0, 1.24, 0.0), skin_mat)
	_add_visual_box(Vector3(0.26, 0.11, 0.26), Vector3(0.0, 1.33, 0.0), _body_mat)
	# Rifle silhouette
	_add_visual_box(Vector3(0.06, 0.08, 0.58), Vector3(0.22, 0.94, -0.26), dark_mat)

	# Overhead green teammate nameplate
	_nameplate = Label3D.new()
	_nameplate.text = display_name
	_nameplate.position = Vector3(0.0, 1.62, 0.0)
	_nameplate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_nameplate.modulate = Color(0.29, 0.87, 0.50)
	_nameplate.font_size = 28
	_nameplate.outline_size = 6
	add_child(_nameplate)

	# 4-Zone Hitbox Areas (Head, Chest, Stomach, Legs)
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
