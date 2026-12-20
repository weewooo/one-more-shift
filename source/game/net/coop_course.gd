extends "res://game/net/duel.gd"
## Shared map-builder run. Both peers reconstruct geometry from the same
## checked tile list. Only the host scores target hits and the joint finish.
const Shared := preload("res://game/net/shared_mode.gd")
const Map := preload("res://game/world/editor/course_data.gd")
const Geometry := preload("res://game/world/editor/course_geometry.gd")
const STATE_BYTES := 21
const FINISH := 6
const RADIUS := 0.62
var wave := 0
var route := {}
var target_mask := 0
var _sequence := 0
var _discs: Array[Node3D] = []
var _goal: Label3D
var _guide: Label3D
var _last_tile := -1
var _last_mask := -1

func start(network: Node) -> void:
	super.start(network)
	route = build(_room,net.mode_data)
	if route.is_empty():
		net.call_deferred("_end","Invalid shared course or obstructed start.")
		return
	var chunk := _room.get_node("CoopRoom")
	for point: Vector3 in route.targets:
		var disc := _target(point)
		chunk.add_child(disc)
		_discs.append(disc)
	_goal = _marker("FINISH",Color("8affe4"))
	_goal.position = route.exit + Vector3.UP*2.7
	chunk.add_child(_goal)
	_guide = _marker("THIS WAY",Color("f6ce8f"))
	_guide.hide()
	chunk.add_child(_guide)
	_spawn()

static func build(room: Node3D, data: Dictionary) -> Dictionary:
	var clean := Shared.sanitize("course",data)
	if room == null or clean.is_empty():
		return {}
	var chunk := Geometry.new()
	if not chunk.build(clean):
		chunk.free()
		return {}
	var start_index := chunk.cells.find(Map.Tile.START)
	var spawn := Map.center(start_index) + Vector3.UP*0.1
	var goal := Map.center(chunk.cells.find(Map.Tile.FINISH))
	var yaw := 0.0
	for side in 4:
		if Map.connects(chunk.cells,start_index,side):
			yaw = -side*PI/2.0
			break
	for point in [spawn+Vector3.LEFT*0.7,spawn+Vector3.RIGHT*0.7,goal+Vector3.UP*0.1]:
		if not chunk._marker_ok(point) or absf(chunk._floor_y(point)-point.y) > 0.35:
			chunk.free()
			return {}
	var targets: Array[Vector3] = []
	for i in Map.COUNT:
		if chunk.cells[i] == Map.Tile.TARGET:
			targets.append(Map.center(i)+Vector3(3.2,1.45,-3.2))
	chunk.name = "CoopRoom"
	FallGuard.add_clip_box(chunk,chunk.bounds)
	chunk.build_dynamic()
	for old in room.get_children():
		if old is FallGuard:
			old.kill_y = chunk.bounds.position.y - 3.0
			old._safe = spawn
			old._has_safe = true
			old._void_t = 0.0
			old._fall_t = 0.0
		elif old.name == &"PlayerSpawn":
			old.position = spawn
		elif not (old is DirectionalLight3D or old is WorldEnvironment):
			room.remove_child(old)
			old.queue_free()
	room.add_child(chunk)
	return {"id":"course","spawn":spawn,"exit":goal,"yaw":yaw,"targets":targets,"cells":chunk.cells}

static func _marker(title: String, tint: Color) -> Label3D:
	var tag := Label3D.new()
	tag.text = title
	tag.modulate = tint
	tag.font_size = 56
	tag.pixel_size = 0.009
	tag.outline_size = 12
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	return tag

static func _target(point: Vector3) -> Node3D:
	# Round practice beacons can be approached from any port.
	var root := Node3D.new()
	root.position = point
	var globe := SphereMesh.new()
	globe.radius = RADIUS
	globe.height = RADIUS*2.0
	globe.radial_segments = 12
	globe.rings = 6
	globe.material = ChunkMats.get_mat(&"paint_red")
	var face := MeshInstance3D.new()
	face.mesh = globe
	root.add_child(face)
	var ring := CylinderMesh.new()
	ring.top_radius = RADIUS+0.006
	ring.bottom_radius = ring.top_radius
	ring.height = 0.095
	ring.material = ChunkMats.get_mat(&"lamp_warm")
	var band := MeshInstance3D.new()
	band.mesh = ring
	root.add_child(band)
	var tag := _marker("TARGET",Color("ffb683"))
	tag.position.y = 0.99
	root.add_child(tag)
	return root

