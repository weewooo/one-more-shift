class_name HookAssist
extends RefCounted
## Picks what the player wanted when the hook ray just misses. Pure scoring plus the ray work, no state and no nodes, so
## the client and the host choose the same thing from the same command. The view never moves, only the hook turns.
## Order: whatever the exact ray meets wins (enemy, barrel, hazard, marked anchor). Bare wall counts as a hit too, but an
## enemy or an anchor very close to the crosshair beats it. If the ray meets nothing, edges near the aim can catch it.
## Numbers: CombatTuning group Hook assist. Strength: GameSettings `hook_assist`, sent along in InputCmd.assist.

enum Kind { ENEMY, HAZARD, ANCHOR, EDGE, WALL, PART }
const ANCHORS := &"grapple_anchor"
const SETTING := &"hook_assist"
const RINGS := 3
const SPOKES := 12

static var _tuning: CombatTuning

static func tuning() -> CombatTuning:
	if _tuning == null:
		_tuning = load("res://game/data/default_combat.tres")
	return _tuning

static func strength(level: int) -> float:
	var t := tuning()
	return t.assist_strength[clampi(level, 0, t.assist_strength.size() - 1)] * CombatRules.current().hook_assist_mult

## Allowed miss in degrees: wide up close, narrow far away.
static func cone(dist: float, reach: float, amount: float, t: CombatTuning) -> float:
	return lerpf(t.assist_cone_near, t.assist_cone_far, smoothstep(t.assist_near, reach, dist)) * amount

## Degrees between `way` and the path the crosshair took from `trail` to `now`.
static func swept_error(trail: Vector3, now: Vector3, way: Vector3) -> float:
	var best := now.angle_to(way)
	if trail.length_squared() > 0.5 and trail.angle_to(now) < 1.2:
		for i in 5:
			best = minf(best, trail.slerp(now, i / 5.0).angle_to(way) if trail.angle_to(now) > 0.001 else best)
	return rad_to_deg(best)

## Lower is better. `miss` in degrees after the target's own size. INF = not allowed.
static func score(kind: Kind, miss: float, swept: float, limit: float, dist: float, reach: float, ahead: float, t: CombatTuning) -> float:
	if dist > reach:
		return INF
	if kind == Kind.WALL:
		return t.assist_wall_bias
	var passed := swept < miss * 0.5
	if limit <= 0.0 or miss > limit * (t.assist_sweep_reach if passed else 1.0):
		return INF
	var out := miss / limit + t.assist_distance_weight * dist / reach - t.assist_motion_weight * maxf(0.0, ahead)
	if passed:
		out -= t.assist_sweep_bonus
	return out + (t.assist_edge_bias if kind == Kind.EDGE else (t.assist_anchor_bias if kind == Kind.ANCHOR else 0.0))

static func best(options: Array) -> Dictionary:
	var out := {}
	for o: Dictionary in options:
		if float(o["score"]) < INF and (out.is_empty() or float(o["score"]) < float(out["score"])):
			out = o
	return out

static func usable(collider: Object) -> bool:
	return collider is StaticBody3D and not (collider as Node).is_in_group(Grapple.NO_GRAPPLE)

static func _ray(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, 1))

static func _ahead(velocity: Vector3, way: Vector3) -> float:
	return velocity.normalized().dot(way) * clampf(velocity.length() / 8.0, 0.0, 1.0)

## Best point for the rope: {kind, point, score, direct} or {}. Same result on both sides of a network game: it only
## reads static geometry and the command.
static func geometry(player: CharacterBody3D, origin: Vector3, basis: Basis, trail: Vector3, reach: float, amount: float) -> Dictionary:
	var t := tuning()
	var space := player.get_world_3d().direct_space_state
	var fwd := -basis.z.normalized()
	var straight := _ray(space, origin, origin + fwd * reach)
	var direct := not straight.is_empty() and usable(straight["collider"])
	var options: Array = []
	if direct:
		options.append({"kind": Kind.WALL, "point": straight["position"], "direct": true, "score": t.assist_wall_bias})
	if amount <= 0.0:
		return best(options)
	for a in player.get_tree().get_nodes_in_group(ANCHORS):
		var mark := a as Node3D
		if mark == null or not mark.is_inside_tree():
			continue
		var to := mark.global_position - origin
		var dist := to.length()
		if dist > reach or dist < 1.0 or to.dot(fwd) <= 0.0:
			continue
		var way := to / dist
		var limit := cone(dist, reach, amount, t)
		var miss := maxf(0.0, rad_to_deg(fwd.angle_to(way)) - rad_to_deg(atan(t.assist_anchor_size / dist)))
		if miss > limit * t.assist_sweep_reach:
			continue
		var hit := _ray(space, origin, origin + way * minf(reach, dist + 0.7))
		if hit.is_empty() or not usable(hit["collider"]) or (hit["position"] as Vector3).distance_to(mark.global_position) > 0.9:
			continue
		options.append({"kind": Kind.ANCHOR, "point": hit["position"], "direct": false,
			"score": score(Kind.ANCHOR, miss, swept_error(trail, fwd, way), limit, dist, reach, _ahead(player.velocity, way), t)})
	if not direct and straight.is_empty():
		var edge := _edge(player, space, origin, basis, trail, reach, amount, t)
		if not edge.is_empty():
			options.append(edge)
	return best(options)

