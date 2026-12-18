class_name PropDebris
extends Node3D
## Pooled debris of broken props (ENV-L1): splintered planks for wooden crates, torn flaps for cardboard. A fixed ring of
## MAX_PIECES RigidBody3D is reused oldest-first, so any number of breaks costs at most MAX_PIECES bodies. Pieces collide
## with the world only (never the player or enemies) and shrink away after LIFETIME s. Meshes: splinters.glb (Blender).

const MAX_PIECES := 40
const LIFETIME := 4.0
const FADE := 0.7
const MODEL := "res://assets/models/props_lash/splinters.glb"
const MESHES := {&"wood": ["PlankA", "PlankB", "PlankC"], &"card": ["FlapA", "FlapB", "FlapC"]}
static var _pool: PropDebris
static var _meshes := {}

var _bodies: Array[RigidBody3D] = []
var _age: Array[float] = []
var _cursor := 0

static func get_pool(tree: SceneTree) -> PropDebris:
	if is_instance_valid(_pool) and _pool.is_inside_tree():
		return _pool
	var scene := tree.current_scene if tree != null else null
	if scene == null:
		return null
	_pool = PropDebris.new()
	_pool.name = "PropDebris"
	scene.add_child(_pool)
	return _pool

static func active_count(tree: SceneTree) -> int:
	var p := get_pool(tree)
	return p.active() if p != null else 0

static func meshes_for(kind: StringName) -> Array:
	if not _meshes.has(kind):
		var out: Array = []
		for nm in MESHES.get(kind, []):
			var m := PropMats.mesh_of(MODEL, nm)
			if m != null:
				out.append(m)
		_meshes[kind] = out
	return _meshes[kind]

func _ready() -> void:
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.3, 0.025, 0.09)
	for i in MAX_PIECES:
		var b := RigidBody3D.new()
		b.collision_layer = 0
		b.collision_mask = 1
		b.mass = 0.4
		b.linear_damp = 0.1
		b.angular_damp = 0.4
		var cs := CollisionShape3D.new()
		cs.shape = shape
		b.add_child(cs)
		var mi := MeshInstance3D.new()
		b.add_child(mi)
		b.freeze = true
		b.visible = false
		add_child(b)
		_bodies.append(b)
		_age.append(-1.0)
	set_physics_process(false)

func active() -> int:
	var n := 0
	for a in _age:
		if a >= 0.0:
			n += 1
	return n

## Spawns `count` pieces of `kind` inside the box `xf` (basis columns = half extents) flying along `vel` plus a burst.
func burst(kind: StringName, xf: Transform3D, vel: Vector3, count: int, power := 3.5) -> void:
	var ms := meshes_for(kind)
	if ms.is_empty():
		return
	for i in count:
		var b := _bodies[_cursor]
		_age[_cursor] = 0.0
		_cursor = (_cursor + 1) % MAX_PIECES
		var local := Vector3(randf_range(-0.8, 0.8), randf_range(-0.8, 0.8), randf_range(-0.8, 0.8))
		var pos := xf * local
		b.freeze = true
		b.global_transform = Transform3D(Basis.from_euler(Vector3(randf() * TAU, randf() * TAU, randf() * TAU)), pos)
		var mi := b.get_child(1) as MeshInstance3D
		mi.mesh = ms[i % ms.size()]
		mi.scale = Vector3.ONE * randf_range(0.7, 1.15)
		b.visible = true
		b.freeze = false
		var out := (pos - xf.origin).normalized() if (pos - xf.origin).length() > 0.01 else Vector3.UP
		b.linear_velocity = vel * randf_range(0.3, 0.7) + out * randf_range(0.5, 1.0) * power + Vector3(0, randf_range(0.5, 2.5), 0)
		b.angular_velocity = Vector3(randf_range(-12, 12), randf_range(-12, 12), randf_range(-12, 12))
	set_physics_process(true)

func _physics_process(dt: float) -> void:
	var any := false
	for i in MAX_PIECES:
		if _age[i] < 0.0:
			continue
		_age[i] += dt
		var left := LIFETIME - _age[i]
		if left <= 0.0:
			_age[i] = -1.0
			_bodies[i].freeze = true
			_bodies[i].visible = false
			continue
		any = true
		if left < FADE:
			(_bodies[i].get_child(1) as MeshInstance3D).scale = Vector3.ONE * (left / FADE)
	if not any:
		set_physics_process(false)
