extends RefCounted
## Keep the road, trench, crosswalk and wallrun clear when dressing changes.
func run() -> Array:
	ChunkMats.warm()
	var room := preload("res://game/world/chunks/switchyard.tscn").instantiate() as ChunkBase
	room.build_static()
	var m := room.meta()
	var d := room.make_def(room.chunk_id, m.biome, m.weight, m.tags)
	var issues := room.validate_geometry()
	issues.append_array(preload("res://tests/test_level_routes.gd").check_def(d))
	if d.entries.size() != 1 or d.exits.size() != 1 or d.entries[0].type != ConnectorDef.STREET or d.exits[0].type != ConnectorDef.STREET:
		issues.append("Switchyard needs two street sockets")
	if d.spawn_slots.size() < 7 or d.cover_points.size() < 6 or d.anchors.size() != 3:
		issues.append("Missing switchyard combat markers")
	for p in d.anchors:
		if not room._solid_at(p + Vector3.UP * 0.05):
			issues.append("Grapple marker lacks a solid beam at %s" % p)
	for i in range(1, 52):
		var y := maxf(-3.6, minf(0, (absf(i - 26) - 21) * 0.36))
		var p := Vector3(-5, y, -i)
		# The trench with both ramps and a run-up. Beyond it the goods stand along the end walls.
		if i > 2 and i < 50 and (not room._solid_at(p + Vector3.DOWN * 0.1) or not room._column_free(p, p.y + 0.2, p.y + 1.8)):
			issues.append("Blocked or unsupported passage at %s" % p)
	for z: int in preload("res://tests/test_level_routes.gd").lane_breaks(room, -2.6, 2.6, -1, -51):
		issues.append("No way along the road at z=%d" % z)
	if not d.has_tag("hub") or d.wallrun_surfaces < 1:
		issues.append("Switchyard needs connected levels and a wallrun surface")
	for i in range(-10, 14):
		var deck := Vector3(i, 4.5, -26)
		if not room._solid_at(deck + Vector3.DOWN * 0.1) or not room._column_free(deck, 4.7, 6.3):
			issues.append("Signal bridge interrupted at %s" % deck)
	for z in range(-48, -3):
		if not room._solid_at(Vector3(-15.6, 2.9, z)) or not room._column_free(Vector3(-15, 0, z), 0.2, 4.8):
			issues.append("West wallrun interrupted at z=%d" % z)
	room.free()
	return issues
