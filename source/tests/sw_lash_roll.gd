extends Node
## A real Player on a floor with one solid wall. Run headless at 120 Hz.
const U := preload("res://tests/combat_util.gd")
var failures := 0

func _check(condition: bool, what: String) -> void:
	if not condition:
		printerr("ROLL FAIL ", what)
		failures += 1

func _box(center: Vector3, size: Vector3) -> void:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	wall.add_child(shape)
	wall.position = center
	add_child(wall)

func _press() -> void:
	Input.action_press("combat_roll")
	await U.wait(self, 2)
	Input.action_release("combat_roll")

func _ready() -> void:
	_box(Vector3(0, -0.5, 0), Vector3(30, 1, 30))
	_box(Vector3(2, 1.5, 0), Vector3(0.2, 3, 7))
	Loadout.reset(false)
	Loadout.set_slots(&"revolver", &"ar")
	var pl := preload("res://game/player/player.tscn").instantiate() as Player
	pl.position.y = 0.1
	add_child(pl)
	await U.wait(self, 40)
	var loco := pl.locomotion
	var holder := pl.weapon_holder
	var gun := holder.state()
	var second := holder.states[1]
	var rig := pl.camera_rig
	gun.mag = 1
	gun.reserve = 9
	second.mag = 0
	second.reserve = 3
	var initial := holder.total_ammo()
	_check(holder._start_reload(), "Reload did not start")
	gun.tick(gun.reload_total * 0.7)
	_check(gun.reloading and gun.cancel_gain() > 0, "Expected a partially inserted reload")
	gun.cooldown = 0.3
	await _press()
	_check(loco.is_rolling() and loco.state == Locomotion.State.ROLL, "Missing roll start")
	_check(gun.mag == gun.mag_cap() and gun.reserve == 10 - gun.mag, "Reserve transfer incorrect")
	_check(not gun.reloading and gun.reload_left == 0.0 and holder._rl_times.is_empty(), "Stale reload")
	_check(gun.cooldown > 0.0 and holder.total_ammo() == initial, "Shot timing or ammo conservation")
	holder._swap(1)
	await _press()
	Input.action_press("grapple")
	await U.wait(self, 18)
	Input.action_release("grapple")
	_check(not pl.grapple.is_active() and second.mag == 0, "Rope or second refill during roll")
	_check(rig._roll_dip > 0.1 and absf(rig._roll_total) < deg_to_rad(12.0), "Camera dip/tilt")
	var pause_pos := pl.global_position
	var pause_cd := loco.roll_cooldown
	get_tree().paused = true
	await U.wait(self, 4)
	get_tree().paused = false
	_check(pl.global_position == pause_pos and loco.roll_cooldown == pause_cd, "Pause advanced roll")
	var hp := pl.health.damageable
	var health := hp.health
	hp.take_damage(5.0)
	_check(hp.health < health, "Invulnerability during roll")
	# Resuming the paused tree can skip the current physics dispatch.
	# Count simulated time from the actual cooldown, excluding paused frames.
	for frame in 29:
		if not loco.is_rolling():
			break
		await U.wait(self, 1)
	print("ROLL forward=", pl.global_position, " cd=", loco.roll_cooldown, " total=", holder.total_ammo())
	_check(not loco.is_rolling() and absf(pl.position.z + 4.5) < 0.02 and pl.is_on_floor(), "Roll travel or duration")
	_check(absf(loco.roll_cooldown - (6.0 - 47.0 / 120.0)) < 0.0001, "Six-second cooldown")
	pl.reset_traversal()
	await _press()
	_check(not loco.is_rolling() and second.mag == 0, "Teleport or swap bypassed cooldown")
	await U.wait(self, 679)
	_check(loco.roll_cooldown == 0.0 and gun.mag == gun.mag_cap() and holder.total_ammo() == initial, "Delayed reload or cooldown")
	GameSettings.set_value(&"motion_scale", 0.0, false)
	U.place(pl, Vector3(0, 0.1, 0))
	await U.wait(self, 20)
	_check(holder._start_reload(), "Second magazine reload")
	Input.action_press("move_right")
	await _press()
	Input.action_release("move_right")
	_check(loco.is_rolling() and second.mag == 3 and second.reserve == 0 and not second.reloading, "Low reserve roll")
	_check(holder.total_ammo() == initial, "Ammo created in second slot")
	await U.wait(self, 25)
	print("ROLL wall=", pl.global_position, " mag=", second.mag, " reserve=", second.reserve)
	_check(pl.position.x > 1.4 and pl.position.x <= 1.56 and not loco.is_rolling(), "Solid wall bypassed")
	_check(is_zero_approx(rig._roll_total) and absf(rig.position.y - loco.eye_height) < 0.01, "Motion reduction")
	loco.roll_cooldown = 0.0
	U.place(pl, Vector3(0, 1.5, 0))
	await U.wait(self, 3)
	await _press()
	_check(not loco.is_rolling() and loco.roll_cooldown == 0.0, "Air roll consumed cooldown")
	await U.wait(self, 60)
	U.aim(pl, Vector3(2, 1.7, 0))
	Input.action_press("grapple")
	await U.wait(self, 4)
	await _press()
	_check(pl.grapple.is_active() and not loco.is_rolling(), "Attached roll")
	Input.action_release("grapple")
	pl.reset_traversal()
	U.place(pl, Vector3(0, 0.1, 0))
	rig.yaw = 0.0
	await U.wait(self, 15)
	Input.action_press("crouch")
	pl.velocity = Vector3.FORWARD * 11.0
	await U.wait(self, 3)
	await _press()
	_check(loco.is_sliding() and not loco.is_rolling(), "Slide roll")
	Input.action_release("crouch")
	pl.reset_traversal()
	await U.wait(self, 4)
	await _press()
	_check(loco.is_rolling() and second.mag == 3 and second.reserve == 0, "No-reserve dodge")
	pl.health.auto_restart = false
	hp.take_damage(9999.0)
	_check(pl.dead and not loco.is_rolling(), "Death left a live roll")
	print("SW-ROLL ", "PASSED" if failures == 0 else "FAILED", " ", failures)
	AudioDirector.quit_game(failures)
