class_name BulletRay
extends RefCounted
## The way of a bullet. Collision shapes are made for walking: a box around a round tank, a slab under a stair. A bullet that
## only knew them would stop in the air beside the tank. So it uses them to find things quickly and then looks whether anything
## is drawn on its way through the shape (room_picture.gd). If not, it flies on.
## Rooms carry their picture in the meta PICTURE, single things get theirs with the first shot. Enemies and whatever has no model on
## its body stop it at their shape.
## Player, camera, enemies and the grappling hook keep using the shapes alone.

const PICTURE := &"picture"
const LOOKS := &"looks"   ## meta of a body whose models hang on another node
const EXACT := &"exact"   ## meta of a shape that is drawn as this very box: walls, floors, plain blocks. Nothing to look up
const Picture := preload("res://game/world/room_picture.gd")
const SKIN := 0.05        ## m around a shape in which drawn trim still belongs to it, along the shot
const STEP := 0.001
const MOST := 24          ## shapes one bullet can pass

static func cast(space: PhysicsDirectSpaceState3D, q: PhysicsRayQueryParameters3D) -> Dictionary:
	var hit := space.intersect_ray(q)
	if hit.is_empty() or _picture(hit.collider) == null:
		return hit
	var from := q.from
	var to := q.to
	var end := to
	var dir := (end - from).normalized()
	var best := {}
	for i in MOST:
		var body := hit.collider as CollisionObject3D
		var picture := _picture(body)
		if picture == null or not picture.ready():
			best = hit
			break
		var id := body.shape_find_owner(hit.shape)
		if body.shape_owner_get_owner(id).has_meta(EXACT):
			best = hit
			break
		var at: Vector3 = hit.position
		var out := _leave(body, id, at, dir)
		var a := at - dir * minf(SKIN, at.distance_to(from))
		var b := at + dir * minf(out + SKIN, at.distance_to(end))
		var seen: Dictionary = picture.cast(body, hit.shape, a, b)
		if not seen.is_empty() and (best.is_empty() or from.distance_to(seen.position) < from.distance_to(best.position) + 0.002):   # the later body is the nearer one: a machine inside the box of the room
			best = hit
			best.position = seen.position
			best.normal = seen.normal if seen.normal.dot(dir) <= 0.0 else -seen.normal
			end = seen.position
		# Somebody may stand in front of what is drawn, or the next shape begins inside this one.
		q.from = at + dir * STEP
		q.to = end
		if (end - q.from).dot(dir) <= 0.0:
			break
		hit = space.intersect_ray(q)
		if hit.is_empty():
			break
	q.from = from
	q.to = to
	return best

static func _picture(what: Object) -> Picture:
	if what.has_meta(PICTURE):
		var known: Variant = what.get_meta(PICTURE)
		return known if known is RefCounted else null
	if not (what is StaticBody3D or what is RigidBody3D):
		return null
	var it: Picture = Picture.of(what)
	what.set_meta(PICTURE, it if it != null else false)
	return it

## Metres from `at` on the skin of a box to where the shot leaves it again.
static func _leave(body: CollisionObject3D, id: int, at: Vector3, dir: Vector3) -> float:
	var box := body.shape_owner_get_shape(id, 0) as BoxShape3D
	if box == null:
		return 4.0
	var inv := (body.global_transform * body.shape_owner_get_transform(id)).affine_inverse()
	var p := inv * at
	var d := inv.basis * dir
	var out := INF
	for k in 3:
		if absf(d[k]) > 0.00001:
			out = minf(out, (signf(d[k]) * box.size[k] * 0.5 - p[k]) / d[k])
	return maxf(out, 0.0)
