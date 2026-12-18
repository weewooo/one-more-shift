extends Node

func _ready() -> void:
	var tag := OS.get_environment("GP24_TAG")
	var original := Loadout.slots()
	var out := ProjectSettings.globalize_path("res://docs/reports/GP-2.4/")
	for id in [&"ar", &"smg", &"pump"]:
		Loadout.set_slots(id, &"revolver")
		var optic := Loadout.optic_of(id)
		Loadout.set_optic(id, &"iron")
		var main := (load("res://game/main.tscn") as PackedScene).instantiate()
		add_child(main)
		var player := main.get_node("Player") as Player
		player.global_position = Vector3(2, 0.1, 9)
		player.camera_rig.yaw = 0.0
		player.camera_rig.pitch = deg_to_rad(-2.0)
		for mode in ["hip", "ads"]:
			if mode == "ads":
				Input.action_press("ads")
			for i in 60:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var image := get_viewport().get_texture().get_image()
			var path := out + "gp24b_%s_%s_%s.jpg" % [tag, id, mode]
			var err := image.save_jpg(path, 0.95)
			print(path, " ", image.get_size(), " ", error_string(err))
		Input.action_release("ads")
		main.queue_free()
		await get_tree().process_frame
		Loadout.set_optic(id, optic)
	Loadout.set_slots(original[0], original[1])
	get_tree().quit()
