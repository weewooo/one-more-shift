extends RefCounted

const Plan := preload("res://game/enemies/cover_plan.gd")

func run() -> Array:
	var failures := []
	var hide := Vector3.ZERO
	var edge := Vector3(2.12, 0, 0)
	var target := Vector3(2.12, 1.55, -12)
	var map := Plan.DangerMap.new()
	if map.unsafe(hide, edge, target):
		failures.append("Empty room should leave both shoulders available")
	# Place the live strip across only the middle of the right-hand step.
	var xf := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0.06, 0, 0))
	map.add_zone(xf, Vector3(1.1, 0.2, 0.2), Vector3(0, 1.25, 1))
	if not map.unsafe(hide, edge, target):
		failures.append("A rotated and offset kill strip must block the full crossing")
	if map.unsafe(hide, -edge, target):
		failures.append("Unsafe right step should leave the opposite side usable")
	if map.unsafe(hide + Vector3.UP * 4, edge + Vector3.UP * 4, target):
		failures.append("A trap below the gallery must not reserve the floor above")
	map = Plan.DangerMap.new()
	map.add_zone(Transform3D.IDENTITY, Vector3.ONE, Vector3.UP)
	if not map.unsafe(hide, edge, target) or not map.unsafe(hide, -edge, target):
		failures.append("A trap on the hiding point should defeat either peek")
	map = Plan.DangerMap.new()
	map.add_blast(Vector3(2.12, 0.2, -5.3), 5.5)
	if not map.unsafe(hide, edge, target) or map.unsafe(hide, -edge, target):
		failures.append("Grenade radius should only deny the exposed side")
	map = Plan.DangerMap.new()
	map.add_blast(Vector3(2.12, 8, 0), 5.5)
	if map.unsafe(hide, edge, target):
		failures.append("Distant airborne grenade must not deny a clear lane")
	map = Plan.DangerMap.new()
	map.barrels.append(Vector3(2.12, 0.5, -3))
	if not map.unsafe(hide, edge, target):
		failures.append("Reject shots past a nearby explosive casing")
	if map.unsafe(hide, edge, Vector3(-8, 1.55, -2)):
		failures.append("An idle barrel away from the shot is not a live blast")
	map.barrels.clear()
	if map.unsafe(hide, edge, target):
		failures.append("Next snapshot must permit a lane when its hazard has gone")
	return failures
