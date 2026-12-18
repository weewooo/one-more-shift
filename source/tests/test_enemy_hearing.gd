extends RefCounted

func run() -> Array:
	var failures := []
	var brain := EnemyBrain.new(EnemyConfig.new(), 7)
	var noise := Vector3(-3, 0, 5)
	brain.hear(noise, false)
	brain.tick(0.1, false, Vector3.ZERO, 1.0)
	if brain.state != EnemyBrain.State.SEARCH or brain.last_known != noise or brain.wants_fire(false):
		failures.append("Hearing should investigate the sound without tracking an unseen player")
	brain.hear(noise, true)
	var remaining := brain.state_timer
	brain.tick(0.5, false, Vector3.ZERO, 1.0)
	brain.hear(noise, true)
	if brain.state != EnemyBrain.State.COVER or brain.state_timer >= remaining:
		failures.append("Nearby blasts should prompt cover without restarting the cover timer")
	return failures
