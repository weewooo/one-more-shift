extends MeshInstance3D
## A single additive surface follows the simulated bones. Electrical contact
## and the ground mark are independent of blood, dismemberment and gore level.
const Pose := preload("res://game/enemies/hazard_pose.gd")
const REACH := 2.5
const CORE := Color(0.75, 0.96, 1)
const HALO := Color(0.065, 0.37, 1)
const AMBER := Color(1, 0.51, 0.09)
var _mesh := ImmediateMesh.new()
static var _mat: StandardMaterial3D    ## kept: with its last user the engine would forget the shader and build it again
var _contact: Node3D
var _chest: Node3D
var _socket_owner: Node3D
var _socket := Vector3.ZERO
var _director: Node
var _links: Array[Array] = []
var _feet: Array[Node3D] = []
var _light: OmniLight3D
var _low := false
var _reduced := false
var _floor_point := Vector3.ZERO
var _earth: Node3D
var _check_at := 0.0
var _marked := false
var _contact_mark := false
var _redraw := 0.0
var _drawing := false
var _front := Vector3.FORWARD
var _seed_phase := 0.0
var _spark_origin := Vector3.ZERO
var _spark_time := -1.0
var _spark_index := -1

static func skin_material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
	return _mat

## One triangle built like the real thing, for the warm-up (ItemWarm).
static func sample() -> Mesh:
	var m := ImmediateMesh.new()
	m.surface_begin(Mesh.PRIMITIVE_TRIANGLES, skin_material())
	m.surface_set_color(CORE)
	for point in [Vector3.ZERO, Vector3.RIGHT * 0.2, Vector3.UP * 0.2]:
		m.surface_add_vertex(point)
	m.surface_end()
	return m

func setup(contact: Node3D, chest: Node3D, body: Array, source: Node3D, socket: Vector3,
		director: Node, low: bool, reduced: bool) -> void:
	name = "Conduction"
	_contact = contact
	_chest = chest
	_socket_owner = source
	_socket = socket
	_director = director
	_low = low
	_reduced = reduced
	mesh = _mesh
	skin_material()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bones := {}
	for part in body:
		if part is PhysicalBone3D:
			bones[String(part.bone_name).trim_prefix(EnemyRig.P)] = part
	if bones.has("Hips"):
		var hips: Node3D = bones.Hips
		_links.append([chest, hips, 0.16, 0.14])
		for side in ["Left", "Right"]:
			_path(bones, side + "Arm", side + "ForeArm", chest, 0.17, 0.078)
			_path(bones, side + "UpLeg", side + "Leg", hips, 0.14, 0.105)
			if bones.has(side + "Foot"):
				_feet.append(bones[side + "Foot"])
	else:
		for part in body:
			if part != chest and part != contact and _links.size() < 4:
				_links.append([chest, part, 0.14, 0.08])
	_feet.append(contact)
	if not low and not reduced and "lights" not in FxPools.skip:
		_light = OmniLight3D.new()
		_light.light_color = Color("7fc6ff")
		_light.shadow_enabled = false
		_light.light_energy = 0.0
		_light.omni_range = 1.65
		add_child(_light)

func _path(bones: Dictionary, near: String, far: String, start: Node3D, radius: float, width: float) -> void:
	if not bones.has(far):
		return
	if _low or not bones.has(near):
		_links.append([start, bones[far], radius, width])
	else:
		_links.append([start, bones[near], radius, width])
		_links.append([bones[near], bones[far], width, width * 0.92])

