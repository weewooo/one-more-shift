extends Node3D
## Bullet against picture: casts a grid of shots at every collision shape of the rooms of Arena, Push, Zombie and duel and compares
## where the bullet stops with what is drawn there. AIR = it stops at a shape although nothing is drawn within the tolerance around
## its way through that shape. THROUGH = it passes a drawn prop that has a shape.
##   .\tools\gd.ps1 res://tests/qa_solid.tscn '--' [--rooms=a,b] [--part=1/3] [--grid=7] [--out=./props.tsv] [--old]
## --old: the plain ray of 0.4.3, for before and after. One line per place in the code that made the shape, worst first.

const TOL := 0.03                      ## m a bullet may stop beside the picture
const SIDES := 8
const Picture := preload("res://game/world/room_picture.gd")
const Kit := preload("res://game/world/chunks/hall_kit.gd")
const DUEL := {"duel_freight": 1, "duel_turbine": 2, "duel_skybridge": 3, "duel_relay": 4, "duel_ring": 5}

var grid := 7
var old := false
var why := false                        ## names what a bullet passed although it is drawn
var _room: Node3D
var _faces: TriangleMesh
var _space: PhysicsDirectSpaceState3D
var _rows := {}                        ## "room|name" -> {shapes, shots, stops, air, far, drift, through, at}
var _shots := 0
var _sizes: Array = []                 ## [triangles, ms to put them in order, room]
var _costs: Array = []                 ## [us of a bullet with the picture, plain, slowest one, room]

func _ready() -> void:
	var rooms: Array = Array(ChunkLibrary.IDS).map(func(id: StringName) -> String: return String(id)) + ["zombie_match"] + DUEL.keys()
	var out := ""
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--rooms="):
			rooms = Array(v.split(","))
		elif a.begins_with("--part="):
			var k := int(v.get_slice("/", 0)) - 1
			var n := int(v.get_slice("/", 1))
			var mine := []
			for i in rooms.size():
				if i % n == k:
					mine.append(rooms[i])
			rooms = mine
		elif a.begins_with("--grid="):
			grid = int(v)
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a == "--old":
			old = true
		elif a == "--why":
			why = true
	ChunkMats.warm()
	ChunkBase.tracing = true
	var t0 := Time.get_ticks_msec()
	for r: String in rooms:
		await _survey(r)
	var keys := _rows.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return _rows[a].air * _rows[a].far > _rows[b].air * _rows[b].far)
	var lines := PackedStringArray(["room\tprop\tshapes\tstops\tair\tair_percent\tfarthest_cm\tfloating_cm\tthrough\tplace"])
	var air := 0
	var stops := 0
	for k: String in keys:
		var e: Dictionary = _rows[k]
		air += e.air
		stops += e.stops
		lines.append("%s\t%s\t%d\t%d\t%d\t%.1f\t%.0f\t%.0f\t%d\t%s" % [k.get_slice("|", 0), k.get_slice("|", 1), e.shapes, e.stops, e.air, 100.0 * e.air / maxi(1, e.stops), e.far * 100.0, e.drift * 100.0, e.through, e.at])
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		f.store_string("\n".join(lines))
		f.close()
	print("\n".join(lines.slice(0, 26)))
	_sizes.sort()
	_costs.sort()
	if ChunkLibrary.use_book:
		var missing: Array = _models_met().filter(func(k: String) -> bool: return not Picture._book.has(k))
		print("BOOK %d models, %d of %d met here are missing in it %s" % [Picture._book.size(), missing.size(), _models_met().size(), missing.slice(0, 5)])
	print("one bullet, us (now, plain, slowest, room): middle %s, dearest %s" % [_costs[_costs.size() / 2], _costs[-1]])
	print("triangles, ms: middle %s, largest %s" % [_sizes[_sizes.size() / 2], _sizes[-1]])
	print("SOLID %s: %d rooms, %d shots, %d stops at a shape, %d in the air, %d ms" % ["old" if old else "now", rooms.size(), _shots, stops, air, Time.get_ticks_msec() - t0])
	get_node("/root/AudioDirector").quit_game(0)

