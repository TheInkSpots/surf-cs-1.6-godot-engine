class_name DroppedWeapon
extends RigidBody3D

## Physical world weapon / C4 pickup dropped via [G] or on carrier death.
## Preserves exact clip/reserve ammo and enforces a short dropper cooldown.

var weapon_id: StringName = &"glock"
var clip: int = 0
var reserve: int = 0
var dropper_id: int = -1
var pickup_cooldown: float = 0.6

static func spawn(
	parent: Node3D,
	wid: StringName,
	clip_amt: int,
	reserve_amt: int,
	world_pos: Vector3,
	throw_vel: Vector3,
	from_actor_id: int = -1
) -> RigidBody3D:
	var dw: RigidBody3D = new()
	dw.weapon_id = wid
	dw.clip = clip_amt
	dw.reserve = reserve_amt
	dw.dropper_id = from_actor_id
	dw.pickup_cooldown = 0.65 if from_actor_id >= 0 else 0.15
	dw.mass = 2.4
	dw.collision_layer = SourceConstants.LAYER_PROPS
	dw.collision_mask = SourceConstants.LAYER_WORLD | SourceConstants.LAYER_PROPS
	dw.linear_damp = 0.4
	dw.angular_damp = 0.5
	dw.global_position = world_pos

	var data: WeaponData = WeaponCatalog.get_weapon(wid)
	var is_c4: bool = wid == &"c4"
	var sz := Vector3(0.24, 0.10, 0.18) if is_c4 else (Vector3(0.10, 0.12, 0.34) if data.slot == WeaponData.Slot.SECONDARY else Vector3(0.12, 0.14, 0.68))

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	dw.add_child(cs)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.28, 0.18) if is_c4 else data.body_color.lightened(0.15)
	mat.roughness = 0.42
	mat.metallic = 0.45
	if is_c4:
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.25, 0.15)
		mat.emission_energy_multiplier = 0.9

	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	bm.material = mat
	mi.mesh = bm
	dw.add_child(mi)

	var lbl := Label3D.new()
	lbl.text = "C4 BOMB" if is_c4 else data.display_name
	lbl.position = Vector3(0.0, 0.28, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 24
	lbl.outline_size = 6
	lbl.modulate = Color(1.0, 0.35, 0.25) if is_c4 else Color(0.92, 0.95, 1.0)
	dw.add_child(lbl)

	parent.add_child(dw)
	dw.linear_velocity = throw_vel
	return dw

func _physics_process(delta: float) -> void:
	if pickup_cooldown > 0.0:
		pickup_cooldown = maxf(pickup_cooldown - delta, 0.0)

func can_actor_pick_up(actor_id: int) -> bool:
	if pickup_cooldown > 0.0 and actor_id == dropper_id:
		return false
	return true
