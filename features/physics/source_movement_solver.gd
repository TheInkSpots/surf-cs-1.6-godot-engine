class_name SourceMovementSolver
extends RefCounted

## Analytical GoldSrc / Source Engine CGameMovement solver augmented with
## Rapier-inspired numerical optimizations (Godot 4.8+ Y-up, 100 Hz fixed tick).
##
## All velocity and distance math runs in Hammer units (u / u/s) so standard
## Source ConVars match CS 1.6 exactly, converting to Godot meters at the
## CharacterBody3D collision boundary via SourceConstants.HAMMER_TO_METERS.

# --- Tunable Source ConVars ---
var sv_gravity: float = SourceConstants.SV_GRAVITY
var sv_accelerate: float = SourceConstants.SV_ACCELERATE
var sv_airaccelerate: float = SourceConstants.SV_AIRACCELERATE_SURF
var sv_friction: float = SourceConstants.SV_FRICTION
var sv_stopspeed: float = SourceConstants.SV_STOPSPEED
var sv_maxvelocity: float = SourceConstants.SV_MAXVELOCITY_SURF
var sv_stepsize: float = SourceConstants.SV_STEPSIZE

# --- Persistent Movement State (compact, rollback-friendly) ---
var velocity_hu: Vector3 = Vector3.ZERO
var on_ground: bool = false
var on_surf_ramp: bool = false
var on_ladder: bool = false
var is_ducking: bool = false
var water_level: int = 0
var water_jump_timer: float = 0.0
var ground_normal: Vector3 = Vector3.UP
var last_surf_normal: Vector3 = Vector3.ZERO
var surface_friction: float = 1.0
var jump_buffer_timer: float = 0.0
var prev_yaw: float = 0.0

# --- Pre-allocated scratch buffer for TryPlayerMove (zero per-tick heap alloc) ---
const MAX_CLIP_PLANES: int = 5
# Exact binary power-of-two skin margin in meters (2^-9 m ≈ 1.95mm; Source_Rapier_math_answer_v2)
const SAFE_MARGIN_M: float = 0.001953125
var _clip_planes: Array[Vector3] = [
	Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO
]

func reset_state(initial_yaw: float = 0.0) -> void:
	velocity_hu = Vector3.ZERO
	on_ground = false
	on_surf_ramp = false
	on_ladder = false
	is_ducking = false
	water_level = 0
	water_jump_timer = 0.0
	ground_normal = Vector3.UP
	last_surf_normal = Vector3.ZERO
	surface_friction = 1.0
	jump_buffer_timer = 0.0
	prev_yaw = initial_yaw

## Computes horizontal forward and right basis vectors in Godot Y-up space
## from yaw (radians; 0 = -Z forward, +X right).
static func horizontal_basis_from_yaw(yaw: float) -> Array[Vector3]:
	var forward := Vector3(-sin(yaw), 0.0, -cos(yaw)).normalized()
	var right := Vector3(cos(yaw), 0.0, -sin(yaw)).normalized()
	return [forward, right]

## Computes wish direction and clamped wish speed from move axes and yaw.
static func compute_wish(yaw: float, forward_move: float, side_move: float, max_speed: float) -> Dictionary:
	var basis_vecs: Array[Vector3] = horizontal_basis_from_yaw(yaw)
	var wish_vec: Vector3 = basis_vecs[0] * forward_move + basis_vecs[1] * side_move
	var wish_len: float = wish_vec.length()
	if wish_len < 0.0001:
		return {"dir": Vector3.ZERO, "speed": 0.0}
	var wish_speed: float = minf(wish_len * max_speed, max_speed)
	return {"dir": wish_vec / wish_len, "speed": wish_speed}

