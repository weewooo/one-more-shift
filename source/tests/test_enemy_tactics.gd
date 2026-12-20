extends RefCounted

const Cover := preload("res://game/enemies/cover_plan.gd")

func run() -> Array:
	var failures := []
	var cfg := EnemyConfig.new()
	var brain := EnemyBrain.new(cfg, 22)
	var seen := Vector3.FORWARD * 12.0
	var behind := Vector3.BACK * 40.0
	brain.tick(0.1, true, seen, 1.0)
	brain.observe_health(45.0)
	brain.tick(0.1, true, seen + Vector3.BACK * 2.0, 1.0)
	brain.observe_health(54.0)
	if brain.closing_speed(Vector3.ZERO) < cfg.run_speed or brain.healing_window <= 0.0:
		failures.append("failed to notice visible closing speed or recovery")
	var observed := brain.last_seen
	brain.tick(cfg.reaction_max + 0.01, false, behind, 1.0)
	brain.observe_health(90.0)
	if brain.healing_window != 0.0 or not brain.visible_velocity.is_zero_approx():
		failures.append("tracked recovery or speed after losing sight")
	var glass := Vector3(-3.0, 0.0, -6.0)
	var gate := Vector3(3.0, 0.0, -8.0)
	if not brain.clue(glass, 0.7) or brain.clue(behind, 0.2) or brain.search_point() != glass:
		failures.append("faint noise displaced stronger lead")
	if not brain.clue(gate, 1.0) or brain.search_point() != gate or brain.last_seen != observed or brain.wants_fire(true):
		failures.append("gate failed to change search independently from combat memory")
	var shift := Vector3.BACK * 60.0
	brain.rebase_world(shift)
	if brain.last_seen != observed - shift or brain.search_point() != gate - shift:
		failures.append("origin shift split sound from search")
	brain.tick(0.1, true, seen, 1.0)
	brain.observe_health(100.0)
	if brain.healing_window > 0.0 or brain.search_point() != seen or not brain.visible_velocity.is_zero_approx():
		failures.append("reacquisition reused hidden velocity, health or sound")
	var scout := EnemyBrain.new(cfg, 19)
	scout.clue(gate, 1.0)
	for i in 5:
		scout.tick(0.1, false, behind, 1.0)
		scout.clue(gate, 1.0)
	if not scout.ready_to_pursue() or scout.state != EnemyBrain.State.SEARCH:
		failures.append("repeated sound prevented investigation")
	var plan := SquadBoard.plan([
		{"id":1, "role":&"heavy", "hostile":true, "pinned":true, "dist":5.0, "aggression":0.0},
		{"id":2, "role":&"rifleman", "hostile":true, "visible":true, "dist":7.0, "aggression":0.4},
		{"id":3, "role":&"flanker", "hostile":true, "visible":true, "dist":9.0, "aggression":1.0}
	], 1.0, 3)
	if plan[1] != SquadBoard.Order.NONE or plan[2] != SquadBoard.Order.SUPPRESS or plan[3] != SquadBoard.Order.FLANK:
		failures.append("pinned ally blocked a coordinated attack")
	if not Cover.crowded(Vector3.LEFT, Vector3.RIGHT, Vector3.BACK, Vector3.FORWARD):
		failures.append("overlapping peek lanes accepted")
	if Cover.crowded(Vector3.LEFT, Vector3.RIGHT, Vector3.BACK + Vector3.UP * 4.0, Vector3.FORWARD + Vector3.UP * 4.0):
		failures.append("reservation blocked a different deck")
	return failures
