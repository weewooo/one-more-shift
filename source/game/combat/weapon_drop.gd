extends RigidBody3D
## A firearm stays with its corpse. Taking it retires the body without invalidating the
## mesh references the corpse still uses for its fade. Knives remain ordinary props.

const Mods = preload("res://game/weapons/attachment_catalog.gd")
const GROUP := &"weapon_drop"
var weapon: WeaponDef
var center := Vector3.ZERO

func offer(id: StringName, local_center: Vector3, attachment_ids: Array = []) -> void:
	if id not in [&"ar", &"smg", &"pump", &"sniper"] or not ResourceLoader.exists(Loadout.def_path(id)):
		return
	var daily := is_inside_tree() and not DailySeed.active(get_tree()).is_empty()
	weapon = Mods.apply(Loadout.def_for(id), [] if daily else attachment_ids)
	center = local_center
	add_to_group(GROUP)

func take() -> void:
	remove_from_group(GROUP)
	weapon = null
	hide()
	freeze = true
	collision_mask = 0

## Reject another floor, a weapon behind the player, and cover between eye and gun.
## Return the angle score so the best-aligned of several drops wins.
func alignment(camera: Camera3D) -> float:
	if weapon == null or is_queued_for_deletion() or not is_visible_in_tree():
		return -1.0
	var eye := camera.global_position
	var pos := to_global(center)
	var delta := pos - eye
	if delta.length_squared() > weapon.pickup_reach * weapon.pickup_reach:
		return -1.0
	var score := -camera.global_basis.z.dot(delta.normalized())
	if score < cos(deg_to_rad(weapon.pickup_cone_deg)):
		return -1.0
	var ray := PhysicsRayQueryParameters3D.create(eye, pos, 1)
	return score if get_world_3d().direct_space_state.intersect_ray(ray).is_empty() else -1.0
