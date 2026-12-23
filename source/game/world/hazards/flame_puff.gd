class_name FlamePuff
extends CPUParticles3D
## Short burst of faceted flame tongues, the same flat look as the blast volume. Frees itself. The number alive is capped, so
## several burning traps never stack up particles.

const MAX_LIVE := 18
static var _live := 0
static var _lump: CylinderMesh
static var _ramp: Gradient
static var _shrink: Curve

static func burst(parent: Node3D, at: Vector3, dir: Vector3, size := 1.0, speed := 2.2) -> void:
	if DisplayServer.get_name() == "headless" or parent == null or not parent.is_inside_tree() or _live >= MAX_LIVE:
		return
	var p := FlamePuff.new()
	p.top_level = true
	p.amount = clampi(roundi(9.0 * size * clampf(float(FxQuality.read_setting(&"gfx_particles")), 0.3, 1.0)), 4, 20)
	p.emission_sphere_radius = 0.16 * size
	p.direction = dir.normalized()
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.scale_amount_min = 0.12 * size
	p.scale_amount_max = 0.3 * size
	parent.add_child(p)
	p.global_position = at
	p.emitting = true

func _init() -> void:
	if _lump == null:
		_lump = CylinderMesh.new()   # a pointed four-sided tongue
		_lump.top_radius = 0.0
		_lump.bottom_radius = 0.36
		_lump.height = 1.7
		_lump.radial_segments = 4
		_lump.rings = 0
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_lump.material = mat
		_ramp = Gradient.new()
		_ramp.offsets = PackedFloat32Array([0.0, 0.25, 0.6, 1.0])
		_ramp.colors = PackedColorArray([Color(1.0, 0.64, 0.22), Color(0.92, 0.36, 0.08), Color(0.50, 0.12, 0.06, 0.95), Color(0.12, 0.07, 0.06, 0.0)])
		_shrink = Curve.new()
		_shrink.add_point(Vector2(0, 0.55))
		_shrink.add_point(Vector2(0.25, 1.0))
		_shrink.add_point(Vector2(1, 0.1))
	mesh = _lump
	color_ramp = _ramp
	scale_amount_curve = _shrink
	one_shot = true
	emitting = false
	explosiveness = 0.75
	lifetime = 0.55
	emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	spread = 34.0
	gravity = Vector3(0, 3.0, 0)
	particle_flag_align_y = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	finished.connect(queue_free)

func _enter_tree() -> void:
	_live += 1

func _exit_tree() -> void:
	_live -= 1
