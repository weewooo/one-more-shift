extends RefCounted

const Route := preload("res://game/world/coop_route.gd")

class SessionDouble extends Node:
	var endless_coop := true
	var tick := 360

func _movement_packet(f: Array) -> void:
	var script := load("res://game/net/coop.gd") as GDScript
	var rotation := [[1, 2], [3, 4], [2, 3], [4, 1]]
	var ids := [&"revolver", &"ar", &"dmr", &"smg", &"lmg"]
	for stage in range(1, 13):
		for slot in 2:
			var expected_id: int = rotation[(stage - 1) % rotation.size()][slot]
			if script.offer_id(stage, slot) != expected_id or script.GUNS[expected_id].id != ids[expected_id]:
				f.append("Incorrect weapon cache rotation at room %d, slot %d" % [stage, slot])
	for cleared: int in [1, 2, 3, 4, 6]:
		var recovery := cleared % 3 == 0
		var expected := Vector2i(68, 20) if recovery else Vector2i(43, 14)
		if script.carry_over(cleared, 43, 8) != expected or script.carry_over(cleared, 100, 47) != Vector2i(100, 48):
			f.append("Incorrect team supply reward after room %d" % cleared)
	var net := SessionDouble.new()
	var server = script.new()
	server.net = net
	server.wave = 1
	server.route = {"posts": server.posts.duplicate(), "panels": [Vector3.ZERO]}
	server.reserve[0] = 9
	server.reserve[1] = 12
	server.enemies = [100, 100, 0, 0]
	var client = script.new()
	client.net = net
	client.mine = 1
	client.wave = 1
	client.route = {"posts": client.posts.duplicate(), "panels": [Vector3.ZERO]}
	var frames := []
	server.state_ready.connect(func(frame: PackedByteArray): frames.append(frame))
	server.posts[0].x += 0.673
	server._send(script.Action.MOVE, 0)
	if frames.size() != 1 or frames[0].size() != 107:
		f.append("Endless motion state size")
	else:
		var frame: PackedByteArray = frames[0]
		client.receive(frame)
		if client._sequence != 1 or client.posts[0].distance_to(server.posts[0]) > 0.009:
			f.append("Guard state failed centimetre roundtrip")
		if client.reserve != [9, 12] or client.team_points != 0 or client.branch != 0:
			f.append("Initial co-op resources not replicated")
		# Corrupt only one field at a time, keeping a newer sequence number.
		for offset: int in [96, 97, 101, 102, 103, 104, 105, 106]:
			var corrupt := frame.duplicate()
			corrupt.encode_u32(0, 2)
			corrupt[offset] = 49
			client.receive(corrupt)
			if client._sequence != 1 or client.reserve != [9, 12] or client.team_points != 0 or client.branch != 0 or client.weapon_ids != [0, 0] or client.loot_mask != 0 or client.broken_mask != 0:
				f.append("Invalid co-op extension accepted at offset %d" % offset)
				break
		var bad := frame.duplicate()
		bad.encode_u32(0, 2)
		# A patrol frame may not grant a valid gun or consume a pickup.
		bad[103] = 1
		client.receive(bad)
		bad[103] = 0
		bad[105] = 1
		client.receive(bad)
		bad[105] = 0
		bad[96] = 1
		client.receive(bad)
		bad[96] = 0
		bad.encode_u32(16, 1)
		client.receive(bad)
		bad.encode_u32(16, 0)
		bad.encode_s16(72, 32767)
		client.receive(bad)
		bad = frame.duplicate()
		bad.encode_u32(0, 2)
		client.receive(bad.slice(0, 68))
		client.receive(bad.slice(0, 96))
		client.receive(bad.slice(0, 103))
		client.receive(bad.slice(0, 106))
		bad[106] = 1
		client.receive(bad) # MOVE cannot silently break a panel.
		bad[4] = script.Action.BREAK_PANEL
		client.receive(bad) # No ammunition spent.
		bad[21] -= 1
		bad[15] = 1
		client.receive(bad) # No second panel in the route.
		bad[15] = 0
		bad[106] = 0
		client.receive(bad) # A break must change the mask.
		if client._sequence != 1 or client.score != [0, 0] or client.weapon_ids != [0, 0] or client.loot_mask != 0 or client.broken_mask != 0:
			f.append("Invalid inventory, score, packet length or guard position accepted")
		server.ammo[0] -= 1
		server.broken_mask = 1
		server._source = 0
		server._send(script.Action.BREAK_PANEL, 0)
		client.receive(frames.back())
		if client._sequence != 2 or client.broken_mask != 1 or client.ammo != server.ammo or client.loot_mask != 0:
			f.append("Panel break did not replicate a single spent round")
		# Simulate a later patrol update with both high weapon IDs equipped.
		# It must preserve the broken pane and a 60-round box vs 48 spare.
		for peer in [server, client]:
			peer.wave = 2
			peer.weapon_ids = [3, 4]
			peer.broken_mask = 1
		server.score = [1, 1]
		server.team_points = 450
		server.enemies = [100, 100, 100, 0]
		server.ammo = [server.gun(0).mag_size, 60]
		server.reserve = [server.gun(0).mag_size, 48]
		server._send(script.Action.MOVE, 1)
		var second: PackedByteArray = frames.back()
		if second[106] != 1:
			f.append("Broken panel omitted from later guard snapshots")
		client.receive(second)
		if client._sequence != 3 or client.ammo != server.ammo or client.reserve != server.reserve or client.broken_mask != 1:
			f.append("Rotated weapon state or persistent panel did not roundtrip")
		var replay := second.duplicate()
		replay.encode_u32(0, 4)
		replay[4] = script.Action.BREAK_PANEL
		replay[35] -= 1 # Actor 1 would spend one more round.
		client.receive(replay)
		replay[35] += 1
		replay[4] = script.Action.MOVE
		replay[106] = 0
		client.receive(replay)
		if client._sequence != 3 or client.broken_mask != 1:
			f.append("A duplicate break or in-room panel reset was accepted")
		# A second prop needs its own bit and a supported site in this room.
		var rack_hit := second.duplicate()
		rack_hit.encode_u32(0, 4)
		rack_hit[4] = script.Action.BREAK_PANEL
		rack_hit[15] = 1
		rack_hit[35] -= 1
		rack_hit[106] = 3
		client.receive(rack_hit)
		if client._sequence != 3:
			f.append("Rack break accepted without a placement")
		client.route.rack = Vector3(4, 0.8, -8)
		rack_hit[106] = 2
		client.receive(rack_hit)
		if client._sequence != 3:
			f.append("Rack break restored glass")
		rack_hit[106] = 3
		client.receive(rack_hit)
		if client._sequence != 4 or client.broken_mask != 3:
			f.append("Independent rack break was lost")
		rack_hit.encode_u32(0, 5)
		rack_hit[35] -= 1
		client.receive(rack_hit)
		if client._sequence != 4:
			f.append("Duplicate rack break spent another round")
		# A new hall restores both while preserving equipment and score.
		rack_hit[4] = script.Event.START
		rack_hit.encode_u32(6, 3)
		rack_hit[62] = 100
		rack_hit[106] = 0
		# Five guards in the first two halls and two transition rewards.
		rack_hit.encode_u32(16, 3)
		rack_hit.encode_u32(30, 2)
		rack_hit.encode_u32(97, 1000)
		client.receive(rack_hit)
		if client._sequence != 5 or client.broken_mask != 0:
			f.append("New hall did not reset destruction")
	server.ready_at = 1
	server.weapon_ids = [1, 2]
	var duel := load("res://game/net/duel.gd") as GDScript
	var trigger := InputCmd.new()
	trigger.buttons = InputCmd.B.FIRE
	server.ammo = [2, 2]
	if server._trigger(0, trigger, 360) != duel.Event.FIRE or server._trigger(0, trigger, 361) != -1:
		f.append("Picked-up rifle ignored held fire or rate limit")
	if server._trigger(1, trigger, 360) != -1:
		f.append("Picked-up marksman rifle fired without a new press")
	trigger.edges = InputCmd.B.FIRE
	if server._trigger(1, trigger, 360) != duel.Event.FIRE or server.ammo != [1, 1]:
		f.append("Pickup trigger failed to consume exactly one round per shot")
	server.ammo[0] = 0
	server.reserve[0] = 0
	if server._trigger(0, trigger, 500) != -1 or server.reload_at[0] != 0:
		f.append("Empty pickup reloaded without reserve")
	server.free()
	client.free()
	net.free()

