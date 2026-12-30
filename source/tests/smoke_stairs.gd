extends Node3D
## Stair walk smoke (headless, real player physics): for every stair flight in every chunk the player sprints straight up and
## straight down the flight (also walking, and up from a run-in with a jump-free approach). Fails if the player ever ends up more
## than 0.4 m below the flight's collision surface, below the lower end, or does not reach the far end region.
## godot --headless --path . res://tests/smoke_stairs.tscn     (-- --part=0/4 walks only every fourth flight, counted over all rooms)

var fails: Array = []
var player: Player
var runs := 0

func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _release() -> void:
	for a in ["move_forward", "move_back", "sprint", "crouch", "jump", "move_left", "move_right"]:
		Input.action_release(a)

func _ready() -> void:
	GameSettings.set_value(&"sprint_toggle", false, false)
	GameSettings.set_value(&"crouch_toggle", false, false)
	player = (load("res://game/player/player.tscn") as PackedScene).instantiate() as Player
	add_child(player)
	await _wait(5)
	var part := 0
	var parts := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			part = int(a.get_slice("=", 1).get_slice("/", 0))
			parts = maxi(1, int(a.get_slice("/", 1)))
	# --only=id,id walks these rooms alone, --full builds the hazards and moving parts too: their railings can stand in a flight.
	var only := PackedStringArray()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.get_slice("=", 1).split(",", false)
	var full := "--full" in OS.get_cmdline_user_args()
	var flight := 0
	for def in ChunkLibrary.all():
		if not only.is_empty() and not String(def.id) in only:
			continue
		var n := (load(ChunkLibrary.scene_path(def.id)) as PackedScene).instantiate() as ChunkBase
		n.build_static()
		if n.stair_runs.is_empty():
			n.free()
			continue
		add_child(n)
		if full:
			n.build_dynamic()
		await _wait(2)
		var i := 0
		for r in n.stair_runs:
			flight += 1
			if (flight - 1) % parts != part:
				i += 1
				continue
			for down in [false, true]:
				for sprint in [true, false]:
					await _walk(String(def.id), i, r, down, sprint)
			i += 1
		remove_child(n)
		n.free()
	_release()
	if fails.is_empty():
		print("STAIRS PASSED (%d walks)" % runs)
		get_node("/root/AudioDirector").quit_game(0)
	else:
		for m in fails:
			printerr("FAIL " + m)
		print("STAIRS FAILED (%d of %d walks)" % [fails.size(), runs])
		get_node("/root/AudioDirector").quit_game(1)

## Height of the flight's walkable surface at horizontal position p (chunk space = world space here).
func _surface(r: Dictionary, p: Vector3) -> float:
	var a: Vector3 = r["a"]
	var b: Vector3 = r["b"]
	var run := Vector2(b.x - a.x, b.z - a.z)
	var t := clampf(Vector2(p.x - a.x, p.z - a.z).dot(run) / run.length_squared(), 0.0, 1.0)
	return lerpf(a.y, b.y, t)

func _walk(id: String, i: int, r: Dictionary, down: bool, sprint: bool) -> void:
	runs += 1
	var a: Vector3 = r["a"]
	var b: Vector3 = r["b"]
	var start := b if down else a
	var goal := a if down else b
	var d := Vector3(goal.x - start.x, 0, goal.z - start.z)
	var len_ := d.length()
	d /= len_
	_release()
	# up: start 2 m before the first step on the floor; down: start 1.2 m back on the top landing
	var p0 := start - d * 1.2 + Vector3(0, 0.15, 0)
	var q := PhysicsRayQueryParameters3D.create(p0 + Vector3(0, 0.3, 0), p0 - Vector3(0, 0.5, 0), 1)
	if get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		p0 = start + d * 0.3 + Vector3(0, 0.15 + (b.y - a.y) / len_ * 0.3 * (-1.0 if down else 1.0), 0)   # no landing: start on the flight
	player.global_position = p0
	player.velocity = Vector3.ZERO
	player.camera_rig.yaw = atan2(-d.x, -d.z)
	player.reset_physics_interpolation()
	await _wait(10)
	Input.action_press("move_forward")
	if sprint:
		Input.action_press("sprint")
	var worst := 0.0
	var reached := false
	var ticks := int((len_ + 4.0) / (4.0 if not sprint else 6.0) * 120.0) + 120
	var tag := "%s stair %d %s %s" % [id, i, "down" if down else "up", "sprint" if sprint else "walk"]
	for k in ticks:
		await get_tree().physics_frame
		var p := player.global_position
		var along := Vector3(p.x - start.x, 0, p.z - start.z).dot(d)
		var lat := absf(Vector3(p.x - start.x, 0, p.z - start.z).dot(d.cross(Vector3.UP)))
		if along > 0.3 and along < len_ - 0.3 and lat < float(r["width"]) * 0.5 - 0.2:
			worst = minf(worst, p.y - _surface(r, p))
		if along >= len_ - 0.2:
			reached = true
		if p.y < minf(a.y, b.y) - 1.5:
			fails.append("%s: fell below the flight (y %.2f at %s)" % [tag, p.y, p])
			_release()
			return
		if reached and k > 30:
			break
	_release()
	if worst < -0.4:
		fails.append("%s: sank %.2f m under the stair surface" % [tag, -worst])
	if not reached:
		fails.append("%s: did not reach the end (at %s, %.1f of %.1f m)" % [tag, player.global_position,
			Vector3(player.global_position.x - start.x, 0, player.global_position.z - start.z).dot(d), len_])
