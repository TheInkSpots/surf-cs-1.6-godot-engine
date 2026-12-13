class_name HEGrenade
extends RigidBody3D

## Deterministic tick-fused CS 1.6 HE Grenade (Jolt RigidBody3D).
## Detonates after 1.65s (165 physics ticks at 100 Hz) applying VPhysics
## radial blast damage and knockback impulses.

var thrower_id: int = 0
var thrower_name: String = "Player"
var thrower_team: int = SourceConstants.Team.TERRORIST
var fuse_ticks_left: int = 165
var blast_radius_hu: float = 350.0
var max_damage: float = 98.0

func _ready() -> void:
	collision_layer = SourceConstants.LAYER_PROPS
	collision_mask = SourceConstants.LAYER_WORLD | SourceConstants.LAYER_PROPS
	mass = 0.65
	continuous_cd = true
	linear_damp = 0.25
	angular_damp = 0.4

	var shape_node := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.09
	shape_node.shape = sphere
	add_child(shape_node)

	var mesh_inst := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.085
	mesh.height = 0.17
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.24, 0.35, 0.20)
	mat.roughness = 0.55
	mesh.material = mat
	mesh_inst.mesh = mesh
	add_child(mesh_inst)

func _physics_process(_delta: float) -> void:
	fuse_ticks_left -= 1
	if fuse_ticks_left <= 0:
		_detonate()

func _detonate() -> void:
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var hits: Array[Dictionary] = VPhysicsHelpers.apply_radial_explosion(
		space_state,
		global_position,
		blast_radius_hu,
		max_damage,
		1.15,
		[get_rid()]
	)

	for hit: Dictionary in hits:
		var actor: Node = hit["node"]
		if actor != null and actor.has_method(&"apply_blast_damage"):
			actor.apply_blast_damage(
				hit["damage"],
				hit["knockback_hu"],
				thrower_id,
				thrower_name,
				thrower_team,
				&"hegrenade"
			)

	# Spawn 3D fireball/smoke/debris VFX + audio burst at world parent
	var parent_node: Node = get_parent()
	if parent_node != null and parent_node is Node3D:
		ExplosionVFX.spawn(parent_node as Node3D, global_position, 1.0)
		var sfx := AudioStreamPlayer3D.new()
		sfx.stream = ProceduralAudio.get_sfx(&"explosion")
		sfx.global_position = global_position
		sfx.unit_size = 14.0
		parent_node.add_child(sfx)
		sfx.play()
		sfx.finished.connect(sfx.queue_free, CONNECT_ONE_SHOT)

	queue_free()
