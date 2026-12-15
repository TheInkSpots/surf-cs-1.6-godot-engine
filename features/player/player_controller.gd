class_name PlayerController
extends CharacterBody3D

## First-person CS 1.6 Player Controller driven by SourceMovementSolver (100 Hz)
## with raw _unhandled_input mouse look (yaw/pitch floats), scroll-wheel bhop,
## WeaponSystem, ViewmodelRig, fixed Velocity-PID Gravity Gun with beam,
## Ladder physics, Footstep audio, Vehicle driving & camera view toggle, and StrafeSync.

signal checkpoint_respawn_requested()
signal interact_requested()
signal damage_taken_flash()
signal weapon_drop_requested(drop_info: Dictionary, origin: Vector3, throw_vel: Vector3)

@onready var collision_shape: CollisionShape3D = %HullShape
@onready var head_pivot: Node3D = %HeadPivot
@onready var camera: Camera3D = %Camera3D
@onready var viewmodel: ViewmodelRig = %ViewmodelRig
@onready var weapon_system: WeaponSystem = %WeaponSystem
@onready var audio_player: AudioStreamPlayer = %AudioPlayer

var _step_audio: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_pool_idx: int = 0
var _step_alt: bool = false
var _grav_beam: MeshInstance3D
var _grav_beam_mat: StandardMaterial3D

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
var assists: int = 0
var deaths: int = 0
var damage_dealt: int = 0
var damage_taken_by: Dictionary = {}

# --- Look & Input State ---
var yaw: float = 0.0
var pitch: float = 0.0
var mouse_sensitivity: float = 0.0022
var base_fov: float = 90.0
var _target_fov: float = 90.0
var _scroll_jump_queued: bool = false
var _fire_just_pressed: bool = false
var _secondary_just_pressed: bool = false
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
var footstep_sfx_id: StringName = &"step_concrete"
var water_level_ref: int = 0
var water_surface_y_ref: float = 0.0
var _prev_water_level: int = 0

# --- Ladder Context (populated by main.gd swept triggers) ---
var in_ladder_volume: bool = false
var active_ladder_normal: Vector3 = Vector3.FORWARD
var active_ladder_speed: float = 200.0
var active_ladder_top_y: float = 99999.0
var _ladder_jump_cooldown: float = 0.0
var _stair_smooth_y: float = 0.0
var _land_dip_y: float = 0.0
var _swim_roll_phase: float = 0.0
var _shield_charge_timer: float = 0.0

# --- Vehicle Driving State ---
var active_vehicle: BuggyVehicle = null

# --- Gravity Gun Carry State (Fixed: masked hull collision + wall-aware hold + smooth vel tracking) ---
var _held_prop: RigidBody3D = null
var _held_prop_saved_mask: int = 0
var _held_prop_saved_grav: float = 1.0

# --- Footstep & Landing Telemetry ---
var _step_dist_accum_m: float = 0.0
var _was_on_ground: bool = false
var _prev_vel_y_hu: float = 0.0

# --- Strafe Sync Telemetry ---
var _strafe_good_ticks: int = 0
var _strafe_total_ticks: int = 0
var _last_yaw_for_sync: float = 0.0
var _hud_sync_accum: float = 0.0

func _ready() -> void:
	collision_layer = SourceConstants.LAYER_PLAYER_HULL
	collision_mask = SourceConstants.LAYER_WORLD | SourceConstants.LAYER_PLAYER_HULL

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

	_step_audio = AudioStreamPlayer.new()
	_step_audio.volume_db = -14.5
	add_child(_step_audio)

	for _i: int in range(6):
		var p := AudioStreamPlayer.new()
		p.volume_db = -5.5
		add_child(p)
		_sfx_pool.append(p)

	# Gravity Gun energy beam visual
	_grav_beam = MeshInstance3D.new()
	_grav_beam_mat = StandardMaterial3D.new()
	_grav_beam_mat.albedo_color = Color(1.0, 0.58, 0.15, 0.78)
	_grav_beam_mat.emission_enabled = true
	_grav_beam_mat.emission = Color(1.0, 0.52, 0.10)
	_grav_beam_mat.emission_energy_multiplier = 3.2
	_grav_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_grav_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var bm := BoxMesh.new()
	bm.size = Vector3(0.032, 0.032, 1.0)
	bm.material = _grav_beam_mat
	_grav_beam.mesh = bm
	_grav_beam.visible = false
	_grav_beam.top_level = true
	add_child(_grav_beam)

	weapon_system.owner_id = actor_id
	weapon_system.owner_name = display_name
	weapon_system.exclude_rids = [get_rid()]
	weapon_system.recoil_kick_requested.connect(_on_recoil_kick)
	weapon_system.fov_override_changed.connect(_on_fov_override)
	weapon_system.sfx_requested.connect(play_sfx)
	weapon_system.shield_charge_requested.connect(_on_shield_charge_requested)
	EventBus.player_weapon_changed.connect(_on_weapon_changed_sync)

	_sync_viewmodel()

