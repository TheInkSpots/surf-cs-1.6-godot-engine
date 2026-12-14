class_name VPhysicsHelpers
extends RefCounted

## Rapier-aligned VPhysics rigid-body math utilities for Jolt RigidBody3D props:
## - Unconditionally stable implicit linear/angular damping
## - Radial explosion blast impulses (linear attenuation over radius R)
## - Velocity-level critically damped PD/PID controller (Gravity Gun carry)
## - Archimedes buoyancy applied at submerged centroid

## Implicit damping: v_{t+dt} = (v_t + a*dt) / (1 + c*dt)
## Avoids velocity inversion instability of explicit (1 - c*dt) when c*dt > 1.
static func apply_implicit_damping(vel: Vector3, accel: Vector3, damping: float, dt: float) -> Vector3:
	return (vel + accel * dt) / (1.0 + maxf(damping, 0.0) * dt)

## Smooth critically-damped velocity tracking controller for Gravity Gun carrying.
## Uses proportional target velocity blended smoothly into current_vel to avoid
## discrete-step velocity oscillation while remaining mass-independent.
static func compute_pid_hold_velocity(
	current_pos: Vector3,
	target_pos: Vector3,
	current_vel: Vector3,
	kp: float = 13.5,
	blend: float = 0.42,
	max_speed: float = 16.0
) -> Vector3:
	var pos_err: Vector3 = target_pos - current_pos
	var desired_vel: Vector3 = pos_err * kp
	var speed: float = desired_vel.length()
	if speed > max_speed:
		desired_vel = (desired_vel / speed) * max_speed
	return current_vel.lerp(desired_vel, clampf(blend, 0.05, 1.0))

## Computes radial explosion impulse and applies it to all Jolt RigidBody3D props
## within blast radius R, returning an Array of hit Dictionaries for actors.
static func apply_radial_explosion(
	space_state: PhysicsDirectSpaceState3D,
	origin_m: Vector3,
	radius_hu: float,
	max_damage: float,
	push_scale: float = 1.0,
	exclude_rids: Array[RID] = []
) -> Array[Dictionary]:
	var radius_m: float = SourceConstants.hu_to_m(radius_hu)
	var shape := SphereShape3D.new()
	shape.radius = radius_m

	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, origin_m)
	query.collision_mask = SourceConstants.LAYER_PROPS | SourceConstants.LAYER_PLAYER_HULL
	query.exclude = exclude_rids

	var results: Array[Dictionary] = space_state.intersect_shape(query, 32)
	var actor_hits: Array[Dictionary] = []

	for hit: Dictionary in results:
		var collider: Object = hit.get("collider")
		if collider == null or not (collider is Node3D):
			continue
		var node := collider as Node3D
		var delta: Vector3 = node.global_position - origin_m
		var dist_m: float = delta.length()
		if dist_m > radius_m:
			continue
		var falloff: float = maxf(0.0, 1.0 - (dist_m / maxf(radius_m, 0.001)))
		var dir: Vector3 = (delta / maxf(dist_m, 0.001)) if dist_m > 0.001 else Vector3.UP

		if collider is RigidBody3D:
			var rb := collider as RigidBody3D
			var impulse_mag: float = max_damage * falloff * push_scale * 0.16
			rb.apply_central_impulse(dir * impulse_mag + Vector3.UP * (impulse_mag * 0.35))
		elif collider.has_method(&"apply_blast_damage"):
			actor_hits.append({
				"node": node,
				"damage": max_damage * falloff,
				"knockback_hu": dir * (480.0 * falloff * push_scale) + Vector3.UP * (180.0 * falloff),
			})

	return actor_hits

## Applies CPhysicsFluidController Archimedes buoyancy at submerged centroid
## with unconditionally stable implicit fluid drag (Source_Rapier_math_answer_v2.md §3.3).
static func apply_buoyancy(
	body: RigidBody3D,
	water_surface_y: float,
	body_half_height: float,
	density_ratio: float = 1.65,
	gravity_m: float = 15.24,
	dt: float = 0.01
) -> void:
	var bottom_y: float = body.global_position.y - body_half_height
	var top_y: float = body.global_position.y + body_half_height
	if bottom_y >= water_surface_y:
		return
	body.sleeping = false
	var submerged_h: float = clampf(water_surface_y - bottom_y, 0.0, top_y - bottom_y)
	var f_sub: float = submerged_h / maxf(top_y - bottom_y, 0.001)
	var buoy_force: float = body.mass * gravity_m * density_ratio * f_sub
	var centroid_offset := Vector3(0.0, -body_half_height * (1.0 - f_sub) * 0.5, 0.0)
	body.apply_force(Vector3.UP * buoy_force, centroid_offset)
	# Implicit fluid drag: v_{t+dt} = v_t / (1 + c_drag * f_sub * dt)
	body.linear_velocity = apply_implicit_damping(body.linear_velocity, Vector3.ZERO, 2.8 * f_sub, dt)
	body.angular_velocity = apply_implicit_damping(body.angular_velocity, Vector3.ZERO, 3.2 * f_sub, dt)
