extends Node
## ADS_TAG selects the capture prefix under _work. Exercise every legal optic and both wall directions.
const PAIRS := [[&"ar", &"pump"], [&"smg", &"ar"], [&"pump", &"revolver"], [&"revolver", &"pump"], [&"sniper", &"revolver"]]

var failures := 0

func _ready() -> void:
	await get_tree().create_timer(0.5).timeout
	get_window().mode = Window.MODE_WINDOWED
	get_window().size = Vector2i(1280, 720)
	var only := OS.get_environment("ADS_ONLY").split(",", false)
	for pair in PAIRS:
		if not only.is_empty() and not (String(pair[0]) in only):
			continue
		Loadout.set_slots(pair[0], pair[1])
		await _round(pair[0])
	print("ADS MATRIX ", "PASSED" if failures == 0 else "FAILED")
	get_node("/root/AudioDirector").quit_game(failures)

func _round(id: StringName) -> void:
	for optic in Loadout.optics_for(id):
		Loadout.set_optic(id, optic)
		var main: Node = (load("res://game/main.tscn") as PackedScene).instantiate()
		add_child(main)
		await get_tree().create_timer(0.5).timeout
		for i in 1:
			await get_tree().process_frame
		var player := main.get_node("Player") as Player
		if OS.get_environment("ADS_DUMP") != "":
			_dump(player.weapon_holder.view, "")
		if OS.get_environment("ADS_DUMP") == "mat":
			for gm in player.weapon_holder.view._gun_mats:
				print("MAT ", gm.get_shader_parameter(&"albedo"), " m=", gm.get_shader_parameter(&"metallic"), " r=", gm.get_shader_parameter(&"roughness"), " alb=", gm.get_shader_parameter(&"use_albedo_tex"), " orm=", gm.get_shader_parameter(&"use_orm_tex"), " split=", gm.get_shader_parameter(&"split_by_metal"), " nrm=", gm.get_shader_parameter(&"use_normal_tex"))
		for hide in OS.get_environment("ADS_HIDE").split(",", false):
			var hn := player.weapon_holder.view._inst.find_child(hide, true, false)
			print("HIDE ", hide, " ", hn)
			if hn != null:
				(hn as Node3D).visible = false
		player.camera_rig.yaw = 0.0
		Input.action_press("ads")
		await get_tree().create_timer(0.8).timeout
		for i in 1:
			await get_tree().process_frame
		await _check(player, "standing")
		for side in [-1, 1]:
			player.global_position = Vector3(-5.2, 3.2, 10.8 if side < 0 else -2.8)
			player.velocity = Vector3(0, 0, side * 6.5)
			player.camera_rig.yaw = 0.0 if side < 0 else PI
			player.camera_rig.pitch = 0.0
			player.locomotion._wall_lock_id = 0
			player.reset_physics_interpolation()
			Input.action_press("move_forward")
			for tick in 45:
				await get_tree().physics_frame
			await _check(player, "left" if side < 0 else "right")
			Input.action_release("move_forward")
			player.global_position = Vector3(0, 0.1, 10)
			player.velocity = Vector3.ZERO
			for tick in 30:
				await get_tree().physics_frame
		Input.action_release("ads")
		main.queue_free()
		await get_tree().process_frame

func _dump(n: Node, ind: String) -> void:
	print("TREE ", ind, n.name, " ", n.get_class(), " vis=", (n as Node3D).visible if n is Node3D else "")
	for c in n.get_children():
		_dump(c, ind + " ")

func _check(player: Player, pose: String) -> void:
	await RenderingServer.frame_post_draw
	var h := player.weapon_holder
	var v := h.view
	var cam := player.camera_rig.camera
	var center := get_viewport().get_visible_rect().size * 0.5
	var err := cam.unproject_position(v._sight_node.global_position).distance_to(center)
	var side := player.locomotion.wall_side()
	var expected := 0 if pose == "standing" else (-1 if pose == "left" else 1)
	var path := "res://_work/%s%s_%s_%s.png" % [OS.get_environment("ADS_TAG"), pose, v.style, v.optic]
	var saved := get_viewport().get_texture().get_image().save_png(path)
	var ray := cam.project_ray_normal(center)
	h._shoot(h.state().def)
	var angle := rad_to_deg(ray.angle_to(h.last_shot.dir))
	if h.state().def.pellets == 1:
		if h.last_spread != 0.0:
			failures += 1
		if not h.last_shot.hit.is_empty():
			var impact: Vector3 = h.last_shot.hit.position - h.last_shot.origin
			angle = maxf(angle, rad_to_deg(ray.angle_to(impact)))
	print("ADS ", v.style, "/", v.optic, " ", pose, " wall=", side, " px=", err, " angle=", angle, " spread=", h.last_spread)
	if saved != OK or err > 0.1 or angle > 0.001 or side != expected or not player.camera_rig.ads:
		failures += 1
