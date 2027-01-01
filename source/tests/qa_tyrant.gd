extends Node
## Exercise the same shock and health components as a Calder Freight match.
const Rules := preload("res://game/modes/survival_rules.gd")
const Shock := preload("res://game/modes/survival_shock.gd")
var failures := []
var starts := 0
var ends := 0

func _ready() -> void:
	get_tree().set_meta(&"oms_survival", true)
	ArenaRun.begin(get_tree(), 1)
	get_tree().set_meta(ArenaRun.META, {"seed": 1, "wave": Rules.TUNE.boss_every})
	var arena := preload("res://game/world/enemy_arena.tscn").instantiate() as EnemyArena
	add_child(arena)
	for i in 600:
		await get_tree().physics_frame
		var solo = arena.rogue.solo
		if solo != null and solo.game != null and solo.map != null:
			if solo.map.get_script().resource_path != "res://game/world/zmap/zombie_map.gd":
				failures.append("wrong map")
			else:
				await _check(solo)
			break
	if starts != 3 or ends != 3:
		failures.append("cast signals")
	arena.queue_free()
	await get_tree().process_frame
	ArenaRun.end(get_tree())
	print("TYRANT casts=", starts, " ends=", ends, " failures=", failures)
	AudioDirector.quit_game(0 if failures.is_empty() else 1)

func _check(solo: Node) -> void:
	solo.set_physics_process(false)
	var player: Player = solo.player
	var start: Vector3 = solo.map.to_global(solo.map.layout().spawns[0])
	var origin := start + Vector3.RIGHT * 3.0
	var boss: Rifleman = solo.spawn(Rules.Kind.TYRANT, {"rise":true, "inside":origin, "outside":origin}, 1.0, 0)
	var shock: Shock = solo.shock
	shock.set_physics_process(false)
	boss.set_physics_process(false)
	shock.began.connect(func(_at: Vector3): starts += 1)
	shock.ended.connect(func(): ends += 1)
	for test in ["jump", "cover", "hit"]:
		player.global_position = start + Vector3.UP * 0.1
		player.velocity = Vector3.ZERO
		var wall: StaticBody3D
		if test == "cover":
			wall = StaticBody3D.new()
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(0.2, 3, 3)
			shape.shape = box
			wall.add_child(shape)
			wall.position = start + Vector3(1.5, 1, 0)
			add_child(wall)
		for i in 40:
			await get_tree().physics_frame
		var hp: float = player.health.damageable.health
		shock.cast(origin + Vector3.UP * 0.055)
		var jumped := false
		var crossed := false
		for i in 480:
			await get_tree().physics_frame
			if test == "jump" and not jumped and shock._time >= Rules.TUNE.shock_windup:
				player.velocity.y = player.locomotion.tuning.jump_velocity
				jumped = true
			shock._physics_process(1.0 / Engine.physics_ticks_per_second)
			if i == 0 and (boss.ai_enabled or not shock.warning or not shock.visible):
				failures.append(test + " windup")
			if shock._crossed and not crossed:
				crossed = true
				var above := player.global_position.y - shock.global_position.y > Rules.TUNE.shock_height
				if above != jumped or shock._clear_path(player) == (test == "cover"):
					failures.append(test + " geometry")
			if not shock._casting:
				break
		var damage: float = hp - player.health.damageable.health
		print("TYRANT ", test, " damage=", damage, " crossed=", crossed)
		if not crossed or not is_equal_approx(damage, Rules.TUNE.shock_damage if test == "hit" else 0.0):
			failures.append(test + " damage")
		if not boss.ai_enabled or shock.visible or shock.warning or shock._casting or shock._cooldown <= 0:
			failures.append(test + " recovery")
		if wall != null:
			wall.free()
