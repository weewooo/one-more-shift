extends RefCounted
## What is drawn in a room, for bullets (bullet_ray.gd): the triangles of the room's own mesh and of the models standing in it.
## The shapes players walk against are boxes. Asking the picture itself keeps every prop right without a second set of shapes
## that somebody has to draw by hand, new ones included. Nothing here is in the physics world: it costs only when a shot asks.

const BOOK := "res://game/data/chunks/picture_book.res"     ## written by tools/bake_rooms.tscn before an export
const SOFT := [&"contact", &"grime", &"grime_heavy", &"stain", &"stain_heavy", &"wet_film", &"soil_soft", &"moss_soft", &"sand_soft", &"ow_beam"]

static var _models := {}               ## key of a mesh -> TriangleMesh
static var faces := {}                 ## key of a mesh -> its triangles, only while the book is being written
static var recording := false
static var _book := {}
static var _book_read := false
static var _lock := Mutex.new()

var _parts: Array = []                 ## [vertices, indices] until the task has put them together. Single things: [node, mesh, TriangleMesh]
var _room: TriangleMesh                ## null for a single thing
var _done := false
var _root: Node                        ## of a single thing: its models hang on it
var _things: Array = []                ## [TriangleMesh, way into its space, box in the room]
var _near := {}                        ## [body, shape] -> the things that reach into it
var _task := -1
var _job := {}
var _home: Node3D                      ## the room itself, for what is put into it later and may move: `_dyn` of ChunkBase
var _guests: Node                      ## the `_dyn` that _near was made with. A room from the pool gets a new one
var _guests_near := {}                 ## [body, shape] -> its models close to this shape
var _loose := {}                       ## metre cells that a shape which is not exact reaches: only triangles there are kept

func add(meshes: Dictionary) -> void:
	for key: StringName in meshes:
		if key not in SOFT:
			_parts.append([meshes[key]["v"], meshes[key]["i"]])

## Room finished: collects its models and puts the triangles in order on another thread.
func seal(room: Node3D, bodies: Array) -> void:
	_home = room
	for ch in room.get_children():
		if ch.name == &"Mesh" and not ch is MeshInstance3D:
			for part: Node in ch.get_children():
				if part is Node3D and not part is CollisionObject3D and not String(part.name).begins_with("Shell_"):
					_collect(part, ch.transform * (part as Node3D).transform)
		elif ch is Node3D and not ch is CollisionObject3D and not ch is ChunkBase and ch.name not in [&"Mesh", &"Skyline", &"SkylineTowers", &"Markers", &"Dynamic"]:
			_collect(ch, (ch as Node3D).transform)
	for body: Node in bodies:
		body.set_meta(BulletRay.PICTURE, self)
		for cs: CollisionShape3D in body.get_children():
			if not cs.shape is BoxShape3D:          # rocks, branches: made from the drawn faces themselves
				cs.set_meta(BulletRay.EXACT, true)
			elif not cs.has_meta(BulletRay.EXACT):
				var size: Vector3 = (cs.shape as BoxShape3D).size
				_mark((cs.transform * AABB(-size * 0.5, size)).grow(BulletRay.SKIN))
	_start()

## A mesh that carries its own shape and may leave the room later (bought doors).
func seal_alone(mesh: Node) -> void:
	mesh.set_meta(BulletRay.PICTURE, self)
	_start()

## One thing that stands or moves for itself (machine, loose prop, door, barrel), made at the first shot at it. Its models are asked where
## they are at that moment, a fan turns. Null when nothing drawn hangs on this body or it is somebody with bones: then its shape counts.
static func of(body: CollisionObject3D) -> RefCounted:
	var it := new()
	it._root = body.get_meta(BulletRay.LOOKS, body)
	if not it._gather(it._root) or it._parts.is_empty():
		return null
	it._done = true
	return it

func _gather(n: Node) -> bool:
	for ch in n.get_children():
		if ch is CollisionObject3D:
			continue
		if ch is MeshInstance3D and ch.mesh != null:
			if ch.skin != null:
				return false
			_parts.append([ch, ch.mesh, _model(ch.mesh)])
		if not _gather(ch):
			return false
	return true

func _now(inv: Transform3D) -> Array:
	var out := []
	for part: Array in _parts:
		if not is_instance_valid(part[0]) or part[0].mesh == null or not _shown(part[0], _root):
			continue
		if part[0].mesh != part[1]:
			part[1] = part[0].mesh
			part[2] = _model(part[1])
		out.append([part[2], (inv * (part[0] as Node3D).global_transform).affine_inverse()])
	return out

