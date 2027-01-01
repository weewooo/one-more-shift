extends Node3D
## Everything that comes off a body. Small bits (flesh, skull shards, brain) are simulated here and drawn with one MultiMesh
## per shape; they fly, bounce, slide and lie around until their slot is needed. Whole limbs and heads are rigid bodies.

const Shapes := preload("res://game/enemies/gore/wound_shapes.gd")
const Profile := preload("res://game/fx/gore_profile.gd")
const TUNE: WoundTuning = preload("res://game/data/gore/wound_tuning.tres")
const SLOTS := 16                 ## per shape: 6 x 16 = 96 bits
const PIECES := 14
enum { FLESH, SHARD, BRAIN, RIB, GUT, JAW }
const GRAVITY := 12.0
static var _shape_meshes: Array[ArrayMesh] = []

class Bit:
	var at: Vector3
	var speed: Vector3
	var turn: Basis
	var axis: Vector3
	var spin: float
	var size: float
	var age := 0.0
	var debt := 0.0
	var state := 0                ## 0 free, 1 flying, 2 lying
	var bled := false

var _bits: Array = []             ## shape -> Array[Bit]
var _next := PackedInt32Array()
var _meshes: Array[MultiMesh] = []
var _rng := RandomNumberGenerator.new()
var _marks := 0

static func of(context: Node) -> Node3D:
	var parent := context.get_parent()
	if parent == null or not parent.is_inside_tree():
		return null
	var found := parent.get_node_or_null("GoreChunks") as Node3D
	if found == null:
		found = new()
		found.name = "GoreChunks"
		parent.add_child(found)
	return found

static func scatter(context: Node, at: Vector3, dir: Vector3, force: float, shapes: Array) -> void:
	if FxQuality.gore() < Profile.THRESHOLD:
		return
	var pool := of(context)
	if pool != null:
		for shape: int in shapes:
			pool.throw(shape, at, dir, force)

static func burst_head(context: Node, at: Vector3, dir: Vector3, force: float) -> void:
	scatter(context, at, dir, force * 1.15, [SHARD, SHARD, SHARD, SHARD, SHARD, BRAIN, BRAIN, BRAIN, BRAIN, FLESH, FLESH, FLESH, JAW])

func _ready() -> void:
	_rng.seed = 7919
	for shape in 6:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = shape_mesh(shape)
		mm.instance_count = SLOTS
		mm.visible_instance_count = 0
		var draw := MultiMeshInstance3D.new()
		draw.multimesh = mm
		draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		draw.custom_aabb = AABB(Vector3.ONE * -400.0, Vector3.ONE * 800.0)
		draw.add_to_group(&"gore_wounds")
		draw.visible = false          # every room has its own pool, and six empty draws each went to the graphics card all the time
		add_child(draw)
		_meshes.append(mm)
		_next.append(0)
		var row: Array[Bit] = []
		for i in SLOTS:
			row.append(Bit.new())
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
		_bits.append(row)
	set_physics_process(false)

func live() -> int:
	var n := 0
	for row: Array in _bits:
		for bit: Bit in row:
			n += int(bit.state > 0)
	return n

func throw(shape: int, at: Vector3, dir: Vector3, force: float) -> void:
	var i := _next[shape]
	_next[shape] = (i + 1) % SLOTS
	var bit: Bit = _bits[shape][i]
	var wild := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-0.4, 1), _rng.randf_range(-1, 1))
	bit.at = to_local(at + wild * 0.05)
	bit.speed = (dir * 0.75 + wild * 0.62 + Vector3.UP * 0.42) * TUNE.chunk_speed * clampf(force, 0.4, 1.5) * _rng.randf_range(0.6, 1.15)
	bit.axis = (wild + Vector3(0.01, 0, 0)).normalized()
	bit.turn = Basis(bit.axis, _rng.randf() * TAU)
	bit.spin = _rng.randf_range(6.0, 17.0)
	bit.size = _rng.randf_range(0.75, 1.3)
	bit.age = 0.0
	bit.debt = 0.0
	bit.state = 1
	bit.bled = false
	_meshes[shape].visible_instance_count = maxi(_meshes[shape].visible_instance_count, i + 1)
	(get_child(shape) as Node3D).visible = true
	set_physics_process(true)

