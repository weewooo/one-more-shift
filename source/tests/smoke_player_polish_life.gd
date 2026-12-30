extends Node
## Damage, interruption and look-device transitions in the real player scene.

var failures: Array[String] = []

func _check(condition: bool, what: String) -> void:
	if not condition:
		failures.append(what)

func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _ready() -> void:
	var main := (load("res://game/main.tscn") as PackedScene).instantiate()
	add_child(main)
	var pl := main.get_node("Player") as Player
	var rig := pl.camera_rig
	var hp := pl.health.damageable
	var tuning := pl.health.tuning
	pl.health.auto_restart = false
	pl.global_position = Vector3(0, 0.1, 15)
	GameSettings.set_value(&"aim_assist_pad", true, false)
	GameSettings.set_value(&"aim_assist_strength", 1.0, false)
	await _wait(20)
	var dummy := main.get_node("TestRoom/Dummy1") as TargetDummy
	var dir := (dummy.global_position + Vector3.UP * 0.9 - rig.camera.global_position).normalized()
	rig.pad_look = true
	rig.yaw = atan2(-dir.x, -dir.z) + deg_to_rad(1.8)
	rig.pitch = asin(dir.y)
	var idle_yaw := rig.yaw
	await _wait(30)
	_check(is_equal_approx(rig.yaw, idle_yaw), "idle stick steered the player's view")
	Input.action_press("look_right", 0.65)
	await _wait(6)
	Input.action_release("look_right")
	_check(not is_equal_approx(rig.yaw, idle_yaw), "active stick has no look input")
	for i in 8:
		rig.hit_flinch(tuning.flinch_ref_damage, {"origin": rig.global_position + rig.global_basis.x}, tuning)
	_check(absf(rig._flinch.y) <= deg_to_rad(tuning.flinch_max_deg) + 0.00001, "simultaneous hits exceeded flinch cap")
	hp.take_damage(hp.max_health * 0.3)
	var throws: Array = []
	pl.grenade.thrown.connect(func() -> void: throws.append(true))
	var wounded := hp.health
	_check(pl.grenade.try_throw(), "throw failed while injured")
	_check(not pl.grenade.try_throw() and throws.size() == 1, "duplicate grenade during cooldown")
	await _wait(4)
	_check(pl.grenade.projectile != null and hp.health == wounded, "throw healed player or lost grenade")
	hp.take_damage(1.0)
	_check(pl.grenade.projectile != null, "normal damage cancelled the throw")
	hp.take_damage(9999.0)
	_check(pl.dead and rig.is_dying() and pl.grenade.projectile == null, "death left the grenade active")
	_check(not pl.grenade.try_throw(), "dead player threw grenade")
	var entry_pitch := rig.pitch
	rig.death_pace = 1.0               # the stop moment holds the fall at first (fx/juice_stop.gd), here only the curve counts
	for i in 15:
		rig._death_step(tuning.death_cam_time / 30.0, 1.7)
	var roll_30 := rig._roll_fx
	rig.end_death()
	_check(is_equal_approx(entry_pitch, rig.pitch) and is_zero_approx(rig._roll_fx), "death camera leaked into revival")
	rig.start_death(tuning)
	for i in 60:
		rig._death_step(tuning.death_cam_time / 120.0, 1.7)
	_check(absf(absf(roll_30) - absf(rig._roll_fx)) < 0.001, "death roll varies with frame rate")
	hp.reset()
	hp.take_damage(hp.max_health * 0.4)
	var injured := hp.health
	await _wait(7)
	_check(not pl.dead and not rig.is_dying(), "in-place respawn failed")
	_check(is_equal_approx(hp.health, injured) and not pl.grenade.is_ready(), "revival healed player or cleared cooldown")
	_check(pl.grenade.projectile == null and not pl.grenade.try_throw(), "revival reused an active grenade")
	hp.reset()
	pl.grenade.reset()
	_check(pl.grenade.try_throw() and throws.size() == 2, "fresh charge unusable at full health")
	pl.grenade.interrupt()
	_check(pl.grenade.projectile == null and not pl.grenade.is_ready(), "room interrupt refunded the charge")
	for what in failures:
		printerr("PLAYER LIFE FAIL ", what)
	if failures.is_empty():
		print("SMOKE PLAYER LIFE PASSED")
	get_node("/root/AudioDirector").quit_game(0 if failures.is_empty() else 1)
