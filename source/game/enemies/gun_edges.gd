extends RefCounted
## Upper and lower edge of a gun every few centimetres, for holding it clear of the vest. The points of a mesh have to be fetched
## back from the graphics card, which stands still for that: 117 to 143 ms when a guard drew his spare revolver for the first time.
## So the warm-up (ItemWarm) asks once for every gun and every fitting, and here they stay.

const STEP := 0.07
const POINTS := 1200
static var _points := {}       ## mesh -> some of its corners
static var _edges := {}        ## mesh and its place on the gun -> [upper, lower edge]

## [slot -> highest point, slot -> lowest point] of everything on the gun that can be seen up close, in the frame of the gun.
static func of(gun: Node3D) -> Array:
	var top := {}
	var low := {}
	var inv := gun.global_transform.affine_inverse()
	for m: MeshInstance3D in gun.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or m.visibility_range_begin > 0.0:
			continue
		var part := _piece(m.mesh, inv * m.global_transform)
		for slot: int in part[0]:
			if not top.has(slot) or (part[0][slot] as Vector3).y > (top[slot] as Vector3).y:
				top[slot] = part[0][slot]
			if not low.has(slot) or (part[1][slot] as Vector3).y < (low[slot] as Vector3).y:
				low[slot] = part[1][slot]
	return [top, low]

static func _piece(mesh: Mesh, to: Transform3D) -> Array:
	var key := [mesh, to.origin.snappedf(0.001), to.basis.x.snappedf(0.001), to.basis.y.snappedf(0.001)]
	if _edges.has(key):
		return _edges[key]
	if not _points.has(mesh):
		var faces := mesh.get_faces()
		var some := PackedVector3Array()
		for i in range(0, faces.size(), maxi(1, faces.size() / POINTS)):
			some.append(faces[i])
		_points[mesh] = some
	var top := {}
	var low := {}
	for corner: Vector3 in _points[mesh]:
		var p := to * corner
		var slot := int(floorf(p.z / STEP))
		if not top.has(slot) or p.y > (top[slot] as Vector3).y:
			top[slot] = p
		if not low.has(slot) or p.y < (low[slot] as Vector3).y:
			low[slot] = p
	_edges[key] = [top, low]
	return _edges[key]
