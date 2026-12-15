class_name WeaponSystem
extends Node

## Manages CS 1.6 player arsenal, ammo, reloading, post-raycast recoil kick,
## nodeless PhysicsDirectSpaceState3D hitscan, 4-zone hitboxes, HE grenades,
## silencer/burst/zoom toggles, and BombTarget C4 plant/defuse.

const ARROW_SCRIPT: GDScript = preload("res://features/weapons/arrow_projectile.gd")

signal recoil_kick_requested(pitch_deg: float, yaw_deg: float)
signal fov_override_changed(target_fov: float)
signal c4_planted(site: StringName, world_pos: Vector3)
signal c4_defused()
signal sfx_requested(sfx_id: StringName)
signal shot_fired_world(origin: Vector3, radius_hu: float)
signal prop_hit(rb: RigidBody3D, dmg: float, hit_pos: Vector3, impulse_dir: Vector3)
signal shield_charge_requested()
signal banner_buff_activated(duration_s: float)

var owner_id: int = 0
var owner_name: String = "Player"
var owner_team: int = SourceConstants.Team.TERRORIST
var exclude_rids: Array[RID] = []

# Slot -> weapon_id (StringName)
var slots: Dictionary = {}
var active_slot: int = WeaponData.Slot.SECONDARY
var active_weapon: WeaponData

# Per-weapon ammo state: weapon_id -> {"clip": int, "reserve": int}
var ammo_state: Dictionary = {}

var _fire_cooldown: float = 0.0
var _reload_timer: float = 0.0
var _spray_index: int = 0
var _spray_reset_timer: float = 0.0
var _burst_remaining: int = 0
var _burst_timer: float = 0.0

var silenced: bool = false
var burst_mode: bool = false
var zoom_level: int = 0
var medieval_mode: bool = false

# Medieval state (bow draw, shield charge cooldown, sword charge-crit, banner buff)
var _bow_charging: bool = false
var _bow_charge: float = 0.0
var _shield_charge_cd: float = 0.0
var _charge_crit_timer: float = 0.0
var _banner_cd: float = 0.0
var banner_buff_timer: float = 0.0

# C4 plant/defuse state
var _plant_progress: float = 0.0
var _defuse_progress: float = 0.0
const C4_PLANT_DURATION: float = 3.2

func _ready() -> void:
	reset_loadout(SourceConstants.Team.TERRORIST, false)

func reset_loadout(team: int, give_c4: bool, is_medieval: bool = false) -> void:
	owner_team = team
	medieval_mode = is_medieval
	slots.clear()
	ammo_state.clear()
	_bow_charging = false
	_bow_charge = 0.0
	_shield_charge_cd = 0.0
	_charge_crit_timer = 0.0
	_banner_cd = 0.0
	banner_buff_timer = 0.0

	if is_medieval:
		slots[WeaponData.Slot.PRIMARY] = &"longbow"
		slots[WeaponData.Slot.SECONDARY] = &"shield"
		slots[WeaponData.Slot.MELEE] = &"sword"
		slots[WeaponData.Slot.UTILITY] = &"banner"
		_init_ammo(&"longbow")
		_init_ammo(&"banner")
		equip_slot(WeaponData.Slot.MELEE)
		return

	slots[WeaponData.Slot.MELEE] = &"knife"
	slots[WeaponData.Slot.UTILITY] = &"gravgun"
	slots[WeaponData.Slot.GRENADE] = &"hegrenade"
	_init_ammo(&"hegrenade")

	var starter_pistol: StringName = &"glock" if team == SourceConstants.Team.TERRORIST else &"usp"
	slots[WeaponData.Slot.SECONDARY] = starter_pistol
	_init_ammo(starter_pistol)

	if give_c4 and team == SourceConstants.Team.TERRORIST:
		slots[WeaponData.Slot.BOMB] = &"c4"
		_init_ammo(&"c4")

	equip_slot(WeaponData.Slot.SECONDARY)