## Tickrate-invariant hybrid exponential ground friction (Rapier optimization):
## Exact analytical exponential decay above sv_stopspeed, linear snap-to-zero below.
func apply_friction(dt: float) -> void:
	var horiz_speed: float = Vector2(velocity_hu.x, velocity_hu.z).length()
	if horiz_speed < 0.1:
		velocity_hu.x = 0.0
		velocity_hu.z = 0.0
		return

	var scale: float
	if horiz_speed > sv_stopspeed:
		scale = exp(-sv_friction * surface_friction * dt)
	else:
		var drop: float = sv_stopspeed * sv_friction * surface_friction * dt
		var new_speed: float = maxf(horiz_speed - drop, 0.0)
		scale = new_speed / horiz_speed

	velocity_hu.x *= scale
	velocity_hu.z *= scale

## Exact Source ground acceleration (Accelerate).
func accelerate(wish_dir: Vector3, wish_speed: float, accel: float, dt: float) -> void:
	var current_speed: float = velocity_hu.dot(wish_dir)
	var add_speed: float = wish_speed - current_speed
	if add_speed <= 0.0:
		return
	var accel_speed: float = minf(accel * dt * wish_speed * surface_friction, add_speed)
	velocity_hu += wish_dir * accel_speed

## Exact Source AirAccelerate with Rapier-inspired sub-tick yaw interpolation
## (N_sub = 4) for smooth high-speed air-strafing without raising the 30 u/s cap.
func air_accelerate_subtick(
	curr_yaw: float,
	forward_move: float,
	side_move: float,
	max_speed: float,
	dt: float
) -> void:
	var sub_steps: int = SourceConstants.SUBTICK_YAW_STEPS
	var sub_dt: float = dt / float(sub_steps)
	var yaw_delta: float = wrapf(curr_yaw - prev_yaw, -PI, PI)

	for s: int in range(sub_steps):
		var frac: float = (float(s) + 0.5) / float(sub_steps)
		var yaw_k: float = prev_yaw + yaw_delta * frac
		var wish: Dictionary = compute_wish(yaw_k, forward_move, side_move, max_speed)
		var wish_dir: Vector3 = wish["dir"]
		var wish_speed: float = wish["speed"]
		if wish_speed <= 0.0:
			continue
		var wish_cap: float = minf(wish_speed, SourceConstants.AIR_SPEED_CAP)
		var current_speed: float = velocity_hu.dot(wish_dir)
		var add_speed: float = wish_cap - current_speed
		if add_speed <= 0.0:
			continue
		var accel_speed: float = minf(sv_airaccelerate * sub_dt * wish_speed * surface_friction, add_speed)
		velocity_hu += wish_dir * accel_speed

## Projects velocity onto plane normal (ClipVelocity).
static func clip_velocity(in_vel: Vector3, normal: Vector3, overbounce: float = 1.0) -> Vector3:
	var backoff: float = in_vel.dot(normal) * overbounce
	var out_vel: Vector3 = in_vel - normal * backoff
	if absf(out_vel.x) < 0.001:
		out_vel.x = 0.0
	if absf(out_vel.y) < 0.001:
		out_vel.y = 0.0
	if absf(out_vel.z) < 0.001:
		out_vel.z = 0.0
	return out_vel

