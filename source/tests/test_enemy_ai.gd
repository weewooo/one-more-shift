extends RefCounted
## Headless unit tests: EnemyConfig numbers, EnemyBrain perception + state transitions, arena spawn rule.

func run() -> Array:
	var f: Array = []
	var cfg := EnemyConfig.new()
	# spread tightens with time and with accuracy, never reaches zero
	if not (cfg.spread_deg(0.0) > cfg.spread_deg(3.0) and cfg.spread_deg(3.0) > 0.5):
		f.append("spread must tighten over time and stay above 0.5 deg")
	var sloppy := EnemyConfig.new()
	sloppy.accuracy = 0.0
	var sharp := EnemyConfig.new()
	sharp.accuracy = 1.0
	if sloppy.spread_deg(1.0) <= sharp.spread_deg(1.0):
		f.append("lower accuracy must give wider spread")
	if cfg.reaction_for(0.0) < 0.35 - 0.001 or cfg.reaction_for(1.0) > 0.6 + 0.001:
		f.append("reaction delay outside 0.35-0.6 s")
	for u in [0.0, 0.5, 0.999, 1.0]:
		var n := cfg.burst_size_for(u)
		if n < cfg.burst_min or n > cfg.burst_max:
			f.append("burst size %d out of range" % n)
	# perception
	var eye := Vector3(0, 1.6, 0)
	var fwd := Vector3(0, 0, -1)
	if not EnemyBrain.can_see(eye, fwd, Vector3(0, 1, -10), 110.0, 50.0, true):
		f.append("target in front, clear: must be seen")
	if EnemyBrain.can_see(eye, fwd, Vector3(0, 1, -10), 110.0, 50.0, false):
		f.append("blocked line of sight must not be seen")
	if EnemyBrain.can_see(eye, fwd, Vector3(0, 1, 10), 110.0, 50.0, true):
		f.append("target behind must not be seen")
	if EnemyBrain.can_see(eye, fwd, Vector3(0, 1, -80), 110.0, 50.0, true):
		f.append("target beyond range must not be seen")
	# state transitions
	var b := EnemyBrain.new(cfg, 7)
	var pp := Vector3(0, 0, -10)
	b.tick(0.1, false, pp, 1.0)
	if b.state != EnemyBrain.State.IDLE:
		f.append("no sight: stays IDLE")
	b.tick(0.1, true, pp, 1.0)
	if b.state != EnemyBrain.State.ALERT or not b.just_spotted:
		f.append("first sight: ALERT + spotted bark")
	if b.reaction_left < 0.35 - 0.001 or b.reaction_left > 0.6 + 0.001:
		f.append("reaction %.2f outside range" % b.reaction_left)
	b.tick(0.2, true, pp, 1.0)
	if b.state != EnemyBrain.State.ALERT or b.wants_fire(true):
		f.append("must not fire during the reaction delay")
	b.tick(0.5, true, pp, 1.0)
	if b.state != EnemyBrain.State.ENGAGE or not b.wants_fire(true):
		f.append("after the reaction delay: ENGAGE and fire")
	if b.wants_fire(false):
		f.append("no fire without sight")
	b.tick(0.1, true, pp, 0.3)
	if b.state != EnemyBrain.State.COVER:
		f.append("hurt below threshold: COVER")
	b.tick(10.0, false, pp, 0.3)
	if b.state != EnemyBrain.State.ENGAGE:
		f.append("cover time over: back to ENGAGE (got %s)" % EnemyBrain.State.keys()[b.state])
	b.tick(0.1, true, pp, 0.3)
	if b.state == EnemyBrain.State.COVER:
		f.append("cover cooldown must prevent immediate re-cover")
	for i in 100:
		b.tick(0.1, false, pp, 0.3)
	if b.state != EnemyBrain.State.SEARCH and b.state != EnemyBrain.State.IDLE:
		f.append("lost player: SEARCH/IDLE, got %s" % EnemyBrain.State.keys()[b.state])
	var h := EnemyBrain.new(cfg, 3)
	h.notify_hurt(pp, 0.9)
	if h.state != EnemyBrain.State.ALERT:
		f.append("shot while idle: ALERT")
	# spawn rule: never close to or in view of the player
	var ppos := Vector3.ZERO
	var pf := Vector3(0, 0, -1)
	if EnemyArena.spawn_allowed(ppos, pf, Vector3(0, 0, -5), false):
		f.append("spawn within 18 m must be refused")
	if EnemyArena.spawn_allowed(ppos, pf, Vector3(0, 0, -30), true):
		f.append("spawn in view with clear LOS must be refused")
	if not EnemyArena.spawn_allowed(ppos, pf, Vector3(0, 0, 30), true):
		f.append("spawn behind the player is fine")
	if not EnemyArena.spawn_allowed(ppos, pf, Vector3(0, 0, -30), false):
		f.append("spawn in front but behind a wall is fine")
	return f
