class_name ChunkEncounters
extends Node
## Enemy encounters for streamed chunks. A chunk is "armed" while it is 1-3 route steps ahead of the player: enemies spawn on its
## spawn slots (never within MIN_DIST of the player, never in view with a clear line), kinds from EncounterPlan.plan where the
## room number ramps with route depth. Enemies live under a per-chunk container (own SquadBoard) so they vanish with the chunk.
## Escalation per hall (EncounterPlan): count, role mix, heavies and hot-hall bounty grow with the hall index.
## A global budget caps live enemies. Optional bonus goal: enough kills in a chunk with a roller door open it and drop an ammo cache.

const RIFLEMAN := preload("res://game/enemies/rifleman.tscn")
const DIFFICULTY := preload("res://game/settings/difficulty.gd")
const ScarceAmmo := preload("res://game/combat/scarce_ammo.gd")
const MIN_DIST := 16.0
const TICK := 0.12

@export var budget := 10
@export var depth_per_room := 6
@export var enabled := true
var streamer: ChunkStreamer
var armed := {}                 ## idx -> {container, want, spawned, kills, goal, rng, done}
var total_spawned := 0
var min_spawn_dist := INF       ## smallest player distance at any spawn (test evidence)
var _t := 0.0
var _spawned := false
var _route: ChunkGenerator
var _spent := {}                ## entered or engaged: never replenish this location on the same run
var _encounter_frame := -1
# A local combat history keeps pacing independent of the audio settings.
var _recent := CombatIntensity.new()
var _alive := 0
var _alive_heavy := 0
var _spawn_body := CapsuleShape3D.new()
var _hall := 0
var hall_stats := {}            ## hall -> {spawned, kinds{kind:n}, hot} (telemetry for the escalation report)

const MAX_HEAVY_ALIVE := 3      ## heavies are expensive: never more than this many live at once

## Escalation state for HUD / push meter. Also signalled: Events.encounter_tier_changed(hall, tier).
func hall_index() -> int:
	return maxi(_hall, 1)

func tier() -> int:
	return EncounterPlan.tier_for(hall_index())

func _ready() -> void:
	_spawn_body.height = 1.75
	_spawn_body.radius = 0.3
	Events.killed.connect(_on_killed)
	Events.hit.connect(_on_hit)
	Events.player_damaged.connect(_on_player_damaged)
	streamer.player_entered_chunk.connect(_on_entered)
	streamer.chunk_releasing.connect(_on_releasing)
	_prewarm()

func alive_count() -> int:
	var n := 0
	_alive_heavy = 0
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if is_instance_valid(e) and not e.is_dead():
			n += 1
			if e.get("variant") == &"heavy":
				_alive_heavy += 1
	return n

func want_for(depth: int) -> int:
	var run_seed := streamer.gen.seed_ if streamer and streamer.gen else 0
	var density := DIFFICULTY.scale(get_tree(), &"density") if is_inside_tree() else 1.0
	return EncounterPlan.plan(run_seed, depth, depth, depth_per_room, "", density).want

func room_for(depth: int) -> int:
	return EncounterPlan.hall_for(depth, depth_per_room)

func _on_player_damaged(amount: float, _info: Dictionary) -> void:
	_recent.add_heat(clampf(amount / 20.0, 0.3, 1.5))

func _recovery(depth: int) -> bool:
	var tree := get_tree()
	var net := tree.root.get_node_or_null("Net")
	var settings := tree.root.get_node_or_null("GameSettings")
	if settings == null or not EncounterPlan.adaptive_allowed(tree.has_meta(DailySeed.META),
			tree.has_meta(&"training_mode"), net != null and net.active, settings.difficulty_preset()):
		return false
	# Both halves of a fork must share a snapshot, even if armed on different ticks.
	for group: Dictionary in armed.values():
		if group.get("depth", -1) == depth:
			return group.recovery
	var player := streamer.player as Player
	if player == null or player.health == null or player.weapon_holder == null:
		return false
	var body := player.health.damageable
	if body == null or body.max_health <= 0.0:
		return false
	var capacity := 0
	var loaded := 0
	for slot: WeaponState in player.weapon_holder.states:
		if slot == null or slot.def == null:
			return false
		if slot.endless:
			continue                      # the pistol never runs out, it says nothing about the need
		capacity += slot.mag_cap() + slot.def.reserve_max
		loaded += slot.mag + slot.reserve
	if capacity <= 0:
		return false
	var ammo := float(loaded) / capacity
	return EncounterPlan.needs_recovery(body.health / body.max_health, ammo, _recent.level() == CombatIntensity.PEAK)