func _spawn() -> void:
	for i in 2:
		var p := players[i]
		if not is_instance_valid(p):
			continue
		p.reset_traversal()
		p.velocity = Vector3.ZERO
		p.global_position = route.spawn + Vector3.RIGHT*(-0.7 if i == 0 else 0.7)
		p.camera_rig.net_offset = Vector3.ZERO
		p.camera_rig.sync_aim(p.global_position+Vector3.UP*p.locomotion.eye_height,route.yaw,0.0)
		p.reset_physics_interpolation()
	if mine == 1 and net.player_net != null:
		net.player_net.hist.clear()
		net.player_net.latest = null

func command(player: Node, cmd: InputCmd) -> void:
	if mine != 0 or winner >= 0 or route.is_empty() or not net.is_host():
		return
	var i := players.find(player)
	if i < 0 or not is_instance_valid(players[1-i]):
		return
	var now: int = net.tick
	if ready_at == 0:
		if i == 1:
			_round(now)
			_send(Event.START,0)
		return
	if now < ready_at:
		return
	if reload_at[i] > 0 and now >= reload_at[i]:
		ammo[i] = GUN.mag_size
		reload_at[i] = 0
		_send(Event.LOADED,i)
	var event := _trigger(i,cmd,now)
	if event == Event.FIRE:
		var hit := _trace_target(player,cmd)
		if hit >= 0:
			target_mask |= 1 << hit
			event = Event.HIT
	if event >= 0:
		_send(event,i)
	if i == 0 and _all_hit() and _inside(players[0]) and _inside(players[1]):
		_send(FINISH,0)

func _all_hit() -> bool:
	return target_mask == (1 << _discs.size()) - 1

func _inside(player: CharacterBody3D) -> bool:
	var d: Vector3 = player.global_position - route.exit
	return absf(d.x) <= 2 and absf(d.z) <= 2 and absf(d.y) < 0.3 and player.is_on_floor()

func _trace_target(player: CharacterBody3D, cmd: InputCmd) -> int:
	var origin: Vector3 = player.global_position + Vector3.UP * player.locomotion.eye_height
	var dir := -Basis.from_euler(Vector3(cmd.pitch,cmd.yaw,0.0)).z
	var distance := 80.0
	var nearest := -1
	for j in _discs.size():
		if target_mask & (1 << j):
			continue
		var point := Geometry3D.segment_intersects_sphere(origin,origin+dir*distance,_discs[j].global_position,RADIUS)
		if not point.is_empty():
			nearest = j
			distance = origin.distance_to(point[0])
	if nearest < 0:
		return -1
	var ray := PhysicsRayQueryParameters3D.create(origin,origin+dir*distance,1,[player.get_rid()])
	ray.hit_from_inside = true
	return nearest if player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty() else -1

func _send(event: int, actor: int) -> void:
	_sequence += 1
	var writer := Wire.Writer.new().u32(_sequence).u8(event).u8(actor).u32(ready_at).u8(target_mask)
	for i in 2:
		writer.u8(ammo[i]).u32(reload_at[i])
	state_ready.emit(writer.data())
	_apply_course(event,actor)

func receive(data: PackedByteArray) -> void:
	if mine != 1 or winner >= 0 or route.is_empty() or data.size() != STATE_BYTES:
		return
	var seq := data.decode_u32(0)
	var event := data[4]
	var actor := data[5]
	var start_at := data.decode_u32(6)
	var mask := data[10]
	if seq != _sequence+1 or actor > 1 or start_at == 0 or mask >= (1 << _discs.size()):
		return
	if event not in [Event.START,Event.FIRE,Event.HIT,Event.RELOAD,Event.LOADED,FINISH]:
		return
	if (event == Event.START) != (_sequence == 0) or (_sequence > 0 and start_at != ready_at):
		return
	if event == Event.HIT:
		var changed := target_mask ^ mask
		if changed == 0 or (changed & (changed-1)) != 0 or mask < target_mask:
			return
	elif mask != target_mask:
		return
	if event == FINISH and (not _all_hit() or actor != 0):
		return
	if event == Event.START and actor != 0:
		return
	var magazines := [data[11],data[16]]
	var deadlines := [data.decode_u32(12),data.decode_u32(17)]
	for i in 2:
		var expected: int = ammo[i]
		var deadline: int = reload_at[i]
		if i == actor:
			if event in [Event.FIRE,Event.HIT]:
				if deadline != 0:
					return
				expected -= 1
			elif event == Event.RELOAD:
				if deadline != 0 or expected >= GUN.mag_size or deadlines[i] <= start_at:
					return
				deadline = deadlines[i]
			elif event == Event.LOADED:
				if deadline == 0:
					return
				expected = GUN.mag_size
				deadline = 0
		if magazines[i] != expected or deadlines[i] != deadline:
			return
	_sequence = seq
	target_mask = mask
	ready_at = start_at
	ammo = magazines
	reload_at = deadlines
	_apply_course(event,actor)

