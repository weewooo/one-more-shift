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
		_flash_mat.albedo_color = Color(2.2, 2.0, 1.7)
		_flash_mat.albedo_texture = FxTextures.star()
		_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_flash_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	mi.mesh = quad
	mi.material_override = _flash_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	parent.add_child(mi)
	mi.global_position = at
	var cam := mi.get_viewport().get_camera_3d()
	var to := cam.global_position - at if cam != null else Vector3.BACK
	var size := clampf(glint_width(to.length()) * 1.8, 0.26, 1.2)       # a star with many points, clearly larger than the warning
	if to.length() > 0.2:
		mi.global_transform = Transform3D((Basis.looking_at(-to.normalized(), Vector3.UP if absf(to.normalized().y) < 0.99 else Vector3.RIGHT)
				* Basis(Vector3.BACK, randf() * TAU)).scaled_local(Vector3.ONE * size), at)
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
	var cam := parent.get_viewport().get_camera_3d() if parent != null and parent.is_inside_tree() else null
	var near := ImpactFx.close_share(cam.global_position.distance_to(pos)) if cam != null else 1.0
	if collider is StaticBody3D and collider.get_child_count() > 1:
		var mi := collider.get_child(1) as MeshInstance3D
		if mi and mi.material_override is ShaderMaterial and mi.material_override.get_shader_parameter("surface_kind") == 3:
			burst(parent, pos, normal, Color("ffbe6a"), 10, 0.075 * near, 5.2, 0.31, true)
			return
	burst(parent, pos, normal, Color(0.64, 0.60, 0.53, 0.52), 7, 0.24 * near, 1.4 * near, 0.38)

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

static var _glint_mats: Array[StandardMaterial3D] = []      ## calm, about to fire

## Width in metres of the warning by the way to the camera [metres, width]: small beside his head up close, still seen across a hall.
const GLINT: Array[Vector2] = [Vector2(3, 0.13), Vector2(5, 0.18), Vector2(10, 0.32), Vector2(25, 0.60), Vector2(40, 0.85)]
const GLINT_PIXELS := 192
const GLINT_POINT := 58.0      ## pixels from the middle to the tip of the wide points
const GLINT_LEAD := 0.05       ## m in front of the muzzle, so that the barrel does not cut it

static func glint_width(metres: float) -> float:
	for i in range(1, GLINT.size()):
		if metres < GLINT[i].x:
			return remap(maxf(metres, GLINT[0].x), GLINT[i - 1].x, GLINT[i].x, GLINT[i - 1].y, GLINT[i].y)
	return GLINT.back().y

## Warning before a burst: a flat, sharp four-pointed glint at the muzzle, no ball of light. Call set_glint to drive it.
static func make_glint(tip: Node3D) -> MeshInstance3D:
	if _glint_mats.is_empty():
		for hot in [false, true]:
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			mat.disable_fog = true
			mat.albedo_texture = _glint_texture(Color("ffb52e") if hot else Color("ff9500"), Color.WHITE if hot else Color("fffce8"))
			_glint_mats.append(mat)
	var mi := MeshInstance3D.new()
	mi.name = "Glint"
	var q := QuadMesh.new()
	q.size = Vector2.ONE * GLINT_PIXELS / (2.0 * GLINT_POINT)        # width 1 from tip to tip, the glow lies around it
	mi.mesh = q
	mi.material_override = _glint_mats[0]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	tip.add_child(mi)
	return mi

## Four broad points, 58 to the sides and 41 up and down, waist at (20, 15), dark rim, pale heart, a faint orange glow around it for
## the corner of the eye. One quarter is calculated and mirrored.
static func _glint_texture(body: Color, core: Color) -> Texture2D:
	var img := Image.create(GLINT_PIXELS, GLINT_PIXELS, false, Image.FORMAT_RGBA8)
	var half := GLINT_PIXELS / 2
	var rim := Color("502000")
	var side := Vector2(15, 38).normalized()       # normals of the two edges of a quarter
	var up := Vector2(26, 20).normalized()
	for y in half:
		for x in half:
			var p := Vector2(x + 0.5, y + 0.5)
			var d := side.dot(p - Vector2(GLINT_POINT, 0)) if p.y * 20.0 < p.x * 15.0 else up.dot(p - Vector2(0, 41))
			var glow := pow(clampf(1.0 - p.length() / (half - 2.0), 0.0, 1.0), 1.5) * 0.28
			var a := clampf(5.5 - d, 0.0, 1.0) * clampf(GLINT_POINT + 5.0 - p.x, 0.0, 1.0)
			var c := rim.lerp(body, clampf(0.5 - d, 0.0, 1.0))
			c = c.lerp(core, clampf((1.0 - p.x / 22.0 - p.y / 18.0) * 14.0 + 0.5, 0.0, 1.0))
			c = Color("ff9500").lerp(c, a)
			c.a = maxf(a, glow)
			for at: Vector2i in [Vector2i(half + x, half + y), Vector2i(half - 1 - x, half + y), Vector2i(half + x, half - 1 - y), Vector2i(half - 1 - x, half - 1 - y)]:
				img.set_pixelv(at, c)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

## `k` 0..1 telegraph progress: opens, grows, then turns and stands at full size just before the first round. That turn is the signal.
static func set_glint(mi: MeshInstance3D, k: float) -> void:
	if mi == null:
		return
	mi.visible = k > 0.0
	if k <= 0.0 or not mi.is_inside_tree():
		return
	var opened := 1.0 - pow(1.0 - clampf(k / 0.15, 0.0, 1.0), 3.0)
	var shut := clampf((k - 0.75) / 0.17, 0.0, 1.0)
	mi.material_override = _glint_mats[int(shut > 0.5 and not HudFeedback.reduced())]
	var tip := mi.get_parent() as Node3D
	var cam := mi.get_viewport().get_camera_3d()
	if cam == null or tip == null:
		return
	var to := cam.global_position - tip.global_position
	var far := to.length()
	if far < 0.2:
		return
	var width := glint_width(far) * lerpf(0.6, 0.8, opened) * lerpf(1.0, 1.25, clampf((k - 0.15) / 0.6, 0.0, 1.0))
	var face := Basis.looking_at(-to / far, cam.global_basis.y) * Basis(Vector3.BACK, deg_to_rad(lerpf(-18.0, 0.0, opened) + 15.0 * shut))
	mi.global_transform = Transform3D(face.scaled_local(Vector3.ONE * width), tip.global_position + to / far * GLINT_LEAD)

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
