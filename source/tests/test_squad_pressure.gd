extends RefCounted

func run() -> Array:
	var f := []
	for i in SquadBoard.MAX_DECISIONS:
		if not SquadBoard.navigation_slot(401, true):
			f.append("Tactical allowance ran out early")
	if SquadBoard.navigation_slot(401, true):
		f.append("Too many tactical evaluations on one frame")
	for i in SquadBoard.MAX_GOALS:
		if not SquadBoard.navigation_slot(401, false):
			f.append("Cover shortlist exhausted steering allowance")
	if SquadBoard.navigation_slot(401, false):
		f.append("Too many goal changes on one frame")
	if not SquadBoard.navigation_slot(402, true) or not SquadBoard.navigation_slot(402, false):
		f.append("Deferred actors cannot resume on the next frame")

	if not SquadBoard.reserve_knife(11, 51, 101, 6):
		f.append("First attacker lost an empty lane")
	if SquadBoard.reserve_knife(12, 51, 101, 6) or not SquadBoard.reserve_knife(12, 52, 101, 6):
		f.append("Concurrent windups should be exclusive per target")
	if not SquadBoard.reserve_knife(11, 51, 106, 4) or SquadBoard.reserve_knife(13, 51, 109, 4):
		f.append("Slow windup lost its lane")
	SquadBoard.release_knife(11)
	if not SquadBoard.reserve_knife(13, 51, 109, 4) or not SquadBoard.reserve_knife(14, 51, 113, 4):
		f.append("Stagger or expiry failed to open the lane")
	for id in [11, 12, 13, 14]:
		SquadBoard.release_knife(id)

	var brain := EnemyBrain.new(EnemyConfig.new(), 18)
	var light := {"weapon": preload("res://game/data/weapons/smg.tres")}
	var pump := {"weapon": preload("res://game/data/weapons/pump.tres"), "pellet_hits": 1}
	var standing := brain.balance_shift(light, Vector3.ZERO, Vector3.BACK, 1.0)
	var graze := brain.balance_shift(pump, Vector3.ZERO, Vector3.BACK, 1.0)
	pump.pellet_hits = 5
	var blast := brain.balance_shift(pump, Vector3.ZERO, Vector3.BACK, 1.0)
	if standing.length() >= blast.length() or graze.length() >= blast.length():
		f.append("Pellet count or weapon impulse did not change the reaction")
	if brain.balance_shift(light, Vector3.ZERO, Vector3.BACK, 0.1).length() <= standing.length():
		f.append("Remaining health did not affect balance")
	var right := brain.balance_shift(light, Vector3.RIGHT * brain.cfg.run_speed, Vector3.BACK, 1.0)
	var left := brain.balance_shift(light, Vector3.LEFT * brain.cfg.run_speed, Vector3.BACK, 1.0)
	if right.z * left.z >= 0.0 or right.y * left.y >= 0.0:
		f.append("Strafing direction did not reverse roll and twist")
	pump.armor = true
	if brain.balance_shift(pump, Vector3.RIGHT, Vector3.BACK, 0.2) != Vector3.ZERO:
		f.append("Armor-only strike added an injury reaction")
	var body := preload("res://assets/characters/mercenary.glb").instantiate() as Node3D
	var look := EnemyLook.new()
	look.setup(body.find_child("Skeleton3D", true, false) as Skeleton3D, body)
	look.check_stride(right)
	look.step(0.08)
	if look.offset(&"hips").dot(look.offset(&"torso")) >= 0.0:
		f.append("Moving impact did not counter-rotate the pelvis")
	look.step(1.5)
	if look.offset(&"hips").length() > 0.001:
		f.append("Balance correction did not recover")
	body.free()
	return f