func _physics_process(dt: float) -> void:
	if NetShare.guest():
		return
	if not enabled or streamer == null or streamer.gen == null or streamer.player == null:
		return
	_recent.step(dt)
	_t += dt
	var frame := Engine.get_process_frames()
	if frame == _encounter_frame:
		return
	_encounter_frame = frame
	EnemyModelPool.top_up()
	if _t < TICK:
		return
	_t = 0.0
	var cd := streamer.cur_depth()
	var lane := (streamer.gen.placed[streamer.cur] as ChunkGenerator.Placed).lane
	var hall := _hall_at(streamer.cur)
	if hall != _hall:
		_hall = hall
		Events.encounter_tier_changed.emit(hall, EncounterPlan.tier_for(hall))
	_spawned = false
	var _tq := GenProf.t()
	_alive = alive_count()
	GenProf.mark("enc.alive", _tq, 0.5)
	var _te := GenProf.t()
	# Live insertion order reflects background build times, not travel order.
	# Give the next approach priority and balance its two lanes before filling
	# distant teams. A fresh door guard matters more than a third rifle.
	var queue: Array[int] = []
	for idx in streamer.live.keys():
		var p := streamer.gen.placed[idx] as ChunkGenerator.Placed
		if p.def.has_tag("start") or _spent.has(idx):
			continue
		if p.depth - cd < 1 or p.depth - cd > 3:
			continue
		if lane != "" and p.lane != "" and lane != p.lane:
			continue
		if not armed.has(idx):
			var container := Node3D.new()
			container.name = "Enemies"
			(streamer.live[idx] as Node3D).add_child(container)
			var r := RandomNumberGenerator.new()
			r.seed = hash([streamer.gen.seed_, idx])
			var recovery := _recovery(p.depth)
			var plan := _plan_for(idx, p, recovery)
			var quota := _quota(p, plan)
			armed[idx] = {"depth": p.depth, "recovery": recovery, "container": container, "want": quota, "plan": plan, "spawned": 0, "kills": 0, "goal": 0, "rng": r, "used": {}, "posts": PackedVector3Array(), "attempt": 0}
		if armed[idx].spawned < armed[idx].want:
			queue.append(idx)
	if _alive >= budget and not queue.is_empty():
		_release_rear_guard(cd)
		# Let the old body and its navigation agent leave before allocating.
		return
	queue.sort_custom(func(i: int, j: int) -> bool:
		var left := _fill_rank(armed[i])
		var right := _fill_rank(armed[j])
		return i < j if left == right else left < right)
	for idx in queue:
		_fill(idx)
		if _spawned:
			break
	GenProf.mark("enc.tick", _te)

func _fill_rank(a: Dictionary) -> int:
	return a.depth * 2 + a.spawned

## Hall number of a placed room. Push counts its own halls (push_encounters.gd).
func _hall_at(idx: int) -> int:
	return EncounterPlan.hall_for((streamer.gen.placed[idx] as ChunkGenerator.Placed).depth, depth_per_room)

func _plan_for(idx: int, p: ChunkGenerator.Placed, recovery: bool) -> Dictionary:
	return EncounterPlan.plan(streamer.gen.seed_, idx, p.depth, depth_per_room, p.lane, DIFFICULTY.scale(get_tree(), &"density"), recovery)

## Narrow approaches and the ramps of the garage cannot support a stacked group. Never remove the last slot of a bounty team.
func _quota(p: ChunkGenerator.Placed, plan: Dictionary) -> int:
	var quota: int = plan.want
	if int(plan.bounty_slot) < 0:
		if not p.def.has_tag("combat_room") and p.def.spawn_slots.size() <= 2:
			quota = mini(quota, 2)
		elif p.def.biome == &"garage":
			quota = mini(quota, 3)
	return quota

## A runner can leave the entire budget posted behind a closed route.
## Reclaim one distant, occluded guard, never a body in play or a bounty.
func _release_rear_guard(depth: int) -> void:
	var player := streamer.player
	var origin := player.global_position + Vector3.UP * 1.6
	for idx in armed:
		var a: Dictionary = armed[idx]
		if a.depth > depth - 2:
			continue
		for node in a.container.get_children():
			var guard := node as Rifleman
			if guard == null or guard.is_dead() or guard.mode != Rifleman.Mode.ALIVE or guard.has_meta(&"hot_bounty"):
				continue
			if guard.sees_player or guard.brain.since_seen < 3.0 or guard.global_position.distance_squared_to(origin) < 38.0 * 38.0:
				continue
			if guard.los(origin, guard.eye()) or guard.los(origin, guard.global_position + Vector3.UP * 0.35):
				continue
			guard.queue_free()
			_spent[idx] = true
			return

