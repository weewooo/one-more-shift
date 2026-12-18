class_name Hitbox
extends Area3D
## Hit zone on a Damageable. Lives on physics layer 2 ("hitbox"), found by weapon rays.

@export var zone: WeaponDef.Zone = WeaponDef.Zone.BODY
var damageable: Damageable

func _init() -> void:
	collision_layer = 2
	collision_mask = 0
	monitoring = false

## `amount` is final damage for this zone (weapon already applied multipliers).
func apply_hit(amount: float, info: Dictionary = {}) -> bool:
	if damageable == null:
		return false
	info["zone"] = zone
	var attachment := get_parent() as BoneAttachment3D
	if attachment != null:
		info["hit_bone"] = attachment.bone_name
	return damageable.take_damage(amount, info)
