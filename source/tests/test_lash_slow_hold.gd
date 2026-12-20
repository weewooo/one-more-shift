extends RefCounted
## Real launch, clock, hips and suspend paths without constructing a world.

func run() -> Array:
	var failures: Array = []
	var enemy := Rifleman.new()
	enemy.config = EnemyConfig.new()
	enemy.mode = Rifleman.Mode.RAGDOLL
	var clock := LocalTime.new()
	enemy.local_time = clock
	enemy.add_child(clock)
	var rig := EnemyPhysical.new()
	enemy.physical = rig
	enemy.add_child(rig)
	rig.lt = clock
	rig.cfg = enemy.config
	rig.simulating = true
	var hips := PhysicalBone3D.new()
	rig.add_child(hips)
	rig.bones.append(hips)
	rig.by_name["Hips"] = hips
	var lash := Lash.new()
	var bystander := LocalTime.new()
	var velocity := Vector3(3.0, 2.0, 35.0)
	var tuning := load("res://game/data/default_combat.tres") as CombatTuning
	for source in [&"kick", &"slide_kick", &"hook", &"hazard"]:
		clock.push(source, 0.3, 0.15)
		clock.tick(0.1)
		enemy.launch(velocity, {"tags": ["lash"]})
		rig.begin_reel(velocity, enemy.config.lash_hold_scale, 0.55)
		for step in 4:
			clock.tick(0.1)
			if not clock.is_slowed() or clock.scale > 0.31 or not Launch.lash_velocity(enemy).is_equal_approx(velocity):
				failures.append("Reel lost local slow motion or world velocity after %s" % source)
				break
		rig.end_reel()
		if not Launch.lash_velocity(enemy).is_equal_approx(velocity):
			failures.append("Double-scaled arrival after %s" % source)
		enemy.suspend(tuning.lash_hold_time)
		clock.tick(0.1)
		if not enemy.is_suspended() or clock.has_effect(&"lash_reel") or clock.scale > 0.31:
			failures.append("Reel failed to hand off to suspension")
		clock.tick(tuning.lash_hold_time + 0.2)
		if clock.is_slowed() or not is_equal_approx(clock.scale, 1.0):
			failures.append("Hold outlived its real-time timeout")
	# Input during the last reel tick owns the new flight, even when the
	# original reel timer has time left. Other effects must survive cleanup.
	rig.begin_reel(velocity, 0.2, 0.55)
	clock.tick(0.1)
	clock.push(&"hazard", 0.15, 0.4)
	lash.active.append({"target": enemy, "beam": null, "held": false})
	lash.cancel_pull(enemy)
	enemy.launch(Vector3.LEFT * 12.0, {"tags": ["kick"]})
	if lash.is_pulling(enemy, true) or clock.has_effect(&"lash_reel") or not clock.has_effect(&"hazard"):
		failures.append("Follow-up retained the cable or erased the hazard")
	if not Launch.lash_velocity(enemy).is_equal_approx(Vector3.LEFT * 12.0):
		failures.append("Follow-up impulse overwritten by the old yank")
	clock.tick(1.0)
	if clock.is_slowed() or bystander.is_slowed() or not is_equal_approx(bystander.scale, 1.0):
		failures.append("Follow-up failed to expire locally")
	rig.begin_reel(velocity, 0.2, 0.55)
	lash.active.append({"target": enemy, "beam": null, "held": false})
	lash.interrupt()
	if rig._reeling or clock.is_slowed():
		failures.append("Player interrupt left a live cable")
	lash.free()
	bystander.free()
	enemy.free()
	return failures
