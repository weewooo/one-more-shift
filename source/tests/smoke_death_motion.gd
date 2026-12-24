extends Node
## Headless integration for animated-to-physical transfer, midair death, landing and cleanup.
const U = preload("res://tests/combat_util.gd")
var failures: Array[String] = []

func _ready() -> void:
	var arena := (load("res://game/world/enemy_arena.tscn") as PackedScene).instantiate() as EnemyArena
	arena.spawn_on_start = false
	add_child(arena)
	var enemies: Array[Rifleman] = []
	for role in [&"rifleman", &"heavy", &"flanker"]:
		var enemy := (load("res://game/enemies/rifleman.tscn") as PackedScene).instantiate() as Rifleman
		enemy.variant = role
		enemy.ai_enabled = false
		enemy.position = Vector3(10 + enemies.size() * 3, 0, 5)
		arena.add_child(enemy)
		enemy.config = enemy.config.duplicate()
		enemy.config.corpse_time = 3.2
		enemy.config.corpse_fade = 0.3
		enemies.append(enemy)
	await U.wait(self, 45)
	if not (enemies[1].damageable.max_health > 100 and enemies[2].config.run_speed > enemies[0].config.run_speed):
		failures.append("variant resources")
	# Fix each launch's per-bone spin independently of other RNG consumers.
	seed(350501)
	enemies[1].launch(Vector3(0, 4, 6), {"tags": ["lash"]})
	seed(350502)
	enemies[2].launch(Vector3(0, 4, 6), {"tags": ["kick"]})
	await U.wait(self, 10)
	enemies[1].suspend(1.2)
	await U.wait(self, 12)
	enemies[0].velocity = Vector3.RIGHT * 2.0
	seed(350503)
	for e in enemies:
		var hips := e.physical.by_name["Hips"] as PhysicalBone3D
		var flying := e.physical.simulating
		var before := hips.linear_velocity if e.physical.simulating else e.velocity
		var start := hips.global_position
		e.damageable.take_damage(500, {"dir": Vector3.FORWARD, "impulse": 1.0, "point": e.aim_point()})
		if not e.physical.simulating or e.local_time.has_effect(&"suspend") or hips.global_position.distance_to(start) > 0.05:
			failures.append("%s pose discontinuity" % e.variant)
		# In the air nothing changes. On his feet the hips add their own swing of the gait and the push at the struck part.
		if hips.linear_velocity.distance_to(before) > (0.1 if flying else 1.2) or (not flying and hips.linear_velocity.dot(before) < before.length_squared() * 0.5):
			failures.append("%s lost momentum" % e.variant)
	# Keep the original 300-tick deadline. A short trace distinguishes
	# late landings, sustained slides and one-frame contact impulses.
	await U.wait(self, 270)
	for i in 3:
		await U.wait(self, 10)
		var pelvis := enemies[1].physical.by_name["Hips"] as PhysicalBone3D
		print("heavy tick ", 280+i*10, " lying ", enemies[1].physical.corpse.lying,
			" position ", pelvis.global_position, " velocity ", pelvis.linear_velocity)
	for e in enemies:
		var hips := e.physical.by_name["Hips"] as PhysicalBone3D
		print(e.variant, " hips ", hips.global_position, " speed ", hips.linear_velocity.length())
		if hips.global_position.y < 0.02 or hips.global_position.y > 0.6 or hips.linear_velocity.length() > 0.8:
			failures.append("%s failed to settle" % e.variant)
	await U.wait(self, 150)
	for e in enemies:
		if is_instance_valid(e):
			failures.append("corpse survived fade")
	print("SMOKE DEATH MOTION ", "PASSED" if failures.is_empty() else str(failures))
	get_node("/root/AudioDirector").quit_game(0 if failures.is_empty() else 1)
