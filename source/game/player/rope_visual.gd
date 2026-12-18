class_name RopeVisual
extends Node3D
## Shared pull and swing cable. The hook's local Y points back along the rope.
const Finishes = preload("res://game/weapons/weapon_finishes.gd")
var _pivots: Array[Node3D] = []
var _open := 0.0

static func start_point(camera: Camera3D) -> Vector3:
	var holder: Variant = camera.get_node_or_null("WeaponHolder")
	if holder == null or holder.view == null:
		return camera.global_position + camera.global_basis * Vector3(-0.17, -0.12, -0.55)
	# Project the glove from viewmodel FOV into the world camera.
	var p := camera.to_local(holder.view.arms.emitter.to_global(Vector3(0, 0.008, -0.05)))
	var fov := float(camera.get_node("/root/GameSettings").get_value(&"viewmodel_fov"))
	var ratio := tan(deg_to_rad(camera.fov) * 0.5) / tan(deg_to_rad(fov) * 0.5)
	return camera.to_global(Vector3(p.x * ratio, p.y * ratio, p.z))

const SEGMENTS := 16
const GRAVITY := 9.8
const DAMPING := 0.985
const ITERATIONS := 8
const WORLD_MASK := 1
const EDGE_STRIDE := 3   ## raycast every Nth point against world edges
const RADIUS := 0.005   ## 1 cm braid

var _segs: Array[MeshInstance3D] = []
var _hook: Node3D
var _pts := PackedVector3Array()
var _prev := PackedVector3Array()
var _live := false
var wave_amp := 0.0          ## lash crack ripple (m); 0 for the grapple
var wave_age := 0.0
var tapered := false         ## thick at the hand, thin at the hook
var _draw := PackedVector3Array()

## The head sits in world space, outside the launcher's viewmodel projection.
static func _metal(surface_name: String) -> StandardMaterial3D:
	var finish := Finishes.for_surface(surface_name)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = finish[0]
	mat.metallic = finish[1]
	mat.roughness = finish[2]
	return mat

func _ready() -> void:
	var Parts := load("res://game/weapons/first_person_arms.gd")
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://game/player/braid.gdshader")
	mat.set_shader_parameter(&"jacket", Finishes.MATERIALS["Polymer"][0])
	mat.set_shader_parameter(&"strand_tip", Finishes.MATERIALS["Phosphate"][0])
	var cyl := CylinderMesh.new()
	cyl.top_radius = RADIUS
	cyl.bottom_radius = RADIUS
	cyl.height = 1.0
	cyl.radial_segments = 8
	cyl.rings = 0
	for i in SEGMENTS:
		var mi := MeshInstance3D.new()
		mi.mesh = cyl
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_segs.append(mi)
	_hook = Node3D.new()
	add_child(_hook)
	_hook.visible = false
	var steel := _metal("Blue steel")
	var collar := _metal("Phosphate")
	var edge := _metal("Machined edges")
	Parts.loft(_hook, steel, [[0,31,31],[10,36,36],[26,36,36],[38,16,16],[179,14,14],[186,21,21],[201,21,21],[204,18,18]], 1).rotation.x = -PI/2
	# Each ferrule clears the shaft, with a 2 mm chamfer at both ends.
	for section: Vector2 in [Vector2(12,39), Vector2(39,20), Vector2(169,20), Vector2(191,24)]:
		var r := section.y
		var band: MeshInstance3D = Parts.loft(_hook, collar, [[0,r-2,r-2],[2,r,r],[7,r,r],[9,r-2,r-2]], 1)
		band.position.y = section.x * 0.001
		band.rotation.x = -PI/2
	for i in 3:
		var arm := Node3D.new()
		_hook.add_child(arm)
		arm.rotation.y = TAU * i / 3.0
		var pivot := Node3D.new()
		arm.add_child(pivot)
		_pivots.append(pivot)
		pivot.position = Vector3(0.026, 0.021, 0)
		Parts.loft(pivot, collar, [[-13,12,12],[13,12,12]], 1)
		Parts.loft(pivot, edge, [[-15,5,5],[-13,7,7],[13,7,7],[15,5,5]], 0.7)
		# Swept, tapered claw with an inward return at the tip.
		var claw: MeshInstance3D = Parts.loft(pivot, steel, [[0,15,7],[29,14,7,7,0],[59,13,7,22,0],[88,12,6,47,0],[104,10,5,80,0],[105,7,4,113,0],[95,1,1,146,0]], 0.46)
		claw.basis = Basis(Vector3.UP, Vector3.BACK, Vector3.RIGHT)

## Shifting both Verlet samples preserves velocity as the origin moves.
func rebase(shift: Vector3) -> void:
	if _live:
		for i in _pts.size():
			_pts[i] -= shift
			_prev[i] -= shift

func hide_all() -> void:
	_open = 0.0
	_live = false
	if _hook.visible:
		_hook.visible = false
		for s in _segs:
			s.visible = false

