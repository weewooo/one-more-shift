extends RefCounted

func run() -> Array:
	var failures := []
	var cfg := EnemyConfig.new()
	var brain := EnemyBrain.new(cfg, 18)
	var react := EnemyReact.new(cfg)
	var known := Vector3.FORWARD * 10
	var hidden := Vector3.BACK * 100
	brain._go(EnemyBrain.State.FLANK)
	brain.since_seen = 0.1
	brain.last_known = known
	react.suppression = 0.9
	if not brain.on_pressure(react, hidden) or brain.state != EnemyBrain.State.COVER or not brain.ducking:
		failures.append("flank ignored suppression")
	if brain.last_known != known or brain.wants_fire(true):
		failures.append("pressure changed a fresh sighting or allowed fire")
	brain.tick(0.4, false, hidden, 1.0)
	var remaining := brain.state_timer
	if brain.on_pressure(react, hidden) or brain.state_timer != remaining:
		failures.append("sustained fire extended the duck indefinitely")
	brain.tick(1.1, true, known, 1.0)
	if brain.ducking or brain.state != EnemyBrain.State.ENGAGE or brain.on_pressure(react, hidden):
		failures.append("failed to resume or ignored cooldown")
	brain._go(EnemyBrain.State.COVER)
	brain.state_timer = 10.0
	brain.tick(cfg.lose_sight_time + 0.1, false, hidden, 1.0)
	if brain.state != EnemyBrain.State.SEARCH or brain.last_known != known:
		failures.append("stale cover tracked the hidden player or blocked search")
	brain._go(EnemyBrain.State.COVER)
	react.duck_cd = 0.0
	if not brain.on_pressure(react, hidden) or not brain.ducking or brain.last_known != hidden:
		failures.append("failed to interrupt a peek using the supplied sound estimate")
	cfg.melee_range = 1.5
	brain._go(EnemyBrain.State.ENGAGE)
	react.duck_cd = 0.0
	if brain.on_pressure(react, hidden) or react.duck_cd > 0.0:
		failures.append("rusher took firearm cover")
	return failures
