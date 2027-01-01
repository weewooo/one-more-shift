extends RefCounted
## Rivet Arc and Furnace 8 beyond their bullets: current that jumps and stuns, fire that burns and goes over. In every mode, so half of
## it runs without the Zombie flag.
const Hits := preload("res://game/combat/kiln_hits.gd")
const Arsenal := preload("res://game/weapons/kiln_arsenal.gd")
const Rules := preload("res://game/modes/survival_rules.gd")
const Volley := preload("res://game/weapons/pellet_volley.gd")
const WoundModel := preload("res://game/enemies/gore/wound_model.gd")

func run() -> Array:
	var failures := []
	for id in [&"kiln_arc", &"kiln_scatter"]:
		var gun := Arsenal.stock(id)
		if Arsenal.about(id) == "" or Arsenal.about(&"ar") != "":
			failures.append("%s does not say what it does" % id)
		for rank in 3:
			var info := {}
			Arsenal.mark_hit(gun, info)
			if not info.has("kiln_effect") or info.kiln_tier != rank:
				failures.append("Weapon refit lost its effect or tier")
				break
			var secondary := Hits.secondary(gun, info.kiln_effect, rank, Vector3.ZERO, Vector3.RIGHT)
			var how := Rules.how_killed(secondary)
			if not secondary.player_shot or secondary.weapon != gun or not secondary.kiln_secondary:
				failures.append("Secondary lost player or weapon credit")
			if how != &"body" or secondary.has("last_bullet") or secondary.has("pellet_hits"):
				failures.append("Secondary duplicated direct-hit rewards")
			if WoundModel.kind_of(secondary) != (&"shock" if id == &"kiln_arc" else &"burn"):
				failures.append("%s tears flesh with its second effect" % id)
			if rank < 2:
				gun = Arsenal.upgrade(gun)
	for i in [1, 2]:
		if Hits.tune.arc_damage[i] <= Hits.tune.arc_damage[i-1] or Hits.tune.burn_damage[i] <= Hits.tune.burn_damage[i-1]:
			failures.append("Kiln tiers must improve both effects")
	_balance(failures)
	return failures

## Neither gun is the only sensible one: weaker than the plain gun of its kind against one, better against three.
func _balance(failures: Array) -> void:
	var arc := Arsenal.stock(&"kiln_arc")
	var fire := Arsenal.stock(&"kiln_scatter")
	var pump := Arsenal.stock(&"pump")
	var sable := Arsenal.stock(&"dmr")
	var burn: float = Hits.tune.burn_damage[0] * Hits.tune.burn_ticks
	if arc.damage >= sable.damage or arc.damage / arc.fire_interval >= sable.damage / sable.fire_interval:
		failures.append("Rivet Arc beats the Sable against a single man")
	if (arc.damage + Hits.tune.arc_jumps * Hits.tune.arc_damage[0]) <= sable.damage:
		failures.append("Rivet Arc has nothing for it against three")
	for m in [2.0, 8.0, 15.0, 25.0]:
		if fire.damage_at(WeaponDef.Zone.BODY, m) * fire.pellets >= pump.damage_at(WeaponDef.Zone.BODY, m) * pump.pellets * 0.75:
			failures.append("Furnace 8 hits as hard as the Bulwark at %d m" % m)
	if fire.damage * fire.pellets + burn >= pump.damage * pump.pellets or fire.damage * fire.pellets + 2.0 * burn <= pump.damage * pump.pellets:
		failures.append("Furnace 8 must stay below the Bulwark against one and beat it once the fire has gone over")
	# Zombie, round 1: one bullet into the head is enough.
	if arc.damage * arc.head_multiplier < Rules.health(1) or fire.damage * fire.head_multiplier * fire.pellets * 0.62 < Rules.health(1):
		failures.append("A head shot in round 1 no longer kills")

