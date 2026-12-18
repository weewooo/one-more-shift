extends Node3D
## Enemy route smoke. Use the same flights as smoke_stairs, then cross every branch in each room.
## godot --headless --audio-driver Dummy --fixed-fps 120 --path . res://tests/sw_nav.tscn
const ROOMS := ["atrium_rise", "atrium_hall", "atrium_sink", "street_courtyard",
	"split_fork_up", "split_fork_down", "split_merge_up", "split_merge_down"]

var runs := 0
var failures := 0

func _ready() -> void:
	ChunkMats.warm()
	for id in ROOMS:
		var chunk := (load(ChunkLibrary.scene_path(id)) as PackedScene).instantiate() as ChunkBase
		chunk.build_static()
		var meta := chunk.meta()
		var def := chunk.make_def(id, meta.biome, meta.weight, meta.tags)
		ChunkLibrary.bake_nav(def)
		var region := NavigationRegion3D.new()
		region.navigation_mesh = def.nav_mesh
		chunk.add_child(region)
		add_child(chunk)
		NavigationServer3D.map_force_update(get_world_3d().navigation_map)
		await get_tree().physics_frame
		for i in chunk.stair_runs.size():
			var flight: Dictionary = chunk.stair_runs[i]
			var a: Vector3 = flight.a
			var b: Vector3 = flight.b
			var offset := (b - a).slide(Vector3.UP).normalized() * 0.9
			await _walk("%s stair %d A-B" % [id, i], a - offset, b + offset, flight.width)
			await _walk("%s stair %d B-A" % [id, i], b + offset, a - offset, flight.width)
		for entry: ConnectorDef in def.entries:
			for exit_: ConnectorDef in def.exits:
				var a := entry.pos - entry.facing * 1.5
				var b := exit_.pos - exit_.facing * 1.5
				await _walk(id + " branch", a, b)
				await _walk(id + " reverse", b, a)
		chunk.free()
		await get_tree().physics_frame
	await get_tree().process_frame
	print("NAVIGATION: %d failures in %d routes" % [failures, runs])
	AudioDirector.quit_game(1 if failures or runs < 100 else 0)

func _walk(label_: String, start: Vector3, goal: Vector3, stair_width := 0.0) -> void:
	runs += 1
	var enemy := Rifleman.new()
	enemy.position = start + Vector3.UP * 0.1
	add_child(enemy)
	# Exercise real search movement and wall recovery. Extend only the investigation time for long branches.
	enemy.brain.hear(goal, false)
	enemy.brain.state_timer = 46.0
	var last := start
	var hz := Engine.physics_ticks_per_second
	for tick in 45 * hz:
		await get_tree().physics_frame
		var p := enemy.global_position
		# A different flight does not count as a successful traversal.
		if stair_width > 0.0 and Geometry3D.get_closest_point_to_segment(p, start, goal).distance_to(p) > stair_width * 0.5:
			break
		if p.distance_to(goal) <= enemy.nav.target_desired_distance + 0.1 and enemy.is_on_floor():
			enemy.free()
			return
		if (tick + 1) % (2 * hz) == 0:
			if p.distance_to(last) < 0.3:
				break
			last = p
	print("NAV FAIL %s: %s to %s stopped %s next %s final %s" % [label_, start, goal,
			enemy.global_position, enemy.nav.get_next_path_position(), enemy.nav.get_final_position()])
	failures += 1
	enemy.free()