func give_weapon(weapon_id: StringName, auto_equip: bool = true) -> void:
	var data: WeaponData = WeaponCatalog.get_weapon(weapon_id)
	slots[data.slot] = weapon_id
	_init_ammo(weapon_id)
	if auto_equip:
		equip_slot(data.slot)
	else:
		_emit_weapon_hud()

func equip_slot(slot_num: int) -> bool:
	if not slots.has(slot_num):
		return false
	active_slot = slot_num
	var wid: StringName = slots[slot_num]
	active_weapon = WeaponCatalog.get_weapon(wid)
	_reload_timer = 0.0
	_burst_remaining = 0
	_spray_index = 0
	zoom_level = 0
	silenced = false
	burst_mode = false
	fov_override_changed.emit(90.0)
	_emit_weapon_hud()
	return true

func get_max_speed_hu() -> float:
	if active_weapon == null:
		return 250.0
	var spd: float = active_weapon.max_speed_hu
	if zoom_level > 0:
		spd *= 0.65
	if _bow_charging:
		spd *= 0.68
	if banner_buff_timer > 0.0:
		spd *= 1.20
	return spd

func has_shield() -> bool:
	return slots.get(WeaponData.Slot.SECONDARY, &"") == &"shield"

func is_holding_shield() -> bool:
	if active_weapon == null:
		return false
	return active_weapon.fire_kind == WeaponData.FireKind.SHIELD or (active_weapon.weapon_id == &"sword" and has_shield())

func grant_charge_crit(duration_s: float = 1.6) -> void:
	_charge_crit_timer = maxf(_charge_crit_timer, duration_s)

func is_reloading() -> bool:
	return _reload_timer > 0.0

func get_reload_progress() -> float:
	if _reload_timer <= 0.0 or active_weapon == null or active_weapon.reload_time <= 0.0:
		return 0.0
	return clampf(1.0 - (_reload_timer / active_weapon.reload_time), 0.0, 1.0)

func is_scoped() -> bool:
	return zoom_level > 0

func is_planting() -> bool:
	return _plant_progress > 0.0

func has_c4() -> bool:
	return slots.has(WeaponData.Slot.BOMB)

func drop_active_weapon() -> Dictionary:
	if active_weapon == null:
		return {}
	if active_slot != WeaponData.Slot.PRIMARY and active_slot != WeaponData.Slot.SECONDARY and active_slot != WeaponData.Slot.BOMB:
		return {}
	var wid: StringName = active_weapon.weapon_id
	var st: Dictionary = ammo_state.get(wid, {"clip": 0, "reserve": 0})
	var info := {"weapon_id": wid, "clip": int(st["clip"]), "reserve": int(st["reserve"]), "slot": active_slot}
	slots.erase(active_slot)
	_plant_progress = 0.0
	_reload_timer = 0.0
	if slots.has(WeaponData.Slot.PRIMARY):
		equip_slot(WeaponData.Slot.PRIMARY)
	elif slots.has(WeaponData.Slot.SECONDARY):
		equip_slot(WeaponData.Slot.SECONDARY)
	else:
		equip_slot(WeaponData.Slot.MELEE)
	return info

func try_pickup_weapon(weapon_id: StringName, clip_amt: int, reserve_amt: int) -> bool:
	var data: WeaponData = WeaponCatalog.get_weapon(weapon_id)
	if data.slot == WeaponData.Slot.BOMB and owner_team != SourceConstants.Team.TERRORIST:
		return false
	if slots.has(data.slot):
		return false
	slots[data.slot] = weapon_id
	ammo_state[weapon_id] = {"clip": clip_amt, "reserve": reserve_amt}
	if data.slot == WeaponData.Slot.PRIMARY or active_slot == WeaponData.Slot.MELEE or active_slot == WeaponData.Slot.UTILITY:
		equip_slot(data.slot)
	else:
		_emit_weapon_hud()
	sfx_requested.emit(&"weapon_pickup")
	return true

func start_reload() -> void:
	if active_weapon == null or active_weapon.clip_size <= 0 or _reload_timer > 0.0:
		return
	var st: Dictionary = ammo_state.get(active_weapon.weapon_id, {"clip": 0, "reserve": 0})
	if st["clip"] >= active_weapon.clip_size or st["reserve"] <= 0:
		return
	_reload_timer = active_weapon.reload_time
	zoom_level = 0
	fov_override_changed.emit(90.0)
	sfx_requested.emit(&"reload_click")

