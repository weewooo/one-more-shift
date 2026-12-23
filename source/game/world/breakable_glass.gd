class_name BreakableGlass
extends StaticBody3D
## Window / skylight pane. Damageable-compatible (`damageable`, `apply_hit`) so bullets break it; also shatters from a kick,
## a fast sprint or slide into it, a launched enemy / prop flying into it (the body is tagged `environment:glass` for
## skillshots) and nearby explosions. Collision is removed the same tick, shards come from the GlassShards pool.
## The thin axis of `size` is the pane normal.

signal shattered(info: Dictionary)

const SPRINT_BREAK := 8.0
const LAUNCH_BREAK := 3.5
const KICK_REACH := 2.6
const SHARD_RADIUS := 2.4
const SHARD_DAMAGE := 6.0

@export var size := Vector3(0.12, 3.0, 4.0)
var damageable: Damageable
var broken := false
var last_tags: Array = []
var _mesh: MeshInstance3D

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
	_mesh = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.93, 0.95, 0.07)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.06
	mat.metallic_specular = 0.9
	bm.material = mat
	_mesh.mesh = bm
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	_build_frame()
	damageable = Damageable.new()
	damageable.name = "Damageable"
	damageable.max_health = 1.0
	add_child(damageable)
	damageable.died.connect(_on_died)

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
			if t is Node3D and Launch.is_launched(t):
				_flying[t.get_instance_id()] = [t, Launch.point_of(t)]

func _physics_process(dt: float) -> void:
	if broken:
		return
	var tree := get_tree()
	_gather(tree)
	var near := _nearby_player(tree)
	if _flying.is_empty() and near == null:
		return
	var n := normal()
	var axis := _axis()
	if not _flying.is_empty():
		for id: int in _flying:
			var t: Variant = _flying[id][0]
			var p: Vector3 = _flying[id][1]
			if not _flown.has(id) or not is_instance_valid(t) or not _inside(p, 0.5 + Launch.radius_of(t), 0.9 + Launch.radius_of(t)):
				continue
			var v: Vector3 = (p - _flown[id][1]) / maxf(dt, 0.0001)
			if v.length() < LAUNCH_BREAK or absf(v.normalized().dot(n)) < 0.3:
				continue
			var tags: Array = ["environment:glass"]
			for prop in [&"launch_tags", &"tags"]:
				var cur: Variant = t.get(prop)
				if cur is Array:
					t.set(prop, Launch.merge_tags(cur, tags))
					break
			shatter({"tags": tags, "dir": v.normalized()})
			return
	var player := near
	if player == null:
		return
	var pp := player.global_position + Vector3.UP
	var depth := absf(to_local(pp)[axis] * 1.0)
	if depth > KICK_REACH or not _inside(pp, 0.4, KICK_REACH):
		return
	var cam := player.get_node_or_null("CameraRig/Camera3D") as Camera3D
	if Input.is_action_just_pressed(&"kick") and cam != null and absf((-cam.global_basis.z).dot(n)) > 0.35:
		shatter({"tags": ["kick"], "dir": -cam.global_basis.z})
		return
	var v3: Vector3 = player.get("velocity") if player.get("velocity") != null else Vector3.ZERO
	if v3.length() >= SPRINT_BREAK and depth < 1.4 and absf(v3.normalized().dot(n)) > 0.5:
		shatter({"tags": ["sprint"], "dir": v3.normalized()})

## The player when he is close enough to matter at all (the exact test follows).
func _nearby_player(tree: SceneTree) -> Node3D:
	var player := Launch.find_player(tree) as Node3D
	if player == null:
		return null
	var reach := (size.length() * 0.5 + KICK_REACH + 0.6) * maxf(1.0, global_basis.get_scale()[global_basis.get_scale().max_axis_index()])
	return player if (player.global_position + Vector3.UP).distance_squared_to(global_position) <= reach * reach else null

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

func _local_box(center: Vector3, extent: Vector3, material: Material, parent: Node3D) -> void:
	var bm := BoxMesh.new()
	bm.size = extent
	bm.material = material
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.position = center
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

## Steel frame around the pane plus faint grime streaks, so intact glass reads as glass without tinting the view.
func _build_frame() -> void:
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color("2b3033")
	steel.metallic = 0.6
	steel.roughness = 0.5
	var grime := StandardMaterial3D.new()
	grime.albedo_color = Color(0.9, 0.93, 0.9, 0.16)
	grime.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	grime.roughness = 0.9
	var ax := _span_axes()
	var a := ax[0]
	var b := ax[1]
	var depth := size[_axis()] + 0.12
	var t := 0.09
	for sign_a in [-1.0, 1.0]:
		var c := Vector3.ZERO
		c[a] = sign_a * (size[a] * 0.5 + t * 0.5)
		var e := Vector3.ONE * depth
		e[a] = t
		e[b] = size[b] + t * 2.0
		_local_box(c, e, steel, self)
	for sign_b in [-1.0, 1.0]:
		var c2 := Vector3.ZERO
		c2[b] = sign_b * (size[b] * 0.5 + t * 0.5)
		var e2 := Vector3.ONE * depth
		e2[b] = t
		e2[a] = size[a]
		_local_box(c2, e2, steel, self)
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
		_local_box(c3, e3, grime, self)

## Jagged glass teeth left in the frame after the pane breaks.
func _build_remnants() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.86, 0.95, 0.98, 0.62)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.1
	var ax := _span_axes()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for edge in 4:
		var along := ax[edge % 2]
		var across := ax[(edge + 1) % 2]
		var side := -1.0 if edge < 2 else 1.0
		var count := int(size[along] / 0.35)
		for i in count:
			var h := rng.randf_range(0.12, 0.55)
			var w := rng.randf_range(0.12, 0.3)
			var prism := PrismMesh.new()
			prism.size = Vector3(w, h, 0.02)
			prism.material = mat
			var mi := MeshInstance3D.new()
			mi.mesh = prism
			# prism local: base on -Y, tip +Y, flat in XY. Map onto the pane plane, tip pointing inward.
			var pos := Vector3.ZERO
			pos[along] = (float(i) + 0.5) / count * size[along] - size[along] * 0.5
			pos[across] = side * (size[across] * 0.5 - h * 0.5)
			mi.position = pos
			var basis_axes := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
			var tip_dir: Vector3 = basis_axes[across] * -side
			var normal_axis: Vector3 = basis_axes[_axis()]
			var xdir: Vector3 = tip_dir.cross(normal_axis)
			mi.basis = Basis(xdir, tip_dir, normal_axis).orthonormalized()
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