func set_input_locked(locked: bool) -> void:
	_input_locked = locked
	if locked:
		_release_held_prop()

func enter_vehicle(vehicle: BuggyVehicle) -> void:
	if vehicle == null:
		return
	_release_held_prop()
	active_vehicle = vehicle
	active_vehicle.set_occupied(true)
	camera.current = false
	viewmodel.visible = false
	collision_layer = 0
	collision_mask = 0
	EventBus.toast_requested.emit("Driving Buggy — [WASD] Drive  [Space] Drift  [V] Switch Camera  [E] Exit", Color(1.0, 0.85, 0.3))

func exit_vehicle() -> void:
	if active_vehicle == null:
		return
	var exit_pos: Vector3 = active_vehicle.get_exit_position()
	active_vehicle.set_occupied(false)
	active_vehicle = null
	global_position = exit_pos
	solver.velocity_hu = Vector3.ZERO
	collision_layer = SourceConstants.LAYER_PLAYER_HULL
	collision_mask = SourceConstants.LAYER_WORLD | SourceConstants.LAYER_PLAYER_HULL
	camera.current = true
	viewmodel.visible = true
	_sync_viewmodel()

func spawn_at(pos: Vector3, start_yaw: float, new_team: int, give_c4: bool, reset_health: bool = true) -> void:
	if active_vehicle != null:
		exit_vehicle()
	team = new_team
	global_position = pos
	yaw = start_yaw
	pitch = 0.0
	_last_yaw_for_sync = start_yaw
	_step_dist_accum_m = 0.0
	_was_on_ground = false
	_ladder_jump_cooldown = 0.0
	solver.reset_state(start_yaw)
	_release_held_prop()

	if reset_health:
		is_alive = true
		health = 100
		damage_taken_by.clear()
		_prev_water_level = 0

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

	camera.current = true
	_apply_camera_rotation()
	_sync_viewmodel()
	emit_vitals()

func _unhandled_input(event: InputEvent) -> void:
	if _input_locked or not is_alive:
		return

	if active_vehicle != null:
		if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			active_vehicle.add_mouse_orbit((event as InputEventMouseMotion).relative.x)
		elif event is InputEventKey:
			var ke_v := event as InputEventKey
			if ke_v.pressed and not ke_v.echo:
				if ke_v.physical_keycode == KEY_E:
					exit_vehicle()
				elif ke_v.physical_keycode == KEY_V or ke_v.physical_keycode == KEY_C:
					var mode_name: String = active_vehicle.toggle_camera_view()
					EventBus.toast_requested.emit("Vehicle Camera: %s" % mode_name, Color(0.4, 0.92, 1.0))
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
			# On macOS, Cocoa maps Ctrl+LeftClick to MOUSE_BUTTON_RIGHT with ctrl_pressed=true
			var is_mac_ctrl_lmb: bool = OS.get_name() == "macOS" and mb.button_index == MOUSE_BUTTON_RIGHT and mb.ctrl_pressed
			if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN or mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				_scroll_jump_queued = true
			elif mb.button_index == MOUSE_BUTTON_LEFT or is_mac_ctrl_lmb:
				if weapon_system.active_weapon != null and weapon_system.active_weapon.fire_kind == WeaponData.FireKind.GRAVGUN:
					_gravgun_punt()
				else:
					_fire_just_pressed = true
			elif mb.button_index == MOUSE_BUTTON_RIGHT:
				if weapon_system.active_weapon != null and weapon_system.active_weapon.fire_kind == WeaponData.FireKind.GRAVGUN:
					_gravgun_toggle_hold()
				elif weapon_system.active_weapon != null and (weapon_system.active_weapon.fire_kind == WeaponData.FireKind.MELEE or weapon_system.active_weapon.fire_kind == WeaponData.FireKind.SHIELD):
					_secondary_just_pressed = true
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
				KEY_G:
					var dropped: Dictionary = weapon_system.drop_active_weapon()
					if not dropped.is_empty():
						var fwd_d: Vector3 = -camera.global_transform.basis.z
						var drop_origin: Vector3 = camera.global_position + fwd_d * 0.65 - Vector3(0.0, 0.12, 0.0)
						var drop_vel: Vector3 = fwd_d * 6.5 + Vector3.UP * 2.2
						weapon_drop_requested.emit(dropped, drop_origin, drop_vel)
						_sync_viewmodel()
				KEY_E:
					interact_requested.emit()
				KEY_B:
					if ke.shift_pressed:
						checkpoint_respawn_requested.emit()

