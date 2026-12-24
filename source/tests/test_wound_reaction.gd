extends RefCounted

func run() -> Array:
	var failures := []
	var cfg := EnemyConfig.new()
	var brain := EnemyBrain.new(cfg, 23)
	var seen := Vector3.FORWARD * 12.0
	brain.tick(0.01, true, seen, 1.0)
	brain.tick(cfg.reaction_max, true, seen, 1.0)
	var behind := Vector3.BACK * 12.0
	var visible := EnemyBrain.can_see(Vector3.ZERO, Vector3.FORWARD, behind, brain.view_cone(12.0), cfg.sight_range, true)
	brain.tick(0.01, visible, behind, 1.0)
	if visible or brain.wants_fire(visible) or brain.last_known != seen:
		failures.append("recent contact gave away an unseen player's position")
	if brain.view_cone(cfg.notice_radius) != 360.0 or brain.view_cone(cfg.peripheral_range + 1.0) != cfg.fov_deg:
		failures.append("notice and distant vision cones no longer match their ranges")
	var react := EnemyReact.new(cfg)
	react.on_hit(cfg.stagger_threshold, false, false)
	for i in 12:
		react.tick(0.1)
		react.on_hit(1.0, true, false)
	if react.staggered() or react.staggers != 1:
		failures.append("leg hits refreshed a stagger during cooldown")
	return failures

## Run inside a scene with the game's autoloads initialized.
func run_rig(parent: Node) -> Array:
	var failures := []
	var actor = load("res://game/enemies/rifleman.tscn").instantiate()
	actor.ai_enabled = false
	parent.add_child(actor)
	var sk: Skeleton3D = actor.skeleton
	var wrist := sk.find_bone("mixamorig_LeftHand")
	var chest := sk.find_bone("mixamorig_Spine2")
	for bone in ["Hips", "RightArm"]:
		actor.hit_react.reset()
		var hit: Hitbox = sk.get_node("Hit%s/Hitbox" % bone)
		hit.apply_hit(1.0, {"dir": Vector3.RIGHT, "point": hit.global_position})
		# In the air or far away there is no physical body: the pose layer alone brings the free hand to the wound.
		for k in 5:
			actor.hit_react.step(0.06)
		var before := sk.get_bone_global_pose(wrist).origin
		actor.hit_react.apply(sk)
		actor.hit_react.apply_arms(sk, true)
		var after := sk.get_bone_global_pose(wrist).origin
		if not after.is_finite() or after.distance_to(before) < 0.02 or after.distance_to(sk.get_bone_global_pose(chest).origin) > 0.6:
			failures.append("support hand failed to answer a hit at %s" % bone)
		actor.anim.advance(0.0)
		for k in 40:
			actor.hit_react.step(0.06)
		if actor.hit_react.active():
			failures.append("the reaction did not end")
	var leg: Hitbox = sk.get_node("HitLeftLeg/Hitbox")
	actor._stun = 0.0
	leg.apply_hit(1.0, {"dir": Vector3.RIGHT, "point": leg.global_position})
	if actor._stun > 0.0:
		failures.append("light leg hit restarted stun within the flinch cooldown")
	actor.free()
	return failures