func toggle_secondary_action() -> void:
	if active_weapon == null:
		return
	if active_weapon.has_zoom:
		zoom_level = (zoom_level + 1) % 3
		var fov: float = 90.0
		if zoom_level == 1:
			fov = active_weapon.zoom_fov_1
		elif zoom_level == 2:
			fov = active_weapon.zoom_fov_2
		fov_override_changed.emit(fov)
		_emit_weapon_hud()
	elif active_weapon.has_silencer:
		silenced = not silenced
		_emit_weapon_hud()
	elif active_weapon.has_burst:
		burst_mode = not burst_mode
		_emit_weapon_hud()

func step_weapons(
	dt: float,
	camera: Camera3D,
	world_root: Node3D,
	viewmodel: ViewmodelRig,
	horiz_speed_hu: float,
	on_ground: bool,
	fire_held: bool,
	fire_just_pressed: bool,
	secondary_just_pressed: bool,
	use_held: bool,
	in_bomb_site: StringName,
	planted_c4_pos: Vector3,
	is_c4_planted: bool,
	has_defuse_kit: bool,
	player_pos: Vector3
) -> void:
	if _fire_cooldown > 0.0:
		_fire_cooldown = maxf(_fire_cooldown - dt, 0.0)
	if _shield_charge_cd > 0.0:
		_shield_charge_cd = maxf(_shield_charge_cd - dt, 0.0)
	if _charge_crit_timer > 0.0:
		_charge_crit_timer = maxf(_charge_crit_timer - dt, 0.0)
	if _banner_cd > 0.0:
		_banner_cd = maxf(_banner_cd - dt, 0.0)
	if banner_buff_timer > 0.0:
		banner_buff_timer = maxf(banner_buff_timer - dt, 0.0)

	if _spray_reset_timer > 0.0:
		_spray_reset_timer = maxf(_spray_reset_timer - dt, 0.0)
		if is_zero_approx(_spray_reset_timer):
			_spray_index = 0

	if _reload_timer > 0.0:
		_reload_timer -= dt
		if _reload_timer <= 0.0:
			_finish_reload()

	# Handle queued 3-round burst shots
	if _burst_remaining > 0:
		_burst_timer -= dt
		if _burst_timer <= 0.0:
			_burst_remaining -= 1
			_burst_timer = 0.065
			_execute_gun_shot(camera, world_root, viewmodel, horiz_speed_hu, on_ground)

	# Handle C4 planting (Terrorist in BombTarget A/B holding fire or E — works standing or crouched)
	if active_weapon != null and active_weapon.fire_kind == WeaponData.FireKind.BOMB:
		if (fire_held or use_held) and in_bomb_site != &"" and not is_c4_planted and on_ground:
			_plant_progress += dt
			EventBus.bomb_status_changed.emit(&"planting", in_bomb_site, clampf(_plant_progress / C4_PLANT_DURATION, 0.0, 1.0), 0.0)
			if _plant_progress >= C4_PLANT_DURATION:
				_plant_progress = 0.0
				slots.erase(WeaponData.Slot.BOMB)
				c4_planted.emit(in_bomb_site, player_pos)
				if not equip_slot(WeaponData.Slot.SECONDARY):
					equip_slot(WeaponData.Slot.MELEE)
		elif _plant_progress > 0.0:
			_plant_progress = 0.0
			EventBus.bomb_status_changed.emit(&"idle", &"", 0.0, 0.0)
		return

	# Handle CT C4 defusal (HOLD E within 115u of planted C4)
	if is_c4_planted and owner_team == SourceConstants.Team.COUNTER_TERRORIST:
		var dist_hu: float = SourceConstants.m_to_hu(player_pos.distance_to(planted_c4_pos))
		if use_held and dist_hu <= 115.0:
			var defuse_dur: float = 5.0 if has_defuse_kit else 10.0
			_defuse_progress += dt
			EventBus.bomb_status_changed.emit(&"defusing", &"", clampf(_defuse_progress / defuse_dur, 0.0, 1.0), 0.0)
			if _defuse_progress >= defuse_dur:
				_defuse_progress = 0.0
				c4_defused.emit()
		elif _defuse_progress > 0.0:
			_defuse_progress = 0.0
			EventBus.bomb_status_changed.emit(&"planted", &"", 0.0, 0.0)

	# Medieval Longbow: hold LMB to charge draw (0..1s), release to fire arced ArrowProjectile
	if active_weapon != null and active_weapon.fire_kind == WeaponData.FireKind.BOW:
		var st_b: Dictionary = ammo_state.get(&"longbow", {"clip": 1, "reserve": 24})
		if fire_held and _fire_cooldown <= 0.0 and (int(st_b["clip"]) > 0 or int(st_b["reserve"]) > 0):
			_bow_charging = true
			_bow_charge = minf(_bow_charge + dt / 0.85, 1.0)
			if viewmodel != null:
				viewmodel.set_bow_draw(_bow_charge)
		elif _bow_charging and not fire_held:
			_fire_longbow_arrow(camera, world_root, viewmodel)
			_bow_charging = false
			_bow_charge = 0.0
			if viewmodel != null:
				viewmodel.set_bow_draw(0.0)
			_fire_cooldown = active_weapon.fire_interval
		return

	# Medieval War Shield: RMB triggers Demoknight Shield Charge, LMB shield bash
	if active_weapon != null and active_weapon.fire_kind == WeaponData.FireKind.SHIELD:
		if secondary_just_pressed:
			if _shield_charge_cd <= 0.0:
				_shield_charge_cd = 6.0
				_charge_crit_timer = 2.0
				sfx_requested.emit(&"shield_charge")
				shield_charge_requested.emit()
			else:
				EventBus.toast_requested.emit("Shield Charge ready in %.1fs" % _shield_charge_cd, Color(0.95, 0.78, 0.35))
		elif fire_just_pressed and _fire_cooldown <= 0.0:
			_execute_melee_swing(camera, viewmodel, false)
			_fire_cooldown = active_weapon.fire_interval
		return

	# Medieval War Banner: LMB blows War Horn for 8s +35% dmg & +20% speed buff
	if active_weapon != null and active_weapon.fire_kind == WeaponData.FireKind.BANNER:
		if fire_just_pressed:
			if _banner_cd <= 0.0:
				_banner_cd = 20.0
				banner_buff_timer = 8.0
				sfx_requested.emit(&"war_horn")
				banner_buff_activated.emit(8.0)
				EventBus.toast_requested.emit("WAR BANNER ACTIVE! +35% Damage & +20% Speed (8s)", Color(1.0, 0.78, 0.25))
			else:
				EventBus.toast_requested.emit("War Banner ready in %.0fs" % _banner_cd, Color(0.85, 0.85, 0.90))
		return

	if active_weapon == null or _reload_timer > 0.0 or _fire_cooldown > 0.0:
		return

	# Knife & Broadsword (Sword + Off-hand Shield: RMB triggers Demoknight Charge when ready, else heavy strike)
	if active_weapon.fire_kind == WeaponData.FireKind.MELEE:
		var is_sword: bool = active_weapon.weapon_id == &"sword"
		if secondary_just_pressed:
			if is_sword and has_shield() and _shield_charge_cd <= 0.0:
				_shield_charge_cd = 6.0
				_charge_crit_timer = 2.0
				sfx_requested.emit(&"shield_charge")
				shield_charge_requested.emit()
				return
			_execute_melee_swing(camera, viewmodel, true)
			_fire_cooldown = 1.05 if is_sword else 1.0
			return
		elif fire_just_pressed or fire_held:
			_execute_melee_swing(camera, viewmodel, false)
			_fire_cooldown = active_weapon.fire_interval
			return
		return

	var want_fire: bool = fire_held if active_weapon.automatic else fire_just_pressed
	if not want_fire:
		return

	match active_weapon.fire_kind:
		WeaponData.FireKind.HITSCAN:
			var st: Dictionary = ammo_state[active_weapon.weapon_id]
			if st["clip"] <= 0:
				start_reload()
				return
			_execute_gun_shot(camera, world_root, viewmodel, horiz_speed_hu, on_ground)
			if burst_mode and active_weapon.has_burst:
				_burst_remaining = mini(2, st["clip"])
				_burst_timer = 0.065
				_fire_cooldown = active_weapon.fire_interval * 2.4
			else:
				_fire_cooldown = active_weapon.fire_interval
		WeaponData.FireKind.GRENADE:
			var st_g: Dictionary = ammo_state.get(&"hegrenade", {"clip": 0, "reserve": 0})
			if st_g["clip"] > 0:
				st_g["clip"] -= 1
				_throw_he_grenade(camera, world_root)
				_fire_cooldown = active_weapon.fire_interval
				if st_g["clip"] <= 0:
					slots.erase(WeaponData.Slot.GRENADE)
					if not equip_slot(WeaponData.Slot.SECONDARY):
						equip_slot(WeaponData.Slot.MELEE)
				else:
					_emit_weapon_hud()

