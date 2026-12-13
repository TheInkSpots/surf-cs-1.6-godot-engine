class_name PlayerController
extends CharacterBody3D

## First-person CS 1.6 Player Controller driven by SourceMovementSolver (100 Hz)
## with raw _unhandled_input mouse look (yaw/pitch floats), scroll-wheel bhop,
## WeaponSystem, ViewmodelRig, Velocity-PID Gravity Gun, and StrafeSync telemetry.

signal checkpoint_respawn_requested()

@onready var collision_shape: CollisionShape3D = %HullShape
@onready var head_pivot: Node3D = %HeadPivot
@onready var camera: Camera3D = %Camera3D
@onready var viewmodel: ViewmodelRig = %ViewmodelRig
@onready var weapon_system: WeaponSystem = %WeaponSystem
@onready var audio_player: AudioStreamPlayer = %AudioPlayer

var actor_id: int = 0
var display_name: String = "Player"
var team: int = SourceConstants.Team.TERRORIST
var is_alive: bool = true
var health: int = 100
var armor: int = 0
var has_helmet: bool = false
var has_defuse_kit: bool = false
var cash: int = EconomySystem.START_CASH
var kills: int = 0
var deaths: int = 0

# --- Look & Input State ---
var yaw: float = 0.0
var pitch: float = 0.0
var mouse_sensitivity: float = 0.0022
var base_fov: float = 90.0
var _target_fov: float = 90.0
var _scroll_jump_queued: bool = false
var _fire_just_pressed: bool = false
var _input_locked: bool = false

# --- Physics Solver & World Context ---
var solver: SourceMovementSolver = SourceMovementSolver.new()
var world_root: Node3D = null
var in_buy_zone: bool = true
var in_bomb_site: StringName = &""
var is_c4_planted_ref: bool = false
var planted_c4_pos_ref: Vector3 = Vector3.ZERO
var spawn_protected_ref: bool = false
var buy_time_left_ref: float = 25.0

# --- Gravity Gun PID Carry State ---
var _held_prop: RigidBody3D = null

# --- Strafe Sync Telemetry ---
var _strafe_good_ticks: int = 0
var _strafe_total_ticks: int = 0
var _last_yaw_for_sync: float = 0.0
var _hud_sync_accum: float = 0.0

func _ready() -> void:
	collision_layer = SourceConstants.LAYER_PLAYER_HULL
	collision_mask = SourceConstants.LAYER_WORLD | SourceConstants.LAYER_PLAYER_HULL

	# Duplicate BoxShape3D so resizing duck hull never mutates shared resource
	var box := BoxShape3D.new()
	var w_m: float = SourceConstants.hu_to_m(SourceConstants.HULL_WIDTH_HU)
	var h_m: float = SourceConstants.hu_to_m(SourceConstants.HULL_STAND_HEIGHT_HU)
	box.size = Vector3(w_m, h_m, w_m)
	collision_shape.shape = box
	collision_shape.position = Vector3(0.0, h_m * 0.5, 0.0)

	head_pivot.position = Vector3(0.0, SourceConstants.hu_to_m(SourceConstants.EYE_STAND_HEIGHT_HU), 0.0)
	camera.fov = base_fov
	camera.near = 0.05
	camera.far = 600.0

	weapon_system.owner_id = actor_id
	weapon_system.owner_name = display_name
	weapon_system.exclude_rids = [get_rid()]
	weapon_system.recoil_kick_requested.connect(_on_recoil_kick)
	weapon_system.fov_override_changed.connect(_on_fov_override)
	weapon_system.sfx_requested.connect(play_sfx)

	_sync_viewmodel()

func set_input_locked(locked: bool) -> void:
	_input_locked = locked
	if locked:
		_release_held_prop()

