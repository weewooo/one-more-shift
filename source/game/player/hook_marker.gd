class_name HookMarker
extends MeshInstance3D
## Small brackets on the thing the hook will grab although the crosshair is beside it. Hidden on a direct hit.

const SIZE := 0.034   ## share of the distance, so it keeps its size on screen
var _age := 0.0

static var _quad: QuadMesh

static func shared_mesh() -> QuadMesh:
	if _quad != null:
		return _quad
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var p := Vector2(absf(x - 31.5), absf(y - 31.5))
			var far := maxf(p.x, p.y)
			if far > 22.0 and far < 28.0 and minf(p.x, p.y) > 13.0:
				img.set_pixel(x, y, Color.WHITE)
			elif far < 30.0 and far > 20.0 and minf(p.x, p.y) > 11.0:
				img.set_pixel(x, y, Color(0.04, 0.08, 0.1, 0.75))
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test = true
	mat.disable_fog = true
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.albedo_color = Color(1.0, 0.82, 0.42, 0.9)
	quad.material = mat
	_quad = quad
	return _quad

func _init() -> void:
	mesh = shared_mesh()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true
	visible = false

func point_at(cam: Camera3D, at: Vector3, dt: float) -> void:
	_age = _age + dt if visible else 0.0
	visible = true
	var dist := cam.global_position.distance_to(at)
	var size := dist * SIZE * (1.0 + 0.8 * exp(-_age * 14.0)) * tan(deg_to_rad(cam.fov) * 0.5)
	global_transform = Transform3D(cam.global_basis.orthonormalized().scaled_local(Vector3.ONE * size), at)
