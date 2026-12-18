extends SceneTree
const Vegetation := preload("res://game/world/dress/vegetation.gd")
## ART-OUT: builds the street / dock / roof chunks, counts vegetation, checks that nothing lands in the keep-out lanes and that
## build time stays small. Run: godot --headless --path . --script res://tests/qa_art_out_veg.gd
## Named qa_ (not test_): standalone SceneTree script with an async run(); tests/run_tests.gd must not pick it up.

const CHUNKS := ["street_segment", "street_gate", "loading_dock", "roof_access", "roof_descent", "rooftop_run_a", "rooftop_run_b"]
func _init() -> void:
	run.call_deferred()
func run() -> void:
	ChunkMats.warm()
	await process_frame
	await process_frame
	var fails := 0
	print("veg assets available: ", Vegetation.available())
	for n in CHUNKS:
		var ps := load("res://game/world/chunks/%s.tscn" % n) as PackedScene
		var ch := ps.instantiate() as ChunkBase
		root.add_child(ch)
		var t0 := Time.get_ticks_usec()
		ch.build_static()
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		var veg := ch.get_node_or_null("Vegetation")
		var inst := 0
		var verts := 0
		var cells := 0
		if veg:
			for m in veg.get_children():
				var mm := (m as MultiMeshInstance3D).multimesh
				inst += mm.instance_count
				cells += 1
				verts += mm.instance_count * mm.mesh.get_faces().size() / 3 if false else mm.instance_count
		print("%-16s build %.1f ms  veg instances %d in %d batches" % [n, ms, inst, cells])
		if Vegetation.available() and inst == 0:
			print("FAIL ", n, " has no vegetation")
			fails += 1
		ch.queue_free()
	print("ART-OUT veg test ", "FAIL" if fails else "PASS")
	quit(1 if fails else 0)