func _apply_course(event: int, actor: int) -> void:
	if event == FINISH:
		winner = 0
		_goal.text = "COMPLETE"
		_guide.hide()
		return
	if event == Event.START:
		wave = 1
	_present(event,actor)
	if event == Event.HIT:
		_feedback = "TARGET DOWN" if actor == mine else "PARTNER HIT TARGET"
		for i in _discs.size():
			_discs[i].visible = (target_mask & (1 << i)) == 0
	_goal.text = "REGROUP HERE" if _all_hit() else "FINISH LOCKED"

static func _tile(pos: Vector3) -> int:
	return roundi(pos.x/Map.SIZE) + Map.WIDTH*roundi(pos.z/Map.SIZE)

func _guide_route(pos: Vector3) -> void:
	# Guide each partner independently through actual ports. A close target
	# on the far side of a sealed wall can be several rooms away.
	var at := _tile(pos)
	if at == _last_tile and _last_mask == target_mask:
		return
	_last_tile = at
	_last_mask = target_mask
	_guide.hide()
	if at < 0 or at >= Map.COUNT:
		return
	var goals := {}
	if _all_hit():
		goals[_tile(route.exit)] = true
	else:
		for i in _discs.size():
			if (target_mask & (1 << i)) == 0:
				goals[_tile(_discs[i].global_position)] = true
	if goals.has(at):
		return
	var first := {}
	first[at] = -1
	var queue: Array[int] = [at]
	while not queue.is_empty():
		var current: int = queue.pop_front()
		for side in 4:
			if not Map.connects(route.cells,current,side):
				continue
			var next := Map.neighbor(current,side)
			if first.has(next):
				continue
			first[next] = side if current == at else first[current]
			if goals.has(next):
				var port: int = first[next]
				var edge := Map.center(at).lerp(Map.center(Map.neighbor(at,port)),0.48)
				_guide.position = edge + Vector3.UP*(2.35+Map.RISE*Map.port(route.cells[at],port))
				_guide.show()
				return
			queue.append(next)

func _process(dt: float) -> void:
	if route.is_empty() or not is_instance_valid(players[mine]) or not is_instance_valid(_view):
		return
	super._process(dt)
	var note := "WAITING FOR PARTNER"
	if winner >= 0:
		note = "COURSE COMPLETE   ·   ESC TO LEAVE"
	elif ready_at > 0 and net.tick < ready_at:
		note = "READY  %d" % ceili((ready_at-net.tick)/float(Wire.TICK_RATE))
	elif ready_at > 0:
		var here: Vector3 = players[mine].global_position
		_guide_route(here)
		var distance := here.distance_to(route.exit)
		note = "BOTH TO THE GREEN SQUARE   ·   %d m" % roundi(distance)
		if not _all_hit():
			var left := 0
			distance = INF
			for i in _discs.size():
				if (target_mask & (1 << i)) == 0:
					left += 1
					distance = minf(distance,here.distance_to(_discs[i].global_position))
			note = "SHOOT TARGETS   ·   %d LEFT   ·   NEAREST %d m" % [left,roundi(distance)]
		elif _inside(players[mine]):
			note = "STAY IN THE SQUARE   ·   WAITING FOR PARTNER"
		if reload_at[mine] > net.tick:
			note += "   /   RELOADING"
		elif Time.get_ticks_msec() < _hit_until:
			note += "   /   " + _feedback
	_label.text = "SHARED COURSE\n" + note