func _physics_process(delta: float) -> void:
	if not is_alive:
		return

	if active_vehicle != null:
		global_position = active_vehicle.global_position
		_grav_beam.visible = false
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
		# Combine InputMap actions with physical key polling so holding Ctrl (Crouch) never
		# blocks WASD movement, jumping, shooting, grenades, or C4 on macOS/desktop.
		var fwd_pos: float = 1.0 if (Input.is_action_pressed(&"move_forward") or Input.is_physical_key_pressed(KEY_W)) else 0.0
		var fwd_neg: float = 1.0 if (Input.is_action_pressed(&"move_back") or Input.is_physical_key_pressed(KEY_S)) else 0.0
		var side_pos: float = 1.0 if (Input.is_action_pressed(&"move_right") or Input.is_physical_key_pressed(KEY_D)) else 0.0
		var side_neg: float = 1.0 if (Input.is_action_pressed(&"move_left") or Input.is_physical_key_pressed(KEY_A)) else 0.0
		forward_move = fwd_pos - fwd_neg
		side_move = side_pos - side_neg
		jump_pressed = Input.is_action_pressed(&"jump") or Input.is_physical_key_pressed(KEY_SPACE)
		jump_just = jump_just or Input.is_action_just_pressed(&"jump")
		duck_held = Input.is_action_pressed(&"duck") or Input.is_physical_key_pressed(KEY_CTRL)
		walk_held = Input.is_action_pressed(&"walk") or Input.is_physical_key_pressed(KEY_SHIFT)
		var mac_ctrl_lmb_held: bool = OS.get_name() == "macOS" and duck_held and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
		fire_held = Input.is_action_pressed(&"fire_primary") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or mac_ctrl_lmb_held
		use_held = Input.is_action_pressed(&"use_action") or Input.is_physical_key_pressed(KEY_E)

	_scroll_jump_queued = false
	if _ladder_jump_cooldown > 0.0:
		_ladder_jump_cooldown = maxf(_ladder_jump_cooldown - delta, 0.0)
	if _shield_charge_timer > 0.0:
		_shield_charge_timer = maxf(_shield_charge_timer - delta, 0.0)
		var ch_fwd: Vector3 = SourceMovementSolver.horizontal_basis_from_yaw(yaw)[0]
		solver.velocity_hu.x = ch_fwd.x * 650.0
		solver.velocity_hu.z = ch_fwd.z * 650.0
		# Shield bash check on enemies directly in front
		var sp_c: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
		var q_c := PhysicsRayQueryParameters3D.create(global_position + Vector3(0.0, 0.9, 0.0), global_position + Vector3(0.0, 0.9, 0.0) + ch_fwd * 1.45)
		q_c.exclude = [get_rid()]
		q_c.collision_mask = SourceConstants.LAYER_HITBOX
		q_c.collide_with_areas = true
		var bash_res: Dictionary = sp_c.intersect_ray(q_c)
		if not bash_res.is_empty() and bash_res["collider"].has_method(&"receive_hitbox_shot"):
			bash_res["collider"].receive_hitbox_shot(55.0, 0.9, actor_id, display_name, team, &"shield")
			play_sfx(&"knife_hit_flesh")
			_shield_charge_timer = 0.0

	# Freeze horizontal movement and jumping while actively planting C4 (crouching with Ctrl stays allowed)
	var planting_lock: bool = (
		weapon_system.is_planting()
		or (
			weapon_system.active_weapon != null
			and weapon_system.active_weapon.fire_kind == WeaponData.FireKind.BOMB
			and (fire_held or use_held)
			and in_bomb_site != &""
			and not is_c4_planted_ref
			and solver.on_ground
		)
	)
	if planting_lock:
		forward_move = 0.0
		side_move = 0.0
		jump_pressed = false
		jump_just = false
		solver.velocity_hu.x = 0.0
		solver.velocity_hu.z = 0.0

	# Water entry/exit splash SFX (no speed reduction — preserves surf momentum)
	if (water_level_ref >= 1 and _prev_water_level == 0) or (water_level_ref == 0 and _prev_water_level >= 2):
		play_sfx(&"water_splash")
	_prev_water_level = water_level_ref

	var pre_pos: Vector3 = global_position
	_prev_vel_y_hu = solver.velocity_hu.y

	# 1. Ladder vs Source Water vs Standard Source + Rapier CGameMovement
	var engage_ladder: bool = in_ladder_volume and _ladder_jump_cooldown <= 0.0
	# Never hijack movement when walking near the top of a ladder on the upper deck
	# unless the player is intentionally stepping outward onto the ladder drop-off
	if engage_ladder and not solver.on_ladder and solver.on_ground and global_position.y >= active_ladder_top_y - 0.18:
		var wish_check: Dictionary = SourceMovementSolver.compute_wish(yaw, forward_move, side_move, 1.0)
		var wdir: Vector3 = wish_check["dir"]
		if wdir.dot(active_ladder_normal) <= 0.35:
			engage_ladder = false

	if engage_ladder:
		var released_ladder: bool = solver.step_ladder_movement(
			self,
			yaw,
			pitch,
			forward_move,
			side_move,
			jump_just,
			active_ladder_normal,
			active_ladder_speed,
			delta,
			active_ladder_top_y
		)
		if released_ladder:
			_ladder_jump_cooldown = 0.28
	elif water_level_ref >= 2:
		solver.step_water_movement(
			self,
			collision_shape,
			yaw,
			pitch,
			forward_move,
			side_move,
			weapon_system.get_max_speed_hu(),
			jump_pressed,
			duck_held,
			water_level_ref,
			water_surface_y_ref,
			delta
		)
	else:
		solver.on_ladder = false
		solver.water_level = water_level_ref
		if water_level_ref == 1:
			if solver.try_water_surface_jump(jump_pressed, jump_just):
				play_sfx(&"water_splash")
		var move_cap: float = weapon_system.get_max_speed_hu()
		solver.step_movement(
			self,
			collision_shape,
			yaw,
			forward_move,
			side_move,
			move_cap,
			jump_pressed,
			jump_just,
			duck_held,
			walk_held,
			delta
		)

	# 2. Player Footstep, Ladder Rung & Landing Audio
	_step_footstep_audio(pre_pos, walk_held)

	# 3. Smooth eye height + Source SmoothViewOnStairs + landing impact dip + camera roll
	if solver.on_ground and not _was_on_ground and _prev_vel_y_hu < -180.0:
		_land_dip_y = clampf(_prev_vel_y_hu * 0.00028, -0.14, 0.0)
	_land_dip_y = lerpf(_land_dip_y, 0.0, minf(delta * 14.0, 1.0))

	var step_dy: float = global_position.y - pre_pos.y
	if solver.on_ground and absf(step_dy) > 0.015 and absf(step_dy) < 0.40:
		_stair_smooth_y = clampf(_stair_smooth_y - step_dy, -0.35, 0.35)
	_stair_smooth_y = lerpf(_stair_smooth_y, 0.0, minf(delta * 16.0, 1.0))
	var target_eye_hu: float = SourceConstants.EYE_DUCK_HEIGHT_HU if solver.is_ducking else SourceConstants.EYE_STAND_HEIGHT_HU
	var target_eye_m: float = SourceConstants.hu_to_m(target_eye_hu) + _stair_smooth_y + _land_dip_y
	head_pivot.position.y = lerpf(head_pivot.position.y, target_eye_m, minf(delta * 18.0, 1.0))

	# Local-space velocity projection (PlayerAnimBridge pattern) for smooth strafe/surf/swim camera roll
	var yaw_basis := Basis(Vector3.UP, yaw)
	var local_vel_hu: Vector3 = yaw_basis.inverse() * solver.velocity_hu
	var strafe_ratio: float = clampf(local_vel_hu.x / 250.0, -1.0, 1.0)
	var target_roll: float = 0.0
	if solver.on_surf_ramp and solver.last_surf_normal.length_squared() > 0.1:
		var right_xz: Vector3 = SourceMovementSolver.horizontal_basis_from_yaw(yaw)[1]
		target_roll = clampf(solver.last_surf_normal.dot(right_xz) * deg_to_rad(3.5), -0.07, 0.07)
	elif water_level_ref >= 2:
		_swim_roll_phase += delta * 2.4
		target_roll = sin(_swim_roll_phase) * deg_to_rad(2.0)
	elif solver.on_ground:
		target_roll = -deg_to_rad(1.2) * strafe_ratio
	camera.rotation.z = lerpf(camera.rotation.z, target_roll, minf(delta * 9.0, 1.0))

	# 4. Step Fixed Gravity Gun Carry & Energy Beam
	_step_gravgun_hold(delta)

	# 5. Step WeaponSystem hitscan / recoil / C4 / HE grenade / Knife stab
	weapon_system.step_weapons(
		delta,
		camera,
		world_root,
		viewmodel,
		solver.get_horizontal_speed_hu(),
		solver.on_ground,
		fire_held,
		_fire_just_pressed,
		_secondary_just_pressed,
		use_held,
		in_bomb_site,
		planted_c4_pos_ref,
		is_c4_planted_ref,
		has_defuse_kit,
		global_position
	)
	_fire_just_pressed = false
	_secondary_just_pressed = false

	# 6. Update rolling air-strafe sync metric
	_update_strafe_sync(side_move)

	# 7. Smooth camera FOV (with Shield Charge FOV punch) & layered viewmodel animation
	var desired_fov: float = _target_fov + (12.0 if _shield_charge_timer > 0.0 else 0.0)
	camera.fov = lerpf(camera.fov, desired_fov, minf(delta * 18.0, 1.0))
	viewmodel.update_visuals(
		delta,
		solver.get_horizontal_speed_hu(),
		solver.on_ground,
		weapon_system.is_reloading(),
		weapon_system.is_scoped(),
		weapon_system.get_reload_progress(),
		solver.velocity_hu.y,
		solver.is_ducking,
		solver.on_ladder,
		water_level_ref,
		_land_dip_y,
		_shield_charge_timer > 0.0
	)

	_hud_sync_accum += delta
	if _hud_sync_accum >= 0.05:
		_hud_sync_accum = 0.0
		emit_vitals()