func _actor(room: Node3D, at: Vector3, soldier := false) -> Rifleman:
	var actor := (load("res://game/enemies/rifleman.tscn") as PackedScene).instantiate() as Rifleman
	if not soldier:
		actor.config = Rules.config(10, Rules.Kind.WALKER)   # survives one volley, a round 1 body would not
		# The volleys below deal 1 damage per pellet but carry the full wound load of the gun. Here only the fire's damage counts.
		actor.config.trauma_threshold *= 2.0
		actor.variant = actor.config.role
	actor.position = at
	actor.ai_enabled = false
	room.add_child(actor)
	actor.set_physics_process(false)
	return actor

func _volley(actor: Rifleman, gun: WeaponDef) -> void:
	var box := actor.skeleton.get_node("HitSpine2/Hitbox") as Hitbox
	var volley := Volley.new()
	for i in gun.pellets:
		var info := {"weapon": gun, "player_shot": true, "point": actor.aim_point(),
			"dir": Vector3.FORWARD, "normal": Vector3.BACK, "distance": 8.0}
		Arsenal.mark_hit(gun, info)
		volley.add(actor, box, WeaponDef.Zone.BODY, 1.0, info)
	volley.resolve()

func _wall(room: Node3D, at: Vector3) -> void:
	var wall := StaticBody3D.new()
	wall.position = at
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.12, 3.0, 1.2)
	cs.shape = shape
	wall.add_child(cs)
	room.add_child(wall)

func play(tree: SceneTree) -> Array:
	var failures := []
	var saved: Variant = tree.get_meta(&"oms_survival") if tree.has_meta(&"oms_survival") else null
	tree.remove_meta(&"oms_survival")
	var room := Node3D.new()
	room.position = Vector3(110, 30, 110)
	tree.root.add_child(room)
	await _current(tree, room, failures)
	await _fire(tree, room, failures)
	room.queue_free()
	if saved != null:
		tree.set_meta(&"oms_survival", saved)
	await tree.process_frame
	return failures

func _current(tree: SceneTree, room: Node3D, failures: Array) -> void:
	var primary := _actor(room, Vector3.ZERO)
	var blocked := _actor(room, Vector3.RIGHT * 1.5)
	var clear := _actor(room, Vector3.FORWARD * 2.5)
	var second := _actor(room, Vector3.FORWARD * 4.5)
	var third := _actor(room, Vector3.FORWARD * 6.5)
	var man := _actor(room, Vector3.BACK * 20.0, true)
	_wall(room, Vector3(0.75, 1.0, 0))
	await tree.physics_frame
	await tree.physics_frame
	var arc := Arsenal.stock(&"kiln_arc")
	var first := {"weapon": arc, "player_shot": true, "point": primary.aim_point(),
			"dir": Vector3.FORWARD, "tags": ["headshot"], "last_bullet": true}
	Arsenal.mark_hit(arc, first)
	var hp := clear.damageable.health
	primary.damageable.take_damage(999.0, first)
	Hits.after_hit(primary, first)
	for victim: Rifleman in [clear, second]:
		if not is_equal_approx(victim.damageable.health, hp - Hits.tune.arc_damage[0]):
			failures.append("Lethal arc did not jump on from body to body")
		var it := victim.get_node_or_null(^"KilnAilment")
		if it == null or it.shock_left <= 0.0:
			failures.append("The current did not stun whom it jumped to")
	if blocked.damageable.health != hp or third.damageable.health != hp:
		failures.append("Arc crossed a wall or hit more than two others")
	# Nobody is held for good: the next hit hurts, but he is only stopped again after a rest.
	var hit := {"weapon": arc, "player_shot": true, "point": man.aim_point(), "dir": Vector3.FORWARD, "tags": []}
	Arsenal.mark_hit(arc, hit)
	man.damageable.take_damage(1.0, hit.duplicate())
	var it := man.get_node_or_null(^"KilnAilment")
	if it == null or not is_equal_approx(it.shock_left, Hits.tune.stun):
		failures.append("A soldier is not stunned outside of Zombie")
	else:
		it.set_physics_process(false)
		it._physics_process(0.01)
		if man._stun <= 0.0 or man._flinch_t <= 0.0:
			failures.append("A stunned soldier goes on shooting")
		it._physics_process(Hits.tune.stun)
		man.damageable.take_damage(1.0, hit.duplicate())
		if it.shock_left > 0.0:
			failures.append("Current holds a soldier for good")
		it._physics_process(Hits.tune.stun_rest)
		man.damageable.take_damage(1.0, hit.duplicate())
		if it.is_queued_for_deletion():
			it = null
		elif it.shock_left <= 0.0:
			failures.append("A rested soldier is not stunned again")
	var puddle := LivePuddleHazard.new()
	room.add_child(puddle)
	puddle.global_position = third.global_position
	await tree.physics_frame
	var wet := {"weapon": arc, "player_shot": true, "point": third.aim_point(), "dir": Vector3.FORWARD, "tags": []}
	Arsenal.mark_hit(arc, wet)
	third.damageable.take_damage(1.0, wet)
	Hits.after_hit(third, wet)
	if puddle.phase == TrapHazard.Phase.READY:
		failures.append("Current in a man who stands in the puddle leaves the water dead")
	puddle.free()
	for e: Rifleman in [primary, blocked, clear, second, third, man]:
		e.free()