## Main 100 Hz player movement tick.
func step_movement(
	body: CharacterBody3D,
	collision_shape: CollisionShape3D,
	yaw: float,
	forward_move: float,
	side_move: float,
	max_speed: float,
	jump_pressed: bool,
	jump_just_pressed: bool,
	duck_held: bool,
	walk_held: bool,
	dt: float
) -> void:
	# 1. Dynamic hull ducking (72u <-> 54u with +9u mid-air crouch-jump lift)
	_update_duck_hull(body, collision_shape, duck_held)
	if water_jump_timer > 0.0:
		water_jump_timer = maxf(water_jump_timer - dt, 0.0)

	var effective_max_speed: float = max_speed
	if is_ducking and on_ground:
		effective_max_speed *= 0.34
	elif walk_held and on_ground:
		effective_max_speed *= 0.52

	# 2. Jump buffering (supports scroll-wheel bhop + 120ms pre-landing buffer)
	if jump_just_pressed:
		jump_buffer_timer = 0.12
	else:
		jump_buffer_timer = maxf(jump_buffer_timer - dt, 0.0)

	# 3. Ground probe before movement
	_categorize_position(body)

	# 4. CheckJumpButton (energy-conserving sqrt(2 * g * h_jump))
	var jumped_this_tick: bool = false
	if on_ground and (jump_buffer_timer > 0.0 or jump_pressed):
		velocity_hu.y = sqrt(2.0 * sv_gravity * SourceConstants.JUMP_HEIGHT_HU)
		on_ground = false
		on_surf_ramp = false
		jump_buffer_timer = 0.0
		jumped_this_tick = true

	# 5. Velocity-Verlet half-step gravity (StartGravity)
	if not on_ground:
		velocity_hu.y -= 0.5 * sv_gravity * dt

	# 6. Ground vs Air acceleration
	if on_ground:
		velocity_hu.y = 0.0
		apply_friction(dt)
		var wish: Dictionary = compute_wish(yaw, forward_move, side_move, effective_max_speed)
		if wish["speed"] > 0.0:
			accelerate(wish["dir"], wish["speed"], sv_accelerate, dt)
	else:
		air_accelerate_subtick(yaw, forward_move, side_move, effective_max_speed, dt)

	# 7. Clamp max velocity
	_clamp_velocity()

	# 8. Move & clip (StepMove on ground or near-ground stair transition, TryPlayerMove in air/surf)
	var allow_step: bool = on_ground or (not jumped_this_tick and not on_surf_ramp and velocity_hu.y <= 35.0 and _has_ground_within(body, SourceConstants.hu_to_m(6.0)))
	if allow_step:
		_step_move(body, dt)
	else:
		_try_player_move(body, dt)

	# 9. Velocity-Verlet second half-step gravity (FinishGravity)
	if not on_ground:
		velocity_hu.y -= 0.5 * sv_gravity * dt

	# 10. Post-move ground categorization (unless we just jumped)
	if not jumped_this_tick:
		_categorize_position(body)

	_clamp_velocity()
	prev_yaw = yaw

