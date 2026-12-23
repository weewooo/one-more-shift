extends RefCounted
## Stand-in behaviour so wounds matter before the AI worker's poses exist (docs/GORE.md). Off with `trauma.fallback = false`.
const Bleed := preload("res://game/fx/gore/gore_bleed.gd")

static func react(actor: Node3D, trauma: EnemyTrauma, event: Dictionary) -> void:
	var e := actor as Rifleman
	if e == null or e.is_dead() or bool(event.fatal):
		return
	if not trauma.can_hold_weapon() and event.zone == &"arm_r":
		e._drop_weapon({"dir": event.dir})
	if trauma.gait() != &"walk" and e.get_node_or_null("WoundWalk") == null:
		var walk := Walk.new()
		walk.name = "WoundWalk"
		walk.actor = e
		walk.trauma = trauma
		e.add_child(walk)

## Limp: keeps the existing limp of EnemyLook alive. Crawl: lowers and tips the model onto its hands.
class Walk extends Node:
	const DROP := {1: 0.42, 2: 0.80}
	const TIP := {1: 0.55, 2: 1.05}
	var actor: Rifleman
	var trauma: EnemyTrauma
	var _down := 0.0
	var _speed := -1.0

	func _physics_process(dt: float) -> void:
		if not trauma.fallback or actor.is_dead():
			if is_instance_valid(actor._model) and _down > 0.0 and actor.is_dead() and not actor.physical.simulating:
				return
			queue_free()
			return
		var gait := trauma.gait()
		var lost := int(trauma.is_severed(&"leg_l")) + int(trauma.is_severed(&"leg_r"))
		if _speed < 0.0:
			_speed = actor.config.run_speed
		actor.config.run_speed = _speed * (0.72 if lost == 0 else (0.5 if lost == 1 else 0.36))
		if lost == 0:
			actor.look.wound(&"legs", "LeftLeg" if gait == &"limp_l" else "RightLeg", actor.aim_point())
			return
		Bleed.drag(actor)
		if actor.mode != Rifleman.Mode.ALIVE or actor.is_rising() or actor.is_entering_window():
			return
		_down = move_toward(_down, 1.0, dt * 2.6)
		actor._model.position.y = actor._model_base_y - float(DROP[lost]) * _down
		actor._model.rotation.x = -float(TIP[lost]) * _down