func _fill(idx: int) -> void:
	var a: Dictionary = armed[idx]
	if a["spawned"] >= a["want"] or _alive >= budget:
		return
	var room := streamer.live.get(idx) as ChunkBase
	if room == null or room._dyn_state != 2:
		return  # Include the finished machinery and shutters in clearance checks.
	var _tf := GenProf.t()
	var slots := streamer.get_spawn_slots(idx)
	GenProf.mark("enc.slots", _tf, 0.5)
	var r: RandomNumberGenerator = a["rng"]
	var order := range(slots.size())
	for i in range(order.size() - 1, 0, -1):          # deterministic shuffle
		var j := r.randi() % (i + 1)
		var tmp = order[i]
		order[i] = order[j]
		order[j] = tmp
	var player := streamer.player
	var used: Dictionary = a["used"]
	var kind: StringName = a.plan.kinds[a.spawned]
	order = _position_order(room, order, used, kind)
	var spacing := 6.5 if (streamer.gen.placed[idx] as ChunkGenerator.Placed).def.biome == &"garage" else 4.0
	for oi in order:
		if a["spawned"] >= a["want"] or _alive >= budget:
			return
		var s: Dictionary = slots[oi]
		if s["role"] == &"entrance" or used.has(oi):
			continue
		var pos: Vector3 = s["pos"]
		var _tw := GenProf.t()
		var _ok := _separated(a.posts, room.to_local(pos), spacing) and _allowed_for_all(pos)
		GenProf.mark("enc.allowed", _tw, 0.5)
		if not _ok or not _reachable(room, pos):
			continue
		used[oi] = true
		_post(idx, a, room, s, r)
		return            # the next spawn must wait a full TICK, including on fast hardware
	# If all authored markers were exposed, only probe one pair of alternate
	# posts per team per tick. No late arrivals once the player enters.
	var replacement := _alternate(room, a, spacing)
	if replacement.is_finite():
		_post(idx, a, room, {"pos": replacement}, r)

static func _separated(posts: PackedVector3Array, point: Vector3, spacing: float) -> bool:
	for prev in posts:
		if prev.distance_squared_to(point) < spacing * spacing:
			return false
	return true

func _alternate(room: ChunkBase, a: Dictionary, spacing: float) -> Vector3:
	var nav := room.get_node_or_null("Nav") as NavigationRegion3D
	if nav == null or not nav.enabled or nav.navigation_mesh == null or room._ent.is_empty() or room._ext.is_empty():
		return Vector3.INF
	var map := nav.get_navigation_map()
	if not map.is_valid() or NavigationServer3D.map_get_iteration_id(map) == 0:
		return Vector3.INF
	for probe in 2:
		var trial := int(a.attempt)
		a.attempt += 1
		var approach: Vector3 = room._ent[trial % room._ent.size()].pos
		var exit_point: Vector3 = room._ext[trial % room._ext.size()].pos
		var mid := approach.lerp(exit_point, 0.42 + 0.15 * float(trial / 2 % 3))
		var side := (exit_point - approach).cross(Vector3.UP).normalized()
		if not room._covers.is_empty() and trial % 4 < 2:
			mid = room._covers[trial / 2 % room._covers.size()]
		mid += side * (1.4 if trial % 2 == 0 else -1.4)
		var candidate := NavigationServer3D.region_get_closest_point(nav.get_rid(), room.to_global(mid))
		var floor_ray := PhysicsRayQueryParameters3D.create(candidate + Vector3.UP * 0.5, candidate - Vector3.UP * 0.65, 1)
		var hit := room.get_world_3d().direct_space_state.intersect_ray(floor_ray)
		if hit.is_empty():
			continue
		var feet: Vector3 = hit.position
		var local := room.to_local(feet)
		if not _separated(a.posts, local, spacing) or not _safe_post(room, local):
			continue
		if _allowed_for_all(feet) and _reachable(room, feet):
			return feet
	return Vector3.INF

static func _safe_post(room: ChunkBase, point: Vector3) -> bool:
	for port: ConnectorDef in room._ent + room._ext:
		if port.pos.distance_squared_to(point) < 9.0:
			return false
	for hazard in room._hazards:
		if point.distance_squared_to(hazard.pos) < 2.5 * 2.5:
			return false
	return true