## from = hand, to = hook tip, sag = metres of droop at the middle, face = surface normal (hook points into the surface).
func show_rope(from: Vector3, to: Vector3, sag: float, face: Vector3, attached: bool) -> void:
	_open = move_toward(_open, 1.0 if attached else 0.0, get_process_delta_time() * 12.0)
	for pivot in _pivots:
		pivot.rotation.z = lerpf(0.61, 0.0, smoothstep(0.0, 1.0, _open))
	var span := from.distance_to(to)
	if span < 0.02:
		hide_all()
		return
	var up := face.normalized() if face.length() > 0.1 else Vector3.UP
	var cam := get_viewport().get_camera_3d()
	var s := LashMotion.hook_scale(cam.global_position.distance_to(to)) if cam != null else 1.0
	s = minf(s, span / 0.25)
	# Pin the braid to the scaled ferrule as it disappears into the launcher.
	var tail := to + up * (0.2 * s)
	var dt := clampf(get_process_delta_time(), 0.0, 1.0 / 20.0)
	_simulate(from, tail, minf(sag, span * 0.17), dt)
	var pts := _pts
	if wave_amp > 0.0:
		LashMotion.apply_wave(_pts, _draw, wave_age, wave_amp)
		pts = _draw
	for i in SEGMENTS:
		_place(_segs[i], pts[i], pts[i + 1], LashMotion.taper((float(i) + 0.5) / SEGMENTS) if tapered else 1.0)
	_hook.visible = true
	var ref := Vector3.RIGHT if absf(up.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var x := ref.cross(up).normalized()
	var z := x.cross(up).normalized()
	_hook.global_transform = Transform3D(Basis(x, up, z).scaled(Vector3.ONE * s), to)

func _place(mi: MeshInstance3D, a: Vector3, b: Vector3, girth := 1.0) -> void:
	var d := b - a
	var len := d.length()
	if len < 0.0005:
		mi.visible = false
		return
	mi.visible = true
	var y := d / len
	var ref := Vector3.RIGHT if absf(y.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var x := ref.cross(y).normalized()
	var z := x.cross(y).normalized()
	mi.global_transform = Transform3D(Basis(x * girth, y * len, z * girth), (a + b) * 0.5)

## Springy kick on the free points (release recoil, rope snapping taut). `strength` ~ 0..1.
func recoil(strength: float, dir := Vector3.ZERO) -> void:
	if not _live:
		return
	var d := dir if dir != Vector3.ZERO else Vector3(randf_range(-1, 1), randf_range(-0.2, 1), randf_range(-1, 1))
	d = d.normalized()
	for i in range(1, SEGMENTS):
		var w := sin(PI * float(i) / SEGMENTS)
		_prev[i] -= d * strength * w * 0.05   # Verlet velocity = pts - prev

## Verlet chain pinned at both ends; sag (m of mid droop) is converted into slack length so a taut rope is straight.
func _simulate(a: Vector3, b: Vector3, sag: float, dt: float) -> void:
	var dist := a.distance_to(b)
	var length := dist + 8.0 * sag * sag / (3.0 * maxf(dist, 0.3))
	var rest := length / SEGMENTS
	if not _live or _pts.size() != SEGMENTS + 1:
		_pts.resize(SEGMENTS + 1)
		_prev.resize(SEGMENTS + 1)
		for i in SEGMENTS + 1:
			var p := a.lerp(b, float(i) / SEGMENTS)
			_pts[i] = p
			_prev[i] = p
		_live = true
	var space: PhysicsDirectSpaceState3D = null
	if is_inside_tree():
		space = get_world_3d().direct_space_state
	var g := Vector3.DOWN * GRAVITY * dt * dt * clampf(sag * 4.0, 0.0, 1.0)   # taut rope: tension beats gravity
	# Reel the free points in with the anchors. Otherwise the shortened cable keeps
	# metres of excess length and the next Verlet step throws it past the hand.
	var previous := _pts[0].distance_to(_pts[-1])
	var shrink := minf(1.0, dist / maxf(previous, 0.001))
	for i in range(1, SEGMENTS):
		var p := _pts[i]
		var velocity := (p - _prev[i]) * DAMPING * shrink
		if shrink < 1.0 or absf(previous - dist) > rest:
			var u := float(i) / SEGMENTS
			p = a.lerp(b, u) + (p - _pts[0].lerp(_pts[-1], u)) * shrink
		_prev[i] = p
		_pts[i] = p + velocity + g
	_pts[0] = a
	_pts[SEGMENTS] = b
	for it in ITERATIONS:
		for i in SEGMENTS:
			var d: Vector3 = _pts[i + 1] - _pts[i]
			var l := d.length()
			if l < 0.0001:
				continue
			var k := (l - rest) / l * 0.5
			if i == 0:
				_pts[i + 1] -= d * k * 2.0
			elif i == SEGMENTS - 1:
				_pts[i] += d * k * 2.0
			else:
				_pts[i] += d * k
				_pts[i + 1] -= d * k
		_pts[0] = a
		_pts[SEGMENTS] = b
	if space != null:
		for i in range(EDGE_STRIDE, SEGMENTS, EDGE_STRIDE):
			var q := PhysicsRayQueryParameters3D.create(_prev[i], _pts[i], WORLD_MASK)
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				_pts[i] = hit["position"] + (hit["normal"] as Vector3) * 0.03
