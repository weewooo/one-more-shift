extends RefCounted

const Progress := preload("res://game/modes/arena_progress.gd")

func run() -> Array:
	var failures := []
	var p := Progress.new()
	var mods := RunModifiers.new()
	var previous := &""
	for wave in range(1, 21):
		p.begin(17, wave, 5)
		if p.goal.id == previous or p.goal_count != 0:
			failures.append("arena goals must rotate and reset")
		previous = p.goal.id
	p.begin(0, 1, 5)
	UpgradePool.apply(&"deadeye", mods)
	UpgradePool.apply(&"headshot", mods)
	var hit := {"tags": ["headshot"], "player_shot": true}
	var first := p.kill(hit, mods)
	var second := p.kill(hit, mods)
	p.kill(hit, mods)
	var fourth := p.kill(hit, mods)
	if not p.goal_met() or p.completed != 1 or second.points != first.points + Progress.TUNE.goal_points:
		failures.append("goal bonus must pay exactly once")
	if first.heal <= 0 or first.ammo <= 0 or fourth.heal != 0 or fourth.ammo != 0:
		failures.append("precision perk cap")
	p.begin(1, 3, 5)
	UpgradePool.apply(&"wall_relay", mods)
	UpgradePool.apply(&"sling", mods)
	var wall := p.kill({"tags": ["wallrun"]}, mods)
	if wall.ammo != 2.0 * Progress.TUNE.wall_ammo:
		failures.append("wall synergy")
	UpgradePool.apply(&"heel_hook", mods)
	UpgradePool.apply(&"kick_force", mods)
	for i in 6:
		p.kill({"tags": ["slide_kick"]}, mods)
	if mods.super_kick_charges != Progress.TUNE.trap_charge_limit:
		failures.append("kick synergy cap")
	for option: Dictionary in UpgradePool.available(RunModifiers.new()):
		if UpgradePool.ARENA.has(option):
			failures.append("arena bonus in zombie drops")
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in 30:
		var cards := UpgradePool.roll(rng, mods, 3, {"hp": 1.0, "full_ammo": true})
		for card in cards:
			if card.id in [&"heal_now", &"ammo_refill"]:
				failures.append("redundant recovery card")
	var dest := Vector3.RIGHT * 10
	var straight := PackedVector3Array([Vector3.ZERO, dest])
	var blocked := PackedVector3Array([Vector3.ZERO, dest * 0.5])
	var detour := PackedVector3Array([Vector3.ZERO, Vector3.BACK * 100, dest])
	if not Progress.reachable(straight, Vector3.ZERO, dest) or Progress.reachable(blocked, Vector3.ZERO, dest) or Progress.reachable(detour, Vector3.ZERO, dest):
		failures.append("unreachable kit")
	return failures
