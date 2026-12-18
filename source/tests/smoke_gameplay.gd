extends Node
## Integration smoke (headless, real physics): godot --headless --path . res://tests/smoke_gameplay.tscn
## Not auto-discovered by run_tests.gd (name does not start with test_).

const U := preload("res://tests/combat_util.gd")
var fails: Array = []

func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)

func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _ready() -> void:
	var main: Node = (load("res://game/main.tscn") as PackedScene).instantiate()
	add_child(main)
	await _wait(30)
	GameSettings.set_value(&"sprint_toggle", false, false)   # smoke drives hold-style actions
	GameSettings.set_value(&"crouch_toggle", false, false)
	GameSettings.set_value(&"auto_sprint", false, false)   # hermetic: a saved auto_sprint=true would make "walk" a sprint
	await _wait(2)   # ToggleState reads auto_sprint in _process
	var player := main.get_node("Player") as Player
	var rig := player.camera_rig
	_check(player.is_on_floor(), "player not on floor after settle")
	# walk vs sprint
	Input.action_press("move_forward")
	var p0 := player.global_position
	await _wait(120)
	var walk := p0.distance_to(player.global_position)
	Input.action_press("sprint")
	p0 = player.global_position
	await _wait(120)
	var sprint := p0.distance_to(player.global_position)
	Input.action_release("sprint")
	Input.action_release("move_forward")
	print("walk 1s: %.2f m, sprint 1s: %.2f m" % [walk, sprint])
	_check(sprint > walk * 1.3, "sprint not faster than walk")
	# jump
	await _wait(60)
	Input.action_press("jump")
	var peak := player.global_position.y
	for i in 60:
		await get_tree().physics_frame
		peak = maxf(peak, player.global_position.y)
	Input.action_release("jump")
	_check(peak > 0.5, "jump too low: %.2f" % peak)
	# crouch shrinks capsule
	Input.action_press("crouch")
	await _wait(60)
	var cap := (player.get_node("CollisionShape3D") as CollisionShape3D).shape as CapsuleShape3D
	_check(cap.height < 1.3, "crouch did not shrink capsule")
	Input.action_release("crouch")
	await _wait(60)
	_check(cap.height > 1.7, "did not stand up again")
	# head shot on a dummy: aim from camera at head, call the weapon directly
	var room := main.get_node("TestRoom")
	var dummy := room.get_node("Dummy0") as TargetDummy
	U.place(player, Vector3(-4, 0.1, 5))
	await _wait(10)
	U.aim(player, dummy.global_position + Vector3(0, 1.72, 0))
	var holder := rig.get_node("Camera3D/WeaponHolder") as WeaponHolder
	await U.weapon_ready(self, holder)
	holder._shoot(holder.state().def)
	await _wait(2)
	_check(not dummy.damageable.alive, "head shot did not kill dummy (health %.0f)" % dummy.damageable.health)
	await _wait(400)
	_check(dummy.damageable.alive, "dummy did not respawn after 3 s")
	# body shot on dummy1 must not kill
	var dummy1 := room.get_node("Dummy1") as TargetDummy
	U.place(player, Vector3(2, 0.1, 5))
	await _wait(10)
	U.aim(player, dummy1.global_position + Vector3(0, 0.9, 0))
	await U.weapon_ready(self, holder)
	holder._shoot(holder.state().def)
	await _wait(2)
	_check(dummy1.damageable.alive and dummy1.damageable.health < 100.0, "body shot result wrong (health %.0f)" % dummy1.damageable.health)
	if fails.is_empty():
		print("SMOKE PASSED")
		get_node("/root/AudioDirector").quit_game(0)
	else:
		for m in fails:
			printerr("SMOKE FAIL " + m)
		get_node("/root/AudioDirector").quit_game(1)