## Multi-plane swept movement (PM_FlyMove / TryPlayerMove) with duplicate-normal
## clamping and surf ramp seam-recovery pass.
func _try_player_move(body: CharacterBody3D, dt: float) -> bool:
	var time_left: float = dt
	var num_planes: int = 0
	var original_vel: Vector3 = velocity_hu
	var primal_vel: Vector3 = velocity_hu
	var hit_wall: bool = false
	var saw_surf_ramp: bool = false
	var safe_margin_m: float = SAFE_MARGIN_M

	for _bump: int in range(4):
		if velocity_hu.length_squared() < 0.0001 or time_left <= 0.00001:
			break

		var motion_hu: Vector3 = velocity_hu * time_left
		var motion_m: Vector3 = SourceConstants.hu_vec_to_m(motion_hu)
		var col: KinematicCollision3D = body.move_and_collide(motion_m, false, safe_margin_m, false)

		if col == null:
			break

		hit_wall = true
		var normal: Vector3 = col.get_normal().normalized()
		var travel_hu: float = SourceConstants.m_to_hu(col.get_travel().length())
		var move_len_hu: float = motion_hu.length()
		var frac: float = clampf(travel_hu / maxf(move_len_hu, 0.0001), 0.0, 1.0)
		time_left -= time_left * frac

		# Track surf ramp contact (0 < n.y < 0.7)
		var is_ramp_normal: bool = normal.y > 0.01 and normal.y < SourceConstants.WALKABLE_NORMAL_Y
		if is_ramp_normal:
			saw_surf_ramp = true

		# Rapier optimization: Duplicate normal clamping (n_i . n_j > 0.999)
		var is_duplicate: bool = false
		for p_idx: int in range(num_planes):
			if _clip_planes[p_idx].dot(normal) > SourceConstants.DUPLICATE_NORMAL_DOT:
				velocity_hu += normal * 0.01
				is_duplicate = true
				break

		if not is_duplicate and num_planes < MAX_CLIP_PLANES:
			_clip_planes[num_planes] = normal
			num_planes += 1

		# Surf ramp seam-recovery pass: prevent dead-stop glitches on coplanar brush seams
		var pre_horiz_speed: float = Vector2(velocity_hu.x, velocity_hu.z).length()
		var clipped: Vector3 = clip_velocity(velocity_hu, normal, 1.0)
		var post_horiz_speed: float = Vector2(clipped.x, clipped.z).length()

		if on_surf_ramp and last_surf_normal != Vector3.ZERO and travel_hu < SourceConstants.DIST_EPSILON * 2.0:
			if pre_horiz_speed > 200.0 and post_horiz_speed < pre_horiz_speed * 0.75:
				# Re-project against previous tick's dominant ramp normal
				velocity_hu = clip_velocity(velocity_hu, last_surf_normal, 1.0)
				continue

		if is_ramp_normal:
			last_surf_normal = normal

		# Multi-plane resolution (1 plane clip, 2 plane crease cross-product, 3+ stop)
		var resolved: bool = false
		for i: int in range(num_planes):
			var test_vel: Vector3 = clip_velocity(original_vel, _clip_planes[i], 1.0)
			var ok: bool = true
			for j: int in range(num_planes):
				if j != i and test_vel.dot(_clip_planes[j]) < -0.001:
					ok = false
					break
			if ok:
				velocity_hu = test_vel
				resolved = true
				break

		if not resolved:
			if num_planes == 2:
				var crease: Vector3 = _clip_planes[0].cross(_clip_planes[1])
				if crease.length_squared() > 0.00001:
					crease = crease.normalized()
					velocity_hu = crease * crease.dot(velocity_hu)
				else:
					velocity_hu = Vector3.ZERO
					break
			else:
				velocity_hu = Vector3.ZERO
				break

		# Prevent bouncing backwards against original direction
		if velocity_hu.dot(primal_vel) <= 0.0:
			velocity_hu = Vector3.ZERO
			break

	on_surf_ramp = saw_surf_ramp and not on_ground
	if not on_surf_ramp and on_ground:
		last_surf_normal = Vector3.ZERO

	return hit_wall

