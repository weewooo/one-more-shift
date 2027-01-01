extends Node3D
## godot --headless --audio-driver Dummy --fixed-fps 120 res://tests/qa_dispatch_run.tscn
## One continuous run. Only regenerate() places the player. All further motion
## comes from the real controller, including the return journeys.
var player: Player
var stream: ChunkStreamer
var pane: BreakableGlass
var origin: Vector3
var failures := []
var crossed := []
var loads := 0
var peak_live := 0
var frames: Array[int] = []
var last_us := 0
var running := false
var previous := 0.0

func _ready() -> void:
	GameSettings.set_value(&"sprint_toggle", false, false)
	GameSettings.set_value(&"crouch_toggle", false, false)
	player = preload("res://game/player/player.tscn").instantiate()
	add_child(player)
	stream = ChunkStreamer.new()
	stream.player = player
	add_child(stream)
	if stream.regenerate(42, ["dispatch_sorter", "switchyard", "warehouse_hall"]) < 0:
		_fail("Unable to start route")
		_finish()
		return
	origin = stream.chunk_world_pos(1, Vector3.ZERO)
	for child in stream.live[1]._dyn.get_children():
		if child is BreakableGlass:
			pane = child
	if pane == null:
		_fail("Missing glass")
		_finish()
		return
	stream.chunk_loaded.connect(func(_idx): loads += 1)
	previous = _pos().z
	running = true
	await _run()
	_finish()

func _run() -> void:
	# Leave the original warehouse through its working door. Slide through
	# the open aisle, then walk back down and up the two sluice flights.
	await _go(0, 59, true, true)
	await _go(-9.5, 59)
	await _go(-9.5, 5)
	# Approach the intact glass, walk sideways to the gallery, then cross.
	await _go(0, 5)
	await _go(0, 2)
	await _go(13, 2)
	await _go(13, 5)
	await _go(13, 29.5)
	if pane.broken:
		_fail("Window broke before the detour")
	await _go(7.5, 29.5)
	await _go(7.5, 59)
	if pane.broken:
		_fail("Open gallery requires breaking the glass")
	# The opposite staircase gives enough run-up for a sprint through glass.
	await _go(13, 59)
	await _go(13, 5, true)
	await _go(13, 2)
	await _go(0, 2)
	if not pane.broken or not pane.last_tags.has("sprint"):
		_fail("Sprint did not break the pane")
	await _go(0, 5)
	await _go(0, 26)
	if not failures.is_empty():
		return
	# Grapple the far wall of the next room through the lower aperture.
	var aim := origin + Vector3(0, 5.2, -63.8)
	var dir := (aim - player.camera_rig.camera.global_position).normalized()
	player.camera_rig.yaw = atan2(-dir.x, -dir.z)
	player.camera_rig.pitch = asin(dir.y)
	for i in 4:
		await get_tree().process_frame
	Input.action_press("grapple")
	var attached := false
	for i in 180:
		await get_tree().physics_frame
		if player.grapple.is_attached():
			attached = true
			if not stream.chunk_world_aabb(2).has_point(player.grapple.anchor):
				_fail("Grapple attached to the near wall")
				break
		if _pos().z >= 35:
			break
	Input.action_release("grapple")
	player.camera_rig.pitch = 0.0
	if not attached or _pos().z < 35:
		_fail("Rope failed to pull through the aperture")
	await _go(0, 67, true)

func _pos() -> Vector3:
	var d := player.global_position - origin
	return Vector3(d.x, d.y, -d.z)

func _go(x: float, z: float, sprint := false, slide := false) -> void:
	if not failures.is_empty():
		return
	var goal := Vector2(x, z)
	var best := INF
	var idle := 0
	var reached := false
	Input.action_press("move_forward")
	if sprint:
		Input.action_press("sprint")
	for i in 2400:
		var pos := _pos()
		var delta := goal - Vector2(pos.x, pos.z)
		if delta.length() <= (0.95 if sprint else 0.6):
			reached = true
			break
		if delta.length() < best - 0.1:
			best = delta.length()
			idle = 0
		idle += 1
		if idle > 90 or not failures.is_empty():
			break
		player.camera_rig.yaw = atan2(-delta.x, delta.y)
		if slide and pos.z >= 28 and pos.z < 35:
			Input.action_press("crouch")
		elif slide:
			Input.action_release("crouch")
		await get_tree().physics_frame
	_release()
	if not reached:
		_fail("Blocked en route to %s" % goal)
		return
	for i in 46:
		await get_tree().physics_frame

func _physics_process(_dt: float) -> void:
	if not running or not failures.is_empty():
		return
	var p := _pos()
	if p.y < -4.4 or stream.stats.kills != 0 or player.dead:
		_fail("Fell or died")
	if not stream.live.has(stream.cur) or not stream.chunk_world_aabb(stream.cur).grow(0.7).has_point(player.global_position):
		_fail("Lost active room")
	peak_live = maxi(peak_live, stream.live.size())
	if (previous < 32) != (p.z < 32):
		if not stream.live.has(1) or not stream.live.has(2):
			_fail("Crossed into an unloaded room")
		var lane := roundi(p.x)
		if lane == 0 and crossed.is_empty() and player.locomotion.state != Locomotion.State.SLIDE:
			_fail("First crossing lost slide")
		if crossed.size() == 4 and not player.grapple.is_attached():
			_fail("Lost rope at seam")
		var expected := [Vector2(0, 0), Vector2(-9.5, -4), Vector2(7.5, 4), Vector2(13, 4), Vector2(0, 0)]
		if crossed.size() >= expected.size() or Vector2(p.x, p.y).distance_to(expected[crossed.size()]) > 1.2:
			_fail("Wrong floor or aperture")
		crossed.append(p)
		print("CROSS ", p, " state=", player.locomotion.state, " attached=", player.grapple.is_attached())
	previous = p.z

func _process(_dt: float) -> void:
	if running:
		var now := Time.get_ticks_usec()
		if last_us:
			frames.append(now - last_us)
		last_us = now

func _release() -> void:
	for key in ["move_forward", "sprint", "crouch", "grapple"]:
		Input.action_release(key)

func _fail(reason: String) -> void:
	if failures.is_empty():
		failures.append("%s at %s room %d" % [reason, _pos(), stream.cur])

func _finish() -> void:
	running = false
	_release()
	if crossed.size() != 5 or loads == 0 or peak_live > ChunkStreamer.MAX_LIVE or stream.cur != 3:
		_fail("Incomplete walk or invalid streaming window")
	frames.sort()
	if not frames.is_empty():
		print("frames=", frames.size(), " p99_us=", frames[floori(frames.size() * 0.99)], " peak_us=", frames.back())
	print("DISPATCH ", "PASS" if failures.is_empty() else failures, " loads=", loads, " live=", peak_live,
		" max_step_ms=", stream.max_step_ms, " max_attach_ms=", stream.max_finalize_ms)
	get_node("/root/AudioDirector").quit_game(int(not failures.is_empty()))
