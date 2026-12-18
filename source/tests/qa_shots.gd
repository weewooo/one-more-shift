extends Node
## QA GUI visual capture (not headless): godot --path . res://tests/qa_shots.tscn
## Saves user://qa_hud.png, qa_ads.png, qa_grapple.png, qa_wallrun.png at the real window resolution.

var player: Player
var rig: CameraRig

func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("user://qa_%s.png" % n)
	print("QA SHOT ", n, " ", img.get_size(), " window ", DisplayServer.window_get_size())

func _aim_at(p: Vector3) -> void:
	var cam_pos := player.global_position + Vector3(0.0, player.locomotion.eye_height, 0.0)
	var d := (p - cam_pos).normalized()
	rig.yaw = atan2(-d.x, -d.z)
	rig.pitch = asin(clampf(d.y, -0.999, 0.999))
	await get_tree().process_frame
	await get_tree().process_frame

func _ready() -> void:
	var main: Node = (load("res://game/main.tscn") as PackedScene).instantiate()
	add_child(main)
	await _wait(60)
	player = main.get_node("Player") as Player
	rig = player.camera_rig
	await _shot("hud")
	# ADS on a dummy
	var dummy := main.get_node("TestRoom/Dummy1") as TargetDummy
	player.global_position = Vector3(2, 0.1, 9)
	player.reset_physics_interpolation()
	await _wait(10)
	await _aim_at(dummy.global_position + Vector3(0, 1.4, 0))
	Input.action_press("ads")
	await _wait(40)
	await _shot("ads")
	Input.action_release("ads")
	await _wait(20)
	# grapple rope to the beam
	player.global_position = Vector3(3, 0.1, 6)
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	await _wait(10)
	await _aim_at(Vector3(3, 10.7, 0))
	Input.action_press("grapple")
	var n := 0
	while not player.grapple.is_attached() and n < 120:
		await _wait(1)
		n += 1
	await _wait(25)
	await _shot("grapple")
	Input.action_release("grapple")
	await _wait(40)
	# wallrun tilt
	player.global_position = Vector3(-5.2, 3.2, 10.8)
	player.velocity = Vector3(0, 0, -6.5)
	rig.yaw = 0.0
	rig.pitch = -0.05
	player.reset_physics_interpolation()
	Input.action_press("move_forward")
	Input.action_press("sprint")
	var k := 0
	while player.locomotion.state != Locomotion.State.WALLRUN and k < 60:
		await _wait(1)
		k += 1
	await _wait(15)
	print("QA wallrun state ", player.locomotion.state, " roll ", player.locomotion.roll_target)
	await _shot("wallrun")
	Input.action_release("move_forward")
	Input.action_release("sprint")
	get_tree().quit(0)