func spawn_at(pos: Vector3, start_yaw: float, new_team: int, give_c4: bool, reset_health: bool = true) -> void:
	team = new_team
	global_position = pos
	yaw = start_yaw
	pitch = 0.0
	_last_yaw_for_sync = start_yaw
	solver.reset_state(start_yaw)
	_release_held_prop()

	if reset_health:
		is_alive = true
		health = 100

	# Restore standing hull
	var box := collision_shape.shape as BoxShape3D
	if box != null:
		var h_m: float = SourceConstants.hu_to_m(SourceConstants.HULL_STAND_HEIGHT_HU)
		box.size.y = h_m
		collision_shape.position.y = h_m * 0.5

	weapon_system.owner_team = team
	if not weapon_system.slots.has(WeaponData.Slot.SECONDARY):
		weapon_system.reset_loadout(team, give_c4)
	elif give_c4 and team == SourceConstants.Team.TERRORIST:
		weapon_system.slots[WeaponData.Slot.BOMB] = &"c4"
		weapon_system.ammo_state[&"c4"] = {"clip": 1, "reserve": 0}
	elif not give_c4:
		weapon_system.slots.erase(WeaponData.Slot.BOMB)

	_apply_camera_rotation()
	_sync_viewmodel()
	emit_vitals()

func _unhandled_input(event: InputEvent) -> void:
	if _input_locked or not is_alive:
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm := event as InputEventMouseMotion
		yaw -= mm.relative.x * mouse_sensitivity
		pitch -= mm.relative.y * mouse_sensitivity
		pitch = clampf(pitch, -PI * 0.495, PI * 0.495)
		_apply_camera_rotation()
		viewmodel.add_look_sway(mm.relative)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN or mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				_scroll_jump_queued = true
			elif mb.button_index == MOUSE_BUTTON_LEFT:
				if weapon_system.active_weapon != null and weapon_system.active_weapon.fire_kind == WeaponData.FireKind.GRAVGUN:
					_gravgun_punt()
				else:
					_fire_just_pressed = true
			elif mb.button_index == MOUSE_BUTTON_RIGHT:
				if weapon_system.active_weapon != null and weapon_system.active_weapon.fire_kind == WeaponData.FireKind.GRAVGUN:
					_gravgun_toggle_hold()
				else:
					weapon_system.toggle_secondary_action()
					_sync_viewmodel()
	elif event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			match ke.physical_keycode:
				KEY_1:
					_equip_slot(WeaponData.Slot.PRIMARY)
				KEY_2:
					_equip_slot(WeaponData.Slot.SECONDARY)
				KEY_3:
					_equip_slot(WeaponData.Slot.MELEE)
				KEY_4:
					_equip_slot(WeaponData.Slot.UTILITY)
				KEY_5:
					_equip_slot(WeaponData.Slot.GRENADE)
				KEY_6:
					_equip_slot(WeaponData.Slot.BOMB)
				KEY_R:
					weapon_system.start_reload()
				KEY_B:
					if ke.shift_pressed:
						checkpoint_respawn_requested.emit()