## The ray left the level: the nearest border of something solid around it, found with rings of rays and then narrowed.
static func _edge(player: CharacterBody3D, space: PhysicsDirectSpaceState3D, origin: Vector3, basis: Basis, trail: Vector3, reach: float, amount: float, t: CombatTuning) -> Dictionary:
	var fwd := -basis.z.normalized()
	var widest := t.assist_cone_near * amount
	var out := {}
	for ring in RINGS:
		for spoke in SPOKES:
			var spin := TAU * (spoke + 0.5 * (ring % 2)) / SPOKES
			var side := (basis.x * cos(spin) + basis.y * sin(spin)).normalized()
			var far := deg_to_rad(widest * (ring + 1) / RINGS)
			var hit := _ray(space, origin, origin + (fwd * cos(far) + side * sin(far)) * reach)
			if hit.is_empty() or not usable(hit["collider"]):
				continue
			var near := deg_to_rad(widest * ring / RINGS)
			for i in 4:
				var mid := (near + far) * 0.5
				var closer := _ray(space, origin, origin + (fwd * cos(mid) + side * sin(mid)) * reach)
				if closer.is_empty() or not usable(closer["collider"]):
					near = mid
				else:
					far = mid
					hit = closer
			var point: Vector3 = hit["position"]
			var dist := origin.distance_to(point)
			var way := (point - origin) / dist
			var value := score(Kind.EDGE, rad_to_deg(far), swept_error(trail, fwd, way), cone(dist, reach, amount, t), dist, reach, _ahead(player.velocity, way), t)
			if value < float(out.get("score", INF)):
				out = {"kind": Kind.EDGE, "point": point, "direct": false, "score": value}
		if not out.is_empty():
			break
	return out

## Shield or other part that can be torn off: {kind, part, point, score, direct, mark}. A little better than an enemy at the
## same place, so the crosshair on the front of a bearer means the shield.
static func part(player: CharacterBody3D, lash: Lash, origin: Vector3, fwd: Vector3, trail: Vector3, amount: float, exact: float) -> Dictionary:
	if not CombatRules.current().can_rip_parts:
		return {}
	var t := tuning()
	var reach := t.lash_range * float(lash._m().lash_range_mult)
	var options: Array = []
	for n in player.get_tree().get_nodes_in_group(RipPart.GROUP):
		var item := n as RipPart
		if item == null or not item.can_rip(origin):
			continue
		var point := item.hook_point()
		var to := point - origin
		var dist := to.length()
		if dist > reach or dist < 0.8 or to.dot(fwd) <= 0.0:
			continue
		var miss := Launch.aim_error_deg(origin, fwd, point, item.hook_radius())
		var direct := miss <= exact
		var swept := maxf(0.0, swept_error(trail, fwd, to / dist) - rad_to_deg(atan(item.hook_radius() / dist)))
		var value := score(Kind.PART, miss, swept if amount > 0.0 else miss, maxf(exact, cone(dist, reach, amount, t)), dist, reach, _ahead(player.velocity, to / dist), t)
		if value == INF:
			continue
		var ray := PhysicsRayQueryParameters3D.create(origin, point, 1)
		ray.exclude = item.own_bodies()
		if not player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			continue
		options.append({"kind": Kind.PART, "part": item, "point": point, "direct": direct, "mark": true, "score": value - (11.0 if direct else 0.05)})
	return best(options)

## Enemies and loose props: {kind, target, point, score, direct}. `exact` is the plain aim cone that needs no assist.
static func target(player: CharacterBody3D, lash: Lash, origin: Vector3, fwd: Vector3, trail: Vector3, amount: float, exact: float) -> Dictionary:
	var t := tuning()
	var space := player.get_world_3d().direct_space_state
	var reach := t.lash_range * float(lash._m().lash_range_mult)
	var options: Array = []
	for n in Launch.targets(player.get_tree()):
		if not lash.can_lash(n):
			continue
		var point := Launch.point_of(n)
		var to := point - origin
		var dist := to.length()
		if dist > reach or dist < 0.8 or to.dot(fwd) <= 0.0:
			continue
		var miss := Launch.aim_error_deg(origin, fwd, point, Launch.radius_of(n))
		var direct := miss <= exact
		var limit := maxf(exact, cone(dist, reach, amount, t) * (1.0 if HazardMagnet.steers(n) else t.assist_prop_share))
		var swept := maxf(0.0, swept_error(trail, fwd, to / dist) - rad_to_deg(atan(Launch.radius_of(n) / dist)))
		var speed: Variant = n.get("velocity")
		if speed is Vector3 and amount > 0.0 and (speed as Vector3).length() > 1.0:
			# A runner was where the crosshair points a moment ago.
			swept = minf(swept, Launch.aim_error_deg(origin, fwd, point - speed * t.assist_reaction, Launch.radius_of(n)))
		var value := score(Kind.ENEMY, miss, swept if amount > 0.0 else miss, limit, dist, reach, _ahead(player.velocity, to / dist), t)
		if value == INF:
			continue
		if not HazardMagnet.steers(n):
			value += t.assist_anchor_bias
		var ray := PhysicsRayQueryParameters3D.create(origin, point, 1)
		if n is CollisionObject3D:
			ray.exclude = [(n as CollisionObject3D).get_rid()]
		if not space.intersect_ray(ray).is_empty():
			continue
		options.append({"kind": Kind.ENEMY, "target": n, "point": point, "direct": direct, "score": value - (10.0 if direct else 0.0)})
	return best(options)