func _physics_process(dt: float) -> void:
	var rays := TUNE.chunk_rays
	var space := get_world_3d().direct_space_state
	var busy := false
	for shape in _bits.size():
		for i in SLOTS:
			var bit: Bit = _bits[shape][i]
			if bit.state == 0:
				continue
			busy = true
			bit.age += dt
			var size := bit.size
			if bit.age > TUNE.chunk_seconds:
				size *= 1.0 - (bit.age - TUNE.chunk_seconds) / 0.8
				if size <= 0.0:
					bit.state = 0
					size = 0.0
			elif bit.state == 2:
				continue
			if bit.state == 1:
				bit.debt += dt
				if rays <= 0:
					continue
				rays -= 1
				_fly(bit, space)
			_meshes[shape].set_instance_transform(i, Transform3D(bit.turn.scaled(Vector3.ONE * size), bit.at))
	if not busy:
		set_physics_process(false)
		for shape in _meshes.size():
			_meshes[shape].visible_instance_count = 0
			(get_child(shape) as Node3D).visible = false

func _fly(bit: Bit, space: PhysicsDirectSpaceState3D) -> void:
	var dt := bit.debt
	bit.debt = 0.0
	bit.speed.y -= GRAVITY * dt
	var from := to_global(bit.at)
	var to := from + bit.speed * dt
	bit.turn = Basis(bit.axis, bit.spin * dt) * bit.turn
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to + bit.speed.normalized() * 0.02, 1))
	if hit.is_empty():
		bit.at = to_local(to)
		if bit.age > 6.0:
			bit.state = 0
		return
	var n: Vector3 = hit.normal
	bit.at = to_local(hit.position + n * 0.012)
	var into := bit.speed.dot(n)
	var along := bit.speed - n * into
	if not bit.bled:
		bit.bled = true
		_mark(hit, along)
	# Wet tissue hardly bounces, it slides out.
	bit.speed = along * 0.58 - n * into * 0.20
	bit.spin *= 0.5
	if n.y > 0.55 and bit.speed.length() < 0.55:
		bit.state = 2

## Every third bit leaves one mark where it lands first.
func _mark(hit: Dictionary, along: Vector3) -> void:
	_marks += 1
	if _marks % 3 != 0:
		return
	var fx := get_node_or_null("/root/FxDirector")
	if fx == null or not fx.visuals or fx.decals == null:
		return
	fx.decals.liquid.splash(hit.position, hit.normal, _rng.randf_range(0.16, 0.30), along - hit.normal)

## Makes room by taking the oldest piece away.
static func room_for_piece(context: Node) -> bool:
	if not context.is_inside_tree():
		return false
	var lying := context.get_tree().get_nodes_in_group(&"gore_parts").filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())
	for i in lying.size() - _piece_budget(context) + 1:
		lying[i].remove_from_group(&"gore_parts")
		lying[i].queue_free()
	return true

static func _piece_budget(context: Node) -> int:
	return mini(PIECES, Profile.part_cap(_mode(context), _reduced(context)))

static func _mode(context: Node) -> StringName:
	return Profile.mode(context, context.get("config") != null and context.config.weapon == &"claws")

static func _reduced(context: Node) -> bool:
	var fx := context.get_node_or_null("/root/FxDirector")
	return fx != null and fx.quality != null and Profile.reduced(fx.quality.blood_slots)

static func add_piece(context: Node3D, mesh: MeshInstance3D, cap: MeshInstance3D, at: Transform3D, radius: float, length: float, dir: Vector3, force: float, carried := Vector3.ZERO) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.collision_layer = 0
	rb.collision_mask = 1
	rb.mass = 2.0 if length < 0.7 else 4.0
	rb.angular_damp = 1.2
	rb.add_to_group(&"gore_parts")
	var cs := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = radius
	capsule.height = maxf(radius * 2.01, length * 0.92)
	cs.shape = capsule
	rb.add_child(cs)
	rb.add_child(mesh)
	rb.add_child(cap)
	context.get_parent().add_child(rb)
	rb.global_transform = at.orthonormalized()
	rb.reset_physics_interpolation()
	var kick := clampf(force, 0.5, 1.5)
	var out := (at.origin - (context.global_position + Vector3.UP)).normalized()
	rb.linear_velocity = carried.limit_length(8.0) + ((dir * 0.8 + out * 0.5) * TUNE.piece_speed + Vector3.UP * TUNE.piece_lift) * kick
	rb.angular_velocity = (out.cross(dir) + Vector3(0.4, -0.5, 0.3)) * TUNE.piece_spin * kick
	var fx := context.get_node_or_null("/root/FxDirector")
	var low := _reduced(context)
	if fx != null and fx.impacts != null:
		fx.impacts.track_bleed(rb, rb.linear_velocity, kick, Profile.OFF if low else _mode(context))
	context.get_tree().create_timer(TUNE.piece_seconds).timeout.connect(rb.queue_free)
	return rb

