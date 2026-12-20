extends RefCounted

func run() -> Array:
	var failures: Array = []
	var enemy := Rifleman.new()
	enemy.config = EnemyConfig.new()
	enemy.physical = EnemyPhysical.new()
	enemy.damageable = Damageable.new()
	enemy.add_child(enemy.physical)
	enemy.add_child(enemy.damageable)
	var bone := PhysicalBone3D.new()
	enemy.physical.add_child(bone)
	enemy.physical.bones.append(bone)
	bone.set_meta(&"hazard_target", enemy)
	var struck := {}
	var gun := load("res://game/data/weapons/pump.tres") as WeaponDef
	EnemyPhysical.hit_corpse(bone, {}, Vector3.RIGHT, gun, struck)
	if not struck.is_empty():
		failures.append("Living enemies must use normal damage resolution")
	enemy.damageable.take_damage(999.0)
	bone.collision_layer = EnemyPhysical.CORPSE_LAYER
	if bone.collision_layer == 0 or bone.collision_layer & (1 | 2 | 4 | 8 | 16):
		failures.append("Corpse layer must be separate from movement and aim targets")
	struck[enemy] = 1
	EnemyPhysical.hit_corpse(bone, {}, Vector3.RIGHT, gun, struck)
	if struck[enemy] != 1 or enemy.damageable.alive:
		failures.append("Repeated pellets must never resolve a second corpse hit")
	enemy._tick_corpse(enemy.config.corpse_time)
	if bone.collision_layer != 0:
		failures.append("Fading bones must not block shots")
	enemy.free()
	return failures
