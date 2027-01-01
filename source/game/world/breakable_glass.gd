class_name BreakableGlass
extends StaticBody3D
## Window / skylight pane. Damageable-compatible (`damageable`, `apply_hit`) so bullets break it; also shatters from a kick,
## a fast sprint or slide into it, a launched enemy / prop flying into it (the body is tagged `environment:glass` for
## skillshots) and nearby explosions. Collision is removed the same tick, shards come from the GlassShards pool.
## The thin axis of `size` is the pane normal.
##
## Hundreds of panes are alive in a town, so a resting pane costs nothing: it has no process of its own and shares its meshes
## and materials with every pane of the same size. One Watch node looks up, by grid cell, only the panes around the player and
## around thrown bodies. The cells live in the space of the pane's parent, so an origin rebase that moves a sector needs no update.

signal shattered(info: Dictionary)

const NET_CALLS: Array[StringName] = [&"net_break", &"net_hit"]

const SPRINT_BREAK := 8.0
const LAUNCH_BREAK := 3.5
const KICK_REACH := 2.6
const SHARD_RADIUS := 2.4
const SHARD_DAMAGE := 6.0
const CELL := 4.0
const REACH := KICK_REACH + 0.2        ## a pane is entered in every cell within this distance of its rectangle

@export var size := Vector3(0.12, 3.0, 4.0)
var damageable: Damageable
var broken := false
var last_tags: Array = []
var _mesh: MeshInstance3D
var _field := 0                        ## instance id of the parent this pane is entered under, 0 = not entered
var _cells: Array[Vector3i] = []

static var _fields := {}               ## parent instance id -> {node: Node3D, cells: {Vector3i: Array of panes}}
static var _watch: Watch
static var _meshes := {}               ## size -> [pane, frame, remnants]
static var _mats: Array[StandardMaterial3D] = []

class Watch extends Node:
	func _physics_process(dt: float) -> void:
		BreakableGlass._tick(get_tree(), dt)

func _ready() -> void:
	add_to_group(&"glass")
	add_to_group(&"surface_glass")
	add_to_group(&"hanging_fixtures")   # Explosion.detonate calls blast()
	collision_layer = 1
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	add_child(cs)
	var parts := _shared(size)
	_mesh = _part(parts[0])
	_part(parts[1])
	damageable = Damageable.new()
	damageable.name = "Damageable"
	damageable.max_health = 1.0
	add_child(damageable)
	damageable.died.connect(_on_died)
	set_notify_local_transform(true)
	_enter_field()
	NetProp.bind(self, [&"broken"], _show_state)

func _notification(what: int) -> void:
	match what:
		NOTIFICATION_LOCAL_TRANSFORM_CHANGED:
			_enter_field()
		NOTIFICATION_ENTER_TREE:
			if is_node_ready():
				_enter_field()             # a room or sector that comes back from the cache
		NOTIFICATION_EXIT_TREE:
			_leave_field()

func _enter_field() -> void:
	_leave_field()
	var home := get_parent_node_3d()
	if broken or home == null or not is_inside_tree():
		return
	_field = home.get_instance_id()
	if not _fields.has(_field):
		_fields[_field] = {"node": home, "cells": {}}
	var cells: Dictionary = _fields[_field].cells
	var box := transform * AABB(size * -0.5, size).grow(REACH)
	var lo := Vector3i((box.position / CELL).floor())
	var hi := Vector3i((box.end / CELL).floor())
	for x in range(lo.x, hi.x + 1):
		for y in range(lo.y, hi.y + 1):
			for z in range(lo.z, hi.z + 1):
				var c := Vector3i(x, y, z)
				if not cells.has(c):
					cells[c] = []
				(cells[c] as Array).append(self)
				_cells.append(c)
	if not is_instance_valid(_watch):
		_watch = Watch.new()
		_watch.name = "GlassPanes"
		get_tree().root.add_child.call_deferred(_watch)

func _leave_field() -> void:
	if _field == 0:
		return
	var field: Dictionary = _fields[_field]
	for c in _cells:
		var list: Array = field.cells[c]
		list.erase(self)
		if list.is_empty():
			field.cells.erase(c)
	if field.cells.is_empty():
		_fields.erase(_field)
	_field = 0
	_cells.clear()

