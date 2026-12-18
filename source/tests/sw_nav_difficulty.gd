extends Node
## Verify the actual Rifleman, including live options, pooled enemies and the daily ruleset.
var errors := 0

func _check(enemy: Rifleman, base: EnemyConfig, speed: float, accuracy: float, aggression: float) -> void:
	var cfg := enemy.config
	if cfg == base or cfg != enemy.brain.cfg or cfg != enemy.react.cfg \
			or cfg.walk_speed != base.walk_speed * speed or cfg.run_speed != base.run_speed * speed \
			or cfg.strafe_speed != base.strafe_speed * speed or cfg.accuracy != minf(1.0, base.accuracy * accuracy) \
			or cfg.aggression != minf(1.0, base.aggression * aggression) \
			or cfg.reposition_interval != base.reposition_interval / aggression \
			or cfg.burst_pause_min != base.burst_pause_min / aggression or cfg.burst_pause_max != base.burst_pause_max / aggression \
			or cfg.max_health != base.max_health or cfg.damage != base.damage:
		printerr("Incorrect local enemy configuration for ", base.role, " at ", [speed, accuracy, aggression])
		errors += 1

func _ready() -> void:
	GameSettings.apply_difficulty(1, false)
	var original := load(Rifleman.DEFAULT_CONFIG) as EnemyConfig
	var base := original.duplicate() as EnemyConfig
	var a := Rifleman.new()
	add_child(a)
	_check(a, base, 1.0, 1.0, 1.0)
	var local := a.config
	GameSettings.apply_difficulty(2, false)
	_check(a, base, 1.10, 1.15, 1.20)
	var b := Rifleman.new()
	b.config = original
	add_child(b)
	_check(b, base, 1.10, 1.15, 1.20)
	remove_child(b)
	GameSettings.apply_difficulty(0, false)
	_check(a, base, 0.90, 0.75, 0.80)
	_check(b, base, 1.10, 1.15, 1.20)
	add_child(b)
	_check(b, base, 0.90, 0.75, 0.80)
	if a.config != local or b.config == local or original.run_speed != base.run_speed or original.accuracy != base.accuracy:
		printerr("Shared or replaced tuning resource")
		errors += 1
	GameSettings.apply_difficulty(1, false)
	_check(a, base, 1.0, 1.0, 1.0)
	_decisions(a)
	_roles()
	_tactics()
	a.free()
	b.free()
	DailySeed.begin(get_tree())
	GameSettings.apply_difficulty(2, false)
	var daily := Rifleman.new()
	daily.variant = &"heavy"
	add_child(daily)
	var heavy := load("res://game/data/enemies/heavy.tres") as EnemyConfig
	_check(daily, heavy, 1.0, 1.0, 1.0)
	GameSettings.apply_difficulty(0, false)
	_check(daily, heavy, 1.0, 1.0, 1.0)
	DailySeed.clear(get_tree())
	daily.free()
	print("RIFLEMAN DIFFICULTY errors=", errors)
	AudioDirector.quit_game(1 if errors else 0)

func _expect(ok: bool, why: String) -> void:
	if not ok:
		printerr(why)
		errors += 1

func _decisions(enemy: Rifleman) -> void:
	var brain := enemy.brain
	var known := Vector3.FORWARD * 10
	brain.tick(0.01, true, known, 1.0)
	brain.duck(known)
	brain.tick(0.7, true, known, 1.0)
	_expect(not brain.wants_fire(true), "No shots while ducking")
	brain.tick(1.0, true, known, 1.0)
	_expect(brain.wants_fire(true), "Interrupted alert must not block shooting forever")
	brain.apply_order(SquadBoard.Order.FLANK)
	brain.tick(2.0, true, known, 1.0)
	_expect(brain.state == EnemyBrain.State.FLANK, "Visible target should prompt ordered flank")
	var player := Node3D.new()
	player.position = Vector3.RIGHT * 2
	add_child(player)
	enemy._player = player
	enemy.sees_player = false
	brain.tick(0.8, false, player.position, 1.0)
	_expect(enemy._engage(0.01)[1] == known and enemy._rush(0.01)[1] == known, "Lost sight should use last known position")
	enemy.sees_player = true
	brain.tick(0.01, true, player.position, 1.0)
	_expect(not brain.wants_fire(true), "Reacquisition requires time to aim")
	enemy._repos_t = 1.0
	_expect(enemy._flank(0.01)[0].x < 0.0, "A flanker without a route should keep fighting")
	brain.tick(4.0, false, known, 1.0)
	_expect(brain.state == EnemyBrain.State.SEARCH and brain.last_known == player.position, "Abandon stale flank")
	player.free()
	var rusher := EnemyReact.new(load("res://game/data/enemies/rusher.tres") as EnemyConfig)
	rusher.on_hit(35, false, false)
	_expect(not rusher.want_evade(true, 10.0), "No dodge while staggered")
	rusher.tick(1.0)
	_expect(rusher.want_evade(true, 10.0), "Recover dodge after stagger")
	rusher.tick(2.0)
	_expect(not rusher.want_evade(true, 10.0), "Held aim alone should not repeat dodges")
	rusher.want_evade(false, 10.0)
	_expect(rusher.want_evade(true, 10.0), "A new aim should trigger another dodge")