## Post-raycast recoil ordering invariant:
## Executes hitscan raycast along pre-kick aim vector BEFORE applying camera recoil kick!
func _execute_gun_shot(camera: Camera3D, world_root: Node3D, viewmodel: ViewmodelRig, horiz_speed_hu: float, on_ground: bool) -> void:
	var st: Dictionary = ammo_state[active_weapon.weapon_id]
	if st["clip"] <= 0:
		return
	st["clip"] -= 1

	var spread: float = active_weapon.scoped_spread if zoom_level > 0 else active_weapon.base_spread
	if not on_ground:
		spread += active_weapon.moving_spread * 1.6
	elif horiz_speed_hu > 60.0:
		spread += active_weapon.moving_spread * clampf(horiz_speed_hu / 250.0, 0.0, 1.0)
	spread += float(_spray_index) * 0.0025

	var space_state: PhysicsDirectSpaceState3D = camera.get_world_3d().direct_space_state
	var origin: Vector3 = camera.global_position
	var forward: Vector3 = -camera.global_transform.basis.z
	var right: Vector3 = camera.global_transform.basis.x
	var up: Vector3 = camera.global_transform.basis.y
	var tracer_start: Vector3 = origin + right * 0.16 - up * 0.10 + forward * 0.45

	for _p: int in range(active_weapon.pellets):
		var sx: float = randf_range(-spread, spread)
		var sy: float = randf_range(-spread, spread)
		var dir: Vector3 = (forward + right * sx + up * sy).normalized()
		var end_pos: Vector3 = origin + dir * active_weapon.range_m
		_fire_hitscan_ray(space_state, world_root, origin, tracer_start, end_pos, active_weapon.damage, active_weapon.armor_ratio)

	# Notify AI sound alertness (silenced shots have shorter hearing radius)
	shot_fired_world.emit(origin, 420.0 if silenced else 1900.0)

	# Apply recoil kick AFTER raycast resolution so first shot is exact crosshair-aligned
	var pitch_kick: float = active_weapon.recoil_pitch_deg
	var yaw_kick: float = randf_range(-active_weapon.recoil_yaw_deg, active_weapon.recoil_yaw_deg)
	if not active_weapon.recoil_pattern.is_empty():
		var idx: int = mini(_spray_index, active_weapon.recoil_pattern.size() - 1)
		var pat: Vector2 = active_weapon.recoil_pattern[idx]
		yaw_kick = pat.x
		pitch_kick = pat.y

	recoil_kick_requested.emit(pitch_kick, yaw_kick)
	_spray_index += 1
	_spray_reset_timer = 0.36

	if viewmodel != null:
		viewmodel.trigger_fire_kick(clampf(pitch_kick * 0.5, 0.4, 2.0), not silenced)

	var sfx: StringName = &"shot_silenced" if silenced else active_weapon.sfx_id
	sfx_requested.emit(sfx)

	# Unscope bolt-action sniper after shot
	if active_weapon.has_zoom and zoom_level > 0:
		zoom_level = 0
		fov_override_changed.emit(90.0)

	_emit_weapon_hud()

