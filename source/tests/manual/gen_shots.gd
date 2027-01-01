extends Node
## GUI capture of the endless world (run via tools\bg.ps1): res://tests/manual/gen_shots.tscn -- <out_dir>
var world: Node3D
var st: ChunkStreamer

func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _ready() -> void:
	var out := "res://docs/reports/qa-shots"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	var wanted := [&"street_segment", &"warehouse_hall"]
	var chosen := 1
	for s in range(1, 400):
		var g := ChunkGenerator.new(s)
		g.ensure_depth(12)
		var ids: Array = g.placed.map(func(p: ChunkGenerator.Placed) -> StringName: return p.def.id)
		if wanted.all(func(w: StringName) -> bool: return ids.has(w)):
			chosen = s
			break
	world = (load("res://game/world/gen/endless_rooms.tscn") as PackedScene).instantiate() as Node3D
	world.enemies = true
	world.seed_override = chosen
	add_child(world)
	st = world.streamer
	world.player.health.auto_restart = false
	print("GEN SHOTS seed ", chosen)
	st.gen.ensure_depth(16)
	await _wait(30)
	var n := 0
	for w in wanted:
		var idx := -1
		for i in st.gen.placed.size():
			if (st.gen.placed[i] as ChunkGenerator.Placed).def.id == w:
				idx = i
				break
		st.cur = idx
		for k in 60:
			if st.live.has(idx):
				break
			var best := -1
			for li in st.live:
				if best < 0 or (st.gen.placed[li] as ChunkGenerator.Placed).depth > (st.gen.placed[best] as ChunkGenerator.Placed).depth:
					best = li
			var bp := st.gen.placed[best] as ChunkGenerator.Placed
			world.player.global_position = bp.entry_world(0)["pos"] - st.offset + Vector3(0, 0.3, 0) + GenMath.rot(Vector3(0, 0, -1), bp.q) * 1.0
			world.player.velocity = Vector3.ZERO
			world.player.reset_physics_interpolation()
			await _wait(25)
		var p := st.gen.placed[idx] as ChunkGenerator.Placed
		var fwd := GenMath.rot(Vector3(0, 0, -1), p.q)
		var e: Dictionary = p.entry_world(0)
		world.player.global_position = e["pos"] - st.offset + Vector3(0, 0.2, 0) + fwd * 2.5
		world.player.velocity = Vector3.ZERO
		world.player.reset_physics_interpolation()
		world.player.get_node("CameraRig").yaw = atan2(-fwd.x, -fwd.z)
		world.player.get_node("CameraRig").pitch = 0.05
		await _wait(200)
		var best_e: Node3D = null
		for en in get_tree().get_nodes_in_group(&"enemy"):
			if en is Node3D and not en.is_dead() and (best_e == null or en.global_position.distance_to(world.player.global_position) < best_e.global_position.distance_to(world.player.global_position)):
				best_e = en
		if best_e != null:
			var dv: Vector3 = (best_e.global_position + Vector3(0, 1.2, 0)) - (world.player.global_position + Vector3(0, 1.6, 0))
			world.player.get_node("CameraRig").yaw = atan2(-dv.x, -dv.z)
			world.player.get_node("CameraRig").pitch = asin(clampf(dv.normalized().y, -0.9, 0.9))
			await _wait(20)
		print("enemies alive ", get_tree().get_nodes_in_group(&"enemy").size(), " nearest ", best_e.global_position.distance_to(world.player.global_position) if best_e else -1.0)
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		n += 1
		var path := ProjectSettings.globalize_path(out) + "/gen_fight_%d_%s.png" % [n, w]
		img.save_png(path)
		print("pos ", world.player.global_position, " cur ", st.cur, " kills ", st.stats["kills"], " live ", st.live.keys(), " chunk aabb ", st.chunk_world_aabb(idx))
		print("GEN SHOT ", path, " ", img.get_size(), " chunk ", idx, " live ", st.live.size())
	get_tree().quit(0)
