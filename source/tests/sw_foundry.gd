extends Node3D
## Run with godot --headless --audio-driver Dummy --path . res://tests/sw_foundry.tscn -- --no-music --no-ambience
const ROOMS := ["warehouse_hall", "warehouse_fork", "warehouse_merge", "start_room",
	"factory_floor", "factory_fork", "factory_merge"]

func _ready() -> void:
	ChunkMats.warm()
	var failures := 0
	var sightlines := 0
	var crossings := 0
	var targets := 0
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.35
	capsule.height = 1.8
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = capsule
	query.collision_mask = 1
	for id in ROOMS:
		var room := (load(ChunkLibrary.scene_path(id)) as PackedScene).instantiate() as ChunkBase
		room.build_static()
		var meta := room.meta()
		var def := room.make_def(id, meta.biome, meta.weight, meta.tags)
		ChunkLibrary.bake_nav(def)
		var region := NavigationRegion3D.new()
		region.navigation_mesh = def.nav_mesh
		room.add_child(region)
		add_child(room)
		# Let the server sync the newly attached region before requesting an actual route.
		for frame in 20:
			await get_tree().physics_frame
		NavigationServer3D.map_force_update(room.get_world_3d().navigation_map)
		var state := room.get_world_3d().direct_space_state
		var errors := room.validate_geometry()
		errors.append_array(preload("res://tests/test_level_routes.gd").check_def(def))
		if not room.skipped_kits.is_empty():
			errors.append("Dropped props %s" % [room.skipped_kits])
		if not _signs_match_exits(room):
			errors.append("Green signs must mark every exit and no other wall")
		var eyes := [Vector3(0, 1.7, -1)] if room._ent.is_empty() else []
		for entry: ConnectorDef in room._ent:
			eyes.append(entry.pos + Vector3(0, 1.7, -1))
		for eye: Vector3 in eyes:
			for port: ConnectorDef in room._ext:
				var lintel := port.pos + Vector3(0, 3.25, 0.5)
				var ray := PhysicsRayQueryParameters3D.create(eye, lintel, 1)
				sightlines += 1
				var hit := state.intersect_ray(ray)
				if not hit.is_empty():
					errors.append("Exit %s obscured from %s at %s" % [port.pos, eye, hit.position])
		# A player must be able to cross the bridge without vaulting its own side rails.
		var factory := String(id).begins_with("factory")
		_check_machines(room, factory, errors)
		if not factory:
			crossings += _check_flanks(room, query, state, errors)
		var depth := 46.0 if factory else 42.0
		var old_depth := 34.0 if factory else 28.0
		if not is_equal_approx(room.bounds.size.z, depth):
			errors.append("Expected %.0f m of usable depth" % depth)
		var rear_slots := 0
		for spawn in def.spawn_slots:
			if spawn.pos.z < -old_depth and room._marker_ok(spawn.pos):
				rear_slots += 1
		if rear_slots < 3:
			errors.append("Only %d valid slots behind the old end wall" % rear_slots)
		var has_return := false
		for flight in room.stair_runs:
			if flight.a.z < -old_depth and flight.b.z >= -old_depth and flight.b.y > 3.5:
				has_return = true
		if not has_return:
			errors.append("The mezzanine needs a return stair into the extension")
		var deck := 5.5 if factory else 4.0
		var rail := Vector3(11.2 if factory else 8.2, deck, -14.1)
		if room._solid_at(rail + Vector3.UP * 0.75) or not room._solid_at(rail + Vector3.UP * (0.52 if factory else 0.49)):
			errors.append("Rail collision does not match the open span at %s" % rail)
		var z := -18.25 if factory else -22.75
		var start := Vector3(-12, deck, z)
		var end := Vector3(12, deck, z)
		var map := room.get_world_3d().navigation_map
		var path := NavigationServer3D.map_get_path(map, start, end, true)
		if path.size() < 2 or path[0].distance_to(start) > 0.6 or path[-1].distance_to(end) > 0.6:
			errors.append("No bridge path between %s and %s (%d polygons, iteration %d)" % [
				NavigationServer3D.map_get_closest_point(map, start), NavigationServer3D.map_get_closest_point(map, end),
				def.nav_mesh.get_polygon_count(), NavigationServer3D.map_get_iteration_id(map)])
		for point in path:
			if absf(point.y - deck) > 0.6:
				errors.append("Navigation leaves the bridge at %s" % point)
				break
		for side in [-1, 1]:
			query.transform = Transform3D(Basis.IDENTITY, Vector3(side * 12, deck + 0.93, z + side * 0.55))
			query.motion = Vector3(-side * 24, 0, 0)
			crossings += 1
			if not state.intersect_shape(query, 1).is_empty() or state.cast_motion(query)[0] < 1:
				errors.append("Bridge blocked from %s" % query.transform.origin)
		for x in range(-12, 13):
			if not room._solid_at(Vector3(x, deck - 0.05, z)):
				errors.append("Bridge has a hole at x=%d" % x)
		# Sweep the marked bypass, then navigate from its far end to every new exit.
		var lane := Vector3(13.75, 0, -32) if factory else Vector3(-12.75 if id == "warehouse_fork" else -13.5, 0, -27)
		var far_end := Vector3(lane.x, 0, -depth + 3.0)
		query.transform = Transform3D(Basis.IDENTITY, lane + Vector3.UP * 0.93)
		query.motion = far_end - lane
		crossings += 1
		if not state.intersect_shape(query, 1).is_empty() or state.cast_motion(query)[0] < 1:
			errors.append("Service lane blocked between %s and %s" % [lane, far_end])
		for port: ConnectorDef in room._ext:
			if not is_equal_approx(port.pos.z, -depth):
				errors.append("Exit %s does not meet the new end wall" % port.pos)
			var target := port.pos - port.facing * 1.5
			var route := NavigationServer3D.map_get_path(map, far_end, target, true)
			if route.is_empty() or route[0].distance_to(far_end) > 0.75 or route[-1].distance_to(target) > 0.75:
				errors.append("Service lane does not reach %s" % target)
		room.build_dynamic()
		await get_tree().physics_frame
		await get_tree().physics_frame
		targets += _check_intakes(room, def, factory, state, errors)
		for issue in errors:
			printerr("%s: %s" % [id, issue])
		failures += errors.size()
		room.free()
	if targets != 15:
		printerr("Expected 15 mounted launch targets across seven rooms")
		failures += 1
	print("FOUNDRY INTAKES: %d mounted launch targets" % targets)
	print("FOUNDRY: %d rooms with bridge navigation, %d sightlines, %d capsule sweeps, %d errors" % [ROOMS.size(), sightlines, crossings, failures])
	AudioDirector.quit_game(1 if failures else 0)