func _roles() -> void:
	var marksman := EnemyBrain.new(load("res://game/data/enemies/marksman.tres") as EnemyConfig, 1)
	var heavy := EnemyBrain.new(load("res://game/data/enemies/heavy.tres") as EnemyConfig, 2)
	var flanker := EnemyBrain.new(load("res://game/data/enemies/flanker.tres") as EnemyConfig, 3)
	_expect(marksman.cover_range_cost(20, 12) < marksman.cover_range_cost(8, 12), "Marksman should make space")
	_expect(heavy.cover_range_cost(7, 7) < heavy.cover_range_cost(14, 7), "Heavy should hold the line")
	_expect(flanker.cover_range_cost(8, 12) < flanker.cover_range_cost(20, 12), "Flanker should keep SMG range")
	flanker.tick(0.01, true, Vector3.ZERO, 1.0)
	flanker.tick(1.0, true, Vector3.ZERO, 1.0)
	flanker.apply_order(SquadBoard.Order.FLANK)
	flanker.tick(1.5, true, Vector3.ZERO, 1.0)
	_expect(flanker.state == EnemyBrain.State.FLANK and not flanker.wants_fire(true), "No shots on the initial dash")
	flanker.tick(flanker.cfg.reaction_max, true, Vector3.ZERO, 1.0)
	_expect(flanker.wants_fire(true), "Flanker should reacquire aim after the dash")

func _tactics() -> void:
	var patrol := SquadBoard.new()
	patrol.report_contact(Vector3(1, 0, -7))
	patrol.update(SquadBoard.CONTACT_MEMORY + 0.1, 100)
	_expect(not patrol.has_contact(), "Stale squad report stayed live")
	var entries := [
		{"id": 1, "role": &"rifleman", "hostile": true, "dist": 12.0, "visible": true, "aggression": 0.5, "mobile": true},
		{"id": 2, "role": &"flanker", "hostile": true, "dist": 16.0, "visible": false, "aggression": 1.0, "mobile": true},
		{"id": 3, "role": &"heavy", "hostile": true, "dist": 10.0, "visible": false, "aggression": 0.0, "mobile": true}]
	var orders := SquadBoard.plan(entries, 1.0, 3)
	_expect(orders[1] == SquadBoard.Order.SUPPRESS and orders[2] == SquadBoard.Order.FLANK, "An occluded heavy stole the firing lane")
	_expect(SquadBoard.choose_lead(entries, orders) == 2, "Flanker failed to take point")
	entries[1].mobile = false
	_expect(SquadBoard.choose_lead(entries, orders, 2) != 2, "Staggered ally kept the advance")
	var brain := EnemyBrain.new(load("res://game/data/enemies/flanker.tres") as EnemyConfig, 13)
	brain.tick(0.01, true, Vector3.ZERO, 1.0)
	brain.tick(1.0, true, Vector3.ZERO, 1.0)
	brain.tick(0.1, false, Vector3(20, 4, 20), 1.0)
	_expect(not brain.ready_to_pursue() and not brain.wants_fire(true), "No pause after sight loss")
	brain.tick(0.9, false, Vector3(15, 8, 15), 1.0)
	_expect(brain.ready_to_pursue() and brain.last_known == Vector3.ZERO, "Unseen position leaked into movement")
	var origin := Vector3(0, 0, 12)
	_expect(not is_finite(brain.angle_cost(origin, Vector3(0, 0, 7), true)), "Direct chase accepted as a flank")
	_expect(brain.angle_cost(origin, Vector3(7, 4, 4), true) < brain.angle_cost(origin, Vector3(7, 0, 4), true),
			"Viable balcony did not improve the angle")
