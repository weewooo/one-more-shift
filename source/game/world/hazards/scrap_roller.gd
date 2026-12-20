extends EnvHazard
## Floor-mounted shear. +Z is the open mouth. The frame and idle drums are ordinary solids.
## Only an incoming launch trips the sensor. One target enters per cycle.

const Profiles := preload("res://game/world/hazards/trap_profiles.gd")
enum Phase { IDLE, WARNING, FEED, STALL }
@export var warn_time := 0.18
@export var feed_time := 0.5
@export var cooldown := 1.15
var phase := Phase.IDLE
var _elapsed := 0.0
var _target: Node3D
var _lamp: StandardMaterial3D
var _drums: Array[MeshInstance3D] = []
var _speed := 0.0
static var _frame: ArrayMesh
static var _roller: ArrayMesh
static var _signals: ArrayMesh

func _init() -> void:
	hazard_type = "press"
	kill_zone_size = Vector3(2.21, 2.08, 2.65)
	kill_zone_offset = Vector3(0, 1.37, 1.835)
	feedback_radius = 0.0

func throw_label() -> String:
	return "SHRED"

func accepts_throw(origin: Vector3) -> bool:
	return active and phase == Phase.IDLE and to_local(origin).z > 0.0

func throw_point(_origin: Vector3) -> Vector3:
	return to_global(Vector3(0, 1.37, 0.96))

func _build() -> void:
	add_box_shape(Vector3(3.2, 0.34, 1.6), Vector3(0, 0.17, 0))
	add_box_shape(Vector3(3.18, 0.31, 1.52), Vector3(0, 2.55, -0.02))
	add_box_shape(Vector3(2.30, 2.06, 1.47), Vector3(0, 1.37, -0.065))
	for side in [-1, 1]:
		add_box_shape(Vector3(0.45, 2.10, 1.45), Vector3(1.375 * side, 1.37, -0.04))
	if _frame == null:
		var model := Profiles.new()
		_frame = model.frame()
		_roller = model.drum()
		_signals = model.signals()
	_part("Frame", _frame, Vector3.ZERO)
	_drums.append(_part("Lower", _roller, Vector3(0, 0.86, 0.218)))
	_drums.append(_part("Upper", _roller, Vector3(0, 1.89, 0.218)))
	var lamps := _part("Warning", _signals, Vector3.ZERO)
	_lamp = _signals.surface_get_material(0).duplicate() as StandardMaterial3D
	lamps.set_surface_override_material(0, _lamp)

