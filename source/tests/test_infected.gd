extends RefCounted

func run() -> Array:
	var failures := []
	var common := preload("res://game/data/enemies/infected.tres")
	var elite := preload("res://game/data/enemies/infected_elite.tres")
	if elite.max_health <= common.max_health or elite.melee_damage <= common.melee_damage or elite.melee_windup <= common.melee_windup:
		failures.append("elite must telegraph its stronger attack for longer")
	var runner := preload("res://game/data/enemies/infected_runner.tres")
	if runner.run_speed <= common.run_speed or runner.melee_windup >= common.melee_windup or runner.max_health >= common.max_health:
		failures.append("runner lost speed or fragility")
	for cfg: EnemyConfig in [common, runner, elite]:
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
		brain.tick(cfg.reaction_max, true, seen, 1.0)
		brain.tick(cfg.reaction_max, true, seen, 1.0)
		if brain.wants_fire(true):
			failures.append("melee brain granted firearm permission")
	return failures

func run_rig(parent: Node) -> Array:
	var failures := []
	var target := Node3D.new()
	var health := Damageable.new()
	health.name = "Damageable"
	target.add_child(health)
	parent.add_child(target)
	var meshes := {}
	for variant in [&"infected", &"infected_runner", &"infected_elite"]:
		var actor = load("res://game/enemies/rifleman.tscn").instantiate()
		actor.variant = variant
		actor.ai_enabled = false
		parent.add_child(actor)
		actor._player = target
		target.position = Vector3.FORWARD
		actor.sees_player = true
		if actor.config.role != variant or actor._gear.name != "Bloom" or not actor._may_advance():
			failures.append("wrong infected spawn")
		if not actor._mesh.visible or actor._mesh.mesh == null or actor._mesh.mesh in EnemySkin.MESH.values():
			failures.append("missing dedicated creature mesh")
		meshes[actor._mesh.mesh] = true
		failures.append_array(_wound_data(actor))
		actor._fire_once()
		actor._drop_weapon({})
		if actor._gear.get_child_count() or actor._drop != null or actor.shots_fired or actor.config.drop_weapon:
			failures.append("infected produced a prop, gun, drop or shot")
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
		if actor._mark.visible or actor._melee_t <= 0.0 or before != health.health:
			failures.append("infected must telegraph with its windup before damage, without a HUD marker")
		actor.sees_player = false
		actor._rush(1.0)
		actor.sees_player = true
		actor._stab(5.0)
		if before != health.health:
			failures.append("strike hit through cover or from too far away")
		actor._melee_cd = 0.0
		actor._rush(0.01)
		target.position = Vector3.RIGHT
		actor._rush(1.0)
		if before != health.health:
			failures.append("attack followed a player who dodged out of its arc")
		target.position = Vector3.FORWARD
		actor._melee_cd = 0.0
		actor._rush(0.01)
		actor._rush(1.0)
		if not is_equal_approx(before - health.health, actor.config.melee_damage) or actor.melee_strikes != 1:
			failures.append("unobstructed strike did not land exactly once")
		actor.free()
	var stale = load("res://game/enemies/rifleman.tscn").instantiate()
	stale.variant = &"infected_unknown_variant"
	stale.config = EnemyConfig.new()
	parent.add_child(stale)
	if stale.config.weapon != &"claws" or stale.config.melee_range <= 0.0 or stale.config.drop_weapon:
		failures.append("unknown infected variant fell through to a soldier")
	stale.free()
	if meshes.size() != 3:
		failures.append("creature roles must have distinct meshes")
	target.free()
	failures.append_array(_first_round_heads(parent))
	return failures

## Owner, 2026-12-30: in round 1 a head shot kills, whatever the gun and however far it carries. From round 2 on the numbers of the gun
## decide again, and round 1 has no Tyrant to make an exception for.
func _first_round_heads(parent: Node) -> Array:
	const Rules := preload("res://game/modes/survival_rules.gd")
	var out := []
	var guns := {&"pistol": true}
	for list: Dictionary in [Rules.GUN_COST, Rules.BOX_POOL]:
		for id: StringName in list:
			guns[id] = true
	for id: StringName in guns:
		var gun := load("res://game/data/weapons/%s.tres" % id) as WeaponDef
		if gun == null:
			out.append("no gun %s" % id)
			continue
		for wave in [1, 2]:
			for pace in [Rules.Pace.SHAMBLE, Rules.Pace.SPRINT]:
				var e = load("res://game/enemies/rifleman.tscn").instantiate()
				e.config = Rules.config(wave, Rules.Kind.RUNNER if pace == Rules.Pace.SPRINT else Rules.Kind.WALKER, pace)
				e.variant = e.config.role
				e.ai_enabled = false
				parent.add_child(e)
				# One bullet or one pellet at the end of its reach: the least a head shot can do.
				var least := gun.damage_at(WeaponDef.Zone.HEAD, gun.range_m)
				e.damageable.take_damage(least, {"source": "player", "player_shot": true, "weapon": gun, "zone": WeaponDef.Zone.HEAD, "hit_bone": "mixamorig_Head",
						"distance": gun.range_m, "point": e.global_position + Vector3.UP * 1.6, "dir": Vector3.BACK})
				if wave == 1 and e.damageable.alive:
					out.append("round 1: a head shot with %s leaves %.0f health" % [id, e.damageable.health])
				if wave == 2 and least < e.config.max_health * 0.5 and not e.damageable.alive:
					out.append("round 2: %s kills with one weak head shot, the rule is for round 1 only" % id)
				e.free()
	return out

## Body and parts ship with the wound system's rest position and zone, equal to what WoundSkin would work out at run time.
func _wound_data(actor: Node3D) -> Array:
	var body: MeshInstance3D = actor._mesh
	var frame := WoundSkin.rest_frame(actor, actor.skeleton)
	var zones := PackedInt32Array()
	for i in actor.skeleton.get_bone_count():
		zones.append(1 + WoundModel.ZONES.find(WoundModel.zone_of(String(actor.skeleton.get_bone_name(i)).trim_prefix(EnemyRig.P))))
	for mesh: ArrayMesh in [body.mesh] + body.get_meta(&"infected_parts"):
		if not WoundSkin._ready_made(mesh):
			return ["%s %s: no wound data" % [actor.variant, mesh.resource_name]]
		var a := mesh.surface_get_arrays(0)
		var want := WoundSkin._custom(a, frame, zones)
		var have: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
		for i in want.size():
			if absf(want[i] - have[i]) > 0.002:
				return ["%s %s: wound data differs at vertex %d, slot %d: %.3f, expected %.3f" % [actor.variant, mesh.resource_name, i / 4, i % 4, have[i], want[i]]]
	return []