func _step_footstep_audio(pre_pos: Vector3, walk_held: bool) -> void:
	# Landing impact sound
	if solver.on_ground and not _was_on_ground and _prev_vel_y_hu < -220.0:
		_play_step_sfx(&"jump_land", randf_range(0.90, 1.06))
		_step_dist_accum_m = 0.0
	_was_on_ground = solver.on_ground

	var moved_m: float = global_position.distance_to(pre_pos)
	if solver.on_ladder:
		_step_dist_accum_m += moved_m
		if _step_dist_accum_m >= 0.65:
			_step_dist_accum_m = 0.0
			_play_step_sfx(&"step_ladder", randf_range(0.92, 1.12))
	elif solver.on_ground and not solver.is_ducking and not walk_held and solver.get_horizontal_speed_hu() > 135.0:
		_step_dist_accum_m += moved_m
		if _step_dist_accum_m >= 1.55:
			_step_dist_accum_m = 0.0
			_step_alt = not _step_alt
			var step_id: StringName = footstep_sfx_id
			if _step_alt:
				if footstep_sfx_id == &"step_concrete":
					step_id = &"step_concrete_2"
				elif footstep_sfx_id == &"step_sand":
					step_id = &"step_sand_2"
			_play_step_sfx(step_id, randf_range(0.95, 1.08))