func _post(idx: int, a: Dictionary, room: ChunkBase, s: Dictionary, r: RandomNumberGenerator) -> void:
	var posts: PackedVector3Array = a.posts
	posts.append(room.to_local(s.pos))
	a.posts = posts
	if not room._ent.is_empty():
		var entry: ConnectorDef = room._ent[int(a.spawned) % room._ent.size()]
		s["watch"] = room.to_global(entry.pos)
	_spawn(idx, a, s, r)
	_alive += 1
	_spawned = true

## Nobody who plays here may see or stand near a new enemy.
func _allowed_for_all(pos: Vector3) -> bool:
	for p in NetShare.players(get_tree()) if NetShare.online() else [streamer.player]:
		if not _allowed(p, pos):
			return false
	return true

func _allowed(player: Node3D, pos: Vector3) -> bool:
	var pp := player.global_position
	if pp.distance_to(pos) < MIN_DIST:
		return false                      # cheap reject before any ray
	var cam := player.get_node_or_null("CameraRig/Camera3D") as Camera3D
	var fwd: Vector3 = -cam.global_basis.z if cam != null else -player.global_basis.z
	var q := PhysicsRayQueryParameters3D.create(pp + Vector3(0, 1.6, 0), pos + Vector3(0, 1.6, 0), 1)
	var space := player.get_world_3d().direct_space_state
	var clear := space.intersect_ray(q).is_empty()
	if not EnemyArena.spawn_allowed(pp, fwd, pos, clear, MIN_DIST):
		return false
	# A narrow post can hide the centreline without hiding both shoulders.
	if cam != null:
		var shoulder := pos + Vector3.UP * 1.4
		var edge := cam.global_basis.x * _spawn_body.radius
		for probe: Vector3 in [pos + Vector3.UP * 0.35, pos + Vector3.UP, pos + Vector3.UP * 1.7, shoulder + edge, shoulder - edge]:
			if cam.is_position_in_frustum(probe) and space.intersect_ray(PhysicsRayQueryParameters3D.create(cam.global_position, probe, 1)).is_empty():
				return false
	var floor_ray := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 0.25, pos - Vector3.UP * 0.3, 1)
	var floor_hit := space.intersect_ray(floor_ray)
	if floor_hit.is_empty() or floor_hit.normal.y < 0.85 or not (floor_hit.collider is StaticBody3D):
		return false
	var body := PhysicsShapeQueryParameters3D.new()
	body.shape = _spawn_body
	body.collision_mask = 1 | 8
	body.transform.origin = pos + Vector3.UP * (_spawn_body.height * 0.5 + 0.04)
	return space.intersect_shape(body, 1).is_empty()

## Static floor alone can be an isolated roof. Project onto this room's own mesh,
## then reject partial paths that stop at the edge of a disconnected island.
static func _reachable(room: ChunkBase, feet: Vector3) -> bool:
	var nav := room.get_node_or_null("Nav") as NavigationRegion3D
	if nav == null or not nav.enabled or nav.navigation_mesh == null:
		return false
	var map := nav.get_navigation_map()
	if not map.is_valid() or NavigationServer3D.map_get_iteration_id(map) == 0:
		return false
	var goal := NavigationServer3D.region_get_closest_point(nav.get_rid(), feet)
	if goal.distance_squared_to(feet) > 0.64:
		return false
	for entry: ConnectorDef in room._ent:
		var door := room.to_global(entry.pos - entry.facing * 1.5)
		var start := NavigationServer3D.region_get_closest_point(nav.get_rid(), door)
		if start.distance_squared_to(door) > 9.0:
			continue
		var path := NavigationServer3D.map_get_path(map, start, goal, false)
		if not path.is_empty() and path[-1].distance_squared_to(goal) < 0.01:
			return true
	return false

