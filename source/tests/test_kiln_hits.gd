extends RefCounted

const Hits := preload("res://game/combat/kiln_hits.gd")
const Arsenal := preload("res://game/weapons/kiln_arsenal.gd")
const Rules := preload("res://game/modes/survival_rules.gd")
const Volley := preload("res://game/weapons/pellet_volley.gd")

func run() -> Array:
	var failures := []
	for id in [&"kiln_arc", &"kiln_scatter"]:
		var gun := Arsenal.stock(id)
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
			if rank < 2:
				gun = Arsenal.upgrade(gun)
	for i in [1, 2]:
		if Hits.tune.arc_damage[i] <= Hits.tune.arc_damage[i-1] or Hits.tune.burn_damage[i] <= Hits.tune.burn_damage[i-1]:
			failures.append("Kiln tiers must improve both effects")
	return failures

func _actor(room: Node3D, at: Vector3) -> Rifleman:
	var actor := (load("res://game/enemies/rifleman.tscn") as PackedScene).instantiate() as Rifleman
	actor.config = Rules.config(10, Rules.Kind.WALKER)   # survives one volley, a round 1 body would not
	# The volleys below deal 1 damage per pellet but carry the full wound load of the gun. Two of them destroy a torso at 585,
	# long after the real damage has killed. Here only the fire's damage counts, so the body gets twice the limit.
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

func play(tree: SceneTree) -> Array:
	var failures := []
	var saved: Variant = tree.get_meta(&"oms_survival") if tree.has_meta(&"oms_survival") else null
	tree.set_meta(&"oms_survival", true)
	var room := Node3D.new()
	room.position = Vector3(110, 30, 110)
	tree.root.add_child(room)
	var primary := _actor(room, Vector3.ZERO)
	var blocked := _actor(room, Vector3.RIGHT * 1.5)
	var clear := _actor(room, Vector3.FORWARD * 2.5)
	var spare := _actor(room, Vector3.FORWARD * 3.5)
	var wall := StaticBody3D.new()
	wall.position = Vector3(0.75, 1.0, 0)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.12, 3.0, 1.2)
	cs.shape = shape
	wall.add_child(cs)
	room.add_child(wall)
	await tree.physics_frame
	await tree.physics_frame
	var arc := Arsenal.stock(&"kiln_arc")
	var first := {"weapon": arc, "player_shot": true, "point": primary.aim_point(),
			"dir": Vector3.FORWARD, "tags": ["headshot"], "last_bullet": true}
	Arsenal.mark_hit(arc, first)
	var hp := clear.damageable.health
	primary.damageable.take_damage(999.0, first)
	Hits.after_hit(primary, first)
	if not is_equal_approx(clear.damageable.health, hp - Hits.tune.arc_damage[0]):
		failures.append("Lethal arc did not jump to the nearest visible infected")
	if blocked.damageable.health != hp or spare.damageable.health != hp:
		failures.append("Arc crossed a wall or hit more than one secondary")
	var scatter := Arsenal.upgrade(Arsenal.stock(&"kiln_scatter"))
	_volley(spare, scatter)
	var burn := spare.get_node_or_null("KilnBurn")
	if burn == null:
		failures.append("Resolved pellets did not ignite")
	else:
		burn.set_physics_process(false)
		burn.call("_physics_process", Hits.tune.burn_interval + 0.001)
		_volley(spare, scatter)
		if spare.get_node("KilnBurn") != burn or burn.get("_remaining") != Hits.tune.burn_ticks - 1:
			failures.append("Pellet batches renewed the active burn")
		for i in Hits.tune.burn_ticks - 1:
			burn.call("_physics_process", Hits.tune.burn_interval + 0.001)
		var total := 2.0 * scatter.pellets + Hits.tune.burn_ticks * Hits.tune.burn_damage[1]
		if not burn.is_queued_for_deletion() or not is_equal_approx(spare.damageable.health, hp - total):
			failures.append("Incendiary damage or expiry exceeded its budget: %.1f of %.1f health left, expected %.1f" % [spare.damageable.health, hp, hp - total])
	room.queue_free()
	tree.set_meta(&"oms_survival", saved)
	await tree.process_frame
	return failures
