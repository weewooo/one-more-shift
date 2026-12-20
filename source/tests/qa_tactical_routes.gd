extends Node3D
## Standalone tactical integration. Static room geometry, no player damage or animation.
## Run headless at --fixed-fps 30 with --audio-driver Dummy. Pass -- --room=ID to isolate a room.
const Cover = preload("res://game/enemies/cover_plan.gd")
var running := 0
var failed := 0
var checked := 0
var routes := 0
var flanks := 0
var peeks := 0
var map: RID
var stride := 45

func _ready() -> void:
	map = get_world_3d().navigation_map
	NavigationServer3D.map_set_use_async_iterations(map, false)
	ChunkMats.warm()
	var filter := ""
	for arg in OS.get_cmdline_user_args():
		if arg == "--one-step":
			stride = 1
		if arg.begins_with("--room="):
			filter = arg.trim_prefix("--room=")
	for batch in range(0, ChunkLibrary.IDS.size(), 6):
		for i in range(batch, mini(batch + 6, ChunkLibrary.IDS.size())):
			var id := ChunkLibrary.IDS[i]
			if filter.is_empty() or String(id) in filter.split(","):
				_room(id, i % 6)
		while running > 0:
			await get_tree().physics_frame
		await get_tree().physics_frame
	print("TACTICAL rooms=", checked, " traversals=", routes, " flanks=", flanks, " peeks=", peeks, " failed=", failed)
	AudioDirector.quit_game(int(checked == 0 or failed > 0))

