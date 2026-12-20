extends RefCounted

const Gore := preload("res://game/fx/gore_parts.gd")
const Flow := preload("res://game/fx/blood_flow.gd")
const Trails := preload("res://game/fx/blood_trails.gd")

func run() -> Array:
	var failures := []
	for i in 4:
		var frame := Basis(Vector3.UP, PI * 0.5 * i)
		var a := Gore.machine_jet("press", frame.z, 0, 2)
		var b := Gore.machine_jet("press", frame.z, 1, 2)
		if a.dot(frame.x) < 0.95 or b.dot(frame.x) > -0.95:
			failures.append("Press must vent through opposite open sides")
		for kind in ["roller", "spikes", "fan"]:
			var v := Gore.machine_jet(kind, frame.z, 0, 1)
			if not v.is_normalized() or v.dot(frame.z) <= 0.0:
				failures.append("Machine spray aimed into housing " + kind)
			if kind == "spikes" and v.y > -0.7:
				failures.append("Pinned contact should drain down the plate")
			if kind == "roller" and v.y <= 0.0:
				failures.append("Roller should throw upwards")
	if not is_zero_approx(Flow.runnel_growth(0.15)) or not is_equal_approx(Flow.runnel_growth(2.5), 1.0):
		failures.append("Contact dwell or settled length")
	var last := 0.0
	for tick in 360:
		var amount := Flow.runnel_growth(float(tick) / 120.0)
		if amount < last or amount > 1.00001:
			failures.append("Fluid moved uphill or overshot")
			break
		last = amount
	if Gore.extra_jets(false, 1.45, 4) != 1:
		failures.append("Low graphics exceeded its single follow-up jet")
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null and tree.root.is_node_ready():
		failures.append_array(play(tree))
	return failures

## Run from the consolidated scene harness once autoloads are present.
func play(tree: SceneTree) -> Array:
	var failures := []
	var actor := Node3D.new()
	tree.root.add_child(actor)
	var tracks := Trails.new()
	actor.add_child(tracks)
	var decals := DecalPool.new()
	actor.add_child(decals)
	decals.configure(1, 20.0)
	tracks.setup(decals)
	for i in 100:
		tracks.track(actor, Vector3.RIGHT, 0.8)
	if tracks._tracks.size() != 1:
		failures.append("Repeated contact must reuse the same trail")
	for i in 20:
		var part := Node3D.new()
		actor.add_child(part)
		tracks.track(part, Vector3.UP, 0.75)
	if tracks._tracks.size() != Trails.TRACKS:
		failures.append("Fragments exceeded the tracking ring")
	if FxQuality.gore() >= 0.75 and not "decals" in FxPools.skip:
		var flow := Flow.new()
		var mount := Vector3(0.14, 0.5, 0.2)
		flow.moving_stain(decals, actor, mount, Vector3.BACK, 0.8)
		var mark := decals._decals[0]
		var tween := mark.get_meta(&"blood_flow") as Tween
		actor.position += Vector3(1, 2, 0)
		actor.rotation.y = PI / 2.0
		actor.scale.z = 0.3
		tween.custom_step(0.9)
		var anchor := mark.global_position - mark.global_basis.z * mark.size.z * 0.25
		if not anchor.is_equal_approx(actor.to_global(mount)):
			failures.append("Runnel detached from moving carrier")
		flow.moving_stain(decals, actor, Vector3.ZERO, Vector3.BACK, 0.5)
		if tween.is_valid() or decals.count() != 1:
			failures.append("FIFO reused stain without retiring the old tween")
	actor.free()
	return failures