func _fire_longbow_arrow(camera: Camera3D, world_root: Node3D, viewmodel: ViewmodelRig) -> void:
	if world_root == null:
		return
	var st: Dictionary = ammo_state.get(&"longbow", {"clip": 1, "reserve": 24})
	if int(st["clip"]) <= 0 and int(st["reserve"]) <= 0:
		return
	if int(st["reserve"]) > 0:
		st["reserve"] = int(st["reserve"]) - 1
		st["clip"] = 1 if int(st["reserve"]) > 0 else 0
	else:
		st["clip"] = 0
	var dmg_mult: float = 1.35 if banner_buff_timer > 0.0 else 1.0
	var arrow_dmg: float = lerpf(45.0, 120.0, _bow_charge) * dmg_mult
	var arrow_spd: float = lerpf(26.0, 54.0, _bow_charge)
	var fwd: Vector3 = -camera.global_transform.basis.z
	ARROW_SCRIPT.spawn(world_root, camera.global_position + fwd * 0.55, fwd, arrow_spd, arrow_dmg, owner_id, owner_name, owner_team, exclude_rids)
	if viewmodel != null:
		viewmodel.trigger_fire_kick(0.85, false)
	sfx_requested.emit(&"bow_release")
	_emit_weapon_hud()

func _execute_melee_swing(camera: Camera3D, viewmodel: ViewmodelRig, is_stab: bool) -> void:
	var space_state: PhysicsDirectSpaceState3D = camera.get_world_3d().direct_space_state
	var origin: Vector3 = camera.global_position
	var fwd: Vector3 = -camera.global_transform.basis.z
	var is_sword: bool = active_weapon.weapon_id == &"sword"
	var reach: float = active_weapon.range_m if is_sword else (2.05 if is_stab else active_weapon.range_m)
	var end_pos: Vector3 = origin + fwd * reach

	var query := PhysicsRayQueryParameters3D.create(origin, end_pos)
	query.exclude = exclude_rids
	query.collision_mask = SourceConstants.LAYER_WORLD | SourceConstants.LAYER_HITBOX | SourceConstants.LAYER_PROPS
	query.collide_with_areas = true
	query.collide_with_bodies = true
	var res: Dictionary = space_state.intersect_ray(query)

	if viewmodel != null:
		viewmodel.trigger_melee_anim(is_stab)

	var swing_sfx: StringName = &"sword_swing" if is_sword else (&"knife_stab" if is_stab else &"knife_swing")
	if res.is_empty():
		sfx_requested.emit(swing_sfx)
		return

	var collider: Object = res.get("collider")
	if collider is RigidBody3D:
		prop_hit.emit(collider as RigidBody3D, 60.0 if is_stab else 30.0, res["position"], fwd)
		sfx_requested.emit(&"knife_hit_wall")
	elif collider != null and collider.has_method(&"receive_hitbox_shot"):
		var dmg: float = (95.0 if is_sword else 65.0) if is_stab else active_weapon.damage
		if is_sword and _charge_crit_timer > 0.0:
			dmg = 165.0
			_charge_crit_timer = 0.0
		# CS 1.6 backstab check for knife
		if not is_sword and is_stab and collider is Node:
			var owner_node: Node = (collider as Node).get("owner_actor")
			if owner_node is Node3D:
				var victim_fwd: Vector3 = -(owner_node as Node3D).global_transform.basis.z
				var a_xz := Vector2(fwd.x, fwd.z).normalized()
				var v_xz := Vector2(victim_fwd.x, victim_fwd.z).normalized()
				if a_xz.dot(v_xz) > 0.35:
					dmg = 180.0
		if banner_buff_timer > 0.0:
			dmg *= 1.35
		var hit_res: Dictionary = collider.receive_hitbox_shot(
			dmg, active_weapon.armor_ratio, owner_id, owner_name, owner_team, active_weapon.weapon_id
		)
		if hit_res.get("hit", false):
			var is_hs: bool = hit_res.get("headshot", false)
			var is_kill: bool = hit_res.get("killed", false)
			EventBus.hitmarker_triggered.emit(is_hs, is_kill)
			sfx_requested.emit(&"knife_hit_flesh")
		else:
			sfx_requested.emit(swing_sfx)
	else:
		sfx_requested.emit(&"knife_hit_wall")

