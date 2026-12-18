extends Node
## Headless integration: Q pulls real ragdolls, then F connects without moving or aiming again.
const U = preload("res://tests/combat_util.gd")

func _ready() -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80, 1, 80)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	add_child(floor_body)
	var player := (load("res://game/player/player.tscn") as PackedScene).instantiate() as Player
	player.position.y = 0.1
	add_child(player)
	await U.wait(self, 45)
	var ok := true
	for scene in [preload("res://game/world/dummy.tscn"), preload("res://game/enemies/rifleman.tscn")]:
		for distance in [5, 16, 32]:
			for delay in [-1, 0, 130]:
				# Previous impacts must not move the firing line for the next distance.
				U.place(player, Vector3(0, 0.1, 0))
				player.lash.cooldown = 0.0
				player.kick.cooldown = 0.0
				var target := scene.instantiate() as Node3D
				if target is Rifleman:
					target.ai_enabled = false
				target.position.z = -distance
				add_child(target)
				await U.wait(self, 25)
				ok = await _pull(player, target, delay) and ok
				target.queue_free()
				await U.wait(self, 70)
	print("SMOKE LASH MOTION ", "PASSED" if ok else "FAILED")
	get_node("/root/AudioDirector").quit_game(0 if ok else 1)

func _pull(player: Player, target: Node3D, delay: int) -> bool:
	U.aim(player, Launch.point_of(target))
	var cam := player.camera_rig.camera
	if player.kick.targets_in_cone(cam.global_position, -cam.global_basis.z).has(target):
		return false
	if not player.lash.try_fire():
		return false
	for i in 75:
		await U.wait(self, 1)
		if delay < 0 and player.kick.targets_in_cone(cam.global_position, -cam.global_basis.z).has(target):
			break
		if target.is_suspended():
			break
	var arrival := Launch.point_of(target)
	await U.wait(self, maxi(0, delay))
	var drift := Launch.point_of(target) - arrival
	var ahead := player.global_position.z - Launch.point_of(target).z
	var held: bool = target.is_suspended()
	var hit := player.kick.try_kick()
	await U.wait(self, 20)
	print(target.name, " delay ", delay, " drift ", drift, " ahead ", ahead, " hit ", hit)
	if delay > 0 and (drift.y < 0.15 or drift.z < 0.25 or ahead < 1.0):
		return false
	return held == (delay >= 0) and hit and not target.is_suspended() and target.launch_tags.has("kick")
