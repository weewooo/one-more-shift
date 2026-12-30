class_name MuzzleFx
extends Node3D
## Player muzzle: short OmniLight burst (2 pooled lights), smoke puff, ejected shell (small RigidBody pool).
## Revolver keeps its casings in the cylinder, so it ejects none.

const NO_EJECT: Array[StringName] = [&"revolver", &"splitter", &"tacker"]
const STRENGTH := {&"pump": 1.0, &"sniper": 0.96, &"revolver": 0.87, &"ar": 0.67, &"smg": 0.49,
	&"midge": 0.45, &"splitter": 1.15, &"ridgeback": 0.85, &"tacker": 0.12}
var _last_ms := -1000
var _power: Array[float] = [1.0, 1.0]
var pools: FxPools
var tuning: FxTuning
var quality: FxQuality
var flash_scale := 1.0
var flashes := 0
var shells_ejected := 0
var _lights: Array[OmniLight3D] = []
var _light_age: Array[float] = []
var _next_light := 0
var _shells: Array[RigidBody3D] = []
var _shell_age: Array[float] = []
var _next_shell := 0
const TRACERS := 12
const SMOKE_ASIDE := 0.045         ## m beside the muzzle while aiming
const HITS := 2
var tracers := 0                    ## tests
var _streaks: Array[MeshInstance3D] = []
var _streak_from: Array[Vector3] = []
var _streak_to: Array[Vector3] = []
var _streak_age: Array[float] = []
var _next_streak := 0
var _hits: Array[OmniLight3D] = []
var _hit_age: Array[float] = []
var _next_hit := 0
var _stars: Array[MeshInstance3D] = []

func setup(p: FxPools, t: FxTuning, q: FxQuality) -> void:
	pools = p
	tuning = t
	quality = q
	for c in get_children():
		c.queue_free()
	_lights.clear()
	_light_age.clear()
	_shells.clear()
	_shell_age.clear()
	_streaks.clear()
	_streak_from.clear()
	_streak_to.clear()
	_streak_age.clear()
	_hits.clear()
	_hit_age.clear()
	for i in HITS:
		var glow := OmniLight3D.new()
		glow.light_color = Color(1.0, 0.74, 0.42)
		glow.omni_range = t.impact_light_range
		glow.shadow_enabled = false
		glow.visible = false
		glow.top_level = true
		add_child(glow)
		_hits.append(glow)
		_hit_age.append(1e9)
	_stars.clear()
	if DisplayServer.get_name() != "headless":
		_build_tracers()
		_build_stars()
	for i in 2:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.72, 0.4)
		l.light_energy = 0.0
		l.omni_range = t.muzzle_light_range
		l.shadow_enabled = false
		l.visible = false
		l.top_level = true
		add_child(l)
		_lights.append(l)
		_light_age.append(1e9)
	if DisplayServer.get_name() != "headless":
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.006
		mesh.bottom_radius = 0.006
		mesh.height = 0.03
		mesh.radial_segments = 6
		var brass := StandardMaterial3D.new()
		brass.albedo_color = Color(0.72, 0.52, 0.2)
		brass.metallic = 0.9
		brass.roughness = 0.35
		mesh.material = brass
		var shape := CapsuleShape3D.new()
		shape.radius = 0.008
		shape.height = 0.032
		var bounce := PhysicsMaterial.new()
		bounce.bounce = 0.4
		bounce.friction = 0.6
		for i in q.shell_slots:
			var rb := RigidBody3D.new()
			rb.collision_layer = 0
			rb.collision_mask = 1
			rb.mass = 0.01
			rb.physics_material_override = bounce
			rb.top_level = true
			var cs := CollisionShape3D.new()
			cs.shape = shape
			rb.add_child(cs)
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			rb.add_child(mi)
			rb.freeze = true
			rb.visible = false
			add_child(rb)
			_shells.append(rb)
			_shell_age.append(1e9)
	set_process(false)

func _build_tracers() -> void:
	var streak := BoxMesh.new()
	streak.size = Vector3.ONE
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.disable_fog = true
	mat.albedo_color = Color(1.0, 0.90, 0.60)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.84, 0.46)
	mat.emission_energy_multiplier = 0.4
	streak.material = mat
	for i in TRACERS:
		var mi := MeshInstance3D.new()
		mi.mesh = streak
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		mi.top_level = true
		mi.visible = false
		add_child(mi)
		_streaks.append(mi)
		_streak_from.append(Vector3.ZERO)
		_streak_to.append(Vector3.ZERO)
		_streak_age.append(1e9)

