class_name RagdollActor
extends Node3D

## Articulated 6-body Jolt Physics Ragdoll (Torso, Head, 2 Arms, 2 Legs)
## joined via ConeTwistJoint3D constraints. Lives on LAYER_PROPS so it reacts
## to bullets, HE grenade explosions, and the Gravity Gun.

var lifetime: float = 20.0 ## <= 0 means persistent (for sandbox testing bays)
var _age: float = 0.0
var torso: RigidBody3D

static func spawn(
	parent: Node3D,
	world_pos: Vector3,
	yaw: float,
	team_color: Color,
	initial_vel_m: Vector3 = Vector3.ZERO,
	impulse_vec: Vector3 = Vector3.ZERO,
	ttl: float = 20.0
) -> RagdollActor:
	var rag := RagdollActor.new()
	rag.lifetime = ttl
	parent.add_child(rag)
	rag.global_position = world_pos
	rag.rotation.y = yaw
	rag._build(team_color, initial_vel_m, impulse_vec)
	return rag

func _process(delta: float) -> void:
	if lifetime > 0.0:
		_age += delta
		if _age >= lifetime:
			queue_free()

func _build(team_color: Color, init_vel: Vector3, impulse: Vector3) -> void:
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = team_color
	body_mat.roughness = 0.72

	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.16, 0.17, 0.20)
	dark_mat.roughness = 0.8

	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.84, 0.68, 0.56)
	skin_mat.roughness = 0.75

	# 1. Torso (central hub body)
	torso = _make_limb("Torso", Vector3(0.42, 0.52, 0.24), Vector3(0.0, 0.86, 0.0), 18.0, body_mat, init_vel)
	# 2. Head
	var head: RigidBody3D = _make_limb("Head", Vector3(0.24, 0.24, 0.24), Vector3(0.0, 1.26, 0.0), 4.5, skin_mat, init_vel)
	# 3. Left & Right Arms
	var arm_l: RigidBody3D = _make_limb("ArmL", Vector3(0.14, 0.46, 0.14), Vector3(-0.30, 0.84, 0.0), 4.0, body_mat, init_vel)
	var arm_r: RigidBody3D = _make_limb("ArmR", Vector3(0.14, 0.46, 0.14), Vector3(0.30, 0.84, 0.0), 4.0, body_mat, init_vel)
	# 4. Left & Right Legs
	var leg_l: RigidBody3D = _make_limb("LegL", Vector3(0.17, 0.54, 0.18), Vector3(-0.12, 0.30, 0.0), 7.5, dark_mat, init_vel)
	var leg_r: RigidBody3D = _make_limb("LegR", Vector3(0.17, 0.54, 0.18), Vector3(0.12, 0.30, 0.0), 7.5, dark_mat, init_vel)

	# Connect via ConeTwistJoint3D (exclude_nodes_from_collision prevents self-jitter)
	_connect_joint(torso, head, Vector3(0.0, 1.13, 0.0), 0.75)
	_connect_joint(torso, arm_l, Vector3(-0.24, 1.04, 0.0), 1.35)
	_connect_joint(torso, arm_r, Vector3(0.24, 1.04, 0.0), 1.35)
	_connect_joint(torso, leg_l, Vector3(-0.12, 0.58, 0.0), 0.95)
	_connect_joint(torso, leg_r, Vector3(0.12, 0.58, 0.0), 0.95)

	if impulse.length_squared() > 0.01:
		torso.apply_central_impulse(impulse)
		head.apply_central_impulse(impulse * 0.45)

func _make_limb(
	limb_name: String,
	sz: Vector3,
	local_pos: Vector3,
	limb_mass: float,
	mat: Material,
	init_vel: Vector3
) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.name = limb_name
	rb.position = local_pos
	rb.mass = limb_mass
	rb.linear_damp = 0.45
	rb.angular_damp = 0.65
	rb.collision_layer = SourceConstants.LAYER_PROPS
	rb.collision_mask = SourceConstants.LAYER_WORLD | SourceConstants.LAYER_PROPS

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	rb.add_child(cs)

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	rb.add_child(mi)

	add_child(rb)
	rb.linear_velocity = init_vel
	return rb

func _connect_joint(a: RigidBody3D, b: RigidBody3D, local_anchor: Vector3, swing_rad: float) -> void:
	var j := ConeTwistJoint3D.new()
	j.position = local_anchor
	j.exclude_nodes_from_collision = true
	j.swing_span = swing_rad
	j.twist_span = 0.45
	add_child(j)
	j.node_a = j.get_path_to(a)
	j.node_b = j.get_path_to(b)
