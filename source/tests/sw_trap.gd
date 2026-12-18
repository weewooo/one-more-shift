extends Node3D
## Real hitboxes, Launch impulses, a second body during retraction and exact per-device attribution.
## Run with --headless --audio-driver Dummy --fixed-fps 120.
const U := preload("res://tests/combat_util.gd")
const Roller := preload("res://game/world/hazards/scrap_roller.gd")
var failures: Array[String] = []
var deaths := {}
var checks := 0

func _ready() -> void:
	seed(812)
	Events.killed.connect(_record)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(66, 1, 24)
	shape.shape = box
	floor_body.position.y = -0.5
	floor_body.add_child(shape)
	add_child(floor_body)
	await U.wait(self, 3)
	await _spikes()
	await _roller(false)
	await _roller(true)
	await _feed(8.0, 1)
	await _feed(14.0, -1)
	await _electric()
	for issue in failures:
		printerr("SW_TRAP ", issue)
	print("SW_TRAP ", "PASS" if failures.is_empty() else "FAIL", " checks=", checks, " errors=", failures.size())
	AudioDirector.quit_game(0 if failures.is_empty() else 1)

func _record(target: Node, info: Dictionary) -> void:
	if not target is Rifleman:
		return
	var id := target.get_instance_id()
	if deaths.has(id):
		failures.append("Duplicate death event for %s" % id)
	deaths[id] = info.duplicate(true)

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures.append(message)

func _fixture(kind: String, p: Vector3) -> EnvHazard:
	var trap := (load("res://game/world/hazards/%s.tscn" % kind) as PackedScene).instantiate() as EnvHazard
	trap.position = p
	add_child(trap)
	return trap

func _enemy(p: Vector3) -> Rifleman:
	var body := Rifleman.new()
	body.position = p
	add_child(body)
	return body

func _attribution(body: Rifleman, trap: EnvHazard, kind: String, roller := false) -> void:
	var record: Dictionary = deaths.get(body.get_instance_id(), {})
	var tags: Array = record.get("tags", [])
	_check(not body.damageable.alive and trap.kills == 1, "%s did not kill once at %s" % [kind, body.aim_point()])
	_check(record.get("hazard_id", 0) == trap.get_instance_id(), "%s lost device identity %s" % [kind, record])
	_check(record.get("environment", "") == kind and tags.has("environment:" + kind), "Missing environment %s" % kind)
	_check(tags.has("kick") and tags.has("lash") and tags.has("roller") == roller, "Wrong launch tags %s" % [tags])

func _spikes() -> void:
	var trap := _fixture("spike_wall", Vector3(-7, 1.04, 0)) as Hazard
	var peer := _fixture("spike_wall", Vector3(-10, 1.04, 0)) as Hazard
	var first := _enemy(Vector3(-7.65, 0.02, 2.3))
	await U.wait(self, 14)
	_check(trap.is_armed() and trap.has_node(^"ForgedHooks"), "Missing fixed hooks or initial charge")
	_check(not trap.try_kill(first, trap.global_position + Vector3.BACK * 0.3), "Walking body was captured")
	Launch.launch(first, Vector3(0, 1.36, -13), {"tags": ["lash", "kick"]})
	for i in 75:
		await U.wait(self, 1)
		if not first.damageable.alive:
			break
	_attribution(first, trap, "spikes")
	_check(first.physical.is_pinned() and not first.can_be_targeted(), "Captured body is not pinned or can still be attacked")
	_check(not trap.is_armed() and not trap.is_in_group(&"hazard") and peer.is_armed(), "Reset is global or contact still lethal")
	var record: Dictionary = deaths.get(first.get_instance_id(), {})
	var point: Vector3 = record.get("point", Vector3.ZERO)
	_check(absf(point.z - 0.3) < 0.025 and point.x < -7.1, "Pin was not on the struck face at %s" % point)
	var second := _enemy(Vector3(-6.34, 0.02, 2.1))
	await U.wait(self, 10)
	Launch.launch(second, Vector3(0, 1, -8.8), {"tags": ["lash", "kick"]})
	_check(not trap.try_kill(second, Vector3(-6.34, 1.1, 0.3)), "Direct contact bypassed cooldown")
	await U.wait(self, 49)
	_check(second.damageable.alive and trap.kills == 1, "A second throw during reset awarded a kill")
	_check(first.physical.is_pinned(), "First body detached before regular cleanup")
	_check(trap.cooldown_left > 0.0 and (trap.get_node(^"Spikes") as Node3D).scale.z < 0.5, "Tines did not retract")
	await U.wait(self, 58)
	_check(trap.is_armed() and trap.is_in_group(&"hazard") and trap.kills == 1, "Reset missed or paid for an old contact")
	trap.queue_free()
	await U.wait(self, 2)
	_check(not first.physical.is_pinned(), "Joint survived anchor unload")
	peer.queue_free()
	first.queue_free()
	second.queue_free()
	await U.wait(self, 3)

