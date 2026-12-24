extends RefCounted
## The sorting hall and control room are a single reversible generator step
## with multiple physical crossings. Existing A/B lane bundles are independent.
const Routes := preload("res://tests/test_level_routes.gd")
const Seeds := preload("res://tests/seedcheck_gen.gd")
const PORTS := [&"dispatch_floor", &"dispatch_drain", &"dispatch_gallery", &"dispatch_window"]

func run() -> Array:
	var failures := []
	var sorter := ChunkLibrary.get_def(&"dispatch_sorter")
	var control := ChunkLibrary.get_def(&"dispatch_control")
	if sorter == null or control == null:
		return ["Exchange rooms missing"]
	for d: ChunkDef in [sorter, control]:
		failures.append_array(Routes.check_def(d))
	var g := ChunkGenerator.new(42)
	if not g.build_route(["dispatch_control", "switchyard", "warehouse_hall"]):
		return ["Failed to place the exchange via its second room"]
	var links := {}
	for edge in g.edges:
		if edge.a == 1 and edge.b == 2:
			var a := (g.placed[1] as ChunkGenerator.Placed).exit_world(edge.a_exit)
			var b := (g.placed[2] as ChunkGenerator.Placed).entry_world(edge.b_entry)
			if a.type != b.type or a.pos != b.pos or a.facing != -b.facing:
				failures.append("Mismatched exchange aperture")
			links[a.type] = a.pos.y
	for kind in PORTS:
		if not links.has(kind):
			failures.append("Unconnected aperture " + kind)
	if links.size() != 4 or links.get(&"dispatch_drain") != -4.0 or links.get(&"dispatch_gallery") != 4.0:
		failures.append("Expected four paths across three floors")
	failures.append_array(Seeds.validate(g))
	# A broken final socket must roll back the entire connection. Clone the
	# entry array to avoid touching the cached library used in the next run.
	var bad := ChunkGenerator.Placed.new()
	bad.origin = (g.placed[2] as ChunkGenerator.Placed).origin
	bad.q = (g.placed[2] as ChunkGenerator.Placed).q
	bad.def = ChunkDef.new()
	bad.def.entries = control.entries.duplicate()
	bad.def.entries[3] = bad.def.entries[2]
	var before := g.edges.size()
	if g._link(1, bad, 0) or g.edges.size() != before:
		failures.append("Incomplete exchange left partial links")
	# Verify headroom and continuous floor at the four joins. Only dynamic
	# glass is allowed to temporarily obstruct the upper window.
	var panes := 0
	for d: ChunkDef in [sorter, control]:
		var node := ChunkLibrary.build_node(load(ChunkLibrary.scene_path(d.id)))
		var crossings := d.exits if d == sorter else d.entries
		for c: ConnectorDef in crossings:
			for step in range(1, 13):
				var feet := c.pos - c.facing * (0.25 * step)
				if not node._solid_at(feet - Vector3.UP * 0.1):
					failures.append("Missing floor at " + c.type)
				for x in [-0.38, 0.0, 0.38]:
					for h in [0.15, 0.9, 1.8]:
						if node._solid_at(feet + Vector3(x, h, 0)):
							failures.append("Blocked path at " + c.type)
		for spec in node._dyn_specs:
			if spec.kind == &"glass":
				if d == sorter and spec.pos.distance_to(Vector3(13, 5.75, -32)) < 0.2:
					panes += 1
				else:          # the shift leader's booth has windows of its own, but no pane may close a crossing
					for c: ConnectorDef in crossings:
						if spec.pos.distance_to(c.pos + Vector3.UP) < 3.0:
							failures.append("%s: pane at %s stands in the crossing %s" % [d.id, spec.pos, c.type])
		node.free()
	if panes != 1:
		failures.append("Expected one breakable observation window")
	return failures
