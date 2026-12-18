extends Node3D
## Short, local-clock response attached to the struck character. No timer queue or world-space
## cache. The contact follows its bone, including across chunk-origin shifts.

const MAX_RIBBONS := 5
static var _rendering := 0
var _source: Node3D
var _socket := Vector3.ZERO
var _contact: Node3D
var _chest: Node3D
var _limbs: Array[Node3D] = []
var _bodies: Array
var _duration := 0.8
var _strength := 2.2
var _age := 0.0
var _life := 0.0
var _next_pulse := 0.0
var _pulse := 0
var _reduced := false
var _mesh: ImmediateMesh
var _material: StandardMaterial3D
var _redraw := 0.0
var _clock: LocalTime

func attach(target: Node, parts: Array, source: Node3D, socket: Vector3, point: Vector3, duration: float, strength: float) -> void:
	name = "ShockResponse"
	_source = source
	_socket = source.to_local(socket) if is_instance_valid(source) else Vector3.ZERO
	_clock = target.get("local_time") as LocalTime
	_duration = maxf(duration, 0.06)
	_strength = strength
	_bodies = parts
	_reduced = bool(FxQuality.read_setting(&"flash_reduction"))
	var nearest := INF
	for body in parts:
		var b := body as Node3D
		var distance := b.global_position.distance_squared_to(point)
		if distance < nearest:
			_contact = b
			nearest = distance
		if b is PhysicalBone3D:
			var bone := String((b as PhysicalBone3D).bone_name)
			if bone.ends_with("Spine2"):
				_chest = b
			if bone.ends_with("ForeArm") or bone.ends_with("UpLeg"):
				_limbs.append(b)
	if _chest == null:
		_chest = parts[0] as Node3D
	if _limbs.is_empty():
		for i in range(1, mini(parts.size(), 5)):
			_limbs.append(parts[i] as Node3D)
	target.add_child(self)
	var fd := get_node_or_null(^"/root/FxDirector")
	if DisplayServer.get_name() == "headless" or _rendering >= MAX_RIBBONS or (fd and not fd.get("visuals")):
		return
	_rendering += 1
	_mesh = ImmediateMesh.new()
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.vertex_color_use_as_albedo = true
	var visual := MeshInstance3D.new()
	visual.name = "Conduction"
	visual.mesh = _mesh
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(visual)

func _exit_tree() -> void:
	if _mesh != null:
		_rendering -= 1
		_mesh = null

func _physics_process(dt: float) -> void:
	var time_factor := _clock.scale if is_instance_valid(_clock) else 1.0
	_age += dt * time_factor
	_life += dt
	if _age >= _duration or _life > 1.9 or not is_instance_valid(_contact) or not is_instance_valid(_chest):
		queue_free()
		return
	if _age >= _next_pulse:
		_next_pulse = _age + 0.078 + _age * 0.12
		var outward := _source.global_basis.z if is_instance_valid(_source) else Vector3.BACK
		var across := _source.global_basis.x if is_instance_valid(_source) else Vector3.RIGHT
		var polarity := -1.0 if _pulse % 2 == 1 else 1.0
		var amp: float = _strength * time_factor * pow(1.0 - _age / _duration, 1.7)
		# A coordinated shoulder contraction, opposing arm rotations and a decreasing release.
		# Preserve existing momentum. Only the first pulse gives a small impulse off the fence.
		for i in _bodies.size():
			var b: Variant = _bodies[i]
			if not is_instance_valid(b):
				continue
			var side := 1.0 if (b.global_position - _chest.global_position).dot(across) >= 0.0 else -1.0
			var lift := 0.64 if b == _chest or b == _contact else -0.12
			var kick := outward * (0.66 if _pulse == 0 else 0.0) + Vector3.UP * lift * polarity
			b.linear_velocity += kick * amp
			b.angular_velocity = b.angular_velocity * 0.54 + (across * 1.15 + outward * side * 2.6) * polarity * amp
		_pulse += 1

func _process(dt: float) -> void:
	if _mesh == null or not is_instance_valid(_contact) or not is_instance_valid(_chest):
		return
	_redraw -= dt
	if _redraw > 0.0:
		return
	_redraw = 1.0 / 30.0
	_mesh.clear_surfaces()
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.global_position.distance_squared_to(_chest.global_position) > 1600:
		return
	var alpha := (1.0 - clampf(maxf(_age / _duration, (_life - 1.5) / 0.4), 0.0, 1.0)) * (0.44 if _reduced else 1.0)
	var contact := _contact.global_position
	var chest := _chest.global_position
	var eye := camera.global_position
	var front := (eye - chest).normalized()
	var paths: Array = []
	if _age < 0.25 and is_instance_valid(_source):
		var socket := _source.to_global(_socket)
		if socket.distance_squared_to(contact) < 6.25:
			paths.append([socket, contact + front * 0.085])
	if _contact != _chest:
		paths.append([contact + front * 0.085, chest + front * 0.18])
	for i in _limbs.size():
		if is_instance_valid(_limbs[i]) and (not _reduced or i % 2 == 0):
			paths.append([chest + front * 0.18, _limbs[i].global_position + front * 0.11])
	var drawing := false
	for i in paths.size():
		var a: Vector3 = paths[i][0]
		var b: Vector3 = paths[i][1]
		if a.distance_squared_to(b) < 0.0025 or a.distance_squared_to(b) > 6.25:
			continue
		if not drawing:
			_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _material)
			drawing = true
		_arc(a, b, front, alpha, i)
	if drawing:
		_mesh.surface_end()

func _arc(a: Vector3, b: Vector3, front: Vector3, alpha: float, seed_index: int) -> void:
	var side := (b - a).cross(front).normalized()
	if side.is_zero_approx():
		side = front.cross(Vector3.UP).normalized()
	var from := a
	var phase := 0.0 if _reduced else floorf(_age * 16.0)
	for i in range(1, 8):
		var to := a.lerp(b, i / 7.0)
		if i < 7:
			to += side * sin(i * 5.38 + seed_index * 11.6 + phase * 4.1) * (0.022 if _reduced else 0.067)
		_ribbon(from, to, side * 0.026, Color(0.13, 0.52, 1.0, alpha * 0.38))
		_ribbon(from, to, side * 0.007, Color(0.62, 0.94, 1.0, alpha))
		from = to

func _ribbon(a: Vector3, b: Vector3, off: Vector3, tint: Color) -> void:
	_mesh.surface_set_color(tint)
	for p in [a - off, a + off, b + off, a - off, b + off, b - off]:
		_mesh.surface_add_vertex(to_local(p))