## Stair step-up (Source StepMove + Rapier 3-stage autostep & snap_to_ground):
## Evaluates Path A (Slide) vs Path B (Step up sv_stepsize -> Forward -> Down)
## with binary power-of-two skin margin, slow-walk riser clearance, and step-down snap.
func _step_move(body: CharacterBody3D, dt: float) -> void:
	var start_pos: Vector3 = body.global_position
	var start_vel: Vector3 = velocity_hu
	var safe_margin_m: float = SAFE_MARGIN_M
	var step_m: float = SourceConstants.hu_to_m(sv_stepsize) + 0.005

	# Path A: standard slide
	var hit_wall: bool = _try_player_move(body, dt)
	if not hit_wall:
		# Rapier snap_to_ground: keep attached when walking down stairs
		if on_ground:
			var snap_col: KinematicCollision3D = body.move_and_collide(
				Vector3(0.0, -(step_m + SourceConstants.hu_to_m(2.0)), 0.0),
				true,
				safe_margin_m,
				false
			)
			if snap_col != null and snap_col.get_normal().y >= SourceConstants.WALKABLE_NORMAL_Y:
				var drop_m: float = snap_col.get_travel().length()
				if drop_m > SourceConstants.hu_to_m(0.5) and drop_m <= step_m:
					body.move_and_collide(Vector3(0.0, -drop_m, 0.0), false, safe_margin_m, false)
					ground_normal = snap_col.get_normal().normalized()
		return

	var horiz_speed_sq: float = start_vel.x * start_vel.x + start_vel.z * start_vel.z
	if horiz_speed_sq < 1.0:
		return

	var slide_pos: Vector3 = body.global_position
	var slide_vel: Vector3 = velocity_hu

	# Overhang early-out: skip Path B if primary wall hit is an overhang (n.y < -0.1)
	if _clip_planes[0].y < -0.1:
		return

	# Path B: restore start, sweep up sv_stepsize, sweep forward horizontally, sweep down
	body.global_position = start_pos
	velocity_hu = Vector3(start_vel.x, 0.0, start_vel.z)

	var up_col: KinematicCollision3D = body.move_and_collide(Vector3(0.0, step_m, 0.0), false, safe_margin_m, false)
	var actual_step_up_m: float = step_m if up_col == null else up_col.get_travel().y

	if actual_step_up_m > SourceConstants.hu_to_m(1.0):
		var pre_fwd_pos: Vector3 = body.global_position
		_try_player_move(body, dt)

		# Rapier min-clearance nudge: when moving slowly against a riser edge,
		# ensure we clear at least 1.5cm onto the upper tread before sweeping down
		var wish_xz := Vector2(start_vel.x, start_vel.z).normalized()
		var moved_fwd: float = Vector2(body.global_position.x - pre_fwd_pos.x, body.global_position.z - pre_fwd_pos.z).dot(wish_xz)
		var extra_nudge_m: float = 0.0
		if moved_fwd < 0.015:
			var nudge_vec := Vector3(wish_xz.x, 0.0, wish_xz.y) * (0.015 - maxf(moved_fwd, 0.0))
			var nudge_col: KinematicCollision3D = body.move_and_collide(nudge_vec, false, safe_margin_m, false)
			extra_nudge_m = nudge_vec.length() if nudge_col == null else nudge_col.get_travel().length()

		var down_col: KinematicCollision3D = body.move_and_collide(
			Vector3(0.0, -(actual_step_up_m + SourceConstants.hu_to_m(3.0)), 0.0),
			false,
			safe_margin_m,
			false
		)

		var landed_walkable: bool = (down_col != null and down_col.get_normal().y >= SourceConstants.WALKABLE_NORMAL_Y) or _has_ground_within(body, SourceConstants.hu_to_m(2.5))
		if landed_walkable:
			var slide_delta := Vector2(slide_pos.x - start_pos.x, slide_pos.z - start_pos.z)
			var step_delta := Vector2(body.global_position.x - start_pos.x, body.global_position.z - start_pos.z)
			var slide_fwd: float = slide_delta.dot(wish_xz)
			var step_fwd: float = step_delta.dot(wish_xz)
			var climbed: bool = body.global_position.y > slide_pos.y + 0.008
			if step_delta.length_squared() > slide_delta.length_squared() or (climbed and (step_fwd > maxf(slide_fwd * 0.4, 0.0002) or extra_nudge_m > 0.002)):
				velocity_hu.y = 0.0
				on_ground = true
				if down_col != null and down_col.get_normal().y >= SourceConstants.WALKABLE_NORMAL_Y:
					ground_normal = down_col.get_normal().normalized()
				return

	# Revert to Path A
	body.global_position = slide_pos
	velocity_hu = slide_vel

func _has_ground_within(body: CharacterBody3D, dist_m: float) -> bool:
	var col: KinematicCollision3D = body.move_and_collide(Vector3(0.0, -dist_m, 0.0), true, SAFE_MARGIN_M, false)
	return col != null and col.get_normal().y >= SourceConstants.WALKABLE_NORMAL_Y

