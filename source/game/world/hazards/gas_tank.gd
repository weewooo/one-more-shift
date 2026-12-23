class_name GasTankHazard
extends TrapHazard
## Propane tank in a cradle (environment:gas_tank), 1.5 x 3 m along Z. A body thrown against it, a shot, a kick or a blast
## snaps a valve: `warn_time` s of hissing and red light, then the tank leaves its cradle like a rocket, away from the
## player, skewers whoever stands in its way (tank_rocket) and explodes. A new tank stands there after `cooldown`.

const CENTER := Vector3(0, 0.84, 0)
@export var warn_time := 0.75
@export var flight := 15.0         ## metres before it blows on its own
@export var top_speed := 19.0
var tank: Node3D
var _trigger: HazardTrigger
var _tags: Array = []
var _dir := Vector3.BACK           ## local
var _speed := 0.0
var _gone := 0.0
var _puff := 0.0
var _hurled := {}

func _init() -> void:
	hazard_type = "gas_tank"
	label = "IGNITE"
	omni = true
	cooldown = 18.0
	kill_zone_size = Vector3(1.9, 1.7, 3.4)
	kill_zone_offset = Vector3(0, 0.95, 0)

func _build() -> void:
	super._build()
	tank = piece("Tank")
	for z in [-0.78, 0.78]:
		add_box_shape(Vector3(1.2, 0.4, 0.2), Vector3(0, 0.2, z))
	_trigger = add_trigger(Vector3(1.0, 1.0, 2.5), CENTER, _on_trigger)

func _on_trigger(info: Dictionary) -> void:
	_ignite(info.get("tags", []))

func _on_kill(target: Node, info: Dictionary) -> void:
	var p: Vector3 = info.get("point", global_position)
	HazardKit.pose(target, "press")
	HazardKit.sfx(self, p, "hazard_press_slam", -4.0)
	HazardKit.fx(get_tree(), "debris", p, Vector3.UP, 0.5)
	if phase == Phase.READY:
		_ignite(info.get("tags", []))

func _ignite(tags: Array) -> void:
	_tags = tags.filter(func(t: Variant) -> bool: return not str(t).begins_with("environment:"))
	_dir = _heading()
	enter(Phase.WARN)
	HazardKit.sfx(self, to_global(CENTER), "hazard_press_alarm", -2.0, 0.0)

## Along the tank, away from the player and with room to fly. Boxed in on both ends it goes straight up.
func _heading() -> Vector3:
	var player := Launch.find_player(get_tree()) as Node3D
	var side := 1.0
	if player != null and to_local(player.global_position).z > 0.0:
		side = -1.0
	for s: float in [side, -side]:
		var d := Vector3(0, 0.14, s).normalized()
		var near_player := player != null and to_local(player.global_position).z * s > 0.0 and absf(to_local(player.global_position).x) < 4.0
		if _clearance(d) > 5.0 and not near_player:
			return d
	return Vector3(0, 1, 0.12 * side).normalized()

func _clearance(d: Vector3) -> float:
	var from := to_global(CENTER + d * 1.3)
	var hit := _ray(from, to_global(CENTER + d * 9.0))
	return 9.0 if hit.is_empty() else from.distance_to(hit["position"]) + 1.3

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1, [get_rid(), _trigger.get_rid()]))

func _entered(p: int) -> void:
	if _trigger == null:
		return
	_trigger.armed = p == Phase.READY and active
	match p:
		Phase.READY:
			_trigger.set_solid(true)
			if tank:
				tank.transform = Transform3D(Basis.IDENTITY, CENTER)
				tank.visible = true
		Phase.WARN:
			_puff = 0.0
		Phase.ACTIVE:
			_trigger.set_solid(false)
			_speed = 5.0
			_gone = 0.0
			_hurled.clear()
			HazardKit.sfx(self, to_global(CENTER), "hazard_press_hiss", 4.0)
			HazardKit.sfx(self, to_global(CENTER), "hazard_void_whoosh", 2.0)
			HazardKit.fx(get_tree(), "dust", global_position, Vector3.UP, 1.8)
		Phase.COOLDOWN:
			if tank:
				tank.visible = false

func _tick(dt: float) -> void:
	if tank == null:
		return
	if phase == Phase.WARN:
		var shake := 0.012 * (1.0 + 2.0 * phase_t / warn_time)
		tank.position = CENTER + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * shake
		_jet(dt, 0.09)
		if phase_t >= warn_time:
			enter(Phase.ACTIVE)
	elif phase == Phase.ACTIVE:
		_fly(dt)

func _fly(dt: float) -> void:
	_speed = minf(top_speed, _speed + 42.0 * dt)
	var from := tank.position
	var step := _dir * _speed * dt
	var nose := from + _dir * 1.3
	var hit := _ray(to_global(from), to_global(nose + step))
	tank.position = from + step
	_gone += step.length()
	var aim := Vector3(0, 0, 1) if _dir.z >= 0.0 else Vector3(0, 0, -1)
	var tilt := Quaternion(aim, _dir) if absf(_dir.z) > 0.01 else Quaternion.IDENTITY
	tank.basis = Basis(tilt * Quaternion(Vector3.BACK, _gone * 1.1))
	_jet(dt, 0.03)
	for t in victims_near(to_global(tank.position), 1.75):
		if not _hurled.has(t.get_instance_id()):
			_hurled[t.get_instance_id()] = true
			if force_kill(t, Launch.point_of(t), Launch.merge_tags(_tags, ["tank_rocket"])):
				HazardKit.push(t, global_basis * (_dir * 9.0) + Vector3.UP * 3.0, 6.0)
	if not hit.is_empty() or _gone >= flight:
		var at := to_global(tank.position)
		enter(Phase.COOLDOWN)
		detonate(at, _tags)

func _jet(dt: float, every: float) -> void:
	_puff -= dt
	if _puff > 0.0:
		return
	_puff = every
	var tail := to_global(tank.position - (tank.basis * Vector3(0, 0, signf(_dir.z) if absf(_dir.z) > 0.2 else 1.0)) * 1.4)
	FlamePuff.burst(self, tail, global_basis * -_dir, 0.5 if phase == Phase.WARN else 1.0, 4.0 if phase == Phase.WARN else 7.0)
	if phase == Phase.WARN and fmod(phase_t, 0.25) < every:
		HazardKit.sfx(self, tail, "hazard_press_hiss", -3.0)

## The flight direction depends on where the host's player stood.
func sync_state() -> PackedFloat32Array:
	return PackedFloat32Array([phase, phase_t, _dir.x, _dir.y, _dir.z])

func apply_sync(state: PackedFloat32Array) -> void:
	if state.size() == 5:
		_dir = Vector3(state[2], state[3], state[4])
	super.apply_sync(state)

func _can_reset() -> bool:
	return people_clear(CENTER, Vector3(1.2, 1.2, 2.7))

func _animate(_dt: float) -> void:
	var warn := phase == Phase.WARN or phase == Phase.ACTIVE
	set_glow(&"emit_red", (0.9 if reduced_flash() else (1.9 if fmod(_pulse, 0.16) < 0.08 else 0.5)) if warn else (0.4 + 0.15 * sin(_pulse * 2.6) if active else 0.0))
