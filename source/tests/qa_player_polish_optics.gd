extends Node
## Compares the physical optic on the loaded weapon and its actual reticle pixels in the firing range.

func _ready() -> void:
	var failures := 0
	Loadout.reset(false)
	for id in [&"ar", &"smg", &"sniper", &"revolver"]:
		Loadout.set_slots(id, &"pump")
		Loadout.set_optic(id, &"red_dot")
		var main := (load("res://game/main.tscn") as PackedScene).instantiate()
		add_child(main)
		var pl := main.get_node("Player") as Player
		pl.global_position = Vector3(2, 0.1, 9)
		pl.camera_rig.yaw = 0.0
		pl.camera_rig.pitch = deg_to_rad(-2.0)
		var view := pl.weapon_holder.view
		var dot := view.model.find_child("RedDot", true, false) as Node3D
		if dot == null:
			dot = view.model.find_child("RedDotSight", true, false) as Node3D
		print(id, " dot ", dot.position if dot else "none", " sight ", view.sight_local())
		if id in [&"ar", &"smg"]:
			var iron := view.model.find_child("SightPoint", true, false) as Node3D
			if dot == null or view.sight_local().y <= view.to_local(iron.global_position).y:
				printerr("OPTICS FAIL reticle behind iron sight ", id)
				failures += 1
		for pose in ["hip", "ads"]:
			if pose == "ads":
				Input.action_press("ads")
			for i in 80:
				await get_tree().process_frame
			if DisplayServer.get_name() == "headless":
				continue
			await RenderingServer.frame_post_draw
			var image := get_viewport().get_texture().get_image()
			var prefix := OS.get_environment("PICKUP_SHOT")
			if not prefix.is_empty() and image.save_jpg("%s_%s_%s.jpg" % [prefix, id, pose], 0.95) != OK:
				failures += 1
			if pose == "ads":
				var mid := image.get_size() / 2
				var visible := false
				for y in range(mid.y - 3, mid.y + 4):
					for x in range(mid.x - 3, mid.x + 4):
						var c := image.get_pixel(x, y)
						visible = visible or (c.r > 0.6 and c.r > c.g * 1.35 and c.r > c.b * 1.35)
				if not visible:
					printerr("OPTICS FAIL no red reticle near center ", id, " center ", image.get_pixelv(mid))
					failures += 1
		var press := InputEventAction.new()
		press.action = &"fire"
		press.pressed = true
		pl.weapon_holder._unhandled_input(press)
		var shot := pl.weapon_holder.last_shot
		if shot.is_empty() or shot["hit"].is_empty():
			printerr("OPTICS FAIL no recorded impact ", id)
			failures += 1
		else:
			var offset: Vector3 = shot["hit"]["position"] - shot["origin"]
			var error := rad_to_deg(offset.angle_to(shot["dir"]))
			print(id, " impact error ", error)
			if error > 0.1:
				printerr("OPTICS FAIL aim error ", id)
				failures += 1
		Input.action_release("ads")
		main.queue_free()
		await get_tree().process_frame
	print("OPTICS ", failures, " failures")
	get_tree().quit(0 if failures == 0 else 1)
