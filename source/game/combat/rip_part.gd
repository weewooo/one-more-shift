class_name RipPart
extends Node3D
## A part an enemy carries that the hook tears off: shield, later weapons or armour. Child of the bearer, front = local -Z.
## Its MeshInstance3D children are the look, its CollisionObject3D children (bullet blocker) go away with it.
##
## Bearer side: create it, `set_bearer(self)`, connect `ripped` and react there (stagger, open guard). It may be freed or
## `locked` at any time. Hook side: HookAssist finds it through GROUP, Lash calls `rip`. Decided where the hook is decided
## (solo or host). A guest replays the same call with the replicated `info` (keys: velocity, time, point, dir, source, tags).

signal ripped(part: RipPart, info: Dictionary)

const GROUP := &"hook_part"

@export var kind: StringName = &"shield"
@export var box := Vector3(0.68, 1.18, 0.10)          ## collision of the loose prop
@export var box_centre := Vector3(0.0, 0.01, -0.09)
@export var weight := 14.0                             ## kg of the loose prop
@export var surface: StringName = &"metal"
@export var front_only := true                         ## only from the side it covers
@export var locked := false                            ## true: the hook ignores it (boss phase, already broken)

var bearer: Node3D
var gone := false

func _ready() -> void:
	add_to_group(GROUP)

func set_bearer(n: Node3D) -> void:
	bearer = n

func hook_point() -> Vector3:
	return to_global(box_centre)

func hook_radius() -> float:
	return maxf(0.3, minf(box.x, box.y) * 0.6)

func can_rip(eye: Vector3) -> bool:
	if gone or locked or not is_inside_tree() or not is_visible_in_tree():
		return false
	if is_instance_valid(bearer) and not Lash.live_target(bearer):
		return false
	return not front_only or (eye - global_position).dot(-global_basis.z) > 0.0

## Bodies a sight ray has to ignore: the bearer and the part's own blocker.
func own_bodies() -> Array[RID]:
	var out: Array[RID] = []
	if bearer is CollisionObject3D:
		out.append((bearer as CollisionObject3D).get_rid())
	for n: CollisionObject3D in find_children("*", "CollisionObject3D", true, false):
		out.append(n.get_rid())
	return out

## Tears it off and returns the loose prop, or null. `info.velocity` is the flight in m/s.
func rip(info: Dictionary) -> LashableProp:
	if gone or not is_inside_tree():
		return null
	gone = true
	remove_from_group(GROUP)
	var prop := RipProp.new()
	prop.setup(self)
	var room: Node = get_tree().current_scene if get_tree().current_scene != null else get_tree().root
	if is_instance_valid(bearer) and bearer.get_parent() != null:
		room = bearer.get_parent()     # stays with its area when the world origin shifts
	room.add_child(prop)
	prop.global_transform = global_transform.orthonormalized().translated_local(box_centre)
	prop.reset_physics_interpolation()
	if bearer is PhysicsBody3D:
		prop.add_collision_exception_with(bearer)
	var player := Launch.find_player(get_tree())
	if player is PhysicsBody3D:
		prop.add_collision_exception_with(player)
	prop.launch(info.get("velocity", Vector3.ZERO), {"source": "rip", "tags": Launch.merge_tags(info.get("tags", []), ["rip_" + String(kind)])})
	prop.brake_in = float(info.get("time", 0.0))
	hide()
	for n: CollisionObject3D in find_children("*", "CollisionObject3D", true, false):
		n.collision_layer = 0
		n.collision_mask = 0
	ripped.emit(self, info)
	queue_free()
	return prop