## Panes that a world point can touch at all (the exact test is _inside).
static func panes_near(p: Vector3) -> Array:
	var out: Array = []
	for field: Dictionary in _fields.values():
		var home: Node3D = field.node
		var list: Variant = field.cells.get(Vector3i((home.to_local(p) / CELL).floor()))
		if list != null:
			out.append_array(list)
	return out

## Guest who came later: the pane is simply gone.
func _show_state() -> void:
	if broken and _mesh.visible:
		collision_layer = 0
		_mesh.visible = false
		_build_remnants()
		_leave_field()
		add_to_group(&"glass_broken")

func net_hit(amount: float, packed: Dictionary, who: Node) -> void:
	apply_hit(amount, NetProp.unpack(packed, who))

## The pane broke on the other PC, by a shot, a boot or somebody running through it.
func net_break(tags: Array, dir: Vector3, _who: Node = null) -> void:
	shatter({"tags": tags, "dir": dir, "echo": true})

func _axis() -> int:
	return 0 if size.x <= size.y and size.x <= size.z else (1 if size.y <= size.z else 2)

## Pane normal in world space.
func normal() -> Vector3:
	return (global_basis * [Vector3.RIGHT, Vector3.UP, Vector3.BACK][_axis()]).normalized()

func apply_hit(amount: float, info: Dictionary = {}) -> bool:
	return damageable.take_damage(maxf(amount, 1.0), info)

func blast(origin: Vector3) -> void:
	if not broken and global_position.distance_to(origin) < 7.0:
		shatter({"tags": ["environment:explosion"], "dir": (global_position - origin).normalized()})

func _on_died(info: Dictionary) -> void:
	shatter(info)

func shatter(info: Dictionary = {}) -> void:
	if broken:
		return
	broken = true
	_leave_field()
	add_to_group(&"glass_broken")
	if NetShare.online() and not info.has("echo") and has_meta(&"net_hash"):
		var told := [info.get("tags", []), info.get("dir", Vector3.ZERO)]
		if NetShare.guest():
			NetShare.ask(self, &"net_break", told)
		else:
			NetShare.tell(self, &"net_break", told)
	collision_layer = 0
	_mesh.visible = false
	_build_remnants()
	last_tags = info.get("tags", [])
	var n := normal()
	var dir: Vector3 = info.get("dir", Vector3.ZERO)
	if dir.length() < 0.1:
		dir = n
	dir = (n * signf(n.dot(dir) if absf(n.dot(dir)) > 0.01 else 1.0) + dir * 0.4).normalized()
	var axis := _axis()
	var half := size * 0.5
	var local_axes := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
	var spans: Array[Vector3] = []
	for i in 3:
		if i != axis:
			spans.append(global_basis * (local_axes[i] * half[i]))
	var pool := GlassShards.get_pool(get_tree())
	if pool != null:
		pool.burst(global_position, spans[0], spans[1], dir, 28)
	Sfx.play_at(self, global_position, &"glass_break", &"hit_body", 0.06, 3.0)
	var ev := get_node_or_null("/root/Events")
	if ev != null:
		ev.noise_made.emit(global_position, 22.0)
	var enemies := get_tree().get_nodes_in_group(&"enemy")
	for e in enemies:
		if e is Node3D and is_instance_valid(e) and (e as Node3D).global_position.distance_to(global_position) < SHARD_RADIUS:
			var d: Variant = e.get("damageable")
			if d is Damageable:
				d.take_damage(SHARD_DAMAGE, {"source": "glass", "point": (e as Node3D).global_position, "dir": dir,
						"impulse": 0.0, "tags": ["environment:glass"]})
	shattered.emit(info)

## Thrown bodies of this tick, gathered once for all panes: id -> [node, point], and the points of the tick before.
static var _flying := {}
static var _flown := {}
static var _flying_tick := -1