func _play_step_sfx(sfx_id: StringName, pitch_sc: float) -> void:
	if _step_audio == null:
		return
	_step_audio.stream = ProceduralAudio.get_sfx(sfx_id)
	_step_audio.pitch_scale = pitch_sc
	_step_audio.play()

func apply_hit_damage(
	base_damage: float,
	armor_ratio: float,
	hit_group: int,
	attacker_id: int,
	attacker_name: String,
	attacker_team: int,
	weapon_id: StringName,
	wallbang: bool = false
) -> Dictionary:
	if not is_alive or spawn_protected_ref:
		return {"hit": false, "headshot": false, "killed": false}
	if attacker_team == team and attacker_id != actor_id:
		return {"hit": false, "headshot": false, "killed": false}

	var dmg: float = base_damage * SourceConstants.hitgroup_multiplier(hit_group)
	if weapon_system.is_holding_shield() or _shield_charge_timer > 0.0:
		dmg *= 0.65
	var is_hs: bool = hit_group == SourceConstants.HitGroup.HEAD
	var armored_zone: bool = (hit_group == SourceConstants.HitGroup.CHEST or hit_group == SourceConstants.HitGroup.STOMACH or (is_hs and has_helmet))

	if armor > 0 and armored_zone:
		var new_dmg: float = dmg * armor_ratio
		var armor_loss: int = int(ceil((dmg - new_dmg) * 0.5))
		armor = maxi(armor - armor_loss, 0)
		dmg = new_dmg

	var actual_dmg: int = mini(health, int(round(dmg)))
	health = maxi(health - actual_dmg, 0)
	if actual_dmg > 0 and attacker_id != actor_id:
		var rec: Dictionary = damage_taken_by.get(attacker_id, {"name": attacker_name, "dmg": 0})
		rec["dmg"] = int(rec["dmg"]) + actual_dmg
		rec["name"] = attacker_name
		damage_taken_by[attacker_id] = rec
		EventBus.damage_dealt.emit(attacker_id, actor_id, actual_dmg)
	damage_taken_flash.emit()
	var killed: bool = health <= 0
	if killed:
		is_alive = false
		deaths += 1
		_release_held_prop()
		if active_vehicle != null:
			exit_vehicle()
		var summary: Dictionary = EventBus.summarize_damage_ledger(damage_taken_by, attacker_team, team)
		summary["wallbang"] = wallbang
		EventBus.actor_killed.emit(attacker_id, attacker_name, actor_id, display_name, weapon_id, is_hs, summary)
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
	if _sfx_pool.is_empty():
		if audio_player == null:
			return
		audio_player.stream = ProceduralAudio.get_sfx(sfx_id)
		audio_player.play()
		return
	var p: AudioStreamPlayer = _sfx_pool[_sfx_pool_idx]
	_sfx_pool_idx = (_sfx_pool_idx + 1) % _sfx_pool.size()
	p.stream = ProceduralAudio.get_sfx(sfx_id)
	var is_shot: bool = String(sfx_id).begins_with("shot_")
	var is_splash: bool = sfx_id == &"water_splash"
	p.pitch_scale = randf_range(0.96, 1.04) if is_shot else (randf_range(0.95, 1.12) if is_splash else 1.0)
	p.volume_db = -1.5 if is_shot else (-14.0 if is_splash else -6.0)
	p.play()