## A supply crate that has left keeps its shape. Whether the zone around it is drawn at the moment does not matter.
func _shown(n: Node, top: Node) -> bool:
	while n != top and n != null:
		if n is Node3D and not n.visible:
			return false
		n = n.get_parent()
	return true

func ready() -> bool:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_room = _job.room
		_job = {}
		_done = true
	return _task < 0 and _done

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)

## The task knows only `_job`: a room can be thrown away while it runs.
func _start() -> void:
	_job = {"parts": _parts, "loose": _loose}
	_parts = []
	_loose = {}
	_task = WorkerThreadPool.add_task(_build.bind(_job), false, "room picture")

static func _build(job: Dictionary) -> void:
	var all := PackedVector3Array()
	var t := Time.get_ticks_usec()
	var before := 0
	for part: Array in job.parts:
		before += (part[1] as PackedInt32Array).size() / 3
		if job.loose.is_empty():
			_unfold(part[0], part[1], all)
		else:
			_keep(part[0], part[1], all, job.loose)
	var room := TriangleMesh.new()
	if not all.is_empty():
		room.create_from_faces(all)
	job["room"] = room
	job.parts.clear()                  # not kept until the first shot
	if ChunkBase.tracing:
		print("PICTURE %d of %d triangles kept, %.0f ms" % [all.size() / 3, before, (Time.get_ticks_usec() - t) / 1000.0])

static func _unfold(v: PackedVector3Array, ii: PackedInt32Array, all: PackedVector3Array) -> void:
	var at := all.size()
	all.resize(at + ii.size())
	for k in ii.size():
		all[at + k] = v[ii[k]]

func _mark(a: AABB) -> void:
	var from := Vector3i(a.position.floor())
	var to := Vector3i(a.end.floor())
	for x in range(from.x, to.x + 1):
		for y in range(from.y, to.y + 1):
			for z in range(from.z, to.z + 1):
				_loose[Vector3i(x, y, z)] = true

## Faces come as pairs of triangles, so two at a time.
static func _keep(v: PackedVector3Array, ii: PackedInt32Array, all: PackedVector3Array, loose: Dictionary) -> void:
	for k in range(0, ii.size(), 6):
		var last := mini(k + 6, ii.size())
		var low := v[ii[k]]
		var high := low
		for n in range(k + 1, last):
			var p := v[ii[n]]
			low = low.min(p)
			high = high.max(p)
		if _touches(loose, Vector3i(low.floor()), Vector3i(high.floor())):
			for n in range(k, last):
				all.append(v[ii[n]])

static func _touches(loose: Dictionary, from: Vector3i, to: Vector3i) -> bool:
	if from == to:
		return loose.has(from)
	if (to.x - from.x + 1) * (to.y - from.y + 1) * (to.z - from.z + 1) > 200:
		return true
	for x in range(from.x, to.x + 1):
		for y in range(from.y, to.y + 1):
			for z in range(from.z, to.z + 1):
				if loose.has(Vector3i(x, y, z)):
					return true
	return false

func _collect(n: Node, xf: Transform3D) -> void:
	if n is MeshInstance3D and n.mesh != null and n.visible:
		_things.append([_model(n.mesh), xf.affine_inverse(), xf * (n.mesh as Mesh).get_aabb()])
	for ch in n.get_children():
		if ch is Node3D:
			_collect(ch, xf * (ch as Node3D).transform)

## Nearest drawn point on a-b (world space) in the room and in the models that reach into this shape: {position, normal} or empty.
func cast(body: CollisionObject3D, shape: int, a: Vector3, b: Vector3) -> Dictionary:
	var to_world := body.global_transform
	var inv := to_world.affine_inverse()
	var p := inv * a
	var q := inv * b
	var best := _room.intersect_segment(p, q) if _room != null else {}
	for thing: Array in (_reaching(body, shape) + _visiting(body, shape, inv, p, q) if _room != null else _now(inv)):
		var way: Transform3D = thing[1]
		var seen: Dictionary = (thing[0] as TriangleMesh).intersect_segment(way * p, way * q)
		if seen.is_empty():
			continue
		var back := way.affine_inverse()
		var at: Vector3 = back * (seen.position as Vector3)
		if best.is_empty() or p.distance_squared_to(at) < p.distance_squared_to(best.position):
			best = {"position": at, "normal": (way.basis.transposed() * (seen.normal as Vector3)).normalized()}
	if best.is_empty():
		return best
	return {"position": to_world * (best.position as Vector3), "normal": (to_world.basis * (best.normal as Vector3)).normalized()}

