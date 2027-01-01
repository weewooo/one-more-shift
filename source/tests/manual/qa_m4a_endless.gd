extends Node
## QA-M4a Endless capture (non-headless via tools\bg.ps1): res://tests/manual/qa_m4a_endless.tscn -- --seed=N
## Teleports the player through generated chunks and saves docs/reports/qa-shots/m4a_<name>.png.
var player: Player
var rig: CameraRig
var endless: Node

func _wait(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _shot(nm: String) -> void:
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://docs/reports/qa-shots/")
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png("%s%s_%s.png" % [dir, _arg("--prefix", "m4a"), nm])
	print("QA SHOT ", nm)

func _visit(idx: int, tag: String) -> void:
	var s: ChunkStreamer = endless.streamer
	var p := s.gen.placed[idx] as ChunkGenerator.Placed
	var e: ConnectorDef = p.def.entries[0]
	var pos := s.chunk_world_pos(idx, e.pos) + Vector3(0, 0.2, 0)
	var fwd := GenMath.rot(-e.facing, p.q)
	print("QA visit ", idx, " ", p.def.id, " ", pos, " enemies ", get_tree().get_nodes_in_group(&"enemy").size())
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	rig.yaw = atan2(-fwd.x, -fwd.z)
	rig.pitch = 0.0
	await _wait(100)
	print("QA   after 100f enemies ", get_tree().get_nodes_in_group(&"enemy").size())
	await _shot("%s_%s_a" % [tag, p.def.id])
	await _wait(120)
	await _shot("%s_%s_b" % [tag, p.def.id])

func _ready() -> void:
	endless = (load("res://game/world/gen/endless_rooms.tscn") as PackedScene).instantiate()
	add_child(endless)
	await _wait(120)
	player = endless.player as Player
	rig = player.camera_rig
	var s: ChunkStreamer = endless.streamer
	var need := PackedStringArray(String(_arg("--ids", "street_segment,shaft_up,shaft_top,warehouse_hall")).split(","))
	var picks: Array = []
	var best_sd := 1
	var best_n := -1
	for sd in range(1, 600):
		var g := ChunkGenerator.new(sd, ChunkLibrary.all())
		g.generate_chunks(7)
		var n := 0
		for id in need:
			for i in range(1, mini(g.placed.size(), 7)):
				if String((g.placed[i] as ChunkGenerator.Placed).def.id) == id:
					n += 1
					break
		if n > best_n:
			best_n = n
			best_sd = sd
		if n == need.size():
			break
	s.regenerate(best_sd)
	print("QA seed ", best_sd, " matched ", best_n)
	for sd in [best_sd]:
		picks.clear()
		for id in need:
			for i in range(1, mini(s.gen.placed.size(), 7)):
				if String((s.gen.placed[i] as ChunkGenerator.Placed).def.id) == id:
					picks.append(i)
					break
		if picks.size() == need.size():
			print("QA seed ", sd)
			break
	await _wait(120)
	if _arg("--perf", "0") == "1":
		Input.action_press("fire")
		var k := 0
		while true:
			var i: int = picks[k % picks.size()]
			var p := s.gen.placed[i] as ChunkGenerator.Placed
			var e: ConnectorDef = p.def.entries[0]
			player.global_position = s.chunk_world_pos(i, e.pos) + Vector3(0, 0.2, 0)
			player.velocity = Vector3.ZERO
			rig.yaw += 0.7
			k += 1
			await _wait(240)
	for i in picks:
		await _visit(i, "c%d" % i)
	get_tree().quit()

func _arg(key: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key + "="):
			return a.get_slice("=", 1)
	return def