func _fire(tree: SceneTree, room: Node3D, failures: Array) -> void:
	var lit := _actor(room, Vector3(0, 0, 40))
	var touched := _actor(room, Vector3(1.0, 0, 40))
	var far := _actor(room, Vector3(5.0, 0, 40))
	await tree.physics_frame
	var scatter := Arsenal.upgrade(Arsenal.stock(&"kiln_scatter"))
	var hp := lit.damageable.health
	_volley(lit, scatter)
	var it := lit.get_node_or_null(^"KilnAilment")
	if it == null or it.ticks != Hits.tune.burn_ticks:
		failures.append("Resolved pellets did not ignite")
		return
	it.set_physics_process(false)
	it._physics_process(Hits.tune.burn_interval + 0.001)
	var over := touched.get_node_or_null(^"KilnAilment")
	if over == null or over.ticks != ceili(Hits.tune.burn_ticks * Hits.tune.spread_share) or over.step != 1:
		failures.append("Fire did not go over to a body that touches")
	else:
		over.set_physics_process(false)
	if far.has_node(^"KilnAilment"):
		failures.append("Fire jumped five metres")
	_volley(lit, scatter)
	if lit.get_node(^"KilnAilment") != it or it.ticks != Hits.tune.burn_ticks:
		failures.append("A second volley did not start the same fire again, or stacked it")
	for i in Hits.tune.burn_ticks:
		it._physics_process(Hits.tune.burn_interval + 0.001)
	var total: float = 2.0 * scatter.pellets + (Hits.tune.burn_ticks + 1) * Hits.tune.burn_damage[1]
	if it.ticks != 0 or not is_equal_approx(lit.damageable.health, maxf(0.0, hp - total)):
		failures.append("Burning exceeded its budget: %.1f of %.1f health left, expected %.1f" % [lit.damageable.health, hp, hp - total])
	# Whoever burned a moment ago is not lit again by the one he lit.
	if over != null:
		over._physics_process(Hits.tune.burn_interval + 0.001)
		if it.ticks > 0:
			failures.append("Two bodies light each other for ever")
	var barrel := ExplosiveBarrel.new()
	room.add_child(barrel)
	barrel.global_position = far.global_position + Vector3(0.9, 0.5, 0)
	await tree.physics_frame
	_volley(far, scatter)
	var hot := far.get_node(^"KilnAilment")
	hot._physics_process(Hits.tune.burn_interval + 0.001)
	if barrel.damageable.alive:
		failures.append("A burning body leaves a barrel cold")
