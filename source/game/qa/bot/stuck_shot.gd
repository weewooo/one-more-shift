extends Node
## Screenshot of a bot stuck spot (non-headless, via tools\bg.ps1). Args after `--`: --seed=N --idx=<chunk idx> --pos=x,y,z (generation space) --yaw=<rad> --out=<png>
## Walks the chunk chain 0..idx by teleporting to each entrance so the streamer loads it, then places the camera 2.5 m behind the stuck point.
var player: Player

func _arg(key: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key + "="):
			return a.get_slice("=", 1)
	return def

func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _ready() -> void:
	var endless := (load("res://game/world/gen/endless.tscn") as PackedScene).instantiate()
	endless.set("seed_override", int(_arg("--seed", "7")))
	add_child(endless)
	await _wait(60)
	player = endless.player as Player
	var s: ChunkStreamer = endless.streamer
	var idx := int(_arg("--idx", "0"))
	for i in range(1, idx + 1):
		if i >= s.gen.placed.size():
			break
		var p := s.gen.placed[i] as ChunkGenerator.Placed
		var e: ConnectorDef = p.def.entries[0]
		player.global_position = s.chunk_world_pos(i, e.pos) + Vector3(0, 0.3, 0)
		player.velocity = Vector3.ZERO
		await _wait(50)
	var c := _arg("--pos", "0,0,0").split(",")
	var pos := Vector3(float(c[0]), float(c[1]), float(c[2])) - s.offset
	var yaw := float(_arg("--yaw", "0"))
	var back := Vector3(sin(yaw), 0, cos(yaw)) * 2.5
	player.global_position = pos + back + Vector3(0, 0.2, 0)
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	player.camera_rig.yaw = yaw
	player.camera_rig.pitch = -0.1
	await _wait(60)
	await RenderingServer.frame_post_draw
	var out := _arg("--out", "user://stuck.png")
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	var img := get_viewport().get_texture().get_image()
	img.resize(1280, 720, Image.INTERPOLATE_BILINEAR)
	img.save_jpg(out, 0.88)
	print("STUCK SHOT ", out, " chunk ", s.gen.placed[mini(idx, s.gen.placed.size() - 1)].def.id)
	get_tree().quit()
