extends "res://tests/qa_bodies.gd"
## What a soldier does after he was shot and lived: his own mind is on, a target stands 13 m in front of him, three low walls
## are near. From the last hit on, 6 s: until his next shot, until he walks again, how long he is helpless, how long he just stands there.
## .\tools\gd.ps1 -TimeoutSec 280 res://tests/qa_hit_mind.tscn --fixed-fps 60 '--' [--seeds=10]
const CASES := [
	["pistol once", [[0.0, "Spine2", "pistol"]]],
	["smg burst", [[0.0, "Spine2", "smg"], [0.08, "Spine", "smg"], [0.16, "LeftArm", "smg"], [0.24, "Spine2", "smg"]]],
	["rifle twice", [[0.0, "Spine2", "ar"], [0.2, "LeftArm", "ar"]]],
	["rifle, falls", [[0.0, "Spine2", "ar"], [0.2, "RightUpLeg", "ar"], [0.4, "Spine2", "ar"], [0.6, "Spine", "ar"]]],
]
const WINDOW := 6.0

func _ready() -> void:
	_stage()
	var nav := NavigationRegion3D.new()
	var mesh := NavigationMesh.new()
	mesh.vertices = PackedVector3Array([Vector3(-30, 0, -30), Vector3(30, 0, -30), Vector3(30, 0, 30), Vector3(-30, 0, 30)])
	mesh.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	nav.navigation_mesh = mesh
	add_child(nav)
	for x: float in [-5.0, 1.8, 6.0]:
		var wall := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(1.6, 1.25, 0.5)
		shape.shape = box
		wall.add_child(shape)
		wall.position = Vector3(x, 0.62, -1.5 + absf(x) * 0.3)
		add_child(wall)
		var mark := Marker3D.new()
		mark.add_to_group(Rifleman.COVER_GROUP)
		add_child(mark)
		mark.global_position = wall.position + Vector3(0, -0.62, 0.85)
	var prey := CharacterBody3D.new()
	var d := Damageable.new()
	d.name = "Damageable"
	d.max_health = 1.0e6
	prey.add_child(d)
	prey.add_to_group(&"player")
	add_child(prey)
	prey.global_position = Vector3(0, 0, -13)
	for i in 20:
		await get_tree().physics_frame
	var seeds := int(_arg("seeds", "10"))
	for job: Array in CASES:
		var sum := {"shot": 0.0, "never": 0, "walk": 0.0, "helpless": 0.0, "stands": 0.0, "shots": 0, "fell": 0, "sways": 0.0, "lies": 0.0, "gets up": 0.0, "shaken": 0.0, "why": {}}
		for s in seeds:
			await _one(job[1], s + 1, sum)
		print("HITMIND %-13s next shot after %.2f s (none in 6 s: %d of %d), walks after %.2f s, helpless %.2f s, stands about in the open %.2f s, rounds fired %.1f, down %d | balance %.2f s, on the floor %.2f, getting up %.2f, on his feet without a mind %.2f, ends %s" % [job[0], sum.shot / seeds, sum.never, seeds,
			sum.walk / seeds, sum.helpless / seeds, sum.stands / seeds, float(sum.shots) / seeds, sum.fell, sum.sways / seeds, sum.lies / seeds, sum["gets up"] / seeds, sum.shaken / seeds, sum.why])
	get_node("/root/AudioDirector").quit_game(0)

func _one(plan: Array, chance: int, sum: Dictionary) -> void:
	seed(chance * 97)
	SquadBoard.reset_all()
	var e := (load("res://game/enemies/rifleman.tscn") as PackedScene).instantiate() as Rifleman
	e.variant = &"rifleman"
	e.equipment_seed = chance
	add_child(e)
	e.brain.rng.seed = chance * 31
	e.global_position = Vector3(0, 0.02, 0)
	e.damageable.max_health = 900.0
	e.damageable.health = 900.0
	e.global_rotation.y = 0.0
	var t := 0.0
	while t < 5.0 and not (e._shot_t < 0.05 and t > 0.6):       # until he fights
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
	for i in 20:
		await get_tree().physics_frame
	t = 0.0
	var shot := 0
	var last: float = plan[-1][0]
	var since := -1.0
	var next := -1.0
	var walk := -1.0
	var going := 0.0
	var was := 9.0
	var low := false
	while since < WINDOW:
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		while shot < plan.size() and t >= plan[shot][0]:
			_fire(e, Vector3(0, 1.6, -13), load("res://game/data/weapons/%s.tres" % plan[shot][2]), plan[shot][1], false, 1.0)
			shot += 1
		t += dt
		since = t - last
		if since < 0.0:
			continue
		if e.mode == Rifleman.Mode.RAGDOLL:
			sum["lies"] += dt
		elif e.mode == Rifleman.Mode.GETUP:
			sum["gets up"] += dt
		elif e._stun > 0.0:
			sum.shaken += dt
		if e._shot_t < was and since > 0.05:
			sum.shots += 1
			next = since if next < 0.0 else next
		was = e._shot_t
		var pace := Vector2(e._hv.x, e._hv.z).length()
		going = going + dt if e.mode == Rifleman.Mode.ALIVE and pace > 1.5 else 0.0
		if walk < 0.0 and going > 0.2:
			walk = since
		low = low or e.mode == Rifleman.Mode.GETUP and String(e._last_clip).begins_with("getup")
		var off: bool = e.mode != Rifleman.Mode.ALIVE or e._stun > 0.0
		sum.helpless += dt if off else 0.0
		sum.stands += dt if not off and pace < 0.4 and not e.in_cover() and e._burst_left <= 0 and e._tele_t <= 0.0 and e._shot_t > 0.5 else 0.0
	sum.shot += WINDOW if next < 0.0 else next
	sum.never += int(next < 0.0)
	sum.walk += WINDOW if walk < 0.0 else walk
	sum.fell += int(low)
	e.queue_free()
	await get_tree().physics_frame
