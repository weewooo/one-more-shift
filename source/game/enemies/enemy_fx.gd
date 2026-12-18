class_name EnemyFx
extends RefCounted
## Visible side of enemy fire: a bright tracer streak flying from the muzzle (readable danger) and a short muzzle flash.
## Pure visuals, no collision, freed by their own tween.

const TRACER_SPEED := 160.0
const TRACER_LEN := 2.2
static var _mat: StandardMaterial3D
static var _flash_mat: StandardMaterial3D
static var count := 0   ## tracers spawned (tests)

static func tracer(parent: Node, from: Vector3, to: Vector3) -> void:
	count += 1
	var dist := from.distance_to(to)
	if dist < 0.5 or not parent.is_inside_tree():
		return
	var dir := (to - from) / dist
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.albedo_color = Color(1.0, 0.82, 0.45)
		_mat.emission_enabled = true
		_mat.emission = Color(1.0, 0.7, 0.3)
		_mat.emission_energy_multiplier = 4.0
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.035, 0.035, TRACER_LEN)
	mi.mesh = bm
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	parent.add_child(mi)
	var half := minf(TRACER_LEN * 0.5, dist * 0.5)
	var start := from + dir * half
	var end := to - dir * half
	mi.global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT), start)
	var tw := mi.create_tween()
	tw.tween_property(mi, "global_position", end, maxf(start.distance_to(end) / TRACER_SPEED, 0.02))
	tw.tween_callback(mi.queue_free)

static func muzzle_flash(parent: Node, at: Vector3) -> void:
	if not parent.is_inside_tree():
		return
	if _flash_mat == null:
		_flash_mat = StandardMaterial3D.new()
		_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_mat.albedo_color = Color(1.0, 0.85, 0.5)
		_flash_mat.emission_enabled = true
		_flash_mat.emission = Color(1.0, 0.75, 0.35)
		_flash_mat.emission_energy_multiplier = 6.0
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.09
	sm.height = 0.18
	mi.mesh = sm
	mi.material_override = _flash_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	parent.add_child(mi)
	mi.global_position = at
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.75, 0.4)
	l.light_energy = 3.0
	l.omni_range = 6.0
	l.shadow_enabled = false
	mi.add_child(l)
	var tw := mi.create_tween()
	tw.tween_interval(0.05)
	tw.tween_callback(mi.queue_free)

## One-shot emitters share two billboard meshes. Hard cap covers chain reactions and overlapping hits.
const MAX_BURSTS := 24
static var _billboards := {}
static var _active: Array[CPUParticles3D] = []

static func _billboard(hot: bool) -> QuadMesh:
	if not _billboards.has(hot):
		var mesh := QuadMesh.new()
		mesh.size = Vector2.ONE
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.billboard_keep_scale = true
		mat.vertex_color_use_as_albedo = true
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if hot else BaseMaterial3D.BLEND_MODE_MIX
		var tex := GradientTexture2D.new()
		tex.width = 32
		tex.height = 32
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.gradient = Gradient.new()
		tex.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
		mat.albedo_texture = tex
		mesh.material = mat
		_billboards[hot] = mesh
	return _billboards[hot]

static func burst(parent: Node, pos: Vector3, direction: Vector3, tint: Color, amount: int, size: float, speed: float, duration: float, hot := false) -> void:
	if not parent or not parent.is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	_active = _active.filter(func(p): return is_instance_valid(p))
	if _active.size() >= MAX_BURSTS:
		return
	var p := CPUParticles3D.new()
	_active.append(p)
	p.one_shot = true
	p.explosiveness = 0.96
	p.amount = amount
	p.lifetime = duration
	p.direction = direction
	p.spread = 70
	p.gravity = Vector3.DOWN * (10.0 if hot else -0.5)
	p.initial_velocity_min = speed * 0.25
	p.initial_velocity_max = speed
	p.scale_amount_min = size * 0.55
	p.scale_amount_max = size
	p.color_ramp = Gradient.new()
	p.color_ramp.colors = PackedColorArray([tint, Color(tint, 0)])
	p.mesh = _billboard(hot)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.emitting = true

static func surface(parent: Node, collider: Object, pos: Vector3, normal: Vector3) -> void:
	if collider is StaticBody3D and collider.get_child_count() > 1:
		var mi := collider.get_child(1) as MeshInstance3D
		if mi and mi.material_override is ShaderMaterial and mi.material_override.get_shader_parameter("surface_kind") == 3:
			burst(parent, pos, normal, Color("ffbe6a"), 10, 0.075, 5.2, 0.31, true)
			return
	burst(parent, pos, normal, Color(0.64, 0.60, 0.53, 0.52), 7, 0.24, 1.4, 0.38)