func _build_stars() -> void:
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.5
	mat.disable_fog = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_texture = FxTextures.star()
	mesh.material = mat
	for i in HITS:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		mi.top_level = true
		mi.visible = false
		add_child(mi)
		_stars.append(mi)

## The player's own shot: a streak from the barrel to the real end of the ray. Aimed shots start under the sight line, so
## the streak never covers the target.
func trace(cam: Camera3D, to: Vector3, aimed := false) -> void:
	if "tracer" in FxPools.skip or cam == null or _streaks.is_empty() or tuning == null:
		return
	var from := muzzle_position(cam)
	if aimed and not barrel.is_finite():
		from = cam.global_position - cam.global_basis.z * tuning.muzzle_forward - cam.global_basis.y * 0.07
	if from.distance_to(to) < 1.5 or (to - from).dot(-cam.global_basis.z) <= 0.0:
		return
	tracers += 1
	var i := _next_streak
	_next_streak = (i + 1) % _streaks.size()
	_streak_from[i] = from
	_streak_to[i] = to
	_streak_age[i] = 0.0
	_draw_streak(i)
	set_process(true)

func _draw_streak(i: int) -> bool:
	var from := _streak_from[i]
	var span := _streak_to[i] - from
	var dist := span.length()
	var time := maxf((dist + tuning.tracer_length) / tuning.tracer_speed, tuning.tracer_time_min)
	var head := (_streak_age[i] / time) * (dist + tuning.tracer_length) + tuning.tracer_length * 0.8
	var a := clampf(head - tuning.tracer_length, 0.0, dist)
	var b := clampf(head, 0.0, dist)
	var mi := _streaks[i]
	mi.visible = _streak_age[i] < time and b - a > 0.05
	if mi.visible:
		var dir := span / dist
		var width := tuning.tracer_width * (0.55 if flash_scale < 1.0 else 1.0)
		var frame := Basis.looking_at(dir, Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT)
		mi.global_transform = Transform3D(frame * Basis.from_scale(Vector3(width, width, b - a)), from + dir * (a + b) * 0.5)
	return _streak_age[i] < time

## Short light where the bullet strikes.
func strike(at: Vector3, power: float) -> void:
	if "hit_light" in FxPools.skip or _hits.is_empty() or tuning == null or flash_scale < 1.0:
		return
	var l := _hits[_next_hit]
	_hit_age[_next_hit] = 0.0
	if not _stars.is_empty():
		var cam := get_viewport().get_camera_3d()
		var mi := _stars[_next_hit]
		if cam != null and cam.global_position.distance_to(at) > 0.6:
			var size := tuning.impact_star_size * power * clampf(cam.global_position.distance_to(at) / 9.0, 0.6, 2.2) \
					* ImpactFx.close_share(cam.global_position.distance_to(at))
			mi.global_transform = Transform3D(cam.global_basis.rotated(cam.global_basis.z.normalized(), randf() * TAU).scaled_local(Vector3.ONE * size), at)
			mi.visible = true
	_next_hit = (_next_hit + 1) % _hits.size()
	l.set_meta(&"power", power)
	l.global_position = at
	l.light_energy = tuning.impact_light_energy * power
	l.visible = true
	set_process(true)

func retire(_weapon: Resource = null) -> void:
	_last_ms = -1000
	for streak in _streaks:
		streak.visible = false
	for i in _streak_age.size():
		_streak_age[i] = 1e9
	for glow in _hits:
		glow.visible = false
	for mark in _stars:
		mark.visible = false
	pools.retire("muzzle_smoke")
	for light in _lights:
		light.visible = false
		light.light_energy = 0.0

var barrel := Vector3.INF       ## muzzle of the current viewmodel in camera space, already in the world projection

## The viewmodel has its own FOV. Move its muzzle to the world point that covers the same pixel.
func set_barrel(cam: Camera3D, view: Node3D, view_fov: float) -> void:
	barrel = Vector3.INF
	if cam == null or not is_instance_valid(view) or not view.is_inside_tree() or not view.has_method("muzzle_local"):
		return
	var p := cam.global_transform.affine_inverse() * (view.global_transform * (view.call("muzzle_local") as Vector3))
	if p.z > -0.15:
		return
	var ratio := tan(deg_to_rad(cam.fov) * 0.5) / maxf(tan(deg_to_rad(view_fov) * 0.5), 0.01)
	barrel = Vector3(p.x * ratio, p.y * ratio, p.z)

func muzzle_position(cam: Camera3D) -> Vector3:
	if barrel.is_finite():
		return cam.global_transform * barrel
	var b := cam.global_basis
	return cam.global_position - b.z * tuning.muzzle_forward + b.x * 0.17 - b.y * 0.11

