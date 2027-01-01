extends MeshInstance3D
## Drawn lightning: one broad zigzag with few kinks, teal rim, white core. Between two points (strike) or over a body (cling).
const RIM := Color(0.10, 0.80, 0.78, 0.92)
const CORE := Color(1.0, 1.0, 0.94, 1.0)
const MAX_LIVE := 14
static var _live := 0
static var _mat: StandardMaterial3D
var _a := Vector3.ZERO
var _b := Vector3.ZERO
var _width := 0.08
var _span := 0.3
var _age := 0.0
var _next := 0.0
var _body: Rifleman
var _calm := false
var _rng := RandomNumberGenerator.new()

static func paint() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.albedo_color = Color(1.5, 1.5, 1.5)
		_mat.disable_fog = true
	return _mat

static func _new(parent: Node3D, span: float) -> MeshInstance3D:
	if DisplayServer.get_name() == "headless" or parent == null or not parent.is_inside_tree() or _live >= MAX_LIVE:
		return null
	var n: MeshInstance3D = (load("res://game/fx/spark_bolt.gd") as GDScript).new()
	n._span = span
	n._calm = bool(FxQuality.read_setting(&"flash_reduction"))
	return n

static func strike(parent: Node3D, from: Vector3, to: Vector3, width: float, span: float) -> void:
	var n := _new(parent, span)
	if n == null or from.distance_to(to) < 0.1:
		if n != null:
			n.free()
		return
	n._a = parent.to_local(from)
	n._b = parent.to_local(to)
	n._width = width
	parent.add_child(n)

## Short bolts that jump over his body and change places.
static func cling(home: Node3D, span: float) -> MeshInstance3D:
	var n := _new(home, span)
	if n == null:
		return null
	n._body = home.get("actor")
	n._width = 0.055
	home.add_child(n)
	return n

func _enter_tree() -> void:
	_live += 1

func _exit_tree() -> void:
	_live -= 1

func _ready() -> void:
	_rng.seed = get_instance_id()
	mesh = ImmediateMesh.new()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_draw()

func _process(dt: float) -> void:
	_age += dt
	if _age >= _span:
		queue_free()
		return
	_next -= dt
	if _next <= 0.0 and not (_calm and _body == null):
		_next = 0.12 if _calm else 0.055
		_draw()

const PLACES := ["Head", "LeftHand", "RightHand", "Spine2", "Hips", "LeftLeg", "RightLeg", "LeftFoot", "RightFoot", "LeftArm", "RightArm"]

func _draw() -> void:
	var im := mesh as ImmediateMesh
	im.clear_surfaces()
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := to_local(cam.global_position)
	var fade := 1.0 - 0.7 * _age / _span
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, paint())
	if _body == null:
		_bolt(im, _a, _b, eye, _width * fade, true)
	elif is_instance_valid(_body):
		for i in 2 if _calm else 3:
			var from := _place(PLACES[_rng.randi() % PLACES.size()], eye)
			var to := _place(PLACES[_rng.randi() % PLACES.size()], eye)
			if from.distance_to(to) > 0.2:
				_bolt(im, from, to, eye, _width * fade, false)
	im.surface_set_color(Color.TRANSPARENT)      # never an empty surface
	for i in 3:
		im.surface_add_vertex(_a)
	im.surface_end()

func _place(bone: String, eye: Vector3) -> Vector3:
	var pb: PhysicalBone3D = _body.physical.by_name.get(bone) if _body.physical.simulating else null
	var at := pb.global_position if pb != null else (_body.skeleton.global_transform * _body.skeleton.get_bone_global_pose(_body.skeleton.find_bone(EnemyRig.P + bone))).origin
	at = to_local(at)
	return at + (eye - at).normalized() * 0.19

func _bolt(im: ImmediateMesh, a: Vector3, b: Vector3, eye: Vector3, width: float, fork: bool) -> void:
	var length := a.distance_to(b)
	var n := clampi(roundi(length / 0.5), 3, 10)
	var pts := PackedVector3Array([a])
	var side := (b - a).cross(eye - a.lerp(b, 0.5)).normalized()
	var up := side.cross((b - a).normalized())
	var swing := clampf(length * 0.10, 0.05, 0.24) * (0.5 if width < 0.05 else 1.0)      # from the muzzle: seen from behind, every kink looks three times as wide
	for i in range(1, n):
		var way := 1.0 if i % 2 == 0 else -1.0
		pts.append(a.lerp(b, (i + _rng.randf_range(-0.25, 0.25)) / n) + (side * way * _rng.randf_range(0.5, 1.0) + up * _rng.randf_range(-0.4, 0.4)) * swing)
	pts.append(b)
	var twig := PackedVector3Array()
	if fork and n > 3 and not _calm:
		var k := _rng.randi_range(1, n - 2)
		var out := (pts[k] - pts[k - 1]).normalized() * swing * 1.6 + side * swing * (1.0 if k % 2 else -1.0) * 1.4
		twig = PackedVector3Array([pts[k], pts[k] + out * 0.55 + up * swing * 0.4, pts[k] + out])
	for pass_ in 2:
		var w := width if pass_ == 0 else width * 0.42
		im.surface_set_color(RIM if pass_ == 0 else CORE)
		_ribbon(im, pts, eye, w)
		if not twig.is_empty():
			_ribbon(im, twig, eye, w * 0.6)

## Ribbon that faces the camera, full in the middle, pointed at its ends. Corners share their points, so it never tears open.
func _ribbon(im: ImmediateMesh, pts: PackedVector3Array, eye: Vector3, width: float) -> void:
	var last := pts.size() - 1
	var l := PackedVector3Array()
	var r := PackedVector3Array()
	for i in pts.size():
		var along := pts[mini(i + 1, last)] - pts[maxi(i - 1, 0)]
		var edge := along.cross(eye - pts[i]).normalized() * width * 0.5 * (0.25 if i == 0 or i == last else 1.0)
		l.append(pts[i] - edge)
		r.append(pts[i] + edge)
	for i in last:
		for p: Vector3 in [l[i], r[i], r[i + 1], l[i], r[i + 1], l[i + 1]]:
			im.surface_add_vertex(p)
