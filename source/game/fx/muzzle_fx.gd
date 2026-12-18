class_name MuzzleFx
extends Node3D
## Player muzzle: short OmniLight burst (2 pooled lights), smoke puff, ejected shell (small RigidBody pool).
## Revolver keeps its casings in the cylinder, so it ejects none.

const NO_EJECT: Array[StringName] = [&"revolver"]
const STRENGTH := {&"pump": 1.0, &"sniper": 0.96, &"revolver": 0.87, &"ar": 0.67, &"smg": 0.49}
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

func retire(_weapon: Resource = null) -> void:
	_last_ms = -1000
	pools.retire("muzzle_smoke")
	for light in _lights:
		light.visible = false
		light.light_energy = 0.0

func muzzle_position(cam: Camera3D) -> Vector3:
	var b := cam.global_basis
	return cam.global_position - b.z * tuning.muzzle_forward + b.x * 0.17 - b.y * 0.11

func fire(cam: Camera3D, weapon_id: StringName) -> void:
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
	l.visible = true
	# Keep the sight clear during sustained fire. Each reused slot gets its own fresh tint.
	var b := cam.global_basis
	var puff := pools.emit("muzzle_smoke", pos, -b.z + b.x * 0.19 + Vector3.UP * 0.26)
	if puff:
		puff.amount_ratio = power
		var m := puff.process_material as ParticleProcessMaterial
		m.color = Color(1.0, 1.0, 1.0, 0.42 + power * 0.58)
		m.scale_max = 0.08 + 0.08 * power
	if weapon_id not in NO_EJECT and not _shells.is_empty():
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
