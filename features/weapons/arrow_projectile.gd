class_name ArrowProjectile
extends Node3D

## Gravity-arced physical Longbow Arrow with swept per-tick collision (zero tunneling).
## Deals headshot/body damage to actors, pushes RigidBody3D props, and sticks into surfaces.

const GRAVITY_M: float = 11.5

var velocity: Vector3 = Vector3.ZERO
var damage: float = 85.0
var shooter_id: int = 0
var shooter_name: String = "Player"
var shooter_team: int = SourceConstants.Team.TERRORIST
var exclude_rids: Array[RID] = []

var _stuck: bool = false
var _life: float = 8.0

static func spawn(
	parent: Node3D,
	origin: Vector3,
	dir: Vector3,
	speed_m: float,
	dmg: float,
	from_id: int,
	from_name: String,
	from_team: int,
	excl: Array[RID]
) -> Node3D:
	var arrow: Node3D = new()
	arrow.velocity = dir.normalized() * speed_m
	arrow.damage = dmg
	arrow.shooter_id = from_id
	arrow.shooter_name = from_name
	arrow.shooter_team = from_team
	arrow.exclude_rids = excl
	parent.add_child(arrow)
	arrow.global_position = origin
	var up_ref: Vector3 = Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	arrow.look_at(origin + dir, up_ref)
	arrow.call(&"_build_mesh")
	return arrow

func _build_mesh() -> void:
	var shaft_mat := StandardMaterial3D.new()
	shaft_mat.albedo_color = Color(0.48, 0.32, 0.16)
	shaft_mat.roughness = 0.75
	var tip_mat := StandardMaterial3D.new()
	tip_mat.albedo_color = Color(0.78, 0.82, 0.88)
	tip_mat.metallic = 0.75
	tip_mat.roughness = 0.3
	var fletch_mat := StandardMaterial3D.new()
	fletch_mat.albedo_color = Color(0.92, 0.25, 0.20) if shooter_team == SourceConstants.Team.TERRORIST else Color(0.28, 0.68, 1.0)

	var shaft := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.022, 0.022, 0.72)
	sm.material = shaft_mat
	shaft.mesh = sm
	add_child(shaft)

	var tip := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(0.04, 0.04, 0.12)
	tm.material = tip_mat
	tip.mesh = tm
	tip.position = Vector3(0.0, 0.0, -0.38)
	add_child(tip)

	var fletch := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.075, 0.015, 0.14)
	fm.material = fletch_mat
	fletch.mesh = fm
	fletch.position = Vector3(0.0, 0.0, 0.30)
	add_child(fletch)

func _physics_process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return
	if _stuck:
		return

	velocity.y -= GRAVITY_M * delta
	var prev_pos: Vector3 = global_position
	var next_pos: Vector3 = prev_pos + velocity * delta

	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(prev_pos, next_pos)
	q.exclude = exclude_rids
	q.collision_mask = SourceConstants.LAYER_WORLD | SourceConstants.LAYER_HITBOX | SourceConstants.LAYER_PROPS | SourceConstants.LAYER_PLAYER_HULL
	q.collide_with_areas = true
	q.collide_with_bodies = true
	var res: Dictionary = space.intersect_ray(q)

	if not res.is_empty():
		var hit_pos: Vector3 = res["position"]
		var col: Object = res.get("collider")
		global_position = hit_pos
		if col != null:
			if col.has_method(&"receive_hitbox_shot"):
				var hit_res: Dictionary = col.receive_hitbox_shot(damage, 0.85, shooter_id, shooter_name, shooter_team, &"longbow")
				if hit_res.get("hit", false) and shooter_id == 0:
					EventBus.hitmarker_triggered.emit(hit_res.get("headshot", false), hit_res.get("killed", false))
				queue_free()
				return
			elif col.has_method(&"apply_hit_damage"):
				col.apply_hit_damage(damage * 0.72, 0.85, SourceConstants.HitGroup.CHEST, shooter_id, shooter_name, shooter_team, &"longbow")
				queue_free()
				return
			elif col is RigidBody3D:
				(col as RigidBody3D).apply_impulse(velocity.normalized() * 14.0, hit_pos - (col as RigidBody3D).global_position)
		_stuck = true
		_life = minf(_life, 6.0)
		return

	global_position = next_pos
	if velocity.length_squared() > 0.5:
		var dir: Vector3 = velocity.normalized()
		var up_ref: Vector3 = Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
		look_at(next_pos + dir, up_ref)