# Check both the generated slots and the real shapes instantiated by the streamed chunk.
func _check_intakes(room: ChunkBase, def: ChunkDef, factory: bool,
		state: PhysicsDirectSpaceState3D, errors: Array) -> int:
	var feeds := 1 if factory or room.chunk_id == &"warehouse_merge" else (0 if room.chunk_id == &"warehouse_hall" else 2)
	var required := {&"press_feed": feeds}
	required[&"spikes" if factory else &"roller"] = 1
	var count := 0
	for hazard: Dictionary in def.hazard_slots:
		var kind: StringName = hazard.kind
		if kind == &"barrel":
			continue # Free-standing explosives do not have a directed intake.
		if not hazard.has("yaw"):
			errors.append("Missing orientation for %s" % kind)
			continue
		var pos: Vector3 = hazard.pos
		var outward := Basis(Vector3.UP, hazard.yaw).z
		var flat := Vector3(pos.x, 0, pos.z)
		var launch := flat + outward * 4
		var has_slot := false
		for enemy: Dictionary in def.spawn_slots:
			if enemy.pos.distance_to(launch) < 0.12 and room._marker_ok(enemy.pos):
				has_slot = true
		if not has_slot:
			errors.append("No unobstructed enemy launch slot at %s" % launch)
		var body: EnvHazard
		for child in room._dyn.get_children():
			if child is EnvHazard and child.position.distance_to(pos) < 0.02:
				body = child
				break
		if not body or body.basis.z.dot(outward) < 0.999:
			errors.append("Missing or rotated %s target at %s" % [kind, pos])
			continue
		if not body.active or body.kills_unlaunched or not body.get_node_or_null("KillZone"):
			errors.append("Incorrect launch detector state on %s at %s" % [kind, pos])
		if kind == &"press_feed":
			if body.kill_zone_size.distance_to(Vector3(1.7, 2.1, 0.6)) > 0.01:
				errors.append("Incorrect nip width or reach at %s" % pos)
			if not room._solid_at(flat - outward * 0.22 + Vector3.UP * 0.72):
				errors.append("Missing roller bed behind %s" % pos)
		if room.variant == "start" and flat.distance_to(Vector3(0, 0, -4)) < 8:
			errors.append("Machine too close to the initial spawn at %s" % pos)
		# Three parallel shots at torso height should all reach the active mouth.
		var normal := outward.cross(Vector3.UP)
		for lane: float in [-0.38, 0.0, 0.38]:
			var bias := Vector3.UP * 0.76 + normal * lane
			var probe := PhysicsRayQueryParameters3D.create(launch + bias, flat - outward + bias, 1)
			var hit := state.intersect_ray(probe)
			if hit.is_empty() or hit.position.distance_to(flat + bias) > 0.98:
				errors.append("No collision or obstructed approach from %s to %s" % [launch + bias, flat + bias])
		required[kind] = required.get(kind, 0) - 1
		count += 1
	for kind in required:
		if required[kind] != 0:
			errors.append("Incorrect number of mounted %s launch targets" % kind)
	return count