## Material penetration resistance: wood/doors/props = 0.5x, stone/concrete = 1.0x.
static func get_surface_resistance(collider: Object) -> float:
	if collider is RigidBody3D:
		return 0.5
	if collider is Node and (collider as Node).has_meta(&"mat_id"):
		var mid: StringName = (collider as Node).get_meta(&"mat_id")
		if mid == &"dust_door" or mid == &"dust_crate":
			return 0.5
	return 1.0

## Probes along `dir` past `hit_point` to find the exact back-face exit of `collider`.
## Returns {"ok": true, "exit_pos": Vector3, "exit_normal": Vector3, "eff_thickness": float} or {"ok": false}.
static func trace_penetration_exit(
	space_state: PhysicsDirectSpaceState3D,
	collider: Object,
	hit_point: Vector3,
	dir: Vector3,
	max_eff_thickness_m: float,
	mask: int
) -> Dictionary:
	if max_eff_thickness_m <= 0.01:
		return {"ok": false}
	var resist: float = get_surface_resistance(collider)
	var max_raw_m: float = max_eff_thickness_m / resist
	var step_m: float = 0.22
	var dist: float = 0.10
	while dist <= max_raw_m + 0.05:
		var probe_pt: Vector3 = hit_point + dir * minf(dist, max_raw_m + 0.04)
		var back_q := PhysicsRayQueryParameters3D.create(probe_pt, hit_point)
		back_q.collision_mask = mask
		back_q.hit_from_inside = false
		back_q.collide_with_areas = false
		back_q.collide_with_bodies = true
		var back_res: Dictionary = space_state.intersect_ray(back_q)
		if not back_res.is_empty() and back_res.get("collider") == collider:
			var exit_pos: Vector3 = back_res["position"]
			var raw_thick: float = hit_point.distance_to(exit_pos)
			var eff_thick: float = raw_thick * resist
			if raw_thick > 0.005 and eff_thick <= max_eff_thickness_m:
				return {
					"ok": true,
					"exit_pos": exit_pos,
					"exit_normal": back_res.get("normal", dir),
					"eff_thickness": eff_thick,
				}
			return {"ok": false}
		dist += step_m
	return {"ok": false}

