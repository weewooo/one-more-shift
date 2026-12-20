extends Node3D
## Short, local-clock response attached to the struck character. No timer queue or world-space
## cache. The contact follows its bone, including across chunk-origin shifts.

const Pose := preload("res://game/enemies/hazard_pose.gd")
const Conduction := preload("res://game/fx/electric_execution.gd")
const MAX_RIBBONS := 5
static var _rendering := 0
var _source: Node3D
var _socket := Vector3.ZERO
var _contact: Node3D
var _chest: Node3D
var _bodies: Array
var _duration := 0.8
var _strength := 2.2
var _age := 0.0
var _life := 0.0
var _pulse := 0
var _reduced := false
var _visual: Conduction
var _owns_slot := false
var _driven := false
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
	if _chest == null:
		_chest = parts[0] as Node3D
	if target is Rifleman and target.physical != null:
		target.physical.sync_shock(_duration)
		_driven = true
	target.add_child(self)
	var fd := get_node_or_null(^"/root/FxDirector")
	if DisplayServer.get_name() == "headless" or fd == null or not fd.get("visuals"):
		return
	var quality := fd.get("quality") as FxQuality
	var low := quality == null or quality.particle_scale <= 0.5
	if _rendering >= (2 if low else MAX_RIBBONS):
		return
	_rendering += 1
	_owns_slot = true
	_visual = Conduction.new()
	add_child(_visual)
	_visual.setup(_contact, _chest, parts, source, _socket, fd, low, _reduced)

func _exit_tree() -> void:
	if _owns_slot:
		_owns_slot = false
		_rendering -= 1
		_visual = null

func _physics_process(dt: float) -> void:
	var time_factor := _clock.scale if is_instance_valid(_clock) else 1.0
	_age += dt * time_factor
	_life += dt
	if _age >= _duration or _life > maxf(1.9, _duration * 4.0) or not is_instance_valid(_contact) or not is_instance_valid(_chest):
		queue_free()
		return
	var progress := _age / _duration
	if is_instance_valid(_visual):
		_visual.sample_ground(progress)
	var beat := Pose.pulse_index(progress)
	if beat < _pulse:
		return
	_pulse = beat + 1
	var outward := _source.global_basis.z if is_instance_valid(_source) else Vector3.BACK
	var across := _source.global_basis.x if is_instance_valid(_source) else Vector3.RIGHT
	var polarity := -1.0 if beat % 2 == 1 else 1.0
	var amp: float = _strength * time_factor * pow(1.0 - progress, 1.7)
	for b: Variant in _bodies:
		if not is_instance_valid(b):
			continue
		var lift := 0.64 if b == _chest or b == _contact else -0.12
		var kick := outward * (0.66 if beat == 0 else 0.0) + Vector3.UP * lift * polarity
		b.linear_velocity += kick * amp
		# Real ragdolls already use HazardPose. Only training bodies need spin.
		if not _driven:
			var side := 1.0 if (b.global_position - _chest.global_position).dot(across) >= 0.0 else -1.0
			b.angular_velocity = b.angular_velocity * 0.54 + (across * 1.15 + outward * side * 2.6) * polarity * amp

func _process(dt: float) -> void:
	if not is_instance_valid(_visual) or not is_instance_valid(_contact) or not is_instance_valid(_chest):
		return
	_reduced = bool(FxQuality.read_setting(&"flash_reduction"))
	_visual.draw_frame(dt, clampf(_age / _duration, 0, 1), _age, _reduced)