func _check_machines(room: ChunkBase, factory: bool, errors: Array) -> void:
	# The dressed halls keep different imported machines. Built-in props are part of the room mesh.
	var required: Dictionary = {
		&"warehouse_hall": {&"hoist": 1},
		&"warehouse_fork": {&"roller": 4, &"hoist": 2},
		&"warehouse_merge": {&"roller": 2, &"hoist": 2},
		&"start_room": {&"roller": 4, &"hoist": 2, &"press": 1},
	}.get(room.chunk_id, {&"roller": 2, &"coiler": 1})
	for child in room.get_children():
		var freight := child.scene_file_path.ends_with("/lashed_freight.glb")
		if not freight and not child.has_meta(&"machine"):
			continue
		var id: StringName = &"lashed_freight" if freight else child.get_meta(&"machine")
		required[id] = required.get(id, 0) - 1
		var surfaces := 0
		var colored := freight or (id == &"hoist" and not factory)
		for model: MeshInstance3D in child.find_children("*", "MeshInstance3D", true, false):
			for surface in model.mesh.get_surface_count():
				surfaces += 1
				if colored:
					# The crane and its freight bake multiple finishes into one vertex-color material.
					var finish := model.get_active_material(surface)
					var colors: Variant = model.mesh.surface_get_arrays(surface)[Mesh.ARRAY_COLOR]
					var tinted: bool = (finish is BaseMaterial3D and finish.vertex_color_use_as_albedo) or (finish is ShaderMaterial and finish.get_shader_parameter(&"vertex_tint") == 1.0)
					if not tinted or colors == null or colors.size() < 2000:
						errors.append("%s missing detailed vertex-colored geometry" % id)
					else:
						var finishes := {}
						for c: Color in colors:
							finishes[c] = true
						if finishes.size() < 3:
							errors.append("%s is missing distinct finishes" % id)
				elif not model.get_surface_override_material(surface):
					errors.append("Machine %s has an unbound finish at surface %d" % [id, surface])
		if surfaces < (1 if colored else 3):
			errors.append("Missing detailed geometry for %s" % id)
	for id in required:
		if required[id] != 0:
			errors.append("Wrong number of imported %s machines, delta %d" % [id, required[id]])

func _check_flanks(room: ChunkBase, query: PhysicsShapeQueryParameters3D,
		state: PhysicsDirectSpaceState3D, errors: Array) -> int:
	var lanes := [
		[Vector3(-11.5, 0, -5), Vector3(-11.5, 0, -23.8)],
		[Vector3(-11.5, 0, -13.82), Vector3(-7.3, 0, -13.82)],
		[Vector3(10, 0, -4), Vector3(10, 0, -22.5)],
		[Vector3(-7.3, 0, -17.3), Vector3(0, 0, -17.3)],
	]
	if room.variant == "start":
		lanes.append([Vector3(0, 0, -4), Vector3(0, 0, -21)])
		lanes.append([Vector3(0, 0, -19), Vector3(10, 0, -19)])
		# The loading platform must slope continuously back to the floor on both ends.
		var deck := Vector3(4.95, 0, -12.1)
		var axis := Basis(Vector3.UP, -0.22).z
		for i in range(-24, 25):
			var offset := i * 0.25
			var p := deck + axis * offset
			var height := 1.25 * clampf((5.8 - absf(offset)) / 2.9, 0, 1)
			var ray := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.8, p - Vector3.UP * 0.25, 1)
			var hit := state.intersect_ray(ray)
			if hit.is_empty() or absf(hit.position.y - height) > 0.025:
				errors.append("Discontinuous loading platform at %s" % p)
				break
	else:
		lanes.append([Vector3(0, 0, -17.3), Vector3(10, 0, -17.3)])
	for pair in lanes:
		query.transform = Transform3D(Basis.IDENTITY, pair[0] + Vector3.UP * 0.93)
		query.motion = pair[1] - pair[0]
		if not state.intersect_shape(query, 1).is_empty() or state.cast_motion(query)[0] < 1:
			errors.append("Flank blocked between %s and %s" % pair)
	return lanes.size()

func _signs_match_exits(room: ChunkBase) -> bool:
	var mesh := (room.get_node("Mesh") as MeshInstance3D).mesh
	var marked := {}
	for i in mesh.get_surface_count():
		if mesh.surface_get_material(i) != ChunkMats.get_mat(&"lamp_green"):
			continue
		for vertex: Vector3 in mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
			# The pass room also has a 12 cm button and two 6 cm cabinet LEDs.
			# Exclude only their footprints. All other green vertices must mark a door.
			if room.chunk_id == &"factory_floor":
				if vertex.distance_to(Vector3(6.8, 0.82, -6.765)) < 0.09:
					continue
				if vertex.distance_to(Vector3(-14.787, 1.31, -14.9)) < 0.05:
					continue
				if vertex.distance_to(Vector3(14.862, 6.81, -29.8)) < 0.05:
					continue
			var matched := false
			for port: ConnectorDef in room._ext:
				var delta := vertex - port.pos
				if absf(delta.x) < 0.6 and delta.y > ChunkBase.DOOR_H and absf(delta.z) < 1:
					marked[port] = true
					matched = true
			if not matched:
				printerr(room.chunk_id, " unexpected green marker at ", vertex)
				return false
	return marked.size() == room._ext.size()
