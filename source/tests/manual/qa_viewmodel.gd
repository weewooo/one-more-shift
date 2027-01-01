extends Node
## QA GUI capture of the weapon viewmodels (not headless): tools\run.ps1 res://tests/manual/qa_viewmodel.tscn
## Writes docs/reports/qa-shots/vm_revolver_hip.png, vm_revolver_ads.png, vm_pump_hip.png, vm_pump_ads.png and reload frames to user://.

var player: Player
var rig: CameraRig

func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _shot(n: String, to_docs := true) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := ProjectSettings.globalize_path("res://docs/reports/qa-shots/%s.png" % n) if to_docs else "user://%s.png" % n
	img.save_png(path)
	print("VM SHOT ", n, " ", img.get_size())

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
	var h := player.weapon_holder
	var dummy := main.get_node("TestRoom/Dummy1") as TargetDummy
	player.global_position = Vector3(2, 0.1, 9)
	player.reset_physics_interpolation()
	await _wait(10)
	await _aim_at(dummy.global_position + Vector3(0, 1.4, 0))
	await _wait(30)
	await _shot("vm_revolver_hip")
	Input.action_press("ads")
	await _wait(40)
	await _shot("vm_revolver_ads")
	Input.action_release("ads")
	await _wait(30)
	# reload phases
	h.states[0].mag = 1
	h._start_reload()
	for k in [0.3, 0.6, 1.0, 1.4, 1.9]:
		await get_tree().create_timer(k - (h.state().def.reload_time - h.state().reload_left)).timeout
		await _shot("vm_revolver_reload_%d" % int(k * 10), false)
	await get_tree().create_timer(1.0).timeout
	# fire frame
	h._swap(1)
	await _wait(40)
	await _shot("vm_pump_hip")
	Input.action_press("ads")
	await _wait(40)
	await _shot("vm_pump_ads")
	Input.action_release("ads")
	await _wait(30)
	h._fire_buffer = 0.3; h._try_fire()
	for i in 4:
		await get_tree().process_frame
	await _shot("vm_pump_fire", false)
	await get_tree().create_timer(0.38).timeout
	await _shot("vm_pump_rack", false)
	get_tree().quit(0)