## Shapes added after seal() may not carry the EXACT marker.
static func _box(body: CollisionObject3D, shape: int) -> AABB:
	var id := body.shape_find_owner(shape)
	var resource := body.shape_owner_get_shape(id, 0)
	var pose := body.shape_owner_get_transform(id)
	if resource is BoxShape3D:
		return pose * AABB(-resource.size * 0.5, resource.size)
	return pose * resource.get_debug_mesh().get_aabb()

func _reaching(body: CollisionObject3D, shape: int) -> Array:
	var key := [body, shape]
	if not _near.has(key):
		var box := _box(body, shape).grow(BulletRay.SKIN)
		_near[key] = _things.filter(func(t: Array) -> bool: return box.intersects(t[2]))
	return _near[key]

## A car on the line hangs on its own node, the box under it belongs to the room. Asked where it is at this moment.
func _visiting(body: CollisionObject3D, shape: int, inv: Transform3D, p: Vector3, q: Vector3) -> Array:
	var now: Variant = _home.get(&"_dyn") if is_instance_valid(_home) else null
	if not is_instance_valid(now):
		return []
	if not is_instance_valid(_guests) or _guests != now:
		_guests = now
		_guests_near.clear()
	var key := [body, shape]
	if not _guests_near.has(key):
		var box := _box(body, shape).grow(3.0)
		_guests_near[key] = _guests.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool:
			return m.mesh != null and m.skin == null and not _loose_body(m) and box.intersects((inv * m.global_transform) * m.get_aabb()))
	var out := []
	for m: Variant in _guests_near[key]:
		if not is_instance_valid(m) or m.mesh == null or not _shown(m, _guests):
			continue
		var pose: Transform3D = inv * (m as MeshInstance3D).global_transform
		if (pose * (m as MeshInstance3D).get_aabb()).grow(0.01).intersects_segment(p, q):
			out.append([_model(m.mesh), pose.affine_inverse()])
	return out

## Loose props answer for themselves and roll away.
func _loose_body(n: Node) -> bool:
	while n != _guests:
		if n is RigidBody3D:
			return true
		n = n.get_parent()
	return false

## The same model stands in many rooms. Its triangles come from the book of the export, or from the driver when there is none.
static func _model(mesh: Mesh) -> TriangleMesh:
	var key := key_of(mesh)
	_lock.lock()
	if not _book_read:
		_book_read = true
		if ChunkLibrary.use_book and ResourceLoader.exists(BOOK):
			_book = load(BOOK).get_meta(&"faces")
	var out: TriangleMesh = _models.get(key)
	_lock.unlock()
	if out != null and (not recording or faces.has(key)):
		return out
	# Without the lock: a room on another thread that asks the driver waits for the main thread, which may want a model itself.
	var all: PackedVector3Array = _book.get(key, PackedVector3Array())
	if all.is_empty():
		all = _read(mesh)
	out = TriangleMesh.new()
	if not all.is_empty():
		out.create_from_faces(all)
	_lock.lock()
	if recording:
		faces[key] = all
	_models[key] = out
	_lock.unlock()
	return out

static func _read(mesh: Mesh) -> PackedVector3Array:
	var all := PackedVector3Array()
	for s in mesh.get_surface_count():
		var m := mesh.surface_get_material(s) as BaseMaterial3D
		if m != null and m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
			continue                    # light beams, glows
		var a := mesh.surface_get_arrays(s) if not mesh is PrimitiveMesh else (mesh as PrimitiveMesh).get_mesh_arrays()
		if a[Mesh.ARRAY_INDEX] == null:
			all.append_array(a[Mesh.ARRAY_VERTEX])
		else:
			_unfold(a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_INDEX], all)
	return all

## Known without asking the driver.
static func key_of(mesh: Mesh) -> String:
	var size := mesh.get_aabb()
	var key := "%.4v %.4v" % [size.position, size.size]
	for s in mesh.get_surface_count():
		key += " %d" % (mesh as ArrayMesh).surface_get_array_index_len(s) if mesh is ArrayMesh else " p"
	return key