func _models_met() -> Array:
	return Picture._models.keys()

static func make(id: String) -> Node3D:
	if id == "zombie":
		var map := ZombieMap.create()
		if not map.built:
			map.build_static()
		return map
	if DUEL.has(id):
		var holder := Node3D.new()
		(load("res://game/world/online_maps.gd") as GDScript).build(holder, DUEL[id])
		return holder
	return ChunkLibrary.build_node(load(ChunkLibrary.scene_path(StringName(id))) as PackedScene)

## The machines, guns and traps a running match puts into the zombie map.
func _match() -> Node3D:
	get_tree().set_meta(&"oms_survival", true)
	ArenaRun.begin(get_tree(), 4)
	var arena := preload("res://game/world/enemy_arena.tscn").instantiate() as EnemyArena
	add_child(arena)
	while arena.rogue.solo == null or arena.rogue.solo.game == null:
		await get_tree().physics_frame
	arena.rogue.solo.game.rest_left = 9999.0
	(arena.get_node("Player") as Node3D).visible = false
	await get_tree().create_timer(0.5).timeout
	get_tree().remove_meta(&"oms_survival")
	return arena

func _survey(id: String) -> void:
	_room = await _match() if id == "zombie_match" else make(id)
	if _room == null:
		print("no room " + id)
		return
	if not _room.is_inside_tree():
		add_child(_room)
	if not id == "zombie_match" and _room.has_method(&"build_dynamic"):
		_room.call(&"build_dynamic")
	for i in 2:
		await get_tree().physics_frame
	for b: RigidBody3D in _room.find_children("*", "RigidBody3D", true, false):
		b.freeze = true
	await get_tree().physics_frame
	for body: Node in _room.find_children("*", "StaticBody3D", true, false):
		while body.has_meta(BulletRay.PICTURE) and not body.get_meta(BulletRay.PICTURE).ready():      # put in order on another thread
			await get_tree().physics_frame
	_space = get_world_3d().direct_space_state
	var where := id
	if DUEL.has(id) or id == "zombie_match":
		where += " (duel)" if DUEL.has(id) else " (Zombie)"
	else:
		var m := (_room as ChunkBase).meta()
		var def := (_room as ChunkBase).make_def(StringName(id), m["biome"], m["weight"], m["tags"])
		where += " (Arena, Push)" if not ArenaRun.eligible([def]).is_empty() else " (Push)"
	var all := drawn(_room)
	var t0 := Time.get_ticks_usec()
	_faces = TriangleMesh.new()
	_faces.create_from_faces(all)
	_sizes.append([all.size() / 3, (Time.get_ticks_usec() - t0) / 1000.0, id])
	for body: Node in _room.find_children("*", "PhysicsBody3D", true, false):
		if (body as CollisionObject3D).collision_layer & 1 and not body is CharacterBody3D:
			for cs: Node in body.get_children():
				if cs is CollisionShape3D and not cs.disabled and cs.shape != null:
					_probe(where, body, cs)
	_clock(id)
	_room.free()
	await get_tree().physics_frame

## Every opaque triangle and every pane, world space. Stains, shadows and light beams stop nothing.
static func drawn(root: Node) -> PackedVector3Array:
	var all := PackedVector3Array()
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree() or mi.name.begins_with("Skyline") or mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		for s in mi.mesh.get_surface_count():
			if not solid(mi.get_active_material(s)):
				continue
			var a := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = mi.global_transform * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			if a[Mesh.ARRAY_INDEX] == null:
				all.append_array(v)
				continue
			var ii: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			var at := all.size()
			all.resize(at + ii.size())
			for k in ii.size():
				all[at + k] = v[ii[k]]
	return all