## `aimed`: the smoke leaves to the side and upwards, clear of the sight line. `shot` counts up in a string: only the first one smokes fully.
func fire(cam: Camera3D, weapon_id: StringName, aimed := false, shot := 0) -> void:
	if cam == null or tuning == null:
		return
	flashes += 1
	var pos := muzzle_position(cam)
	var now := Time.get_ticks_msec()
	var rapid := now - _last_ms < 155
	_last_ms = now
	var power := float(STRENGTH.get(weapon_id, 0.75)) * (0.72 if rapid else 1.0)
	_power[_next_light] = power
	var l := _lights[_next_light]
	_light_age[_next_light] = 0.0
	_next_light = (_next_light + 1) % _lights.size()
	l.global_position = pos
	l.light_energy = tuning.muzzle_light_energy * flash_scale * power
	l.visible = "muzzle_light" not in FxPools.skip
	# Keep the sight clear during sustained fire. Each reused slot gets its own fresh tint.
	var b := cam.global_basis
	var at := pos + b.y * 0.05 - b.z * 0.12
	var way := -b.z + b.x * 0.19 + Vector3.UP * 0.26
	if aimed:
		at = pos + b.x * SMOKE_ASIDE - b.y * 0.02
		way = b.x + Vector3.UP * 0.6 - b.z * 0.2
	var puff := pools.emit("muzzle_smoke", at, way)
	if puff:
		var burst := aimed and shot > 0
		puff.amount_ratio = power * (0.45 if burst else 1.0)
		puff.speed_scale = 1.9 if burst else (1.35 if aimed else 1.0)
		var m := puff.process_material as ParticleProcessMaterial
		m.color = Color.WHITE
		m.scale_max = (0.07 + 0.06 * power) * (0.7 if burst else 1.0)
		m.scale_min = 0.05 if burst else 0.07
		m.initial_velocity_min = 0.3 if aimed else 0.7      # stays close to the barrel instead of flying off
		m.initial_velocity_max = 0.75 if aimed else 1.85
	if weapon_id not in NO_EJECT and not _shells.is_empty() and "shell" not in FxPools.skip:
		_eject(cam, pos)
	set_process(true)

func _eject(cam: Camera3D, pos: Vector3) -> void:
	var rb := _shells[_next_shell]
	_shell_age[_next_shell] = 0.0
	_next_shell = (_next_shell + 1) % _shells.size()
	var b := cam.global_basis
	rb.freeze = true
	rb.global_transform = Transform3D(b.rotated(b.z, randf() * TAU), pos + b.x * 0.05 + b.z * 0.4)
	rb.visible = true
	rb.freeze = false
	rb.linear_velocity = b.x * tuning.shell_speed * randf_range(0.7, 1.2) + b.y * randf_range(1.0, 2.2) + b.z * randf_range(0.2, 0.8)
	rb.angular_velocity = Vector3(randf_range(-30, 30), randf_range(-30, 30), randf_range(-30, 30))
	shells_ejected += 1

func active_shells() -> int:
	var n := 0
	for rb in _shells:
		if rb.visible:
			n += 1
	return n

func _process(dt: float) -> void:
	var busy := false
	for i in _streaks.size():
		if _streak_age[i] < 1e8:
			_streak_age[i] += dt
			if _draw_streak(i):
				busy = true
			else:
				_streak_age[i] = 1e9
	for i in _hits.size():
		if _hits[i].visible:
			_hit_age[i] += dt
			var left := 1.0 - _hit_age[i] / tuning.impact_light_time
			_hits[i].visible = left > 0.0
			if not _stars.is_empty():
				_stars[i].visible = _stars[i].visible and left > 0.15
			_hits[i].light_energy = tuning.impact_light_energy * float(_hits[i].get_meta(&"power", 1.0)) * maxf(left, 0.0)
			busy = busy or left > 0.0
	for i in _lights.size():
		_light_age[i] += dt
		var l := _lights[i]
		if l.visible:
			var k := 1.0 - _light_age[i] / tuning.muzzle_light_time
			if k <= 0.0:
				l.visible = false
				l.light_energy = 0.0
			else:
				l.light_energy = tuning.muzzle_light_energy * flash_scale * _power[i] * k * k
				busy = true
	for i in _shells.size():
		var rb := _shells[i]
		if rb.visible:
			_shell_age[i] += dt
			if _shell_age[i] > tuning.shell_life:
				rb.freeze = true
				rb.visible = false
			else:
				busy = true
	if not busy:
		set_process(false)
