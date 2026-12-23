extends RefCounted
## A sealed industrial pulse cell. All projectile geometry leaves with its owner.
## Explosion.detonate owns damage, audio, flash, smoke, scorch and camera response.

const SECTORS := 16
const TRIM := Color("202e36")
const STEEL := Color("687d83")
const EDGES := Color("9eaeb1")
const PAINT := Color("4c695f")
const SIGNAL := Color("e1a332")
const GASKET := Color("151f26")
static var _case_mesh: ArrayMesh
static var _lamp_mesh: ArrayMesh
static var _wake_mesh: ArrayMesh
static var _last_burst_ms := -1000
static var _last_chips_ms := -1000

class Flight:
	extends Node3D
	var rotor := Node3D.new()
	var lens := StandardMaterial3D.new()
	var wake: MeshInstance3D
	var last := Vector3.ZERO
	var age := -1.0
	var roll := 0.0

## Planar faces with separate bevel normals, batched into one opaque surface.
static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	st.set_normal((d - a).cross(b - a).normalized())
	st.set_color(tint.srgb_to_linear())
	for p: Vector3 in [a, b, d, b, c, d]:
		st.add_vertex(p * 0.001)

static func _ring(st: SurfaceTool, y: float, radius: float, top: float, outer: float, tint: Color, stripe := false) -> void:
	var step := TAU / SECTORS
	for i in SECTORS:
		var low := Vector3.RIGHT.rotated(Vector3.DOWN, step * i)
		var high := Vector3.RIGHT.rotated(Vector3.DOWN, step * (i + 1))
		var a := low * radius + Vector3.UP * y
		var b := high * radius + Vector3.UP * y
		var c := high * outer + Vector3.UP * top
		var d := low * outer + Vector3.UP * top
		if stripe and i % 2 == 0:
			_quad(st, a, a.lerp(b, 0.09), d.lerp(c, 0.44), d, tint)
			_quad(st, a.lerp(b, 0.09), a.lerp(b, 0.56), d.lerp(c, 0.91), d.lerp(c, 0.44), TRIM)
			_quad(st, a.lerp(b, 0.56), b, c, d.lerp(c, 0.91), tint)
		else:
			_quad(st, a, b, c, d, tint)

static func _cap(st: SurfaceTool, y: float, radius: float, normal: Vector3, tint: Color) -> void:
	st.set_normal(normal)
	st.set_color(tint.srgb_to_linear())
	var centre := Vector3.UP * y
	for i in SECTORS:
		st.add_vertex(centre * 0.001)
		for j in [i, i + 1]:
			var axis := Vector3.RIGHT.rotated(-normal, TAU * float(j) / SECTORS)
			st.add_vertex((centre + axis * radius) * 0.001)

