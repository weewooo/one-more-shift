class_name ArcBolt
extends MeshInstance3D
## One jagged electric arc between two points in the parent's space. Redrawn a few times, then gone.

static var _mat: StandardMaterial3D
var _a := Vector3.ZERO
var _b := Vector3.ZERO
var _life := 0.0
var _span := 0.24
var _next := 0.0
var _width := 0.03
var _calm := false

static func strike(parent: Node3D, from: Vector3, to: Vector3, span := 0.24, width := 0.03) -> void:
	if DisplayServer.get_name() == "headless" or parent == null or not parent.is_inside_tree():
		return
	var bolt := ArcBolt.new()
	bolt._a = parent.to_local(from)
	bolt._b = parent.to_local(to)
	bolt._span = span
	bolt._width = width
	parent.add_child(bolt)

func _ready() -> void:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat.vertex_color_use_as_albedo = true
	_calm = bool(FxQuality.read_setting(&"flash_reduction"))
	mesh = ImmediateMesh.new()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_draw_bolt()

func _process(dt: float) -> void:
	_life += dt
	if _life >= _span:
		queue_free()
		return
	_next -= dt
	if _next <= 0.0 and not _calm:
		_next = 0.045
		_draw_bolt()

func _draw_bolt() -> void:
	var im := mesh as ImmediateMesh
	im.clear_surfaces()
	var axis := _b - _a
	var length := axis.length()
	if length < 0.02:
		return
	axis /= length
	var u := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := axis.cross(u)
	var steps := clampi(ceili(length / 0.22), 4, 24)
	var fade := (0.35 if _calm else 1.0) * (1.0 - 0.6 * _life / _span)
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _mat)
	for pass_ in 2:
		var w := _width * (2.6 if pass_ == 0 else 0.7)
		im.surface_set_color(Color(0.34, 0.45, 0.58, 0.22 * fade) if pass_ == 0 else Color(0.72, 0.82, 0.9, 0.85 * fade))
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([int(_life * 1000.0), get_instance_id()])
		var prev := _a
		for i in range(1, steps + 1):
			var t := float(i) / steps
			var sway := minf(0.22, length * 0.12) * sin(t * PI)
			var p := _a + axis * length * t + (u * rng.randf_range(-1, 1) + v * rng.randf_range(-1, 1)) * sway
			if i == steps:
				p = _b
			for side: Vector3 in [u, v]:
				var s := side * w * 0.5
				for q: Vector3 in [prev - s, prev + s, p + s, prev - s, p + s, p - s]:
					im.surface_add_vertex(q)
			prev = p
	im.surface_end()