func _physics_process(delta: float) -> void:
	if not is_alive:
		return

	var forward_move: float = 0.0
	var side_move: float = 0.0
	var jump_pressed: bool = false
	var jump_just: bool = _scroll_jump_queued
	var duck_held: bool = false
	var walk_held: bool = false
	var fire_held: bool = false
	var use_held: bool = false

	if not _input_locked:
		forward_move = Input.get_axis(&"move_back", &"move_forward")
		side_move = Input.get_axis(&"move_left", &"move_right")
		jump_pressed = Input.is_action_pressed(&"jump")
		jump_just = jump_just or Input.is_action_just_pressed(&"jump")
		duck_held = Input.is_action_pressed(&"duck")
		walk_held = Input.is_action_pressed(&"walk")
		fire_held = Input.is_action_pressed(&"fire_primary")
		use_held = Input.is_action_pressed(&"use_action")

	_scroll_jump_queued = false

	# 1. Step Source + Rapier hybrid CGameMovement solver
	solver.step_movement(
		self,
		collision_shape,
		yaw,
		forward_move,
		side_move,
		weapon_system.get_max_speed_hu(),
		jump_pressed,
		jump_just,
		duck_held,
		walk_held,
		delta
	)

	# 2. Smooth eye height transition between standing (64u) and ducking (46u)
	var target_eye_hu: float = SourceConstants.EYE_DUCK_HEIGHT_HU if solver.is_ducking else SourceConstants.EYE_STAND_HEIGHT_HU
	var target_eye_m: float = SourceConstants.hu_to_m(target_eye_hu)
	head_pivot.position.y = lerpf(head_pivot.position.y, target_eye_m, minf(delta * 18.0, 1.0))

	# 3. Step Gravity Gun Velocity-PID hold if active
	_step_gravgun_hold()

	# 4. Step WeaponSystem hitscan / recoil / C4 / HE grenade
	weapon_system.step_weapons(
		delta,
		camera,
		world_root,
		viewmodel,
		solver.get_horizontal_speed_hu(),
		solver.on_ground,
		fire_held,
		_fire_just_pressed,
		use_held,
		in_bomb_site,
		planted_c4_pos_ref,
		is_c4_planted_ref,
		has_defuse_kit,
		global_position
	)
	_fire_just_pressed = false

	# 5. Update rolling air-strafe sync metric
	_update_strafe_sync(side_move)

	# 6. Smooth camera FOV & viewmodel bob/sway
	camera.fov = lerpf(camera.fov, _target_fov, minf(delta * 18.0, 1.0))
	viewmodel.update_visuals(
		delta,
		solver.get_horizontal_speed_hu(),
		solver.on_ground,
		weapon_system.is_reloading(),
		weapon_system.is_scoped()
	)

	_hud_sync_accum += delta
	if _hud_sync_accum >= 0.05:
		_hud_sync_accum = 0.0
		emit_vitals()

func apply_hit_damage(
	base_damage: float,
	armor_ratio: float,
	hit_group: int,
	attacker_id: int,
	attacker_name: String,
	attacker_team: int,
	weapon_id: StringName
) -> Dictionary:
	if not is_alive or spawn_protected_ref:
		return {"hit": false, "headshot": false, "killed": false}
	if attacker_team == team and attacker_id != actor_id:
		return {"hit": false, "headshot": false, "killed": false}

	var dmg: float = base_damage * SourceConstants.hitgroup_multiplier(hit_group)
	var is_hs: bool = hit_group == SourceConstants.HitGroup.HEAD
	var armored_zone: bool = (hit_group == SourceConstants.HitGroup.CHEST or hit_group == SourceConstants.HitGroup.STOMACH or (is_hs and has_helmet))

	if armor > 0 and armored_zone:
		var new_dmg: float = dmg * armor_ratio
		var armor_loss: int = int(ceil((dmg - new_dmg) * 0.5))
		armor = maxi(armor - armor_loss, 0)
		dmg = new_dmg

	health = maxi(health - int(round(dmg)), 0)
	var killed: bool = health <= 0
	if killed:
		is_alive = false
		deaths += 1
		_release_held_prop()
		EventBus.actor_killed.emit(attacker_id, attacker_name, actor_id, display_name, weapon_id, is_hs)
	emit_vitals()
	return {"hit": true, "headshot": is_hs, "killed": killed}

func apply_blast_damage(
	dmg: float,
	knockback_hu: Vector3,
	attacker_id: int,
	attacker_name: String,
	attacker_team: int,
	weapon_id: StringName
) -> void:
	solver.velocity_hu += knockback_hu
	solver.on_ground = false
	apply_hit_damage(dmg, 0.6, SourceConstants.HitGroup.CHEST, attacker_id, attacker_name, attacker_team, weapon_id)

func emit_vitals() -> void:
	EventBus.player_vitals_changed.emit(
		health,
		armor,
		has_helmet,
		has_defuse_kit,
		cash,
		in_buy_zone,
		buy_time_left_ref
	)

func play_sfx(sfx_id: StringName) -> void:
	if audio_player == null:
		return
	audio_player.stream = ProceduralAudio.get_sfx(sfx_id)
	audio_player.play()

func get_strafe_sync_percent() -> float:
	if _strafe_total_ticks <= 0:
		return 0.0
	return (float(_strafe_good_ticks) / float(_strafe_total_ticks)) * 100.0

