extends Node
## GUI-only visual check (not headless): .\tools\bg.ps1 res://tests/manual/shot_viewmodel.tscn
## Saves user://vm_open.png (open room) and user://vm_wall.png (nose against a wall: viewmodel must not clip).

func _ready() -> void:
	var main: Node = (load("res://game/main.tscn") as PackedScene).instantiate()
	add_child(main)
	for i in 40:
		await get_tree().process_frame
	var player := main.get_node("Player") as Player
	var rig := player.camera_rig
	rig.yaw = 0.0
	await _shot("vm_open")
	player.global_position = Vector3(0, 0.1, 19.62)
	rig.yaw = PI   # facing +z, the south wall
	for i in 40:
		await get_tree().process_frame
	await _shot("vm_wall")
	var h := player.weapon_holder
	h.view.on_fire()
	for i in 3:
		await get_tree().process_frame
	await _shot("vm_fire")
	# hitmarker + dummy stagger: head shot on Dummy0
	player.global_position = Vector3(-4, 0.1, 5)
	await get_tree().physics_frame
	var dummy := main.get_node("TestRoom/Dummy1") as TargetDummy
	player.global_position = Vector3(2, 0.1, 5)
	await get_tree().physics_frame
	await get_tree().process_frame
	await get_tree().process_frame
	var from: Vector3 = rig.camera.global_position
	var dd := (dummy.global_position + Vector3(0, 0.9, 0) - from).normalized()
	rig.yaw = atan2(-dd.x, -dd.z)
	rig.pitch = asin(dd.y)
	rig._process(0.016)
	h._shoot(h.state().def)
	for i in 6:
		await get_tree().process_frame
	await _shot("vm_hit")
	get_tree().quit(0)

func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://%s.png" % n)
