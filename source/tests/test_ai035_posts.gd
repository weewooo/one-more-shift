extends RefCounted

## A sprint should already meet an armed approach. The readiness improvement
## never permits unseen fire, damaged sight lines, or a guard stacked on a trap.
func run() -> Array:
	var failures := []
	for run_seed in [0, 7, 42, 1337]:
		for depth in [1, 2]:
			var plan := EncounterPlan.plan(run_seed, depth, depth, 6)
			if plan.want != 3 or not plan.kinds.has(&"rifleman"):
				failures.append("Missing opening crossfire at depth %d" % depth)
			for lane in ["A", "B"]:
				var half := EncounterPlan.plan(run_seed, depth, depth, 6, lane)
				if half.want < 1:
					failures.append("Empty opening lane " + lane)
	var cfg := EnemyConfig.new()
	if cfg.first_warning_time <= cfg.telegraph_time or cfg.reaction_max + cfg.first_warning_time > 0.90:
		failures.append("First-contact tell lost or response too late")
	var brain := EnemyBrain.new(cfg, 101)
	var contact := Vector3.FORWARD * 16.0
	brain.clue(contact, 0.9)
	brain.tick(0.65, false, Vector3.ZERO, 1.0)
	if brain.wants_fire(true) or brain.seen_once or not brain.ready_to_pursue():
		failures.append("A squad report should trigger investigation without granting sight")
	brain.tick(0.01, true, contact, 1.0)
	if brain.wants_fire(true):
		failures.append("The sentry skipped its recognition delay")
	brain.tick(cfg.reaction_max, true, contact, 1.0)
	if not brain.wants_fire(true) or brain.wants_fire(false):
		failures.append("A settled sentry needs a fresh sightline")
	var posts := PackedVector3Array([Vector3.ZERO])
	if ChunkEncounters._separated(posts, Vector3.LEFT * 3.9, 4.0) or not ChunkEncounters._separated(posts, Vector3.LEFT * 4.1, 4.0):
		failures.append("Neighbouring sentries did not retain their spacing")
	var room := ChunkBase.new()
	room._ent.append(ConnectorDef.make(&"door", true, Vector3.ZERO, Vector3.BACK))
	room._hazards.append({"pos": Vector3.FORWARD * 12.0})
	if ChunkEncounters._safe_post(room, Vector3.FORWARD) or ChunkEncounters._safe_post(room, Vector3.FORWARD * 11.0):
		failures.append("An alternate post blocked an entrance or overlapped a trap")
	if not ChunkEncounters._safe_post(room, Vector3.FORWARD * 7.0):
		failures.append("The middle of the approach should accept a guard")
	room.free()
	return failures
