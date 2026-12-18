extends RefCounted
## Daily runs use a common ruleset. Custom values stay saved for the next regular run.
static func scale(tree: SceneTree, key: StringName) -> float:
	if tree == null or tree.has_meta(DailySeed.META):
		return 1.0
	var settings := tree.root.get_node_or_null("GameSettings")
	if settings == null:
		return 1.0
	return float(settings.get_value(StringName("difficulty_" + String(key))))

## Apply from the original tuning so repeated preset changes never compound.
static func tune_enemy(config: EnemyConfig, base: EnemyConfig, speed: float, accuracy: float, aggression: float) -> void:
	config.walk_speed = base.walk_speed * speed
	config.run_speed = base.run_speed * speed
	config.strafe_speed = base.strafe_speed * speed
	config.accuracy = clampf(base.accuracy * accuracy, 0.0, 1.0)
	config.aggression = clampf(base.aggression * aggression, 0.0, 1.0)
	config.burst_pause_min = base.burst_pause_min / aggression
	config.burst_pause_max = base.burst_pause_max / aggression
	config.reposition_interval = base.reposition_interval / aggression