func _equip_slot(slot_num: int) -> void:
	if weapon_system.equip_slot(slot_num):
		if slot_num != WeaponData.Slot.UTILITY:
			_release_held_prop()
		_sync_viewmodel()

func _sync_viewmodel() -> void:
	if viewmodel != null and weapon_system.active_weapon != null:
		viewmodel.set_weapon(weapon_system.active_weapon, weapon_system.silenced)

func _apply_camera_rotation() -> void:
	head_pivot.transform.basis = Basis()
	head_pivot.rotate_object_local(Vector3.UP, yaw)
	head_pivot.rotate_object_local(Vector3.RIGHT, pitch)

func _on_recoil_kick(pitch_deg: float, yaw_deg: float) -> void:
	pitch = clampf(pitch + deg_to_rad(pitch_deg), -PI * 0.495, PI * 0.495)
	yaw -= deg_to_rad(yaw_deg)
	_apply_camera_rotation()

func _on_fov_override(fov: float) -> void:
	_target_fov = base_fov if is_equal_approx(fov, 90.0) else fov

func _gravgun_toggle_hold() -> void:
	if _held_prop != null:
		_release_held_prop()
		return
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var origin: Vector3 = camera.global_position
	var end_pos: Vector3 = origin + (-camera.global_transform.basis.z) * 10.0
	var q := PhysicsRayQueryParameters3D.create(origin, end_pos)
	q.collision_mask = SourceConstants.LAYER_PROPS
	var res: Dictionary = space.intersect_ray(q)
	if not res.is_empty() and res["collider"] is RigidBody3D:
		_held_prop = res["collider"] as RigidBody3D
		_held_prop.gravity_scale = 0.0

func _gravgun_punt() -> void:
	var forward: Vector3 = -camera.global_transform.basis.z
	if _held_prop != null:
		var prop: RigidBody3D = _held_prop
		_release_held_prop()
		prop.apply_central_impulse(forward * 22.0 + Vector3.UP * 3.5)
		play_sfx(&"shot_shotgun")
		return
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var origin: Vector3 = camera.global_position
	var q := PhysicsRayQueryParameters3D.create(origin, origin + forward * 8.0)
	q.collision_mask = SourceConstants.LAYER_PROPS
	var res: Dictionary = space.intersect_ray(q)
	if not res.is_empty() and res["collider"] is RigidBody3D:
		(res["collider"] as RigidBody3D).apply_central_impulse(forward * 20.0 + Vector3.UP * 3.0)
		play_sfx(&"shot_shotgun")

func _step_gravgun_hold() -> void:
	if _held_prop == null or not is_instance_valid(_held_prop):
		_held_prop = null
		return
	var target_pos: Vector3 = camera.global_position + (-camera.global_transform.basis.z) * 2.4
	_held_prop.linear_velocity = VPhysicsHelpers.compute_pid_hold_velocity(
		_held_prop.global_position,
		target_pos,
		_held_prop.linear_velocity,
		18.0,
		2.8,
		18.0
	)
	_held_prop.angular_velocity *= 0.85

func _release_held_prop() -> void:
	if _held_prop != null and is_instance_valid(_held_prop):
		_held_prop.gravity_scale = 1.0
	_held_prop = null

func _update_strafe_sync(side_move: float) -> void:
	var dyaw: float = wrapf(yaw - _last_yaw_for_sync, -PI, PI)
	_last_yaw_for_sync = yaw
	if solver.on_ground:
		_strafe_good_ticks = 0
		_strafe_total_ticks = 0
		return
	if absf(dyaw) > 0.0004 and absf(side_move) > 0.1:
		_strafe_total_ticks = mini(_strafe_total_ticks + 1, 200)
		# Turning left (dyaw > 0) matches A (side_move < 0); turning right (dyaw < 0) matches D (side_move > 0)
		if (dyaw > 0.0 and side_move < 0.0) or (dyaw < 0.0 and side_move > 0.0):
			_strafe_good_ticks = mini(_strafe_good_ticks + 1, _strafe_total_ticks)
