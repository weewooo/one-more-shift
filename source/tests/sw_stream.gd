extends Node
## Run as a standalone scene so the first streamer owns the registry's original static nodes.
class Probe extends Node3D:
	var resets := 0
	var last := Vector3.ZERO
	var shifted := Vector3.ZERO

	func rebase_traversal(d: Vector3) -> void:
		shifted -= d

	func reset_traversal() -> void:
		resets += 1
		last = global_position

func _ready() -> void:
	var probe := Probe.new()
	add_child(probe)
	probe.global_position = Vector3(20, 1, 0)
	var st := ChunkStreamer.new()
	st.player = probe
	add_child(st)
	var limit := st.budget.reserve_limit(FxQuality.preset_key() == "low", st._pressure)
	var expected := mini(ChunkLibrary.IDS.size(), limit)
	var ok := st.pool.size() == expected and st._pool_size == expected
	var refs: Array[WeakRef] = []
	for id in ChunkLibrary.IDS:
		if not st.pool.has(id):
			continue
		var stock: Array = st.pool.get(id, [])
		ok = ok and stock.size() == 1
		for node in stock:
			refs.append(weakref(node))
	ok = ok and refs.size() == expected
	for path in ChunkLvl.HAZARD_SCENES.values():
		ok = ok and ChunkLvl._scene_cache.has(path)
	var room := ChunkLvl.new()
	room.hazard_scene(&"spikes", Vector3.ZERO)
	room.hazard_scene(&"void", Vector3.RIGHT)
	room.build_dynamic_begin()
	var first := room.build_dynamic_step(0)
	ok = ok and not first and room._dyn.get_child_count() == 1
	var done := room.build_dynamic_step(0)
	ok = ok and done and room._dyn.get_child_count() == 2 and room._hazards.size() == 2
	room.free()
	var ms := st.regenerate(4242)
	ok = ok and probe.resets == 1 and probe.last == Vector3(20, 1, 0)
	st._update_current()
	ok = ok and st._entered_once
	var room_root := st.live[0] as Node3D
	var squad: Array[Rifleman] = []
	var point := Vector3(3, 0, -6)
	for i in 2:
		var enemy := preload("res://game/enemies/rifleman.tscn").instantiate() as Rifleman
		enemy.ai_enabled = false
		enemy.position = point + Vector3.RIGHT * i
		room_root.add_child(enemy)
		squad.append(enemy)
		enemy.brain.last_known = point
		enemy.nav.target_position = point
		enemy.foot.legs[0]["lock"] = point
	squad[0].board.report_contact(point)
	var delta := Vector3(probe.global_position.x, 0, probe.global_position.z)
	st.rebase()
	ok = ok and probe.resets == 1 and probe.shifted == -delta
	for i in squad.size():
		var enemy := squad[i]
		ok = ok and enemy.home == point + Vector3.RIGHT * i - delta and enemy.global_position == enemy.home
		ok = ok and enemy.foot.legs[0]["lock"] == point - delta
		ok = ok and enemy.brain.last_known == point - delta and enemy.nav.target_position == point - delta
		ok = ok and enemy.board.last_known == point - delta
		enemy.free()
	SquadBoard._boards.erase(room_root.get_instance_id())
	var restart := st.regenerate(101)
	ok = ok and probe.resets == 2 and not st._entered_once
	# Start the opening fork alone, then require both nearest lanes in the next worker pair.
	st.set_physics_process(false)
	st._request_loads(2)
	for tick in 120:
		await get_tree().physics_frame
		st._poll_pending()
		if st.pending.is_empty():
			break
	ok = ok and st.live.has(2) and st.pending.is_empty()
	st._request_loads(3)
	var sides := {}
	for idx in st.pending:
		var p := st.gen.placed[idx] as ChunkGenerator.Placed
		sides[p.lane] = p.depth
	ok = ok and sides.get("A") == 3 and sides.get("B") == 3
	ok = ok and st.pending.size() <= ChunkStreamer.MAX_PENDING and st._target_depth() >= 3
	st.free()
	for ref in refs:
		ok = ok and ref.get_ref() == null
	print("SW STREAM ", "PASS" if ok else "FAIL", " initial nodes=", refs.size(), " ms=", ms, " restart=", restart)
	get_node("/root/AudioDirector").quit_game(int(not ok))