## Tests downward 2u probe to determine walkable ground (n.y >= 0.7) vs airborne/surf.
func _categorize_position(body: CharacterBody3D) -> void:
	if velocity_hu.y > 180.0:
		on_ground = false
		return

	var probe_m: float = SourceConstants.hu_to_m(3.0 if on_ground else 2.0)
	var col: KinematicCollision3D = body.move_and_collide(Vector3(0.0, -probe_m, 0.0), true, SAFE_MARGIN_M, false)
	if col != null:
		var n: Vector3 = col.get_normal().normalized()
		if n.y >= SourceConstants.WALKABLE_NORMAL_Y:
			on_ground = true
			on_surf_ramp = false
			ground_normal = n
			return
		elif n.y > 0.01:
			on_ground = false
			on_surf_ramp = true
			last_surf_normal = n
			return

	on_ground = false

## Dynamic hull ducking (72u <-> 54u). Resizes BoxShape3D.size directly (never scales node).
## Mid-air duck shifts center up +9u (raising feet by 18u for crouch-jumps).
func _update_duck_hull(body: CharacterBody3D, collision_shape: CollisionShape3D, want_duck: bool) -> void:
	var box := collision_shape.shape as BoxShape3D
	if box == null:
		return

	if want_duck and not is_ducking:
		is_ducking = true
		var duck_h_m: float = SourceConstants.hu_to_m(SourceConstants.HULL_DUCK_HEIGHT_HU)
		box.size.y = duck_h_m
		collision_shape.position.y = duck_h_m * 0.5
		if not on_ground:
			body.global_position.y += SourceConstants.hu_to_m(SourceConstants.CROUCH_AIR_SHIFT_HU)
	elif not want_duck and is_ducking:
		# Verify upward +18u ceiling clearance before uncrouching
		var clearance_m: float = SourceConstants.hu_to_m(SourceConstants.HULL_STAND_HEIGHT_HU - SourceConstants.HULL_DUCK_HEIGHT_HU)
		var safe_margin_m: float = SourceConstants.hu_to_m(SourceConstants.DIST_EPSILON)
		var col: KinematicCollision3D = body.move_and_collide(Vector3(0.0, clearance_m, 0.0), true, safe_margin_m, true)
		if col == null:
			is_ducking = false
			var stand_h_m: float = SourceConstants.hu_to_m(SourceConstants.HULL_STAND_HEIGHT_HU)
			box.size.y = stand_h_m
			collision_shape.position.y = stand_h_m * 0.5
			if not on_ground:
				body.global_position.y -= SourceConstants.hu_to_m(SourceConstants.CROUCH_AIR_SHIFT_HU)

func _clamp_velocity() -> void:
	velocity_hu.x = clampf(velocity_hu.x, -sv_maxvelocity, sv_maxvelocity)
	velocity_hu.y = clampf(velocity_hu.y, -sv_maxvelocity, sv_maxvelocity)
	velocity_hu.z = clampf(velocity_hu.z, -sv_maxvelocity, sv_maxvelocity)

func get_horizontal_speed_hu() -> float:
	return Vector2(velocity_hu.x, velocity_hu.z).length()