## Only project from the lowest available contact to a nearby solid surface.
## Store the point locally to keep origin shifts from stretching an arc.
func sample_ground(t: float) -> void:
	if t < _check_at or not is_instance_valid(_director) or not _director.visuals:
		return
	_check_at = t + (0.18 if _low else 0.095)
	if not _contact_mark and is_instance_valid(_socket_owner):
		_contact_mark = true
		var point := _socket_owner.to_global(_socket)
		var axis := _socket_owner.global_basis.z.normalized()
		# Scuff only a real contact surface; gaps in the fence stay empty.
		if not _low and _director.decals != null:
			var probe := PhysicsRayQueryParameters3D.create(point + axis * 0.22, point - axis * 0.36, 1)
			var mark := get_world_3d().direct_space_state.intersect_ray(probe)
			if not mark.is_empty():
				_director.decals.add("scorch", mark.position, mark.normal, 0.20, Color(0.7,0.78,0.81,0.74))
	_earth = null
	for node in _feet:
		if is_instance_valid(node) and (_earth == null or node.global_position.y < _earth.global_position.y):
			_earth = node
	if not is_instance_valid(_earth):
		return
	var origin := _earth.global_position
	var ray := PhysicsRayQueryParameters3D.create(origin + Vector3.UP * 0.12, origin + Vector3.DOWN * 0.86, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y < 0.55:
		_earth = null
		return
	_floor_point = to_local(hit.position + hit.normal * 0.019)
	if not _marked and t >= 0.33 and _director.decals != null:
		_marked = true
		_director.decals.add("scorch", hit.position, hit.normal, 0.38, Color(0.64, 0.7, 0.84, 0.68))

static func intensity(t: float, reduced: bool) -> float:
	var fade := 1.0 - smoothstep(0.68, 1.0, t)
	if reduced:
		return 0.32 * fade
	return (0.48 + 0.52 * Pose.pulse_scale(t)) * fade

func draw_frame(dt: float, t: float, age: float, reduced: bool) -> void:
	if _reduced != reduced:
		_redraw = 0.0
	_reduced = reduced
	if _light != null and reduced:
		_light.light_energy = 0.0
	_redraw -= dt
	if _redraw > 0.0:
		return
	_redraw = 1.0 / (22.0 if _low else 48.0)
	_mesh.clear_surfaces()
	_drawing = false
	if _light != null:
		_light.light_energy = 0.0
	var camera := get_viewport().get_camera_3d()
	if camera == null or not is_instance_valid(_director) or not _director.visuals:
		return
	var chest := _chest.global_position
	var eye := camera.global_position
	var dist := eye.distance_to(chest)
	if dist > (26.0 if _low else 40.0) or dist < 0.2 or camera.is_position_behind(chest):
		return
	_front = global_basis.inverse() * (eye - chest).normalized()
	_seed_phase = 0.0 if reduced else floorf(age * 19.0)
	var alpha := intensity(t, reduced) * smoothstep(0.2, 1.6, dist)
	var touch := to_local(_contact.global_position) + _front * (0.18 if _contact == _chest else 0.10)
	var torso := to_local(chest) + _front * 0.18
	if _light != null and not reduced:
		_light.position = touch.lerp(torso, 0.5)
		_light.light_energy = 1.3 * alpha
	var socket := touch
	if is_instance_valid(_socket_owner):
		socket = to_local(_socket_owner.to_global(_socket))
		if socket.distance_squared_to(touch) < REACH * REACH:
			_arc(socket, touch, alpha * (1.0 - smoothstep(0.27, 0.58, t)), 0, true)
		else:
			socket = touch
	if _contact != _chest:
		_arc(touch, torso, alpha, 1, true)
	for i in _links.size():
		var pair := _links[i]
		if not is_instance_valid(pair[0]) or not is_instance_valid(pair[1]):
			continue
		var a := to_local(pair[0].global_position) + _front * float(pair[2])
		var b := to_local(pair[1].global_position) + _front * float(pair[3])
		_arc(a, b, alpha * 0.87, i + 2, i % 2 == 0)
	if is_instance_valid(_earth):
		var earth := to_local(_earth.global_position) + _front * 0.07
		_arc(earth, _floor_point, alpha * 0.86, 22, false)
		if not _low and not reduced:
			for i in 3:
				var spread := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 3.0 + 0.6)
				_arc(_floor_point, _floor_point + spread * 0.28, alpha * 0.55, i + 23, false)
	if not reduced:
		_sparks(socket, touch, t, age)
	if _drawing:
		_mesh.surface_end()

## Sparse, ballistic fragments share the same draw call. A second shower
## comes from the struck limb on the middle contraction instead of the socket.
func _sparks(socket: Vector3, touch: Vector3, t: float, age: float) -> void:
	var pulse := Pose.pulse_index(t)
	if (pulse == 0 or (pulse == 2 and not _low)) and pulse != _spark_index:
		_spark_index = pulse
		_spark_time = age
		_spark_origin = socket if pulse == 0 else touch
	if _spark_time < 0.0:
		return
	var elapsed := age - _spark_time
	for i in (3 if _low else 7):
		var life := 0.15 + 0.027 * (i % 5)
		if elapsed >= life:
			continue
		var velocity := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4) * (1.25 + 0.31 * (i % 4))
		velocity.y = 0.7 + 0.37 * ((i * 3) % 7)
		var point := _spark_origin + velocity * elapsed + Vector3.DOWN * 6.8 * elapsed * elapsed
		var tail := point - (velocity + Vector3.DOWN * 13.6 * elapsed) * 0.027
		var axis := (point - tail).cross(_front).normalized()
		_strip(tail, point, axis * 0.005, Color(AMBER, 1.0 - elapsed / life))

static func path(a: Vector3, b: Vector3, side: Vector3, step: float, index: int, n: int) -> PackedVector3Array:
	var pts := PackedVector3Array([a])
	var amplitude := minf(0.06, 0.14 * a.distance_to(b))
	for i in range(1, n):
		var u := float(i) / n
		var kink := sin(i * 5.38 + index * 11.6 + step * 4.1) + 0.38 * sin(i * 2.72 - step * 3.0)
		pts.append(a.lerp(b, u) + side * amplitude * kink * sin(PI * u))
	pts.append(b)
	return pts

func _arc(a: Vector3, b: Vector3, alpha: float, index: int, fork: bool) -> void:
	var length := a.distance_to(b)
	if length < 0.035 or length > REACH or alpha < 0.008:
		return
	var side := (b - a).cross(_front).normalized()
	if side.is_zero_approx():
		side = _front.cross(Vector3.UP).normalized()
	if side.is_zero_approx():
		side = Vector3.RIGHT
	var segments := 4 if _low or _reduced else clampi(ceili(length * 15.0), 5, 11)
	var pts := path(a, b, side, _seed_phase, index, segments)
	for i in segments:
		var width := 1.0 - 0.35 * i / segments
		_strip(pts[i], pts[i+1], side * 0.024 * width, Color(HALO, alpha * 0.32))
		_strip(pts[i], pts[i+1], side * 0.0065 * width, Color(CORE, alpha))
	if fork and not _reduced and not _low and length > 0.14:
		var root := pts[segments / 2]
		var tip := root + (b-a) * 0.32 + side * minf(length * 0.32, 0.15) * (1.0 if index % 4 else -1.0)
		var branch := path(root, tip, side, _seed_phase, index+33, 4)
		for j in 4:
			_strip(branch[j], branch[j+1], side * (0.005 - 0.001 * j), Color(CORE, alpha * (0.7 - 0.14 * j)))

func _strip(a: Vector3, b: Vector3, edge: Vector3, color: Color) -> void:
	if not _drawing:
		_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _mat)
		_drawing = true
	_mesh.surface_set_color(color)
	for point in [a - edge, a + edge, b + edge, a - edge, b + edge, b - edge]:
		_mesh.surface_add_vertex(point)
