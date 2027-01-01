extends "res://tests/smoke_stairs.gd"
## Combined route test. Keep all three subareas together so the probes cross
## authored boundaries rather than checking each part against an empty neighbour.

var paths: Array[Dictionary] = []
var leaps := 0

func _ready() -> void:
	ChunkMats.warm()
	GameSettings.set_value(&"sprint_toggle", false, false)
	GameSettings.set_value(&"crouch_toggle", false, false)
	player = preload("res://game/player/player.tscn").instantiate() as Player
	add_child(player)
	var room := preload("res://game/world/chunks/works_crossing.tscn").instantiate() as ChunkLvl
	room.build_static()
	var info := room.meta()
	var data := room.make_def(room.chunk_id, info.biome, info.weight, info.tags)
	fails.append_array(room.validate_geometry())
	fails.append_array(preload("res://tests/test_level_routes.gd").check_def(data))
	if not room.skipped_kits.is_empty():
		fails.append("Unplaced props: %s" % [room.skipped_kits])
	if data.entries.size() != 1 or data.exits.size() != 1 or data.entries[0].type != ConnectorDef.DOOR or data.exits[0].type != ConnectorDef.DOOR:
		fails.append("Expected one standard door at each end")
	elif data.entries[0].pos != Vector3.ZERO or data.exits[0].pos != Vector3(20.75, -3, -64):
		fails.append("Shifted door sockets")
	if not data.has_tag("hub") or not data.has_tag("vroute") or room.stair_runs.size() < 6:
		fails.append("Missing upper routes or city stairs")
	add_child(room)
	room.build_dynamic()
	await _wait(5)
	_perimeter()
	for flight: Dictionary in room.stair_runs:
		paths.append(flight)
	_lanes()
	for i in paths.size():
		for reverse: bool in [false, true]:
			await _walk("works_crossing", i, paths[i], reverse, true)
	for side: float in [-1, 1]:
		await _jump_off(side, 4, -24, -3)
		await _jump_off(side, 8, -40, 1.6 if side < 0 else -3.0)
	_release()
	room.free()
	for msg in fails:
		printerr("FAIL ", msg)
	var ok := fails.is_empty() and paths.size() >= 35 and runs == paths.size() * 2 and leaps == 4
	print("CROSSING ", "PASSED" if ok else "FAILED", " walks=", runs, " jumps=", leaps, " issues=", fails.size())
	AudioDirector.quit_game(0 if ok else 1)

func _lane(a: Vector3, b: Vector3, width := 2.4) -> void:
	paths.append({"a": a, "b": b, "width": width})

func _lanes() -> void:
	_lane(Vector3(-1.6, 0, -1.6), Vector3(-1.6, 0, -51), 3.0)
	_lane(Vector3(20.75, -3, -54), Vector3(20.75, -3, -62.4))
	for z: float in [-10, -32, -54]:
		var cross := -55.6 if z == -54 else z  # behind the wagon on the turntable
		_lane(Vector3(-8.5, 0, cross), Vector3(8.5, 0, cross), 5.0)
		for s: float in [-1, 1]:
			_lane(Vector3(17 * s, -3, z), Vector3(10 * s, 0, z), 5.0)
	_lane(Vector3(-8.1, 4, -24), Vector3(8.1, 4, -24))
	_lane(Vector3(-6.5, 4, -40), Vector3(6.5, 4, -40))
	_lane(Vector3(-3.8, 8, -24), Vector3(3.8, 8, -24))
	_lane(Vector3(-8.1, 8, -40), Vector3(8.1, 8, -40))
	_lane(Vector3(0, 8, -24), Vector3(0, 8, -40))
	for s: float in [-1, 1]:
		_lane(Vector3(7.05 * s, 4, -24), Vector3(7.05 * s, 4, -40))
	for z: float in [-10, -24, -54]:
		_lane(Vector3(-18.7, -3, z), Vector3(-28, -3, z))
	_lane(Vector3(-28.5, -3, -7), Vector3(-28.5, -3, -57))
	_lane(Vector3(-18, -3, -7), Vector3(-18, -3, -34))
	_lane(Vector3(20.75, -3, -14), Vector3(20.75, -3, -30))
	# Both ridges have a ramp at either end and a level crossing at the summit.
	for crest in [[26.5, -14.0, -30.0, -1.7], [20.75, -35.0, -49.0, -1.35]]:
		var near_top := Vector3(crest[0], crest[3], crest[1] - 5)
		var far_top := Vector3(crest[0], crest[3], crest[2] + 5)
		_lane(Vector3(crest[0], -3, crest[1]), near_top)
		_lane(Vector3(crest[0], -3, crest[2]), far_top)
		_lane(near_top + Vector3.FORWARD * 0.9, far_top + Vector3.BACK * 0.9)

## A single real jump at walking speed, without a grapple or a second impulse.
func _jump_off(side: float, y: float, z: float, destination: float) -> void:
	_release()
	player.global_position = Vector3(side * 5.8, y + 0.13, z)
	player.velocity = Vector3.ZERO
	player.camera_rig.yaw = -side * PI * 0.5
	player.reset_physics_interpolation()
	await _wait(15)
	Input.action_press("move_forward")
	for tick in 50:
		await get_tree().physics_frame
		if player.global_position.x * side >= 6.85:
			break
	Input.action_press("jump")
	await _wait(3)
	Input.action_release("jump")
	var rose := false
	for tick in 240:
		await get_tree().physics_frame
		var p := player.global_position
		if p.y > y + 0.5:
			rose = true
		if rose and player.is_on_floor():
			if p.x * side >= 11.8 and absf(p.y - destination) < 0.25 and absf(p.z - z) < 0.75:
				leaps += 1
			else:
				fails.append("Unexpected landing from y=%s toward x=%s at %s" % [y, side, p])
			_release()
			return
	fails.append("No jump landing from y=%s toward x=%s" % [y, side])
	_release()

func _perimeter() -> void:
	for s: float in [-1, 1]:
		for height: float in [1.25, 9.5]:
			for k in range(2, 64, 4):
				_boundary(Vector3(33 * s, height, -k), Vector3(30 * s, height, -k))
			for k in range(-30, 31, 4):
				_boundary(Vector3(k + 0.125, height, -32 + s * 33), Vector3(k + 0.125, height, -32 + s * 30))

func _boundary(a: Vector3, b: Vector3) -> void:
	var query := PhysicsRayQueryParameters3D.create(a, b, 1, [player.get_rid()])
	if get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		fails.append("Perimeter opening near %s" % a)
