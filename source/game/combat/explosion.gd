class_name Explosion
extends RefCounted
## A grenade and the barrels it ignites synchronously share one damage ledger.
## Independent blasts outside that call keep their normal behaviour.
static var _chain := {}

static func _blocked(src: Node3D, target: Node3D, pos: Vector3, point: Vector3) -> bool:
	if pos.distance_squared_to(point) < 0.0001:
		return false
	var skip: Array[RID] = []
	if src is CollisionObject3D:
		skip.append(src.get_rid())
	if target is CollisionObject3D:
		skip.append(target.get_rid())
	var query := PhysicsRayQueryParameters3D.create(pos, point, 1, skip)
	return not src.get_world_3d().direct_space_state.intersect_ray(query).is_empty()

static func detonate(src: Node3D, pos: Vector3, tags: Array, tuning: CombatTuning, grenade := false) -> void:
	if NetShare.guest() and not tags.has("player_grenade"):
		Sfx.play_at(src, pos, &"explosion", &"land", 0.08, 6.0)
		return                   # the host works out who is hurt
	var previous := _chain
	if grenade:
		_chain = {}
		_chain[src] = true
	var covered := grenade or (not _chain.is_empty() and tags.has("player_grenade"))
	var tree := src.get_tree()
	tree.call_group(&"hanging_fixtures", &"blast", pos)
	tree.call_group(&"enemy", &"hear_blast", pos)
	var tg := Launch.merge_tags(tags, ["environment:explosion"])
	var radius := tuning.explosion_radius
	var targets := Launch.targets(tree)
	# Resolve direct character hits before a nearby drum can consume their damage entry.
	if covered:
		targets.sort_custom(func(a: Node3D, b: Node3D) -> bool:
			return not a.is_in_group(&"explosive") and b.is_in_group(&"explosive"))
		_hurt_player(src, pos, tg, tuning, true)
	for n in targets:
		if not is_instance_valid(n) or n == src or (covered and _chain.has(n)):
			continue
		var p := Launch.point_of(n)
		var d := p.distance_to(pos)
		if d > radius or (covered and _blocked(src, n, pos, p)):
			continue
		var f := 1.0 - smoothstep(0.75, radius, d) if grenade else 1.0 - 0.8 * d / radius
		if f <= 0.0:
			continue
		if covered:
			_chain[n] = true
		var dir := p - pos
		dir = dir.normalized() if dir.length() > 0.05 else Vector3.UP
		var info := {"source": "explosion", "environment": "explosion", "dir": dir, "point": p,
				"blast_origin": pos, "blast_falloff": f, "impulse": 0.0, "tags": tg.duplicate()}
		if grenade:
			info["player_grenade"] = true
			info["blast_distance"] = d
			info["blast_radius"] = radius
		var dmg: Variant = n.get("damageable")
		if dmg is Damageable:
			dmg.take_damage(tuning.explosion_damage * lerpf(tuning.explosion_edge if grenade else 0.0, 1.0, f), info)
		var vel := (dir + Vector3(0, 0.7, 0)).normalized() * tuning.explosion_launch_speed * f
		Launch.launch(n, vel, {"tags": tg})
		Launch.slowmo(n, &"explosion", 0.4, 0.5)
	if not covered:
		_hurt_player(src, pos, tg, tuning, false)
	if grenade:
		_chain = previous
	Sfx.play_at(src, pos, &"explosion", &"land", 0.08, 6.0)

static func _hurt_player(src: Node3D, pos: Vector3, tags: Array, tuning: CombatTuning, covered: bool) -> void:
	for pl in Launch.players(src.get_tree()):
		_hurt_one(pl as Node3D, src, pos, tags, tuning, covered)

static func _hurt_one(pl: Node3D, src: Node3D, pos: Vector3, tags: Array, tuning: CombatTuning, covered: bool) -> void:
	if pl == null or (covered and _chain.has(pl)):
		return
	var radius := tuning.explosion_radius
	var pd := pl.global_position.distance_to(pos)
	var ph: Variant = pl.get("health")
	if pd >= radius or ph == null:
		return
	if covered:
		if _blocked(src, pl, pos, pl.global_position + Vector3.UP):
			return
		_chain[pl] = true
	ph.damageable.take_damage(tuning.explosion_player_damage * (1.0 - pd / radius), {"source": "explosion", "tags": tags.duplicate()})
