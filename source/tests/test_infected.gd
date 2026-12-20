extends RefCounted

func run() -> Array:
	var failures := []
	var common := preload("res://game/data/enemies/infected.tres")
	var elite := preload("res://game/data/enemies/infected_elite.tres")
	if elite.max_health <= common.max_health or elite.melee_damage <= common.melee_damage or elite.melee_windup <= common.melee_windup:
		failures.append("elite must telegraph its stronger attack for longer")
	for cfg: EnemyConfig in [common, elite]:
		if cfg.weapon != &"claws" or cfg.drop_weapon or cfg.fire_range > 0 or cfg.melee_range <= 0 or cfg.grenade_cooldown > 0:
			failures.append("infected carried ranged equipment")
		var brain := EnemyBrain.new(cfg, 23)
		var seen := Vector3.FORWARD * 12.0
		brain.tick(0.01, true, seen, 1.0)
		brain.tick(cfg.reaction_max, true, seen, 0.1)
		brain.flank_timer = 0.0
		brain.order = SquadBoard.Order.FLANK
		brain.tick(0.1, true, seen, 0.1)
		brain.tick(0.6, false, Vector3.RIGHT, 0.1)
		if brain.state != EnemyBrain.State.ENGAGE or brain.last_known != seen or not brain.ready_to_pursue():
			failures.append("infected lost pursuit or tracked a hidden target")
	var small := EnemySkin.bloom(false)
	var large := EnemySkin.bloom(true)
	if small.get_surface_count() != 1 or small.get_aabb().size.length() >= large.get_aabb().size.length() or large != EnemySkin.bloom(true):
		failures.append("missing or uncached elite silhouette")
	return failures

func run_rig(parent: Node) -> Array:
	var failures := []
	var target := Node3D.new()
	var health := Damageable.new()
	health.name = "Damageable"
	target.add_child(health)
	parent.add_child(target)
	for variant in [&"infected", &"infected_elite"]:
		var actor = load("res://game/enemies/rifleman.tscn").instantiate()
		actor.variant = variant
		actor.ai_enabled = false
		parent.add_child(actor)
		actor._player = target
		target.position = Vector3.FORWARD
		actor.sees_player = true
		if actor.config.role != variant or actor._gear.name != "Bloom" or not actor._may_advance():
			failures.append("wrong infected spawn")
		var before := health.health
		actor._rush(0.01)
		actor.look.infected_reach(0.2, 0.9)
		var sk: Skeleton3D = actor.skeleton
		var wrist := sk.find_bone("mixamorig_RightHand")
		var before_reach := sk.get_bone_global_pose(wrist).origin
		actor.look.infected_reach(0.3, 0.01)
		var after_reach := sk.get_bone_global_pose(wrist).origin
		if not after_reach.is_finite() or after_reach.distance_to(before_reach) < 0.2:
			failures.append("claw did not reach after windup")
		if not actor._mark.visible or actor._melee_t <= 0.0 or before != health.health:
			failures.append("strike lacked a visible warning")
		actor.sees_player = false
		actor._rush(1.0)
		actor.sees_player = true
		actor._stab(5.0)
		if before != health.health:
			failures.append("strike hit through cover or from too far away")
		actor._melee_cd = 0.0
		actor._rush(0.01)
		actor._rush(1.0)
		if not is_equal_approx(before - health.health, actor.config.melee_damage) or actor.melee_strikes != 1:
			failures.append("unobstructed strike did not land exactly once")
		actor.free()
	target.free()
	return failures