static func _build_meshes() -> void:
	if _case_mesh:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Millimetre stations, all inside the 105 mm collision sphere.
	var profile := [
		[-93, 34, GASKET], [-89, 46, STEEL], [-81, 57, TRIM], [-77, 60, EDGES],
		[-73, 60, GASKET], [-70, 56, PAINT], [-57, 70, STEEL], [-53, 73, PAINT],
		[-22, 75, TRIM], [-19, 78, SIGNAL], [-15, 78, SIGNAL], [10, 78, SIGNAL],
		[14, 78, TRIM], [18, 74, GASKET], [31, 74, STEEL], [34, 76, PAINT],
		[51, 72, PAINT], [66, 60, STEEL], [70, 55, TRIM], [71, 45, GASKET],
		[76, 44, STEEL], [80, 48, TRIM], [88, 48, EDGES], [91, 44, TRIM],
		[91, 31, GASKET], [87, 30, GASKET]]
	_cap(st, -93, 34, Vector3.DOWN, TRIM)
	for row in profile.size() - 1:
		var a: Array = profile[row]
		var b: Array = profile[row + 1]
		_ring(st, a[0], a[1], b[0], b[1], a[2], row == 10)
	_cap(st, 87, 30, Vector3.UP, GASKET)
	# Eight raised impact rails are tapered into the shoulder and lower bumper.
	for i in 8:
		var n := Vector3.RIGHT.rotated(Vector3.DOWN, TAU * i / 8.0)
		var t := n.cross(Vector3.UP)
		for upper in [false, true]:
			var y0 := 35.0 if upper else -53.0
			var y1 := 58.0 if upper else -24.0
			var r0 := 81.0 if upper else 77.0
			var r1 := 72.0 if upper else 82.0
			var p := n * r0 + Vector3.UP * y0
			var q := n * r1 + Vector3.UP * y1
			_quad(st, p - t * 9, p + t * 9, q + t * 8, q - t * 8, TRIM)
			var foot := p - n * 9 - Vector3.UP * 2
			var head := q - n * 9 + Vector3.UP * 2
			_quad(st, foot - t * 12, foot + t * 12, p + t * 9, p - t * 9, STEEL)
			_quad(st, q - t * 8, q + t * 8, head + t * 11, head - t * 11, STEEL)
			_quad(st, p + t * 9, foot + t * 12, head + t * 11, q + t * 8, STEEL)
			_quad(st, foot - t * 12, p - t * 9, q - t * 8, head - t * 11, STEEL)
	st.index()
	_case_mesh = st.commit()
	var shell := StandardMaterial3D.new()
	shell.vertex_color_use_as_albedo = true
	shell.metallic = 0.48
	shell.roughness = 0.48
	_case_mesh.surface_set_material(0, shell)

	# An inset lens at each facet and a recessed tell-tale on top remain readable while tumbling.
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SECTORS:
		var n := Vector3.RIGHT.rotated(Vector3.DOWN, TAU * (i + 0.5) / SECTORS)
		var t := n.cross(Vector3.UP)
		var p := n * 74 + Vector3.UP * 20
		_quad(st, p - t * 10, p + t * 10, p + t * 10 + Vector3.UP * 9, p - t * 10 + Vector3.UP * 9, Color.WHITE)
	_ring(st, 87, 24, 92, 20, Color.WHITE)
	_cap(st, 92, 20, Vector3.UP, Color.WHITE)
	st.index()
	_lamp_mesh = st.commit()

	# One short tapered streak along the preceding flight tangent, without particle nodes per frame.
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		for j in [i, i + 1, -1]:
			if j == -1:
				st.set_color(Color(1.0, 0.35, 0.04, 0.0))
				st.add_vertex(Vector3.BACK)
			else:
				st.set_color(Color(1.0, 0.58, 0.11, 0.62))
				st.add_vertex(Vector3.RIGHT.rotated(Vector3.BACK, TAU * float(j) / 6.0) * 0.021)
	_wake_mesh = st.commit()
	var trail := StandardMaterial3D.new()
	trail.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	trail.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	trail.vertex_color_use_as_albedo = true
	trail.cull_mode = BaseMaterial3D.CULL_DISABLED
	_wake_mesh.surface_set_material(0, trail)

static func _piece(parent: Node3D, mesh: Mesh) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)
	return piece

## A resting copy for shelves and wall boards.
static func display(parent: Node3D) -> Node3D:
	_build_meshes()
	var root := Node3D.new()
	parent.add_child(root)
	for mesh: Mesh in [_case_mesh, _lamp_mesh]:
		_piece(root, mesh)
	return root

