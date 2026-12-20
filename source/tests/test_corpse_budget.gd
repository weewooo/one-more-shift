extends RefCounted

func run() -> Array:
	var failures: Array = []
	var oldest := EnemyPhysical.new()
	var newest := EnemyPhysical.new()
	var cfg := EnemyConfig.new()
	cfg.max_active_corpses = 1
	for body in [oldest, newest]:
		body.cfg = cfg
		body.allow_settle = false
		var bone := PhysicalBone3D.new()
		bone.collision_layer = EnemyPhysical.CORPSE_LAYER
		body.add_child(bone)
		body.bones.append(bone)
		body.wake_corpse()
	if oldest._budget_corpse(cfg.corpse_sleep_delay, oldest.bones[0]):
		failures.append("airborne corpse slept")
	oldest.floor_near = true
	newest.floor_near = true
	if not oldest._budget_corpse(0.01, oldest.bones[0]) or newest._budget_corpse(2.0, newest.bones[0]):
		failures.append("oldest supported body should sleep first")
	if oldest.bones[0].collision_layer != EnemyPhysical.CORPSE_LAYER:
		failures.append("sleep disabled weapon hits")
	oldest.wake_corpse()
	if oldest.corpse_sleeping or not newest._budget_corpse(0.01, newest.bones[0]):
		failures.append("shot must wake the older body and transfer priority")
	cfg.max_active_corpses = 0
	if oldest._budget_corpse(0.01, oldest.bones[0]):
		failures.append("shot response cut short")
	if not oldest._budget_corpse(cfg.corpse_sleep_delay, oldest.bones[0]):
		failures.append("zero budget ignored")
	for body in [oldest, newest]:
		body.stop()
		body.free()
	return failures