static func shape_mesh(shape: int) -> ArrayMesh:
	if _shape_meshes.is_empty():
		for i in 6:
			_shape_meshes.append(_make(i))
	return _shape_meshes[shape]

static func _make(shape: int) -> ArrayMesh:
	var s := Shapes.new()
	var T := Shapes.Tissue
	s.begin()
	s.smooth(true)
	match shape:
		FLESH:
			s.blob(Vector3.ZERO, Vector3(0.040, 0.021, 0.030), 6, 9, func(d: Vector3) -> Vector2: return Vector2(1.0 + 0.30 * sin(d.x * 5.0 + 1.0) * cos(d.z * 6.0) + 0.16 * sin(d.y * 9.0), 1.0))
			s.tissue = T.FAT
			s.blob(Vector3(0.008, 0.014, 0), Vector3(0.026, 0.009, 0.020), 4, 7)
		SHARD:
			s.tissue = T.BONE
			s.smooth(false)
			var rows := []
			for layer in 2:
				for k in 3:
					var row := []
					for i in 7:
						var a := TAU * i / 7.0
						var r := 0.036 * k / 2.0 * (1.0 + 0.35 * sin(i * 2.7 + 1.0))
						row.append([Vector3(sin(a) * r * 1.25, (0.012 if layer == 0 else 0.006) - r * r * 6.0, cos(a) * r), 1.0 if layer == 0 else 0.7, 0.0])
					rows.append(row)
				if layer == 0:
					s.grid(rows)
					rows = []
			rows.reverse()
			s.grid(rows)
		BRAIN:
			s.tissue = T.BRAIN
			s.blob(Vector3.ZERO, Vector3(0.032, 0.022, 0.026), 8, 10, func(d: Vector3) -> Vector2: return Vector2(1.0 + 0.17 * sin(d.x * 9.0) * sin(d.z * 8.0 + 1.0), 1.0))
		RIB:
			s.tissue = T.BONE
			s.smooth(false)
			s.tube([Vector3(-0.06, 0, 0.016), Vector3(-0.02, 0, -0.004), Vector3(0.03, 0, -0.002), Vector3(0.066, 0, 0.024)], [Vector2(0.012, 0.007), Vector2(0.012, 0.007), Vector2(0.012, 0.007), Vector2(0.004, 0.003)], 4)
		GUT:
			s.tissue = T.GUT
			var path := []
			var r := []
			for i in 12:
				path.append(Vector3(sin(i * 1.05) * 0.035, 0.006 * (i % 2), -0.055 + i * 0.010))
				r.append(Vector2.ONE * (0.012 + 0.002 * sin(i * 2.0)))
			s.tube(path, r, 7)
		JAW:
			s.tissue = T.BONE
			s.tube([Vector3(-0.05, 0.03, 0.03), Vector3(-0.046, 0, 0.02), Vector3(-0.024, -0.004, -0.028), Vector3(0.0, -0.004, -0.042), Vector3(0.024, -0.004, -0.028), Vector3(0.046, 0, 0.02), Vector3(0.05, 0.03, 0.03)],
					[Vector2(0.006, 0.008), Vector2(0.008, 0.010), Vector2(0.007, 0.009), Vector2(0.008, 0.010), Vector2(0.007, 0.009), Vector2(0.008, 0.010), Vector2(0.006, 0.008)], 6)
			s.smooth(false)
			for i in 8:
				var a := (i - 3.5) * 0.30
				s.block(Vector3(sin(a) * 0.033, 0.010, -0.004 - cos(a) * 0.036), Vector3(0.0036, 0.007, 0.003), Basis(Vector3.UP, -a))
			s.tissue = T.MUSCLE
			s.smooth(true)
			s.blob(Vector3(0, -0.004, 0.0), Vector3(0.026, 0.008, 0.030), 5, 8)
	var m := ShaderMaterial.new()
	m.shader = preload("res://game/fx/gore/chunk.gdshader")
	return s.finish(m)