func _room(id: StringName, column: int) -> void:
	running += 1
	checked += 1
	var room := ChunkLibrary.build_node(load(ChunkLibrary.scene_path(id)))
	var meta := room.meta()
	var data := room.make_def(id, meta.biome, meta.weight, meta.tags)
	ChunkLibrary.bake_nav(data)
	var region := NavigationRegion3D.new()
	region.navigation_mesh = data.nav_mesh
	room.add_child(region)
	var base := Vector3(column * 176, 0, 0)
	room.position = base
	add_child(room)
	var target := Node3D.new()
	room.add_child(target)
	var e := Rifleman.new()
	e.variant = &"flanker"
	room.add_child(e)
	e._player = target
	e.set_physics_process(false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	NavigationServer3D.map_force_update(map)
	var doors: Array[Vector3] = []
	var traversed := 0
	var starts: Array[Vector3] = []
	if id == &"start_room":
		starts.append(base + ChunkStreamer.START_LOCAL.slide(Vector3.UP))
	for entry: ConnectorDef in data.entries:
		starts.append(base + entry.pos - entry.facing * 1.5)
	for start in starts:
		doors.append(start)
		for exit_: ConnectorDef in data.exits:
			var finish := base + exit_.pos - exit_.facing * 1.5
			doors.append(finish)
			if await _walk(e, id, start, finish, "route"):
				traversed += 1
				routes += 1
			else:
				failed += 1
	var points := doors.duplicate()
	for slot in data.spawn_slots:
		points.append(base + slot.pos)
	for cover: Vector3 in data.cover_points:
		points.append(base + cover)
	var usable: Array[Vector3] = []
	var levels := {}
	for p: Vector3 in points:
		var near := NavigationServer3D.map_get_closest_point(map, p)
		if near.distance_to(p) > 0.9 or not Cover._floor(e, p):
			continue
		var path := NavigationServer3D.map_get_path(map, doors[0], p, true)
		if path.is_empty() or path[-1].distance_to(p) > 0.9:
			continue
		if not usable.has(p):
			usable.append(p)
			levels[roundi(p.y)] = true
	var angles := []
	var protected := []
	for floor_y: int in levels:
		var done := false
		for a in usable:
			if roundi(a.y) != floor_y:
				continue
			for b in usable:
				var dist := a.distance_to(b)
				if dist < 4.0 or dist > 21.0 or not e.los(a + Vector3.UP * 1.5, b + Vector3.UP * 1.55):
					continue
				e.global_position = a + Vector3.UP * 0.05
				target.global_position = b
				e.brain.last_known = b
				e.brain._go(EnemyBrain.State.FLANK)
				e.sees_player = true
				e._choose_angle(true)
				if not e._has_spot:
					continue
				var dest := e._spot
				if await _walk(e, id, a, dest, "flank"):
					flanks += 1
					angles.append("%s>%s" % [floor_y, roundi(dest.y)])
				else:
					failed += 1
				done = true
				break
			if done:
				break
		for c: Vector3 in data.cover_points:
			var hide := base + c
			if roundi(hide.y) != floor_y or not usable.has(hide):
				continue
			for b in usable:
				if b.distance_to(hide) < 4 or b.distance_to(hide) > e.config.fire_range:
					continue
				var aim := b + Vector3.UP * 1.55
				if Cover.shields(e, hide, aim) and not Cover.exit_step(e, hide, aim).is_zero_approx():
					if not await _peek(e, hide, b):
						print("TACTICAL FAIL ", id, " cover ", hide-base, " target ", b-base)
						failed += 1
						break
					protected.append(floor_y)
					peeks += 1
					break
			if protected.has(floor_y):
				break
	if angles.is_empty() or traversed == 0:
		print("TACTICAL FAIL ", id, " missing traversal or flank")
		failed += 1
	print("TACTICAL ", id, " routes=", traversed, " reachable=", usable.size(), "/", points.size(), " levels=", levels.keys(), " flank=", angles, " cover=", protected)
	room.free()
	running -= 1

func _walk(e: Rifleman, id: StringName, a: Vector3, b: Vector3, kind: String) -> bool:
	e.global_position = a + Vector3.UP * 0.05
	e._hv = Vector3.ZERO
	e._vy = 0.0
	e._dodge_t = 0.0
	e._blocked_time = 0.0
	e.nav.target_position = b
	var last := a
	var hz := Engine.physics_ticks_per_second
	var dt := 1.0 / hz
	for i in 32 * hz:
		if i % stride == 0:
			await get_tree().physics_frame
		if e.global_position.distance_to(b) <= 0.92 and e.is_on_floor():
			return true
		var vel := Vector3.ZERO
		var face := Vector3.ZERO
		if kind == "flank":
			var result := e._flank(dt)
			face = result[1]
			vel = e._face_cap(result[0], face)
		else:
			vel = e._nav_vel(b, e.config.run_speed)
			face = vel
		if e._dodge_t > 0:
			e._dodge_t -= dt
			vel = e._dodge_dir * e.config.run_speed
		e._move(dt, vel, face)
		if i % (2 * hz) == 2 * hz - 1:
			if last.distance_to(e.global_position) < 0.22:
				break
			last = e.global_position
	var offset := e.get_parent_node_3d().global_position
	print("path=", NavigationServer3D.map_get_path(map, a, b, true), " index=", e.nav.get_current_navigation_path_index(), " wall=", e.get_wall_normal(), " floor=", e.get_floor_normal(), " base=",offset)
	print("TACTICAL FAIL ", id, " ", kind, " a=", a-offset, " b=", b-offset, " stopped=", e.global_position-offset, " next=", e.nav.get_next_path_position()-offset)
	return false

# Feed the real cover state machine one validated reservation. Verify that a
# physical sidestep actually exposes the eye, even on an elevated platform.
func _peek(e: Rifleman, hide: Vector3, target: Vector3) -> bool:
	var marker := Node3D.new()
	e.get_parent().add_child(marker)
	marker.global_position = hide
	e.global_position = hide + Vector3.UP * 0.05
	e._hv = Vector3.ZERO
	e._vy = 0.0
	e._player.global_position = target
	e.brain.last_known = target
	e.brain._go(EnemyBrain.State.COVER)
	e._cover_plan.reset()
	e._cover = marker
	var dt := 1.0 / Engine.physics_ticks_per_second
	var success := false
	for i in 4 * Engine.physics_ticks_per_second:
		if i % stride == 0:
			await get_tree().physics_frame
		e.sees_player = e.los(e.eye(), target + Vector3.UP * 1.55)
		var step := e._take_cover(dt)
		e._move(dt, step[0], step[1])
		if not is_instance_valid(e._cover):
			break
		if e._peeking and e.is_on_floor() and e.los(e.eye(), target + Vector3.UP * 1.55):
			success = true
			break
	e._release_cover()
	e._cover = null
	marker.free()
	return success