func _fire_hitscan_ray(
	space_state: PhysicsDirectSpaceState3D,
	world_root: Node3D,
	origin: Vector3,
	tracer_start: Vector3,
	end_pos: Vector3,
	base_damage: float,
	armor_ratio: float
) -> void:
	var dir: Vector3 = (end_pos - origin).normalized()
	var total_dist: float = origin.distance_to(end_pos)
	var cur_origin: Vector3 = origin
	var cur_damage: float = base_damage
	var pen_left: int = active_weapon.penetration_count if active_weapon != null else 0
	var max_thick: float = active_weapon.penetration_max_thickness_m if active_weapon != null else 0.0
	var dmg_retain: float = active_weapon.penetration_damage_retain if active_weapon != null else 0.0
	var penetrated: bool = false
	var final_hit_point: Vector3 = end_pos
	var final_hit_normal: Vector3 = Vector3.ZERO
	var ray_mask: int = SourceConstants.LAYER_WORLD | SourceConstants.LAYER_HITBOX | SourceConstants.LAYER_PROPS

	for _seg: int in range(pen_left + 1):
		if cur_damage < 3.0 or cur_origin.distance_to(origin) >= total_dist:
			break
		var query := PhysicsRayQueryParameters3D.create(cur_origin, end_pos)
		query.exclude = exclude_rids
		query.collision_mask = ray_mask
		query.collide_with_areas = true
		query.collide_with_bodies = true

		var res: Dictionary = space_state.intersect_ray(query)
		if res.is_empty():
			final_hit_point = end_pos
			final_hit_normal = Vector3.ZERO
			break

		var hit_point: Vector3 = res["position"]
		var hit_normal: Vector3 = res.get("normal", Vector3.ZERO)
		final_hit_point = hit_point
		final_hit_normal = hit_normal

		var collider: Object = res.get("collider")
		if collider == null:
			break

		if collider.has_method(&"receive_hitbox_shot"):
			var hit_res: Dictionary = collider.receive_hitbox_shot(
				cur_damage,
				armor_ratio,
				owner_id,
				owner_name,
				owner_team,
				active_weapon.weapon_id,
				penetrated
			)
			if hit_res.get("hit", false):
				var is_hs: bool = hit_res.get("headshot", false)
				var is_kill: bool = hit_res.get("killed", false)
				EventBus.hitmarker_triggered.emit(is_hs, is_kill)
				sfx_requested.emit(&"headshot" if is_hs else &"hitmarker")
			break

		# Hit world brush or dynamic RigidBody3D prop
		if collider is RigidBody3D:
			var rb := collider as RigidBody3D
			BulletTracer.spawn_bullet_hole(rb, hit_point, hit_normal)
			prop_hit.emit(rb, cur_damage, hit_point, dir)
		elif world_root != null:
			BulletTracer.spawn_bullet_hole(world_root, hit_point, hit_normal)

		if pen_left <= 0 or max_thick <= 0.0:
			break

		var exit_info: Dictionary = trace_penetration_exit(
			space_state,
			collider,
			hit_point,
			dir,
			max_thick,
			SourceConstants.LAYER_WORLD | SourceConstants.LAYER_PROPS
		)
		if not bool(exit_info.get("ok", false)):
			break

		var exit_pos: Vector3 = exit_info["exit_pos"]
		var exit_n: Vector3 = exit_info["exit_normal"]
		var eff_thick: float = float(exit_info["eff_thickness"])
		var hole_parent: Node3D = (collider as Node3D) if collider is RigidBody3D else world_root
		if hole_parent != null:
			BulletTracer.spawn_bullet_hole(hole_parent, exit_pos, exit_n)

		var thick_factor: float = clampf(1.0 - (eff_thick / (max_thick * 1.8)), 0.35, 1.0)
		cur_damage *= dmg_retain * thick_factor
		penetrated = true
		pen_left -= 1
		cur_origin = exit_pos + dir * 0.03

	if world_root != null:
		BulletTracer.spawn(world_root, tracer_start, final_hit_point, Color(1.0, 0.90, 0.45), final_hit_normal)

