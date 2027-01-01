extends Node
## Real actors, actual trap events, own clocks and simultaneous payouts.
var failures: Array = []
var awards: Array = []

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var world := Node3D.new()
	add_child(world)
	# The pure runner executes before the scene tree can host decals and tweens.
	var continuity = load("res://tests/test_gore_continuity.gd").new()
	var continuity_failures: Array = continuity.play(get_tree())
	print("HAZARD CONTINUITY ", continuity_failures)
	failures.append_array(continuity_failures)
	var spike = load("res://tests/test_spike_pin.gd").new()
	var spike_failures: Array = await spike.verify_live(world)
	print("SPIKE PIN ", spike_failures)
	failures.append_array(spike_failures)
	# Retire all spike probe bodies before listening for skillshot awards.
	await get_tree().process_frame
	var evaluator := load("res://game/combat/skillshot_evaluator.gd").new() as Node
	world.add_child(evaluator)
	get_tree().root.get_node("Events").skillshot.connect(func(a: Dictionary): awards.append(a))
	var actors := []
	var traps := []
	for i in 2:
		var actor := load("res://game/enemies/rifleman.tscn").instantiate() as Rifleman
		actor.ai_enabled = false
		actor.position = Vector3(i * 6.0, 3, 0)
		world.add_child(actor)
		actors.append(actor)
		var trap := load("res://game/world/hazards/%s.tscn" % ["hydraulic_press","hv_fence"][i]).instantiate() as EnvHazard
		trap.position = actor.position + Vector3.FORWARD * 4
		world.add_child(trap)
		traps.append(trap)
	for j in 3:
		await get_tree().physics_frame
	for i in 2:
		var actor: Rifleman = actors[i]
		var tags := ["slide_kick","slide"] if i == 0 else ["kick","airborne","grapple"]
		Launch.launch(actor, Vector3.FORWARD * 10, {"tags":tags})
		Launch.slowmo(actor, &"kick", 0.3, 1.0)
		traps[i].try_kill(actor, actor.aim_point())
		traps[i].try_kill(actor, actor.aim_point())
		if traps[i].kills != 1 or actor.physical.finish_left <= 0.0:
			failures.append("death response " + str(i))
	if awards.size() != 2:
		failures.append("expected two awards")
	else:
		for i in 2:
			var a: Dictionary = awards[i]
			print("HAZARD ", a.id, " points=", a.points, " grade=", a.stage, " focus=", a.get("highlight", false))
			if a.id != ["under_press","swing_shift"][i] or a.victim_id != actors[i].get_instance_id() or a.hazard_id != traps[i].get_instance_id() or a.get("highlight", false) != (i == 0):
				failures.append("attribution " + str(i))
	if actors[0].local_time.target_scale() >= 0.3:
		failures.append("kick masked finish")
	for j in 245:
		await get_tree().physics_frame
	for actor in actors:
		if actor.local_time.scale != 1.0 or actor.physical.finish_left > 0.0:
			failures.append("restore")
		for bone in actor.physical.bones:
			if not bone.global_position.is_finite():
				failures.append("invalid physical state")
	world.queue_free()
	for j in 10:
		await get_tree().process_frame
	print("HAZARD RESPONSE ", failures)
	get_tree().root.get_node("AudioDirector").quit_game(0 if failures.is_empty() else 1)