static var _solid := {}
static func solid(m: Material) -> bool:
	if not _solid.has(m):
		var soft := false
		for key: StringName in ChunkBase.NO_LIFT:
			soft = soft or (not String(key).begins_with("pane") and ChunkMats.get_mat(key) == m)
		if m is BaseMaterial3D and (m as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and (m as BaseMaterial3D).shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
			soft = true
		_solid[m] = not soft
	return _solid[m]

func _shoot(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	return _space.intersect_ray(q) if old else BulletRay.cast(_space, q)

static func _name(body: Node, cs: Node) -> String:
	if cs.has_meta(&"from"):
		var from := " < ".join(String(cs.get_meta(&"from")).split(" < ").slice(0, 2))
		if from.begins_with("hall_kit"):
			var size: Vector3 = (cs.shape as BoxShape3D).size
			for piece: StringName in Kit.PIECES:
				var s: Array = Kit.PIECES[piece]
				if Vector3(s[0], s[2], s[1]).is_equal_approx(size):
					return "%s, %s" % [piece, from]
		return from
	var n := body
	while n.get_script() == null and n.get_parent() != null:
		n = n.get_parent()
	if n is ChunkBase:
		return "%s %s" % [body.name, String(cs.name) if not String(cs.name).begins_with("@") else "support"]
	return "%s %s" % [(n.get_script() as Script).resource_path.get_file() if n.get_script() != null else "", n.get("prop_kind") if n.get("prop_kind") else body.name if not String(body.name).begins_with("@") else ""]

func _probe(id: String, body: CollisionObject3D, cs: CollisionShape3D) -> void:
	var xf := cs.global_transform
	var box := cs.shape.get_debug_mesh().get_aabb() if not cs.shape is BoxShape3D else AABB(-(cs.shape as BoxShape3D).size * 0.5, (cs.shape as BoxShape3D).size)
	var key := "%s|%s" % [id, _name(body, cs)]
	var e: Dictionary = _rows.get_or_add(key, {"shapes": 0, "shots": 0, "stops": 0, "air": 0, "far": 0.0, "drift": 0.0, "through": 0, "at": ""})
	e.shapes += 1
	if e.at == "":
		e.at = "%.2v" % (cs.global_position - _room.global_position)
	var c := xf * box.get_center()
	var half := box.size * 0.5
	var owner_ := body.find_children("*", "CollisionShape3D", false, false).find(cs)
	for side in SIDES:
		var yaw := TAU * side / SIDES + 0.13
		var dir := Vector3(sin(yaw), -0.12 if side % 2 == 0 else -0.5, cos(yaw)).normalized()
		var u := dir.cross(Vector3.UP).normalized()
		var w := u.cross(dir)
		var ru := _reach(xf.basis, half, u)
		var rw := _reach(xf.basis, half, w)
		var rd := _reach(xf.basis, half, dir)
		for i in grid:
			for j in grid:
				var o := c + u * ru * ((i + 0.5) / grid * 2.0 - 1.0) * 0.999 + w * rw * ((j + 0.5) / grid * 2.0 - 1.0) * 0.999
				var a := o - dir * (rd + 0.02)
				var b := o + dir * (rd + 0.02)
				_shots += 1
				var way := _inside(xf, box, a, b)
				if way.is_empty():
					continue
				var seen := _faces.intersect_segment(way[0] - dir * 0.05, way[1] + dir * 0.05)
				var hit := _shoot(a, b)
				if hit.is_empty():
					if not _faces.intersect_segment(way[0], way[1]).is_empty():
						e.through += 1
						if why and e.through < 4:
							print("THROUGH ", key, ": ", _who(way[0] - dir * 0.05, way[1] + dir * 0.05))
					continue
				if hit.collider != body or body.shape_owner_get_owner(body.shape_find_owner(hit.shape)) != cs:
					continue
				e.stops += 1
				if not seen.is_empty():
					e.drift = maxf(e.drift, (seen.position - hit.position).dot(dir))
					continue
				var miss := _miss(way[0] - dir * 0.05, way[1] + dir * 0.05, u, w)
				if miss > TOL:
					e.air += 1
					if miss > e.far:
						e.far = miss
						e.at = "%.2v from %.2v" % [hit.position - _room.global_position, -dir]

func _who(a: Vector3, b: Vector3) -> String:
	var out := ""
	for mi: MeshInstance3D in _room.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree() or not (mi.global_transform * mi.get_aabb()).grow(0.01).intersects_segment(a, b):
			continue
		var inv := mi.global_transform.affine_inverse()
		var seen := Picture._model(mi.mesh).intersect_segment(inv * a, inv * b)
		if not seen.is_empty():
			out += "%s at %.2v; " % [_room.get_path_to(mi), mi.global_transform * (seen.position as Vector3)]
	return out

## How far beside the shot something is drawn, up to 60 cm.
func _miss(a: Vector3, b: Vector3, u: Vector3, w: Vector3) -> float:
	for r: float in [0.03, 0.06, 0.1, 0.2, 0.35, 0.6]:
		for k in 8:
			var off := (u * cos(TAU * k / 8.0) + w * sin(TAU * k / 8.0)) * r
			if not _faces.intersect_segment(a + off, b + off).is_empty():
				return r
	return 1.0

static func _reach(b: Basis, half: Vector3, axis: Vector3) -> float:
	return absf(b.x.dot(axis)) * half.x + absf(b.y.dot(axis)) * half.y + absf(b.z.dot(axis)) * half.z

## What one bullet costs, plain and with the picture, from the middle of the room in all directions.
func _clock(id: String) -> void:
	var box := AABB(Vector3(-20, 0, -45), Vector3(40, 6, 45)) if not _room is ChunkBase else (_room as ChunkBase).bounds
	var ways := []
	for i in 400:
		var eye := box.position + box.size * Vector3(0.3 + 0.1 * (i % 5), 0, 0.2 + 0.12 * (i % 6)) + Vector3.UP * (1.7 - box.position.y)
		ways.append([eye, eye + Vector3(sin(i * 2.4), -0.05 + 0.1 * sin(i * 0.7), cos(i * 2.4)).normalized() * 200.0])
	var spent := [0, 0]
	var worst := 0
	for turn in 3:                          # the first round fills what is looked up once
		for now in 2:
			var t0 := Time.get_ticks_usec()
			for w: Array in ways:
				var q := PhysicsRayQueryParameters3D.create(w[0], w[1], 3)
				if now == 0:
					_space.intersect_ray(q)
				else:
					var t1 := Time.get_ticks_usec()
					BulletRay.cast(_space, q)
					if turn > 0:
						worst = maxi(worst, Time.get_ticks_usec() - t1)
			if turn > 0:
				spent[now] += Time.get_ticks_usec() - t0
	_costs.append([spent[1] / 800.0, spent[0] / 800.0, worst, id])

## The part of a-b inside the turned box, or empty.
static func _inside(xf: Transform3D, box: AABB, a: Vector3, b: Vector3) -> PackedVector3Array:
	var inv := xf.affine_inverse()
	var p := inv * a
	var d := inv * b - p
	var from := 0.0
	var to := 1.0
	for k in 3:
		if absf(d[k]) < 0.000001:
			if p[k] < box.position[k] or p[k] > box.end[k]:
				return PackedVector3Array()
			continue
		var t0 := (box.position[k] - p[k]) / d[k]
		var t1 := (box.end[k] - p[k]) / d[k]
		from = maxf(from, minf(t0, t1))
		to = minf(to, maxf(t0, t1))
	return PackedVector3Array([a.lerp(b, from), a.lerp(b, to)]) if from < to else PackedVector3Array()