func _on_weapon_changed_sync(_wid: StringName, _dname: String, _clip: int, _res: int, _zoom: int, _sil: bool, _burst: bool) -> void:
	_sync_viewmodel()

func _on_shield_charge_requested() -> void:
	_shield_charge_timer = 1.10
	weapon_system.grant_charge_crit(2.0)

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
		viewmodel.set_weapon(weapon_system.active_weapon, weapon_system.silenced, weapon_system.has_shield())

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
	var end_pos: Vector3 = origin + (-camera.global_transform.basis.z) * 11.0
	var q := PhysicsRayQueryParameters3D.create(origin, end_pos)
	q.collision_mask = SourceConstants.LAYER_PROPS
	var res: Dictionary = space.intersect_ray(q)
	if not res.is_empty() and res["collider"] is RigidBody3D:
		var rb := res["collider"] as RigidBody3D
		if rb is BuggyVehicle:
			return
		_held_prop = rb
		_held_prop_saved_mask = rb.collision_mask
		_held_prop_saved_grav = rb.gravity_scale
		# Mask out player hull while held so prop never fights or launches the player
		rb.collision_mask = rb.collision_mask & (~SourceConstants.LAYER_PLAYER_HULL)
		rb.gravity_scale = 0.0
		rb.sleeping = false
		play_sfx(&"gravgun_grab")

