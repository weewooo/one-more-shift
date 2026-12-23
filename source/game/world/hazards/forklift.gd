class_name ForkliftHazard
extends TrapHazard
## Reach truck with a jammed switch (environment:forklift), 1.5 x 3 m. A body landing on the forks sets it off: the
## carriage shoots `reach` m forward with the victim on it and spears every enemy in the lane (fork_lunge), then
## rolls back. The truck itself never moves and the carriage has no collider, so nobody gets pinned by accident.

const FORK_Y := 0.95
@export var reach := 1.7
@export var thrust_time := 0.16
@export var hold_time := 0.7
@export var return_time := 1.4
var carriage: AnimatableBody3D
var _tip := 1.45
var _shaken := 0.0

func _init() -> void:
	hazard_type = "forklift"
	label = "SKEWER"
	cooldown = 0.8
	kill_zone_size = Vector3(1.5, 1.7, 1.8)
	kill_zone_offset = Vector3(0, 1.0, 1.05)

func _build() -> void:
	super._build()
	add_box_shape(Vector3(1.2, 1.1, 1.7), Vector3(0, 0.55, -0.65))
	add_box_shape(Vector3(1.0, 1.0, 1.0), Vector3(0, 1.55, -0.68))
	add_box_shape(Vector3(0.9, 2.1, 0.3), Vector3(0, 1.1, 0.22))
	add_box_shape(Vector3(0.75, 0.1, 1.0), Vector3(0, 0.67, 0.9))
	carriage = AnimatableBody3D.new()
	carriage.name = "CarriageBody"
	carriage.collision_layer = 0
	carriage.collision_mask = 0
	carriage.sync_to_physics = false
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(0.7, 0.08, 1.1)
	cs.shape = s
	cs.position = Vector3(0, 0.67, 0.9)
	carriage.add_child(cs)
	add_child(carriage)
	var visual := piece("Carriage")
	if visual:
		visual.get_parent().remove_child(visual)
		visual.owner = null
		carriage.add_child(visual)
		visual.transform = Transform3D.IDENTITY

func _on_kill(target: Node, info: Dictionary) -> void:
	var l := carriage.to_local(info.get("point", global_position))
	var tip := Vector3(0.28 * (1.0 if l.x >= 0.0 else -1.0), clampf(l.y, 0.68, 1.1), clampf(l.z, 0.75, 1.3))
	RebarHazard.impale_on(self, carriage, target, info, tip, global_basis.z)
	if phase == Phase.ACTIVE:
		return
	enter(Phase.ACTIVE)
	HazardKit.sfx(self, to_global(Vector3(0, 1.5, 0)), "hazard_press_hiss", 0.0)
	HazardKit.noise(get_tree(), global_position, 16.0)

func _tick(_dt: float) -> void:
	if phase != Phase.ACTIVE:
		carriage.position.z = 0.0
		return
	var before := carriage.position.z
	if phase_t < thrust_time:
		carriage.position.z = reach * sqrt(phase_t / thrust_time)
	elif phase_t < thrust_time + hold_time:
		carriage.position.z = reach
		if before < reach:
			_shaken = 1.0
			HazardKit.sfx(self, to_global(Vector3(0, 1, 1.5)), "hazard_press_slam", -2.0)
			spark(to_global(Vector3(0, 0.9, 0.35)), global_basis.z, 0.7)
	else:
		var t := (phase_t - thrust_time - hold_time) / return_time
		carriage.position.z = reach * (1.0 - smoothstep(0.0, 1.0, t))
		if t >= 1.0:
			enter(Phase.COOLDOWN)
		return
	if _is_guest():
		return
	for v in victims_near(to_global(Vector3(0, FORK_Y, 1.0 + carriage.position.z * 0.5)), 2.6):
		var p := to_local(Launch.point_of(v))
		if absf(p.x) < 0.8 and p.z > 0.2 and p.z < _tip + carriage.position.z + 0.25 and p.y > 0.1 and p.y < 2.1:
			force_kill(v, to_global(Vector3(p.x, FORK_Y, p.z)), ["fork_lunge"])

func _animate(dt: float) -> void:
	_shaken = maxf(0.0, _shaken - dt * 3.0)
	if model:
		model.rotation.x = -0.035 * _shaken * sin(_shaken * 9.0)
		model.position.y = (0.0025 * sin(_pulse * 47.0) if active and phase == Phase.READY else 0.0)