## Source func_ladder movement: bypasses gravity, climbs along 3D look pitch
## when holding W/S, strafes laterally across rungs with A/D, smoothly enters
## downward from the upper platform lip, and jumps off cleanly on Space.
func step_ladder_movement(
	body: CharacterBody3D,
	yaw: float,
	pitch: float,
	forward_move: float,
	side_move: float,
	jump_just_pressed: bool,
	ladder_normal: Vector3,
	climb_speed_hu: float,
	dt: float,
	ladder_top_y: float = 99999.0
) -> bool:
	on_ladder = true
	on_ground = false
	on_surf_ramp = false

	if jump_just_pressed:
		velocity_hu = ladder_normal.normalized() * 270.0 + Vector3.UP * 165.0
		on_ladder = false
		return true

	var n: Vector3 = Vector3(ladder_normal.x, 0.0, ladder_normal.z).normalized()
	var basis_vecs: Array[Vector3] = horizontal_basis_from_yaw(yaw)
	var fwd_xz: Vector3 = basis_vecs[0]
	var right_xz: Vector3 = basis_vecs[1]

	var look_3d := Vector3(fwd_xz.x * cos(pitch), sin(pitch), fwd_xz.z * cos(pitch)).normalized()
	var at_top_lip: bool = body.global_position.y >= ladder_top_y - 0.18
	var climb_vel: Vector3 = Vector3.ZERO

	if absf(forward_move) > 0.05:
		var facing_wall: bool = fwd_xz.dot(-n) > 0.15
		var vertical_sign: float
		if look_3d.y < -0.18:
			# Looking down + W climbs down; looking down + S climbs up
			vertical_sign = -1.0
		elif look_3d.y > 0.18:
			# Looking up + W climbs up; looking up + S climbs down
			vertical_sign = 1.0
		elif at_top_lip:
			# At the upper deck lip looking level: walking forward off the edge descends!
			vertical_sign = -1.0 if not facing_wall else 1.0
		else:
			vertical_sign = 1.0 if facing_wall else -1.0

		var vert_cmd: float = forward_move * vertical_sign
		climb_vel += Vector3.UP * (vert_cmd * climb_speed_hu)

		if at_top_lip and vert_cmd > 0.05:
			# Cleanly top out onto the upper deck and release ladder capture
			velocity_hu = (-n) * 155.0 + Vector3.UP * 95.0
			on_ladder = false
			_try_player_move(body, dt)
			return true
		elif at_top_lip and vert_cmd < -0.05:
			# Guide gently outward (+n) past the deck lip onto the rungs
			climb_vel += n * 95.0
		else:
			# Gentle pull toward ladder plane while mid-shaft
			climb_vel += (-n) * (absf(forward_move) * 35.0)

	if absf(side_move) > 0.05:
		var tangent: Vector3 = Vector3.UP.cross(n).normalized()
		var side_proj: float = right_xz.dot(tangent)
		climb_vel += tangent * (side_move * signf(side_proj if absf(side_proj) > 0.1 else 1.0) * climb_speed_hu * 0.72)

	velocity_hu = climb_vel
	_try_player_move(body, dt)
	return false

## Source-style surface skim jump when surfing/wading at water_level == 1:
## preserves full horizontal surf momentum so players can water-skip / bhop across water.
func try_water_surface_jump(jump_pressed: bool, jump_just_pressed: bool) -> bool:
	if jump_just_pressed:
		jump_buffer_timer = 0.12
	if jump_pressed or jump_buffer_timer > 0.0:
		jump_buffer_timer = 0.0
		velocity_hu.y = sqrt(2.0 * sv_gravity * SourceConstants.JUMP_HEIGHT_HU)
		on_ground = false
		on_surf_ramp = false
		water_jump_timer = 0.24
		return true
	return false