func _gravgun_punt() -> void:
	var forward: Vector3 = -camera.global_transform.basis.z
	if _held_prop != null:
		var prop: RigidBody3D = _held_prop
		_release_held_prop()
		prop.linear_velocity = forward * 22.0 + Vector3.UP * 3.8
		play_sfx(&"shot_shotgun")
		return
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var origin: Vector3 = camera.global_position
	var q := PhysicsRayQueryParameters3D.create(origin, origin + forward * 9.0)
	q.collision_mask = SourceConstants.LAYER_PROPS
	var res: Dictionary = space.intersect_ray(q)
	if not res.is_empty() and res["collider"] is RigidBody3D:
		var rb := res["collider"] as RigidBody3D
		rb.apply_central_impulse(forward * clampf(rb.mass * 14.0, 120.0, 900.0) + Vector3.UP * 45.0)
		play_sfx(&"shot_shotgun")

func _step_gravgun_hold(_delta: float) -> void:
	if _held_prop == null or not is_instance_valid(_held_prop):
		_held_prop = null
		_grav_beam.visible = false
		return

	# Wall-aware hold point: stop smoothly before static world geometry
	var origin: Vector3 = camera.global_position
	var fwd: Vector3 = -camera.global_transform.basis.z
	var desired_dist: float = 2.5
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(origin, origin + fwd * (desired_dist + 0.55))
	q.collision_mask = SourceConstants.LAYER_WORLD
	var wall_res: Dictionary = space.intersect_ray(q)
	if not wall_res.is_empty():
		desired_dist = maxf(1.15, origin.distance_to(wall_res["position"]) - 0.55)

	var target_pos: Vector3 = origin + fwd * desired_dist
	if target_pos.distance_to(_held_prop.global_position) > 9.5:
		_release_held_prop()
		return

	_held_prop.linear_velocity = VPhysicsHelpers.compute_pid_hold_velocity(
		_held_prop.global_position,
		target_pos,
		_held_prop.linear_velocity,
		13.5,
		0.42,
		16.0
	)
	# Smoothly damp spin and gently align upright toward camera yaw
	var target_basis := Basis(Vector3.UP, yaw)
	var rot_diff: Quaternion = target_basis.get_rotation_quaternion() * _held_prop.global_transform.basis.get_rotation_quaternion().inverse()
	var axis: Vector3 = rot_diff.get_axis()
	var angle: float = rot_diff.get_angle()
	if angle > PI:
		angle -= TAU
	if axis.is_finite() and absf(angle) > 0.02:
		_held_prop.angular_velocity = _held_prop.angular_velocity.lerp(axis * clampf(angle * 6.0, -5.0, 5.0), 0.35)
	else:
		_held_prop.angular_velocity *= 0.72

	# Update Gravity Gun beam mesh
	var beam_start: Vector3 = origin + camera.global_transform.basis.x * 0.22 - camera.global_transform.basis.y * 0.16 + fwd * 0.45
	var beam_end: Vector3 = _held_prop.global_position
	var b_len: float = beam_start.distance_to(beam_end)
	if b_len > 0.05:
		_grav_beam.visible = true
		_grav_beam.global_position = (beam_start + beam_end) * 0.5
		var b_dir: Vector3 = (beam_end - beam_start) / b_len
		var up_ref: Vector3 = Vector3.UP if absf(b_dir.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
		_grav_beam.look_at(beam_end, up_ref)
		_grav_beam.scale = Vector3(1.0, 1.0, b_len)

func _release_held_prop() -> void:
	if _held_prop != null and is_instance_valid(_held_prop):
		_held_prop.collision_mask = _held_prop_saved_mask
		_held_prop.gravity_scale = _held_prop_saved_grav
	_held_prop = null
	if _grav_beam != null:
		_grav_beam.visible = false

func _update_strafe_sync(side_move: float) -> void:
	var dyaw: float = wrapf(yaw - _last_yaw_for_sync, -PI, PI)
	_last_yaw_for_sync = yaw
	if solver.on_ground or solver.on_ladder:
		_strafe_good_ticks = 0
		_strafe_total_ticks = 0
		return
	if absf(dyaw) > 0.0004 and absf(side_move) > 0.1:
		_strafe_total_ticks = mini(_strafe_total_ticks + 1, 200)
		if (dyaw > 0.0 and side_move < 0.0) or (dyaw < 0.0 and side_move > 0.0):
			_strafe_good_ticks = mini(_strafe_good_ticks + 1, _strafe_total_ticks)
