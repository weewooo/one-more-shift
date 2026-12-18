class_name GlassShards
extends Node3D
## Pooled glass splinters. A fixed ring of RigidBody3D shards is reused (oldest first), so any number of breaks costs
## at most MAX_SHARDS bodies. Shards collide with the world only, never with the player, and expire after LIFETIME seconds.

const MAX_SHARDS := 48
const LIFETIME := 3.2
const FADE := 0.6
static var _pool: GlassShards
static var _material: StandardMaterial3D

var _bodies: Array[RigidBody3D] = []
var _age: Array[float] = []
var _cursor := 0

## Shared pool for the current scene (recreated after a scene reload).
static func get_pool(tree: SceneTree) -> GlassShards:
	if is_instance_valid(_pool) and _pool.is_inside_tree():
		return _pool
	var scene := tree.current_scene
	if scene == null:
		return null
	_pool = GlassShards.new()
	_pool.name = "GlassShards"
	scene.add_child(_pool)
	return _pool

static func active_count(tree: SceneTree) -> int:
	var p := get_pool(tree)
	return p.active() if p != null else 0

func _ready() -> void:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.albedo_color = Color(0.86, 0.95, 0.98, 0.72)
		_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_material.roughness = 0.08
		_material.metallic_specular = 0.9
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.3, 0.015, 0.2)
	mesh.material = _material
	var shape := BoxShape3D.new()
	shape.size = mesh.size
	for i in MAX_SHARDS:
		var b := RigidBody3D.new()
		b.collision_layer = 0
		b.collision_mask = 1
		b.mass = 0.05
		b.linear_damp = 0.2
		var cs := CollisionShape3D.new()
		cs.shape = shape
		b.add_child(cs)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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

## Spawns `count` shards across a rectangle (center, right/up half extents) flying roughly along `dir`.
func burst(center: Vector3, right: Vector3, up: Vector3, dir: Vector3, count: int) -> void:
	for i in count:
		var b := _bodies[_cursor]
		_age[_cursor] = 0.0
		_cursor = (_cursor + 1) % MAX_SHARDS
		b.freeze = true
		b.global_transform = Transform3D(Basis.from_euler(Vector3(randf() * TAU, randf() * TAU, randf() * TAU)),
				center + right * randf_range(-1, 1) + up * randf_range(-1, 1))
		(b.get_child(1) as MeshInstance3D).scale = Vector3.ONE * randf_range(0.5, 1.4)
		b.visible = true
		b.freeze = false
		b.linear_velocity = dir * randf_range(1.5, 5.5) + Vector3(randf_range(-1.5, 1.5), randf_range(0.0, 2.5), randf_range(-1.5, 1.5))
		b.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9))
	set_physics_process(true)

func _physics_process(dt: float) -> void:
	var any := false
	for i in MAX_SHARDS:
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