## Rank only authored positions. Keep the seeded shuffle for ties and run every visibility
## check after ranking. Spread the group across side cover and an adjacent floor if available.
func _position_order(room: ChunkBase, shuffled: Array, used: Dictionary, kind: StringName) -> Array:
	var scores := {}
	var ranked := []
	for i in shuffled:
		var slot: Dictionary = room._slots[i]
		if slot.role == &"entrance" or used.has(i):
			continue
		var point: Vector3 = slot.pos
		var spacing := INF
		var level := INF
		for previous in used:
			var other: Vector3 = room._slots[previous].pos
			spacing = minf(spacing, point.distance_to(other))
			level = minf(level, absf(point.y - other.y))
		if spacing < 4.0:
			continue
		var score := 0.0
		if used.is_empty():
			if slot.role == &"ground":
				score += 2.0
			if _kick_line_clear(room, point):
				score += 5.0
		else:
			if level >= 1.8 and level <= 5.5:
				score += 3.0
			if absf(point.x) >= 3.0:
				score += 1.0
			score += minf(spacing, 12.0) * 0.1
		if (kind == &"marksman" and slot.role == &"elevated") or (kind == &"flanker" and slot.role == &"flank"):
			score += 4.0
		for cover in room._covers:
			if point.distance_squared_to(cover) < 9.0:
				score += 6.0 if kind == &"sentinel" else 1.0
				break
		scores[i] = score - ranked.size() * 0.0001
		ranked.append(i)
	ranked.sort_custom(func(i: int, j: int) -> bool: return scores[i] > scores[j])
	return ranked

func _kick_line_clear(room: ChunkBase, feet: Vector3) -> bool:
	for hazard in room._hazards:
		var kind: StringName = hazard.kind
		if kind == &"barrel" or kind == &"electric_closed":
			continue
		var rel: Vector3 = (feet - hazard.pos).rotated(Vector3.UP, -float(hazard.yaw))
		var height := 0.0
		match kind:
			&"spikes", &"press_feed": height = 0.95
			&"fan": height = 1.4
		if absf(rel.y + height) > 0.45:
			continue
		# Most intakes face +Z. Roller nips accept either side, presses open along X,
		# and the standing side of a drop edge is behind its outward-facing rail.
		var forward := rel.z
		var across := rel.x
		match kind:
			&"press_feed": forward = absf(rel.z)
			&"press":
				forward = absf(rel.x)
				across = rel.z
			&"void": forward = -rel.z
		if forward < 3.0 or forward > 7.0 or absf(across) > 0.8:
			continue
		var toward: Vector3 = hazard.pos - feet
		toward.y = 0.0
		var sweep := PhysicsShapeQueryParameters3D.new()
		sweep.shape = _spawn_body
		sweep.collision_mask = 1 | 8
		sweep.transform.origin = room.to_global(feet + Vector3.UP * 1.05)
		var stop := 1.8 if kind == &"press" else 1.0
		sweep.motion = room.global_basis * (toward - toward.normalized() * stop)
		var travel := room.get_world_3d().direct_space_state.cast_motion(sweep)
		if not travel.is_empty() and travel[0] >= 1.0:
			return true
	return false

func _spawn(idx: int, a: Dictionary, s: Dictionary, r: RandomNumberGenerator) -> void:
	var plan: Dictionary = a["plan"]
	var kind: StringName = plan["kinds"][a["spawned"]]
	if kind == &"heavy" and _alive_heavy >= MAX_HEAVY_ALIVE:
		kind = &"shotgunner"
	elif kind == &"heavy":
		_alive_heavy += 1
	var _ts := GenProf.t()
	GenProf.note("spawn " + String(kind))
	var e := RIFLEMAN.instantiate() as Rifleman
	e.in_parts = true
	e.skin_b = kind == &"grenadier" or r.randf() < 0.4
	e.variant = kind
	e.equipment_seed = hash([streamer.gen.seed_, idx, a["spawned"]])
	if kind == &"rifleman" and a["spawned"] == plan.get("compact_slot", -1):
		# Keep the team's ordinary rifleman behaviour, but use a shorter effective
		# distance and lighter rounds to match the compact model and its pickup.
		e.config = (load(Rifleman.DEFAULT_CONFIG) as EnemyConfig).duplicate() as EnemyConfig
		e.config.weapon = &"smg"
		e.config.fire_range = 22.0
		e.config.preferred_min = 5.0
		e.config.preferred_max = 12.0
		e.config.fire_rate = 7.5
		e.config.damage = 5.0
	var arms: Array = plan.get("arms", [])
	if a["spawned"] < arms.size() and arms[a["spawned"]] != &"" and kind == plan["kinds"][a["spawned"]]:
		e.config = preload("res://game/world/gen/push_rules.gd").armed(kind, arms[a["spawned"]])
	var container := a["container"] as Node3D
	container.add_child(e)
	e.global_position = s["pos"]
	e.home = e.global_position
	if s.has("watch"):
		e.post_at(s.watch, int(a.spawned))
	else:
		e.rotation.y = r.randf() * TAU
	if a["spawned"] == plan["bounty_slot"]:
		e.set_meta(&"hot_bounty", {"hall": plan["hall"], "points": plan["bounty_points"]})
	var hs: Dictionary = hall_stats.get(plan["hall"], {"spawned": 0, "kinds": {}, "hot": plan["hot"]})
	hs["spawned"] += 1
	hs["hot"] = hs["hot"] or plan["hot"]
	hs["kinds"][kind] = hs["kinds"].get(kind, 0) + 1
	hall_stats[plan["hall"]] = hs
	a["spawned"] += 1
	total_spawned += 1
	GenProf.mark("enc.spawn", _ts)
	min_spawn_dist = minf(min_spawn_dist, streamer.player.global_position.distance_to(e.global_position))
	a["goal"] = mini(3, a["spawned"])