## Source-style WaterMove + CheckWaterJump: buoyancy float at surface,
## 3D pitch swimming, Space to rise, Ctrl to dive, and ledge water-jump out of pools.
func step_water_movement(
	body: CharacterBody3D,
	collision_shape: CollisionShape3D,
	yaw: float,
	pitch: float,
	forward_move: float,
	side_move: float,
	max_speed: float,
	jump_pressed: bool,
	duck_held: bool,
	water_lvl: int,
	water_surface_y: float,
	dt: float
) -> void:
	_update_duck_hull(body, collision_shape, duck_held)
	water_level = water_lvl
	on_ground = false
	on_surf_ramp = false
	on_ladder = false

	# Active water-jump arc: let Source-style pop-out carry the player over the rim
	if water_jump_timer > 0.0:
		water_jump_timer = maxf(water_jump_timer - dt, 0.0)
		velocity_hu.y -= sv_gravity * dt
		_try_player_move(body, dt)
		prev_yaw = yaw
		return

	# CheckWaterJump: waist/chest deep + Space + facing a ledge with clear air above
	if water_lvl >= 2 and jump_pressed:
		var basis_j: Array[Vector3] = horizontal_basis_from_yaw(yaw)
		var fwd_xz: Vector3 = basis_j[0]
		var wall_col: KinematicCollision3D = body.move_and_collide(fwd_xz * 0.80, true, SAFE_MARGIN_M, false)
		if wall_col != null and absf(wall_col.get_normal().y) < 0.45:
			var orig_pos: Vector3 = body.global_position
			var lift_m: float = maxf(water_surface_y - orig_pos.y + 0.35, 0.85)
			var up_c: KinematicCollision3D = body.move_and_collide(Vector3(0.0, lift_m, 0.0), true, SAFE_MARGIN_M, false)
			if up_c == null:
				body.global_position = orig_pos + Vector3(0.0, lift_m, 0.0)
				var top_clear: KinematicCollision3D = body.move_and_collide(fwd_xz * 0.70, true, SAFE_MARGIN_M, false)
				body.global_position = orig_pos
				if top_clear == null:
					velocity_hu.x = fwd_xz.x * 165.0
					velocity_hu.z = fwd_xz.z * 165.0
					velocity_hu.y = 315.0
					water_jump_timer = 0.50
					_try_player_move(body, dt)
					prev_yaw = yaw
					return

	# Light vertical damping when swimming; preserve horizontal surf speed when jumping on water
	if not jump_pressed:
		var drag: float = exp(-1.2 * dt)
		velocity_hu.y *= drag
		var h_spd: float = Vector2(velocity_hu.x, velocity_hu.z).length()
		if h_spd <= max_speed:
			velocity_hu.x *= drag
			velocity_hu.z *= drag

	# 3D swimming wish vector along full view pitch
	var basis_vecs: Array[Vector3] = horizontal_basis_from_yaw(yaw)
	var fwd_3d := Vector3(basis_vecs[0].x * cos(pitch), sin(pitch), basis_vecs[0].z * cos(pitch)).normalized()
	var wish_vec: Vector3 = fwd_3d * forward_move + basis_vecs[1] * side_move
	if jump_pressed:
		wish_vec.y += 1.0
	elif duck_held:
		wish_vec.y -= 0.90

	var water_max: float = max_speed * 0.82
	var wish_len: float = wish_vec.length()
	if wish_len > 0.001:
		var wish_dir: Vector3 = wish_vec / wish_len
		var wish_speed: float = minf(wish_len * water_max, water_max)
		var cur_spd: float = velocity_hu.dot(wish_dir)
		var add_spd: float = wish_speed - cur_spd
		if add_spd > 0.0:
			velocity_hu += wish_dir * minf(11.0 * dt * wish_speed, add_spd)

	# Archimedes surface buoyancy: naturally float & gently bob at chest level when not diving
	var hull_h_m: float = SourceConstants.hu_to_m(SourceConstants.HULL_DUCK_HEIGHT_HU if is_ducking else SourceConstants.HULL_STAND_HEIGHT_HU)
	var target_feet_y: float = water_surface_y - hull_h_m * 0.66
	var depth_err_m: float = target_feet_y - body.global_position.y
	if not duck_held and not (absf(forward_move) > 0.1 and pitch < -0.35):
		var buoy_accel: float = clampf(depth_err_m * 340.0, -180.0, 260.0)
		velocity_hu.y += buoy_accel * dt
		# Damp vertical oscillation near surface
		if absf(depth_err_m) < 0.25 and not jump_pressed:
			velocity_hu.y *= exp(-3.2 * dt)

	# Surface jump: pressing Space while floating at the surface hops out of the water preserving full surf speed
	if jump_pressed and water_lvl == 2 and body.global_position.y >= water_surface_y - hull_h_m * 0.85:
		velocity_hu.y = maxf(velocity_hu.y, sqrt(2.0 * sv_gravity * SourceConstants.JUMP_HEIGHT_HU))
		water_jump_timer = 0.24

	_clamp_velocity()
	_try_player_move(body, dt)
	prev_yaw = yaw
