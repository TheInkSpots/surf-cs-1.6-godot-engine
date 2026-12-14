class_name HitboxZone
extends Area3D

## 4-zone CS 1.6 segmented hitbox Area3D (Head 4.0x, Stomach 1.25x, Chest 1.0x, Legs 0.75x).
## Lives on SourceConstants.LAYER_HITBOX and forwards shots to its owning actor.

@export var hit_group: int = SourceConstants.HitGroup.CHEST
var owner_actor: Node = null

func _ready() -> void:
	collision_layer = SourceConstants.LAYER_HITBOX
	collision_mask = 0
	monitoring = false
	monitorable = true

func receive_hitbox_shot(
	base_damage: float,
	armor_ratio: float,
	attacker_id: int,
	attacker_name: String,
	attacker_team: int,
	weapon_id: StringName,
	wallbang: bool = false
) -> Dictionary:
	if owner_actor != null and owner_actor.has_method(&"apply_hit_damage"):
		return owner_actor.apply_hit_damage(
			base_damage,
			armor_ratio,
			hit_group,
			attacker_id,
			attacker_name,
			attacker_team,
			weapon_id,
			wallbang
		)
	return {"hit": false, "headshot": false, "killed": false}
