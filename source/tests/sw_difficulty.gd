extends Node

const RULES := preload("res://game/settings/difficulty.gd")
var failures: Array[String] = []

func _check(ok: bool, message: String) -> void:
	if not ok and failures.size() < 5:
		failures.append(message)

func _ready() -> void:
	var health := PlayerHealth.new()
	health.damageable = Damageable.new()
	health.add_child(health.damageable)
	GameSettings.set_value(&"difficulty_damage", 1.5, false)
	GameSettings.set_value(&"difficulty_regen", 0.5, false)
	GameSettings.set_value(&"difficulty_density", 0.5, false)
	add_child(health)
	health.damageable.take_damage(10.0, {})
	_check(health.damageable.health == 85.0, "Damage before first physics tick")
	var mods := RunModifiers.new()
	mods.damage_taken_mult = 0.5
	mods.regen_rate_mult = 1.5
	health.since_damage = 10.0
	health.tick_with(mods, 1.0)
	_check(health.damageable.health == 85.0 and health.damageable.damage_mult == 0.75, "Arena modifiers")
	mods.regen_enabled = true
	health.tick_with(mods, 1.0)
	_check(is_equal_approx(health.damageable.health, 92.5), "Stacked regeneration")
	get_tree().set_meta(DailySeed.META, 1234)
	health.tick_with(RunModifiers.new_neutral(), 0.5)
	_check(health.damageable.health == 97.5 and health.damageable.damage_mult == 1.0, "Daily health")
	_check(RULES.scale(get_tree(), &"density") == 1.0, "Daily density")
	get_tree().remove_meta(DailySeed.META)
	for seed_id in 64:
		for depth in [1, 15, 21, 63, 180]:
			var normal := EncounterPlan.plan(seed_id, depth, depth, 6)
			if normal.tier == 0:
				_check(not normal.kinds.has(&"flanker"), "Early flanker")
			for factor in [0.5, 1.0, 1.5]:
				var whole := EncounterPlan.plan(seed_id, depth, depth, 6, "", factor)
				var a := EncounterPlan.plan(seed_id, depth, depth, 6, "A", factor)
				var b := EncounterPlan.plan(seed_id, depth + 1, depth, 6, "B", factor)
				_check(whole.want == clampi(roundi(normal.want * factor), 1, EncounterPlan.MAX_WANT), "Density or cap")
				_check(a.want + b.want == whole.want and a.bounty_points + b.bounty_points == whole.bounty_points, "Split pressure")
	print("DIFFICULTY ", "PASSED" if failures.is_empty() else failures)
	AudioDirector.quit_game(int(not failures.is_empty()))