func _throw_he_grenade(camera: Camera3D, world_root: Node3D) -> void:
	if world_root == null:
		return
	var nade := HEGrenade.new()
	nade.thrower_id = owner_id
	nade.thrower_name = owner_name
	nade.thrower_team = owner_team
	var forward: Vector3 = -camera.global_transform.basis.z
	nade.global_position = camera.global_position + forward * 0.55
	world_root.add_child(nade)
	nade.linear_velocity = forward * 15.5 + Vector3.UP * 3.8
	sfx_requested.emit(&"knife_swing")

func _finish_reload() -> void:
	if active_weapon == null:
		return
	var st: Dictionary = ammo_state[active_weapon.weapon_id]
	var needed: int = active_weapon.clip_size - st["clip"]
	var take: int = mini(needed, st["reserve"])
	st["clip"] += take
	st["reserve"] -= take
	sfx_requested.emit(&"reload_click")
	_emit_weapon_hud()

func _init_ammo(weapon_id: StringName) -> void:
	var data: WeaponData = WeaponCatalog.get_weapon(weapon_id)
	ammo_state[weapon_id] = {"clip": data.clip_size, "reserve": data.max_reserve}

func _emit_weapon_hud() -> void:
	if active_weapon == null:
		return
	var st: Dictionary = ammo_state.get(active_weapon.weapon_id, {"clip": 0, "reserve": 0})
	EventBus.player_weapon_changed.emit(
		active_weapon.weapon_id,
		active_weapon.display_name,
		st["clip"],
		st["reserve"],
		zoom_level,
		silenced,
		burst_mode
	)