func _part(label: String, mesh: ArrayMesh, p: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	part.position = p
	for i in mesh.get_surface_count():
		part.set_surface_override_material(i, mesh.surface_get_material(i))
	add_child(part)
	return part

func _active_changed(v: bool) -> void:
	# Bypass the old instant-kill collider path. The guarded nip handles all captures.
	if is_in_group(&"hazard"):
		remove_from_group(&"hazard")
	phase = Phase.IDLE
	_elapsed = 0.0
	_target = null
	_speed = 0.0
	if _lamp:
		_lamp.emission_energy_multiplier = 0.7 if v else 0.0

func _enter(p: Phase) -> void:
	phase = p
	if _chevrons:
		_chevrons.visible = active and p != Phase.STALL
	_elapsed = 0.0
	var reduced := bool(FxQuality.read_setting(&"flash_reduction"))
	match phase:
		Phase.WARNING:
			_lamp.emission_energy_multiplier = 1.4 if reduced else 3.8
			HazardKit.sfx(self, to_global(Vector3(0, 2.45, 0.5)), "hazard_press_alarm", -9.0, 0.0)
		Phase.FEED:
			_lamp.emission_energy_multiplier = 1.15 if reduced else 2.4
			HazardKit.sfx(self, to_global(Vector3(0, 1.37, 0.5)), "hazard_press_hiss", -8.0)
		Phase.STALL, Phase.IDLE:
			_lamp.emission_energy_multiplier = 0.12 if phase == Phase.STALL else 0.7
			_target = null

func _physics_process(dt: float) -> void:
	if not active:
		return
	# The teeth pull in body-local metres. A slowed kick needs the same travel budget
	# as a normal throw. Keep the lamp warning and motor lockout on the machine clock.
	var factor := HazardKit._time_scale(_target) if phase == Phase.FEED and is_instance_valid(_target) else 1.0
	_elapsed += dt * maxf(0.25, factor)
	if phase == Phase.STALL:
		if _elapsed >= cooldown:
			_enter(Phase.IDLE)
	elif phase == Phase.IDLE:
		_seek()
	else:
		if phase == Phase.WARNING and _elapsed >= warn_time:
			_enter(Phase.FEED)
		if (phase == Phase.FEED and _elapsed >= feed_time) or not _draw_in(dt):
			if phase != Phase.STALL:
				_enter(Phase.STALL)
	var wanted := 10.6 if phase == Phase.FEED else (4.1 if phase == Phase.WARNING else 0.0)
	_speed = move_toward(_speed, wanted, dt * (80.0 if phase == Phase.STALL else 39.0))
	if _speed > 0.0:
		_drums[0].rotate_x(-_speed * dt)
		_drums[1].rotate_x(_speed * dt)

func _seek() -> void:
	if not has_contacts():
		return
	var nearest := 3.6
	for entry in zone_targets():
		var body := entry[0] as Node3D
		if body == null or not Launch.is_launched(body):
			continue
		var point := Launch.point_of(body)
		var p := to_local(point)
		if not _in_feed(p) or p.z >= nearest or Launch.lash_velocity(body).dot(global_basis.z) > 0.75:
			continue
		var q := PhysicsRayQueryParameters3D.create(to_global(Vector3(p.x, p.y, 0.74)), point, 1, [get_rid()])
		if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			continue
		_target = body
		nearest = p.z
	if _target != null:
		_enter(Phase.WARNING)

func _in_feed(p: Vector3) -> bool:
	return absf(p.x) < 1.12 and p.y > 0.22 and p.y < 2.52 and p.z > 0.35 and p.z < 3.45

func _draw_in(dt: float) -> bool:
	if not is_instance_valid(_target) or not Launch.is_launched(_target):
		return false
	var d := HazardKit.damageable_of(_target)
	if d == null or not d.alive:
		return false
	var p := to_local(Launch.point_of(_target))
	if not _in_feed(p):
		return false
	if phase == Phase.FEED and p.z <= 1.16:
		return try_kill(_target, to_global(Vector3(p.x, p.y, 0.68)))
	var v := global_basis.inverse() * Launch.lash_velocity(_target)
	if v.z > 3.0:
		return false
	# Cap approach speed during the alarm, then pull the body between the rolls.
	var want := Vector3(-p.x * 2.8, (1.37 - p.y) * 5.2, -8.8)
	v = v.lerp(want, 1.0 - exp(-dt * 22.0))
	if phase == Phase.WARNING:
		v.z = maxf(v.z, -maxf(p.z - 1.46, 0.0) / maxf(warn_time - _elapsed, 0.04))
	Launch.restore_motion(_target, global_basis * v)
	return true

func try_kill(target: Node, point: Vector3, extra: Array = []) -> bool:
	if phase != Phase.FEED or target != _target or not is_instance_valid(target) or not Launch.is_launched(target):
		return false
	return super.try_kill(target, point, Launch.merge_tags(extra, ["roller"]))

func _on_kill(target: Node, info: Dictionary) -> void:
	_enter(Phase.STALL)
	var p: Vector3 = info.get("point", global_position)
	for b in HazardKit.bodies_of(target):
		b.linear_velocity *= 0.12
		b.angular_velocity *= 0.24
	HazardKit.push(target, -global_basis.z * 1.6 + Vector3.DOWN * 1.5)
	HazardKit.sfx(self, p, "hazard_fan_chop", -3.0)
	if not bool(FxQuality.read_setting(&"flash_reduction")):
		HazardKit.fx(get_tree(), "spark", p, global_basis.z, 0.68)
	HazardKit.noise(get_tree(), p, 16.0)