static func _gather(tree: SceneTree) -> void:
	var tick := Engine.get_physics_frames()
	if tick == _flying_tick:
		return
	_flown = _flying if _flying_tick == tick - 1 else {}
	_flying = {}
	_flying_tick = tick
	for g in [&"launchable", &"lashable"]:
		for t in tree.get_nodes_in_group(g):
			if t is LashableProp and not t._launched:      # a hall holds sixty things that lie still
				continue
			if t is Node3D and Launch.is_launched(t):
				_flying[t.get_instance_id()] = [t, Launch.point_of(t)]

static func _tick(tree: SceneTree, dt: float) -> void:
	if _fields.is_empty():
		return
	_gather(tree)
	for id: int in _flying:
		if not _flown.has(id):
			continue
		var p: Vector3 = _flying[id][1]
		var v: Vector3 = (p - _flown[id][1]) / maxf(dt, 0.0001)
		if v.length() < LAUNCH_BREAK:
			continue
		for pane: BreakableGlass in panes_near(p):
			if is_instance_valid(_flying[id][0]):
				pane._meet_body(_flying[id][0], p, v)
	var player := Launch.find_player(tree) as Node3D
	if player != null:
		for pane: BreakableGlass in panes_near(player.global_position + Vector3.UP):
			pane._meet_player(player)

func _meet_body(t: Node3D, p: Vector3, v: Vector3) -> void:
	if broken or not _inside(p, 0.5 + Launch.radius_of(t), 0.9 + Launch.radius_of(t)) or absf(v.normalized().dot(normal())) < 0.3:
		return
	var tags: Array = ["environment:glass"]
	for prop in [&"launch_tags", &"tags"]:
		var cur: Variant = t.get(prop)
		if cur is Array:
			t.set(prop, Launch.merge_tags(cur, tags))
			break
	shatter({"tags": tags, "dir": v.normalized()})

func _meet_player(player: Node3D) -> void:
	if broken:
		return
	var n := normal()
	var pp := player.global_position + Vector3.UP
	var depth := absf(to_local(pp)[_axis()])
	if depth > KICK_REACH or not _inside(pp, 0.4, KICK_REACH):
		return
	var cam := player.get_node_or_null("CameraRig/Camera3D") as Camera3D
	if Input.is_action_just_pressed(&"kick") and cam != null and absf((-cam.global_basis.z).dot(n)) > 0.35:
		shatter({"tags": ["kick"], "dir": -cam.global_basis.z})
		return
	var v3: Vector3 = player.get("velocity") if player.get("velocity") != null else Vector3.ZERO
	if v3.length() >= SPRINT_BREAK and depth < 1.4 and absf(v3.normalized().dot(n)) > 0.5:
		shatter({"tags": ["sprint"], "dir": v3.normalized()})

## True when world point `p` lies within the pane's rectangle (grown by `grow`) and within `depth` of its plane.
func _inside(p: Vector3, grow: float, depth: float) -> bool:
	var l := to_local(p)
	var axis := _axis()
	var half := size * 0.5
	for i in 3:
		if i == axis:
			if absf(l[i]) > depth:
				return false
		elif absf(l[i]) > half[i] + grow:
			return false
	return true

## Local axes spanning the pane (the two that are not the thin one).
func _span_axes() -> Array[int]:
	var out: Array[int] = []
	for i in 3:
		if i != _axis():
			out.append(i)
	return out

