extends Node3D
## Real training room, target travel, score accounting and reset. Run headless as sw_train.tscn.

func _ready() -> void:
	var failures: Array = preload("res://tests/test_gp_mode_training.gd").new().run()
	get_tree().set_meta(&"training_mode", true)
	var room := preload("res://game/world/test_room.tscn").instantiate()
	add_child(room)
	var tr := room.get_node("TrainingRange") as TrainingRange
	tr.seed_override = 73
	await get_tree().process_frame
	await get_tree().physics_frame
	var initial := tr.targets.map(func(d: TargetDummy): return d._home)
	for seed_value in [73, 42, 1234, 7, 85, 3462]:
		tr.seed_override = seed_value
		tr.reset_round()
		await get_tree().physics_frame
		if tr.targets.size() != 8 or tr._lanes.size() != 8:
			failures.append("Incomplete placement at seed %d" % seed_value)
		if seed_value == 73 and tr.targets.map(func(d: TargetDummy): return d._home) != initial:
			failures.append("Same seed changed the layout")
		for target in tr._lanes:
			if tr._occupied(target, tr._lanes[target]):
				failures.append("Overlapping tracks at seed %d" % seed_value)
	var d := tr.targets[0]
	var ev := get_node("/root/Events")
	ev.shot_fired.emit(null)
	d.damageable.take_damage(5.0, {"player_shot": true})
	d.damageable.take_damage(120.0, {"player_shot": true, "zone": WeaponDef.Zone.HEAD})
	if tr.headshots != 1 or tr.kills != 1 or tr.hits != 1 or tr.streak != 1:
		failures.append("A multi-pellet headshot must score exactly once")
	ev.shot_fired.emit(null)
	await get_tree().process_frame
	await get_tree().process_frame
	if tr.streak != 0 or tr.best_streak != 1 or tr.stats().accuracy != 0.5:
		failures.append("Miss must break the streak without losing the best streak")
	await get_tree().create_timer(3.2).timeout
	if not d.damageable.alive or not d.has_node("Mover"):
		failures.append("Target should respawn with an active mover")
	for failure in failures:
		printerr("FAIL ", failure)
	print("TRAINING ", "PASSED" if failures.is_empty() else "FAILED")
	get_node("/root/AudioDirector").quit_game(0 if failures.is_empty() else 1)
