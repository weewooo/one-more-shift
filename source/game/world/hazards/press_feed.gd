extends EnvHazard
## Two-sided detector within a room's existing roller nip. Its centre sits at axle height.
## Only the modeled mill provides collision. Players and standing enemies pass unharmed.

var _hold := 0.0

func _init() -> void:
	hazard_type = "press"
	kill_zone_size = Vector3(1.7, 2.1, 0.6)
	feedback_radius = 0.0

func throw_label() -> String:
	return "SHRED"

func accepts_throw(_origin: Vector3) -> bool:
	return active and _hold <= 0.0

func throw_point(origin: Vector3) -> Vector3:
	return to_global(Vector3.BACK * signf(to_local(origin).z) * kill_zone_size.z * 0.5)

func _active_changed(_v: bool) -> void:
	if is_in_group(&"hazard"):
		remove_from_group(&"hazard")

func _physics_process(dt: float) -> void:
	_hold = maxf(0.0, _hold - dt)
	if active and _hold == 0.0:
		_scan_zone()

func try_kill(target: Node, point: Vector3, extra: Array = []) -> bool:
	if not active or _hold > 0.0 or not is_instance_valid(target) or target.is_in_group(&"player") or not Launch.is_launched(target):
		return false
	var reach := kill_zone_size * 0.5
	var p := to_local(point)
	if absf(p.x) > reach.x + 0.28 or absf(p.y) > reach.y + 0.28 or absf(p.z) > reach.z + 0.28:
		return false
	return super.try_kill(target, to_global(p.clamp(-reach, reach)), Launch.merge_tags(extra, ["roller"]))

func _on_kill(target: Node, info: Dictionary) -> void:
	_hold = 0.75
	var p: Vector3 = info.get("point", global_position)
	var out := global_basis.z * (1.0 if to_local(p).z >= 0.0 else -1.0)
	for body in HazardKit.bodies_of(target):
		body.linear_velocity *= 0.18
		body.angular_velocity *= 0.25
	HazardKit.push(target, -out * 1.65 + Vector3.DOWN * 0.85)
	HazardKit.sfx(self, p, "hazard_press_slam", -3.0, 0.05)
	if not bool(FxQuality.read_setting(&"flash_reduction")):
		HazardKit.fx(get_tree(), "spark", p, out, 0.65)
	HazardKit.noise(get_tree(), p, 16.0)