func _part(mesh: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

static func _clear(color: Color, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = roughness
	return m

## Pane and frame of one size, built once. The remnants follow at the first break.
func _shared(of: Vector3) -> Array:
	_lock.lock()
	if _mats.is_empty():
		var glass := _clear(Color(0.85, 0.93, 0.95, 0.07), 0.06)
		glass.metallic_specular = 0.9
		var steel := StandardMaterial3D.new()
		steel.albedo_color = Color("2b3033")
		steel.metallic = 0.6
		steel.roughness = 0.5
		_mats = [glass, steel, _clear(Color(0.9, 0.93, 0.9, 0.16), 0.9), _clear(Color(0.72, 0.86, 0.9, 0.34), 0.1)]
	var known: Variant = _meshes.get(of)
	_lock.unlock()
	if known != null:
		return known
	var bm := BoxMesh.new()
	bm.size = of
	bm.material = _mats[0]
	var parts := [bm, _build_frame(), null]
	_lock.lock()
	if not _meshes.has(of):
		_meshes[of] = parts
	parts = _meshes[of]
	_lock.unlock()
	return parts

static var _lock := Mutex.new()

## The frame of a size takes 5 to 10 ms. Rooms have theirs made on the thread that builds them.
static func warm(of: Vector3) -> void:
	var pane := BreakableGlass.new()
	pane.size = of
	pane._shared(of)
	pane.free()

static func _box(st: SurfaceTool, center: Vector3, extent: Vector3) -> void:
	var bm := BoxMesh.new()
	bm.size = extent
	st.append_from(bm, 0, Transform3D(Basis.IDENTITY, center))

## Steel frame around the pane plus faint grime streaks, so intact glass reads as glass without tinting the view.
func _build_frame() -> ArrayMesh:
	var ax := _span_axes()
	var a := ax[0]
	var b := ax[1]
	var depth := size[_axis()] + 0.12
	var t := 0.09
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sign_a in [-1.0, 1.0]:
		var c := Vector3.ZERO
		c[a] = sign_a * (size[a] * 0.5 + t * 0.5)
		var e := Vector3.ONE * depth
		e[a] = t
		e[b] = size[b] + t * 2.0
		_box(st, c, e)
	for sign_b in [-1.0, 1.0]:
		var c2 := Vector3.ZERO
		c2[b] = sign_b * (size[b] * 0.5 + t * 0.5)
		var e2 := Vector3.ONE * depth
		e2[b] = t
		e2[a] = size[a]
		_box(st, c2, e2)
	st.set_material(_mats[1])
	var mesh := st.commit()
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 3:
		var c3 := Vector3.ZERO
		c3[a] = rng.randf_range(-0.4, 0.4) * size[a]
		c3[b] = rng.randf_range(-0.4, 0.4) * size[b]
		c3[_axis()] = size[_axis()] * 0.5 + 0.004
		var e3 := Vector3.ONE * 0.003
		e3[a] = rng.randf_range(0.2, 0.6)
		e3[b] = rng.randf_range(0.04, 0.12)
		_box(st, c3, e3)
	st.set_material(_mats[2])
	return st.commit(mesh)

## Splinters left in the frame after the pane breaks.
func _build_remnants() -> void:
	var parts := _shared(size)
	if parts[2] == null:
		parts[2] = _teeth()
	_part(parts[2])

func _teeth() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ax := _span_axes()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for edge in 4:
		var along := ax[edge % 2]
		var across := ax[(edge + 1) % 2]
		var side := -1.0 if edge < 2 else 1.0
		var at := 0.0
		while at < size[along]:
			# Mostly low and wide, longer ones near the corners, gaps of any width between them, every tip leans another way.
			var corner := 1.0 - minf(minf(at, size[along] - at) / 0.6, 1.0)
			var w := minf(rng.randf_range(0.1, 0.42), size[along] - at)
			var h := rng.randf_range(0.03, 0.11) + (rng.randf_range(0.1, 0.34) if rng.randf() < 0.14 + corner * 0.5 else 0.0)
			var mid := at + w * 0.5
			at += w + (rng.randf_range(0.15, 1.1) if rng.randf() < 0.45 else 0.0)
			if w < 0.05:
				continue
			var prism := PrismMesh.new()
			prism.size = Vector3(w, h, 0.02)
			prism.left_to_right = rng.randf_range(0.0, 1.0)
			# prism local: base on -Y, tip +Y, flat in XY. Map onto the pane plane, tip pointing inward.
			var pos := Vector3.ZERO
			pos[along] = mid - size[along] * 0.5
			pos[across] = side * (size[across] * 0.5 - h * 0.5)
			var basis_axes := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
			var tip_dir: Vector3 = basis_axes[across] * -side
			var normal_axis: Vector3 = basis_axes[_axis()]
			var xdir: Vector3 = tip_dir.cross(normal_axis)
			st.append_from(prism, 0, Transform3D(Basis(xdir, tip_dir, normal_axis).orthonormalized(), pos))
	st.set_material(_mats[3])
	return st.commit()