func _on_entered(idx: int, _room: Node3D) -> void:
	if _route != streamer.gen:
		_route = streamer.gen
		_spent.clear()
		_recent.reset()
	_spent[idx] = true

func _on_hit(target: Node, _info: Dictionary) -> void:
	if not is_instance_valid(target) or not target.is_in_group(&"enemy"):
		return
	for idx in armed:
		if (armed[idx].container as Node).is_ancestor_of(target):
			_recent.add_heat(0.3)
			_spent[idx] = true
			return

func _on_killed(target: Node, info: Dictionary) -> void:
	if is_instance_valid(target) and target.has_meta(&"hot_bounty") and info.get("source") != "enemy":
		var b: Dictionary = target.get_meta(&"hot_bounty")
		target.remove_meta(&"hot_bounty")
		Events.encounter_bounty_killed.emit(int(b["hall"]), int(b["points"]), target)
	for idx in armed:
		var a: Dictionary = armed[idx]
		var c := a["container"] as Node
		if is_instance_valid(c) and c.is_ancestor_of(target):
			_recent.on_kill()
			a["kills"] += 1
			if a["kills"] >= a["goal"] and a["goal"] > 0 and not a.get("done", false):
				a["done"] = true
				_unlock(idx)
			return

## Bonus goal reward: open the chunk's roller doors and drop an ammo cache behind them.
func _unlock(idx: int) -> void:
	var node := streamer.live.get(idx) as ChunkBase
	if node == null:
		return
	var dyn := node.get_node_or_null("Dynamic")
	if dyn == null:
		return
	for d in dyn.get_children():
		if d is RollerDoor:
			(d as RollerDoor).open("goal")
			var at := (d as Node3D).global_position + (d as Node3D).global_basis.x * 2.5
			if ScarceAmmo.active(get_tree()):
				var id := EncounterPlan.cache_gun(streamer.gen.seed_, idx)
				var gun := load(Loadout.def_path(id)) as WeaponDef
				preload("res://game/combat/weapon_drop.gd").toss(node, gun, gun.mag_size * 2, at, Vector3.UP * 0.4)
				continue
			var drop := AmmoDrop.new()
			node.add_child(drop)
			drop.global_position = at + Vector3(0, -1.6, 0)

func _on_releasing(idx: int, _node: Node3D) -> void:
	if not armed.has(idx):
		return
	if armed[idx].spawned > 0:
		_spent[idx] = true
	var c = armed[idx]["container"]
	if is_instance_valid(c):
		SquadBoard._boards.erase(c.get_instance_id())
		c.get_parent().remove_child(c)
		c.free()          # immediately: enemies out of the tree must not receive Events signals before the deferred free
	armed.erase(idx)

## Pays the one-off costs (glb import load, animation library, config resources) while the level loads, not at the first fight.
func _prewarm() -> void:
	var t0 := GenProf.t()
	var holder := Node3D.new()
	holder.name = "PrewarmHolder"
	holder.position = Vector3(0, -900, 0)
	add_child(holder)
	for kind in [&"rifleman", &"shotgunner", &"rusher", &"heavy", &"flanker", &"marksman", &"sentinel", &"shield", &"grenadier", &"brute"]:
		for skin_b in [false, true]:
			if skin_b and kind != &"rifleman":
				continue
			var e := RIFLEMAN.instantiate() as Rifleman
			e.skin_b = skin_b
			e.variant = kind
			holder.add_child(e)
			EnemyModelPool.warm(e.config.model_path)
	SquadBoard._boards.erase(holder.get_instance_id())
	remove_child(holder)
	holder.free()
	for i in 3:
		EnemyModelPool.top_up()
	GenProf.mark("enc.prewarm", t0, 0.0)

func _exit_tree() -> void:
	EnemyModelPool.shutdown()
