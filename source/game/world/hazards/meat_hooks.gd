class_name MeatHooksHazard
extends TrapHazard
## Slaughterhouse rail with five hanging hooks (environment:meat_hooks), 3 x 1 m. The nearest free hook takes the body and
## keeps it hanging; the other hooks swing. A loaded hook is free again when its victim is gone.

const TOP := 2.66
const TIP := Vector3(0, -0.77, 0.2)
var _hooks: Array[Node3D] = []
var _load: Array = [null, null, null, null, null]
var _swing := PackedFloat32Array([0, 0, 0, 0, 0])
var _speed := PackedFloat32Array([0, 0, 0, 0, 0])

func _init() -> void:
	hazard_type = "meat_hooks"
	label = "HANG"
	cooldown = 0.9
	kill_zone_size = Vector3(2.8, 1.9, 1.3)
	kill_zone_offset = Vector3(0, 1.45, 0.45)

func _build() -> void:
	super._build()
	add_box_shape(Vector3(2.8, 1.75, 0.1), Vector3(0, 1.35, -0.3))
	add_box_shape(Vector3(3.0, 0.75, 0.3), Vector3(0, 2.75, -0.1))
	for s in [-1, 1]:
		add_box_shape(Vector3(0.18, 2.8, 0.2), Vector3(s * 1.4, 1.4, -0.12))
	for i in 5:
		_hooks.append(piece("Hook%d" % i))

func free_hook(x: float) -> int:
	var best := -1
	for i in 5:
		if is_instance_valid(_load[i]):
			continue
		if best < 0 or absf(_x(i) - x) < absf(_x(best) - x):
			best = i
	return best

static func _x(i: int) -> float:
	return -1.0 + i * 0.5

func _may_kill(target: Node) -> bool:
	return free_hook(to_local(Launch.point_of(target as Node3D)).x) >= 0

func _on_kill(target: Node, info: Dictionary) -> void:
	enter(Phase.COOLDOWN)
	var i := maxi(0, free_hook(to_local(info.get("point", global_position)).x))
	_load[i] = target
	for k in 5:
		_speed[k] = randf_range(1.2, 2.6) * (0.25 if k == i else 1.0) * (1.0 if k % 2 == 0 else -1.0)
	RebarHazard.impale_on(self, self, target, info, Vector3(_x(i), TOP, -0.05) + TIP, global_basis.z)
	HazardKit.noise(get_tree(), global_position, 12.0)

func _animate(dt: float) -> void:
	for i in 5:
		if _hooks[i] == null:
			continue
		var idle := 0.03 * sin(_pulse * 1.3 + i * 1.7)
		_speed[i] += (-_swing[i] * 16.0 - _speed[i] * 1.1) * dt
		_swing[i] += _speed[i] * dt
		var loaded := is_instance_valid(_load[i])
		_hooks[i].rotation = Vector3(_swing[i] * 0.4 + idle, 0.0, (_swing[i] * 0.25 if not loaded else 0.0))