func _roller(slowed: bool) -> void:
	var mill := _fixture("scrap_roller", Vector3.ZERO) as Roller
	var body := _enemy(Vector3(0.94, 0.02, 4.75) if slowed else Vector3(0, 0.02, 2.7))
	await U.wait(self, 22)
	_check(mill.phase == Roller.Phase.IDLE and body.damageable.alive, "Idle roller caught a walker")
	_check((mill.get_node(^"Upper") as MeshInstance3D).mesh is ArrayMesh and (mill.get_node(^"Lower") as MeshInstance3D).mesh == (mill.get_node(^"Upper") as MeshInstance3D).mesh,
			"Roller did not share modeled drums")
	if slowed:
		Launch.launch(body, Vector3(-3.9, 1.1, -18.5), {"tags": ["lash", "kick", "pull_kick"]})
		Launch.slowmo(body, &"kick", 0.3, 1.0)
	else:
		Launch.launch(body, Vector3(0, 1.1, -11.0), {"tags": ["lash", "kick"]})
	var warning := 0
	var feeding := false
	for i in 216:
		await U.wait(self, 1)
		if mill.phase == Roller.Phase.WARNING:
			warning += 1
		if mill.phase == Roller.Phase.FEED:
			feeding = true
		if not body.damageable.alive:
			break
	_attribution(body, mill, "press", true)
	_check(warning >= 18 and feeding, "Roller skipped warning or intake")
	_check(mill.phase == Roller.Phase.STALL, "Roller did not lock after a feed")
	await U.wait(self, 28)
	_check(is_zero_approx(mill._speed), "Roller did not stop during stall")
	await U.wait(self, 125)
	_check(mill.phase == Roller.Phase.IDLE and mill.kills == 1, "Roller did not reset exactly once")
	body.queue_free()
	mill.queue_free()
	await U.wait(self, 3)

func _feed(x: float, side: int) -> void:
	var trap := _fixture("press_feed", Vector3(x, 0.93, 0))
	var body := _enemy(Vector3(x, 0.02, 2.2 * side))
	await U.wait(self, 14)
	Launch.launch(body, Vector3(0, 1.1, -12 * side), {"tags": ["lash", "kick"]})
	await U.wait(self, 48)
	_attribution(body, trap, "press", true)
	body.queue_free()
	trap.queue_free()
	await U.wait(self, 3)

func _electric() -> void:
	GameSettings.set_value(&"flash_reduction", true, false)
	GameSettings.set_value(&"gore", 0.0, false)
	var trap := _fixture("hv_fence", Vector3(20, 0, 0))
	var body := _enemy(Vector3(20, 0.02, 2.35))
	await U.wait(self, 14)
	Launch.launch(body, Vector3(0, 1.2, -13), {"tags": ["lash", "kick"]})
	await U.wait(self, 48)
	_attribution(body, trap, "live_wire")
	var effect := body.get_node_or_null(^"ShockResponse")
	_check(effect != null and bool(effect.get("_reduced")) and int(effect.get("_pulse")) > 0, "Reduced shock did not run")
	await U.wait(self, 130)
	_check(not body.has_node(^"ShockResponse"), "Shock response outlived its decay")
	body.queue_free()
	trap.queue_free()
	await U.wait(self, 3)
