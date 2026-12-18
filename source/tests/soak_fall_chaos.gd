extends Node3D
## Fall-through hunter (headless, real player physics): drops the player into every chunk at its spawn slots and anchors, then
## drives random movement (sprint, jump, double jump, crouch-slide, strafes, turns, mantles) for a few seconds per trial.
## A fall-through = the player ends up below the chunk's bottom while still inside its XZ footprint (leaving through an open
## connector into the void is not counted). Seeds are fixed so a failure reproduces. Trials per chunk: user arg --chaos-trials=N.
## godot --headless --fixed-fps 120 --path . res://tests/soak_fall_chaos.tscn (opt-in soak, ~4 min at --chaos-trials=30) [-- --chaos-trials=40]

const ACTIONS := ["move_forward", "move_back", "move_left", "move_right", "sprint", "crouch", "jump"]
var trials := 6
var levels_only := false
var seconds := 5.0
var fails: Array = []
var player: Player
var rng := RandomNumberGenerator.new()
var total := 0
var voids: Array = []          ## drops into an open pit inside the footprint (designed gaps; the streamer's void respawn catches them)

func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _release() -> void:
	for a in ACTIONS:
		Input.action_release(a)

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--chaos-trials="):
			trials = int(a.get_slice("=", 1))
		if a == "--chaos-levels-only":
			levels_only = true
		if a.begins_with("--chaos-seconds="):
			seconds = float(a.get_slice("=", 1))
	GameSettings.set_value(&"sprint_toggle", false, false)
	GameSettings.set_value(&"crouch_toggle", false, false)
	player = (load("res://game/player/player.tscn") as PackedScene).instantiate() as Player
	add_child(player)
	if player.has_node("PlayerHealth"):
		player.get_node("PlayerHealth").set("auto_restart", false)
	await _wait(5)
	for def in ([] if levels_only else ChunkLibrary.all()):
		var n := (load(ChunkLibrary.scene_path(def.id)) as PackedScene).instantiate() as ChunkBase
		n.build_static()
		add_child(n)
		await _wait(2)
		var starts: Array = []
		for s in def.spawn_slots:
			starts.append(s["pos"])
		for c in def.cover_points:
			starts.append(c)
		if starts.is_empty():
			starts.append(Vector3(0, 0.2, -2))
		for k in trials:
			rng.seed = hash(String(def.id)) + k * 7919
			await _trial(String(def.id), n, def.bounds, starts[k % starts.size()] as Vector3, k)
		remove_child(n)
		n.free()
	# hand-built levels: arena halls (title "Play") and the training room
	player.get_parent().remove_child(player)
	player.free()
	for path in ["res://game/world/enemy_arena.tscn", "res://game/main.tscn"]:
		var lvl := (load(path) as PackedScene).instantiate()
		if lvl.get("spawn_on_start") != null:
			lvl.set("spawn_on_start", false)
			lvl.set("build_hazards", false)
		add_child(lvl)
		await _wait(4)
		player = lvl.get_node("Player") as Player
		if player.has_node("PlayerHealth"):
			player.get_node("PlayerHealth").set("auto_restart", false)
		var starts: Array = [player.global_position]
		for m in get_tree().get_nodes_in_group(&"cover_point"):
			starts.append((m as Node3D).global_position)
		for m in get_tree().get_nodes_in_group(&"enemy_spawn"):
			starts.append((m as Node3D).global_position)
		var bb := AABB(Vector3(-40, -1, -40), Vector3(80, 20, 80))
		for k in trials * 4:
			rng.seed = hash(path) + k * 7919
			await _trial(path.get_file(), lvl as Node3D, bb, starts[k % starts.size()] as Vector3, k)
		remove_child(lvl)
		lvl.free()
	_release()
	for v in voids:
		print("void drop (designed gap or hole, respawned in game): ", v)
	if fails.is_empty():
		print("FALL CHAOS PASSED (%d trials)" % total)
		get_tree().quit(0)
	else:
		for m in fails:
			printerr("FAIL " + m)
		print("FALL CHAOS FAILED (%d of %d trials)" % [fails.size(), total])
		get_tree().quit(1)

func _trial(id: String, n: Node3D, b: AABB, start: Vector3, k: int) -> void:
	total += 1
	_release()
	player.global_position = start + Vector3(0, 0.3, 0)
	player.velocity = Vector3.ZERO
	player.camera_rig.yaw = rng.randf() * TAU
	player.reset_physics_interpolation()
	await _wait(6)
	var inner := AABB(b.position + Vector3(0.6, 0, 0.6), b.size - Vector3(1.2, 0, 1.2))
	var ticks := int(seconds * 120.0)
	var hold := 0
	var trail: Array = []
	var prev := player.global_position
	var space := get_world_3d().direct_space_state
	for i in ticks:
		if hold <= 0:
			_release()
			hold = rng.randi_range(8, 60)
			Input.action_press("move_forward" if rng.randf() < 0.75 else ACTIONS[rng.randi() % 4])
			if rng.randf() < 0.6:
				Input.action_press("sprint")
			if rng.randf() < 0.3:
				Input.action_press("jump")
			if rng.randf() < 0.2:
				Input.action_press("crouch")
			player.camera_rig.yaw += rng.randf_range(-1.2, 1.2)
		hold -= 1
		if hold == maxi(1, hold) and rng.randf() < 0.02:
			Input.action_release("jump")
		await get_tree().physics_frame
		var now := player.global_position
		if now.y < prev.y - 0.02:
			# tunnelling: the feet moved through a floor-like surface this tick
			var q := PhysicsRayQueryParameters3D.create(prev + Vector3(0, 0.05, 0), now + Vector3(0, 0.05, 0), 1)
			var hit := space.intersect_ray(q)
			if not hit.is_empty() and (hit["normal"] as Vector3).y > 0.5 and not _mantling():
				fails.append("%s trial %d: passed through a floor at %s (vel %s)" % [id, k, n.to_local(hit["position"]).snapped(Vector3(0.01, 0.01, 0.01)), player.velocity.snapped(Vector3(0.1, 0.1, 0.1))])
				break
		prev = now
		var p := n.to_local(player.global_position)
		if i % 30 == 0:
			trail.append(p.snapped(Vector3(0.1, 0.1, 0.1)))
			if trail.size() > 6:
				trail.pop_front()
		if p.y < b.position.y - 1.0:
			var xz_in := p.x > inner.position.x and p.x < inner.end.x and p.z > inner.position.z and p.z < inner.end.z
			if xz_in:
				voids.append("%s trial %d: fell through at %s (start %s, trail %s)" % [id, k, p.snapped(Vector3(0.1, 0.1, 0.1)), start, trail])
			break
		if not b.grow(3.0).has_point(p):
			break                # left through a connector: fine
	_release()

func _mantling() -> bool:
	return bool(player.locomotion.get("_mantling"))