static func hit(parent: Node, pos: Vector3, normal: Vector3, lethal: bool, armor: bool) -> void:
	if armor:
		burst(parent, pos, normal, Color("ffd8a1"), 7, 0.065, 4.0, 0.24, true)
	var settings := parent.get_node_or_null("/root/GameSettings")
	var gore := float(settings.get_value(&"gore")) if settings else 0.0
	var tint := Color(0.46, 0.42, 0.37, 0.46) if gore <= 0 or armor else Color(0.42, 0.038, 0.025, 0.68 * gore)
	burst(parent, pos, normal, tint, 13 if lethal else 7, 0.23 if lethal else 0.14, 2.2, 0.33)

## Helmet knocked off (GP-2.3): a hard white-orange spark spray off the impact side, a short hot flash light and a
## grey paint/dust puff, so the break reads at 25 m without a UI marker.
static func helmet_break(parent: Node, pos: Vector3, dir: Vector3) -> void:
	var out := (-dir + Vector3.UP * 0.6).normalized()
	burst(parent, pos, out, Color("fff0c8"), 22, 0.11, 7.0, 0.38, true)
	burst(parent, pos, Vector3.UP, Color(0.58, 0.58, 0.56, 0.6), 9, 0.3, 1.6, 0.55)
	if not parent or not parent.is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.82, 0.55)
	l.light_energy = 1.6
	l.omni_range = 2.5
	l.shadow_enabled = false
	parent.add_child(l)
	l.global_position = pos + out * 0.15
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.12)
	tw.tween_callback(l.queue_free)

static var _glint_mat: StandardMaterial3D

## Telegraph glint: a small hot billboard star at the muzzle, parented to it (call set_glint to drive it).
static func make_glint(tip: Node3D) -> MeshInstance3D:
	if _glint_mat == null:
		_glint_mat = StandardMaterial3D.new()
		_glint_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_glint_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glint_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_glint_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		_glint_mat.no_depth_test = false
		var g := Gradient.new()
		g.set_color(0, Color(1.0, 0.95, 0.8, 1.0))
		g.set_color(1, Color(1.0, 0.5, 0.2, 0.0))
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(0.5, 0.0)
		tex.width = 64
		tex.height = 64
		_glint_mat.albedo_texture = tex
	var mi := MeshInstance3D.new()
	mi.name = "Glint"
	var q := QuadMesh.new()
	q.size = Vector2(0.32, 0.32)
	mi.mesh = q
	mi.material_override = _glint_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	tip.add_child(mi)
	return mi

## `k` 0..1 telegraph progress: grows, then flickers just before the first round.
static func set_glint(mi: MeshInstance3D, k: float) -> void:
	if mi == null:
		return
	mi.visible = k > 0.0
	if k > 0.0:
		var flick := 1.0 + 0.35 * sin(k * 40.0) * smoothstep(0.6, 1.0, k)
		mi.scale = Vector3.ONE * (0.35 + 0.9 * smoothstep(0.0, 0.5, k)) * flick

static var _laser_mat: StandardMaterial3D

## Marksman laser: a thin additive beam (top level, driven by set_laser). Hidden until set_laser gets k > 0.
static func make_laser(owner_node: Node3D) -> MeshInstance3D:
	if _laser_mat == null:
		_laser_mat = StandardMaterial3D.new()
		_laser_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_laser_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_laser_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_laser_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_laser_mat.albedo_color = Color(1.0, 0.12, 0.06, 0.55)
	var mi := MeshInstance3D.new()
	mi.name = "Laser"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.006
	cyl.bottom_radius = 0.006
	cyl.height = 1.0
	cyl.radial_segments = 6
	cyl.rings = 1
	mi.mesh = cyl
	mi.material_override = _laser_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	mi.visible = false
	owner_node.add_child(mi)
	return mi

## Beam from `from` to `to`; `k` 0..1 intensity (thickens and brightens toward the shot). k <= 0 hides it.
static func set_laser(mi: MeshInstance3D, from: Vector3, to: Vector3, k: float) -> void:
	if mi == null:
		return
	var d := to - from
	mi.visible = k > 0.0 and d.length() > 0.05
	if not mi.visible:
		return
	var y := d.normalized()
	var x := y.cross(Vector3.UP if absf(y.y) < 0.99 else Vector3.RIGHT).normalized()
	var z := x.cross(y)
	var w := lerpf(0.6, 2.2, k)
	mi.global_transform = Transform3D(Basis(x * w, y * d.length(), z * w), from + d * 0.5)
	mi.transparency = clampf(1.0 - (0.25 + 0.75 * k), 0.0, 1.0)