## The hand copy uses the same coloured shell as the flying body, but is projected
## in viewmodel space. Its surface follows the glove even at extreme player FOVs.
static func held(hand: Node3D) -> Node3D:
	var grip := Node3D.new()
	grip.name = "HeldPulseCell"
	hand.add_child(grip)
	grip.position = Vector3(0.035, 0.023, -0.030)
	grip.scale = Vector3.ONE * 0.51
	grip.rotation.z = -0.23
	if DisplayServer.get_name() == "headless":
		return grip
	_build_meshes()
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
uniform float angle = 70.0;
uniform bool lamp = false;
void vertex() {
	vec4 p = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	p.xy *= (1.0 / tan(radians(angle) * 0.5)) / PROJECTION_MATRIX[0][0];
	p.z = mix(p.z, p.w, 0.92);
	POSITION = p;
}
void fragment() {
	ALBEDO = lamp ? vec3(1.0, 0.31, 0.025) : COLOR.rgb;
	METALLIC = 0.44;
	ROUGHNESS = 0.56;
	EMISSION = ALBEDO * (lamp ? 0.65 : 0.12);
}"""
	for mesh: Mesh in [_case_mesh, _lamp_mesh]:
		var part := _piece(grip, mesh)
		part.layers = 1 << 10
		part.extra_cull_margin = 3.0
		var m := ShaderMaterial.new()
		m.shader = shader
		m.set_shader_parameter(&"angle", float(hand.get_node("/root/GameSettings").get_value(&"viewmodel_fov")))
		m.set_shader_parameter(&"lamp", mesh == _lamp_mesh)
		part.material_override = m
	return grip

## A short, expanding pressure skirt and weighted fragments use the surface normal
## as their local up axis. The regular blast pool owns the only flash and light.
class Pressure:
	extends Node3D
	var age := 0.0
	var skirt: MeshInstance3D
	var dust := StandardMaterial3D.new()
	var fragments: Array[MeshInstance3D] = []
	var velocities: Array[Vector3] = []

	func _process(dt: float) -> void:
		age += dt
		var t := minf(1.0, age / 0.245)
		var width := 0.22 + 2.45 * (1.0 - pow(1.0 - t, 3.0))
		skirt.scale = Vector3(width, 0.45 + t, width)
		dust.albedo_color = Color(0.84, 0.68, 0.48, 0.27 * (1.0 - t))
		skirt.visible = t < 1.0
		for i in fragments.size():
			var chip := fragments[i]
			if not chip.visible:
				continue
			velocities[i].y -= 18.0 * dt
			chip.position += velocities[i] * dt
			chip.rotate_x(dt * (11.0 + i))
			chip.rotate_y(dt * 7.0)
			chip.scale = Vector3.ONE * (1.0 - 0.98 * smoothstep(0.26, 0.58, age))
			if chip.position.y < 0.0:
				chip.visible = false
		if age >= 0.58:
			queue_free()

static func _pressure(parent: Node, pos: Vector3, n: Vector3) -> void:
	var wave := Pressure.new()
	parent.add_child(wave)
	wave.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, n)), pos)
	var shell := TorusMesh.new()
	shell.rings = 32
	shell.ring_segments = 8
	shell.inner_radius = 0.80
	shell.outer_radius = 1.04
	wave.dust.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wave.dust.albedo_color = Color(0.84, 0.68, 0.48, 0.23)
	wave.dust.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shell.material = wave.dust
	wave.skirt = _piece(wave, shell)
	wave.skirt.scale = Vector3.ONE * 0.15
	var shard := PrismMesh.new()
	shard.size = Vector3(0.082, 0.046, 0.128)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("4a3830")
	mat.emission_enabled = true
	mat.emission = Color("913109")
	shard.material = mat
	for i in 9:
		var chip := _piece(wave, shard)
		chip.rotation.z = i * 1.43
		wave.fragments.append(chip)
		var outward := Vector3.RIGHT.rotated(Vector3.UP, i * 2.40) * (3.2 + 0.55 * (i % 5))
		wave.velocities.append(outward + Vector3.UP * (2.1 + (i % 4) * 0.92))

static func attach(projectile: Node3D) -> Node3D:
	var model := Flight.new()
	model.name = "PulseCell"
	projectile.add_child(model)
	if projectile.is_inside_tree():
		Sfx.play_at(projectile, projectile.global_position, &"enemy_throw", &"kick_whoosh", 0.06, -7.0)
	model.add_child(model.rotor)
	if DisplayServer.get_name() == "headless":
		return model
	_build_meshes()
	_piece(model.rotor, _case_mesh)
	var led := _piece(model.rotor, _lamp_mesh)
	model.lens.albedo_color = Color("ff9c32")
	model.lens.emission_enabled = true
	model.lens.emission = Color("ff671e")
	model.lens.emission_energy_multiplier = 0.8
	led.material_override = model.lens
	model.wake = _piece(model, _wake_mesh)
	model.wake.visible = false
	return model

static func animate(model: Node3D, elapsed: float, remaining: float) -> void:
	var cell := model as Flight
	if not cell or not cell.wake or not cell.is_inside_tree():
		return
	var settings := cell.get_node("/root/GameSettings")
	var director := cell.get_node("/root/FxDirector")
	var current := cell.global_position
	var dt := elapsed - cell.age
	var step := cell.last.distance_to(current)
	var moving := cell.age >= 0.0 and dt > 0.0 and step > 0.001 and step < 3.0
	var motion := clampf(float(settings.get_value(&"motion_scale")), 0.0, 1.0)
	var reduced := bool(settings.get_value(&"flash_reduction"))
	var speed := step / dt if moving else 0.0
	# New positions after a streaming origin shift never become long streaks.
	if moving:
		cell.roll += minf(step * 3.7, dt * 13.0) * motion
		cell.rotor.rotation = Vector3(cell.roll, cell.roll * 0.26, cell.roll * 0.43)
	cell.wake.visible = moving and speed > 3.0 and motion > 0.05 and director.visuals and not reduced
	if cell.wake.visible:
		var back := cell.to_local(cell.last).normalized()
		var up := Vector3.RIGHT if absf(back.y) > 0.95 else Vector3.UP
		var length := clampf(speed * 0.038, 0.1, 0.86) * motion
		cell.wake.basis = Basis.looking_at(-back, up).scaled_local(Vector3(1, 1, length))
		cell.wake.position = back * 0.073
	cell.last = current
	cell.age = elapsed
	# Two short amber pulses, followed by a steady orange warning. Never a dynamic light.
	var pulse := maxf(1.0 - smoothstep(0.0, 0.105, absf(remaining - 0.86)),
		1.0 - smoothstep(0.0, 0.085, absf(remaining - 0.44)))
	var hot := 1.0 - smoothstep(0.10, 0.31, remaining)
	cell.lens.emission_energy_multiplier = 0.85 if reduced or not director.visuals else 0.8 + 2.4 * maxf(pulse, hot)

static func _spray(pool: FxPools, at: Vector3, direction: Vector3, ratio: float, strength: float) -> void:
	var slot := pool.emit("spark", at, direction)
	if not slot:
		return
	# Only fields also reset by ImpactFx._sparks on reuse. No shared material replacement.
	slot.amount_ratio = ratio
	var recipe := slot.process_material as ParticleProcessMaterial
	recipe.initial_velocity_max = pool.tuning.spark_speed * strength
	recipe.scale_min = 0.2
	recipe.scale_max = 0.72 * strength

static func bounce(projectile: Node3D, point: Vector3, normal: Vector3) -> void:
	if not projectile.is_inside_tree():
		return
	var now := Time.get_ticks_msec()
	if now - int(projectile.get_meta(&"cell_clink_ms", -1000)) < 110:
		return
	var settings := projectile.get_node("/root/GameSettings")
	var director := projectile.get_node("/root/FxDirector")
	projectile.set_meta(&"cell_clink_ms", now)
	Sfx.play_at(projectile, point, &"grenade_bounce", &"impact_metal", 0.075, -8.0)
	if not director.visuals or not director.pools or now - _last_chips_ms < 90:
		return
	if bool(settings.get_value(&"flash_reduction")) or float(settings.get_value(&"motion_scale")) < 0.1:
		return
	_last_chips_ms = now
	var n := normal.normalized() if not normal.is_zero_approx() else Vector3.UP
	_spray(director.pools, point + n * 0.018, n, 0.22, 0.54)

static func explode(parent: Node, pos: Vector3, normal := Vector3.UP) -> void:
	# Reuse the single blast's flash, sound and light.
	if not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	var settings := parent.get_node("/root/GameSettings")
	var director := parent.get_node("/root/FxDirector")
	if not director.visuals or not director.pools:
		return
	var now := Time.get_ticks_msec()
	if now - _last_burst_ms < 190:
		return
	_last_burst_ms = now
	var pool: FxPools = director.pools
	var n := normal.normalized() if not normal.is_zero_approx() else Vector3.UP
	var motion := clampf(float(settings.get_value(&"motion_scale")), 0.0, 1.0)
	var centre := pos + n * 0.075
	pool.emit("landing", centre, n, 1.0 + 0.72 * motion)
	if bool(settings.get_value(&"flash_reduction")) or motion < 0.1:
		return
	var tangent := n.cross(Vector3.FORWARD if absf(n.z) < 0.88 else Vector3.RIGHT).normalized()
	_spray(pool, centre, (n * 0.8 + tangent).normalized(), 0.68 * motion, 1.28)
	var pl := Launch.find_player(parent.get_tree()) as Node3D
	if pl != null and pl.get("camera_rig") != null:
		var proximity := 1.0 - smoothstep(1.0, 18.0, pl.global_position.distance_to(pos))
		pl.get("camera_rig").add_shake(0.33 * proximity)
	if pool.quality.particle_scale >= 0.65:
		_pressure(parent, centre, n)
		_spray(pool, centre, (n * 0.54 - tangent).normalized(), 0.49 * motion, 1.12)
		for i in 3:
			var drift := tangent.rotated(n, TAU * i / 3.0)
			pool.emit("landing", centre + drift * 0.74, (n * 0.35 + drift).normalized(), 0.9 * motion)
