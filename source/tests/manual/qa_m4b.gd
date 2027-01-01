extends Node
## QA-M4b capture (GUI via bg.ps1): res://tests/manual/qa_m4b.tscn -- stage=arena|train
## arena: enemy readability at 10/25/40 m next to dark crates + revolver/pump reload + kick. train: lash flail on a dummy.
var player: Player
var rig: CameraRig
var root_node: Node

func _arg(key: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key + "="):
			return a.get_slice("=", 1)
	return def

func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _shot(nm: String) -> void:
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://docs/reports/qa-shots/")
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png("%sm4b_%s.png" % [dir, nm])
	print("QA SHOT ", nm)

func _aim(p: Vector3) -> void:
	var cam := player.global_position + Vector3(0, player.locomotion.eye_height, 0)
	var d := (p - cam).normalized()
	rig.yaw = atan2(-d.x, -d.z)
	rig.pitch = asin(clampf(d.y, -0.999, 0.999))
	await _wait(2)

func _place(p: Vector3) -> void:
	player.global_position = p
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	await _wait(8)

func _tap(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	Input.parse_input_event(e)
	await _wait(2)
	var r := InputEventAction.new()
	r.action = action
	r.pressed = false
	Input.parse_input_event(r)

func _ready() -> void:
	if _arg("stage", "arena") == "train":
		await _train()
	else:
		await _arena()
	get_tree().quit()

func _arena() -> void:
	root_node = (load("res://game/world/enemy_arena.tscn") as PackedScene).instantiate()
	add_child(root_node)
	await _wait(120)
	player = root_node.get_node("Player") as Player
	rig = player.camera_rig
	get_tree().call_group(&"enemy", &"queue_free")
	await _wait(5)
	# reloads: revolver then pump, shots mid-animation
	player.weapon_holder.state().mag = 1
	await _place(Vector3(0, 0.1, 12))
	await _aim(Vector3(0, 1.5, -20))
	await _tap("reload")
	await _wait(22)
	await _shot("revolver_reload_a")
	await _wait(25)
	await _shot("revolver_reload_b")
	await _wait(120)
	await _tap("weapon_next")
	await _wait(90)
	player.weapon_holder.state().mag = 1
	await _tap("reload")
	await _wait(25)
	await _shot("pump_reload_a")
	await _wait(30)
	await _shot("pump_reload_b")
	await _wait(150)
	# enemies at 10 / 25 / 40 m along -Z, one beside a dark crate each
	var xs := [-3.0, 0.0, 3.0]
	var dist := [10.0, 25.0, 40.0]
	var list: Array = []
	for i in 3:
		var m := Marker3D.new()
		root_node.add_child(m)
		m.global_position = Vector3(xs[i] * 0.0 + 0.0, 0.1, 12.0 - dist[i]) if false else Vector3(xs[i], 0.1, 12.0 - dist[i])
		var e: Node3D = root_node.spawn_at(m)
		list.append(e)
	await _wait(40)
	for e in list:
		e.process_mode = Node.PROCESS_MODE_DISABLED
	await _aim(Vector3(0, 1.3, -14))
	await _shot("enemies_10_25_40")
	for i in 3:
		await _aim(list[i].global_position + Vector3(0, 1.2, 0))
		await _shot("enemy_%dm" % int(dist[i]))
	# kick a crate-like prop: kick with a dummy-free swing
	await _place(Vector3(0, 0.1, 12))
	await _aim(Vector3(0, 0.6, 9))
	await _tap("kick")
	await _wait(6)
	await _shot("kick_a")
	await _wait(8)
	await _shot("kick_b")

func _train() -> void:
	root_node = (load("res://game/main.tscn") as PackedScene).instantiate()
	add_child(root_node)
	await _wait(60)
	player = root_node.get_node("Player") as Player
	rig = player.camera_rig
	var d := root_node.get_node("TestRoom/Dummy1") as TargetDummy
	for i in 20:
		if d.mode == TargetDummy.Mode.STAND:
			break
		await get_tree().create_timer(0.5).timeout
	await _place(Vector3(2, 0.1, 0))
	await _aim(d.aim_point())
	player.lash.cooldown = 0.0
	player.lash.try_fire()
	for k in 4:
		await _wait(18)
		await _shot("lash_%d" % k)