func run() -> Array:
	var failures := []
	_movement_packet(failures)
	var room := Node3D.new()
	var safety := FallGuard.new()
	room.add_child(safety)
	var seen := {}
	var racks := 0
	var first := {}
	if Route.IDS.size() != 33:
		failures.append("Expected all 33 co-op areas")
	for district in Route.DISTRICTS:
		if district.size() >= Route.BRANCH_OFFSET:
			failures.append("Branch offset no longer clears the widest district")
	for stage in range(1, Route.IDS.size() + 2):
		var result := Route.build(room, 17, stage)
		var chunk := room.get_node_or_null("CoopRoom") as ChunkBase
		if result.is_empty() or chunk == null:
			failures.append("Missing co-op stage %d" % stage)
			break
		if result.id != Route.room_id(17, stage) or chunk.chunk_id != result.id:
			failures.append("Substitution masked an invalid seeded room at stage %d" % stage)
		if result.id == "railway_fork":
			if not result.fork or result.exit.x > -5 or result.alt_exit.x < 5:
				failures.append("The railway must offer two real lateral exits")
			if Route.room_id(17, stage + 1) != &"shop_street" or Route.room_id(17, stage + 1, 1) != &"pine_trail":
				failures.append("Station signs point to wrong destination")
			if Route.room_id(17, stage + 2) != &"walkup_block" or Route.room_id(17, stage + 2, 1) != &"ranger_outpost":
				failures.append("City and forest lanes need a continuation")
		var entry := (chunk._ent[0] as ConnectorDef).pos
		if not result.spawn.is_equal_approx(entry + Vector3(0, 0.1, -2)):
			failures.append("Player starts have wrong entrance height in %s" % result.id)
		for side: float in [-0.7, 0.7]:
			var start: Vector3 = result.spawn + Vector3.RIGHT * side
			if absf(chunk._floor_y(start) - entry.y) > 0.25:
				failures.append("Spawn over a ledge or wrong floor in %s" % result.id)
		if stage == 1:
			first = result
		if stage > Route.IDS.size() and result.id == Route.room_id(17, stage - 1):
			failures.append("Repeated a room across decks")
		seen[result.id] = true
		if result.posts.size() != 4 or room.get_child_count() != 2 or safety.get_parent() != room:
			failures.append("Wrong co-op guard count or stale geometry")
		if result.exit.distance_to(result.alt_exit) <= 3.75 + 1.2:
			failures.append("Overlapping exit radii in %s" % result.id)
		var points: Array = [result.spawn + Vector3.RIGHT * 0.7, result.spawn - Vector3.RIGHT * 0.7, result.exit, result.alt_exit]
		if result.loot.size() != 4:
			failures.append("Missing weapon or supply point in %s" % result.id)
		if result.panels.size() != 1 or not result.panels[0].is_finite():
			failures.append("Missing breakable panel in %s" % result.id)
		else:
			var foot: Vector3 = result.panels[0] - Vector3.UP * 1.1
			if not chunk._marker_ok(foot) or not chunk._marker_ok(foot + Vector3.BACK * 1.5):
				failures.append("No supported shot toward glass in %s" % result.id)
			for cache: Vector3 in result.loot:
				if absf(cache.x - foot.x) < 1.55 and absf(cache.z - foot.z) < 0.72:
					failures.append("Panel obstructs a cache in %s" % result.id)
		if result.rack.is_finite():
			racks += 1
			var base: Vector3 = result.rack - Vector3.UP * 0.8
			if not chunk._marker_ok(base) or not chunk._marker_ok(base + Vector3.BACK * 1.5) or base.distance_to(result.spawn) < 3.0:
				failures.append("Unsupported rack or blocked spawn in %s" % result.id)
			for cache: Vector3 in result.loot:
				if base.distance_to(cache) < 2.2:
					failures.append("Rack obstructs a pickup in %s" % result.id)
		for i in result.loot.size():
			var item: Vector3 = result.loot[i]
			if absf(item.y - entry.y) > 0.8:
				failures.append("Supply on another level in %s" % result.id)
			for j in i:
				if item.distance_to(result.loot[j]) < 1.5:
					failures.append("Overlapping supply points in %s" % result.id)
		for i in result.posts.size():
			var post: Vector3 = result.posts[i]
			if post.z > -10 or post.distance_to(result.exit) < 3.0:
				failures.append("Guard too close to a transition in %s" % result.id)
			for j in i:
				if post.distance_to(result.posts[j]) < 1.0:
					failures.append("Overlapping guard posts in %s" % result.id)
		if result.id in Route.DISTRICTS[4] or result.id in Route.DISTRICTS[5]:
			if not result.posts.any(func(p: Vector3) -> bool: return p.y >= 2.0) or not result.posts.any(func(p: Vector3) -> bool: return absf(p.y) < 0.5):
				failures.append("Missing high or ground guard in %s" % result.id)
		points.append_array(result.loot)
		points.append_array(result.posts)
		for p in points:
			if not chunk._marker_ok(p):
				failures.append("Unusable position %s in %s" % [p, result.id])
		for item in chunk._dyn.get_children():
			if not (item is Light3D or item is Label3D):
				failures.append("Co-op spawned a dynamic hazard")
	if seen.size() != Route.IDS.size():
		failures.append("Not all co-op rooms are reachable")
	if racks == 0:
		failures.append("No co-op hall has a second breakable")
	var previous := room.get_node_or_null("CoopRoom")
	if not Route._try_build(room, &"unavailable_coop_test").is_empty() or room.get_node_or_null("CoopRoom") != previous:
		failures.append("Unavailable stage removed the current floor")
	if Route.build(room, 17, 1) != first:
		failures.append("Co-op rotation did not reproduce its opening")
	var alternate := Route.build(room, 17, 2, 1)
	if alternate.is_empty() or alternate.id != Route.room_id(17, 2, 1) or alternate.id == Route.room_id(17, 2, 0):
		failures.append("Alternate exit did not build its own seeded destination")
	for seed_value in 64:
		var prev := &""
		var prev_alt := &""
		for n in range(1, Route.IDS.size() * 3 + 2):
			var id := Route.room_id(seed_value, n)
			var alt := Route.room_id(seed_value, n, 1)
			if id == alt or id in [prev, prev_alt] or alt in [prev, prev_alt] or id != Route.room_id(seed_value, n, 0) or alt != Route.room_id(seed_value, n, 1):
				failures.append("Unstable or repeated stage at seed %d room %d" % [seed_value, n])
				break
			prev = id
			prev_alt = alt
	room.free()
	return failures
