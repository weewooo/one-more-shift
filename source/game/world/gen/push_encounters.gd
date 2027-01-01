class_name PushEncounters
extends ChunkEncounters
## Fights of the straight Push chain: one group per hall from push_rules.gd, links stay empty. Adds the pressure from
## behind (hunters through the entry door of the hall), the locker after each sector, the hall without light and the
## machines that hurt the player as well. Everything here is run-local and host side.

const Rules := preload("res://game/world/gen/push_rules.gd")
const PushRoute := preload("res://game/world/gen/push_route.gd")
const Fixtures := preload("res://game/world/gen/push_fixtures.gd")
const Blackout := preload("res://game/world/gen/push_blackout.gd")
## Links with ground to fight on: the roof court beside the skybridge. All others are a rest between two halls.
const LINK_POSTS := {&"skybridge": 3}
const LET_GO := 0.25          ## s between two looks at hunters that lost their hall

signal sector_entered(sector: int, title: String, text: String)
signal hunters_coming(seconds: float)      ## countdown start
signal hunters_arrived(group: int)
signal elite_entered(hall: int)

var hall_time := 0.0          ## s in the current hall
var hunts := 0                ## groups that came in this hall
var hunters: Array[Rifleman] = []
var hunter_log: Array = []    ## [{hall, t, n}] telemetry for the acceptance run
var _next_hunt := INF
var _hunt_retry := 0.0
var _pending_hunters: Array[StringName] = []
var _old_hunters: Array[Rifleman] = []
var _let_go := 0.0
var _call_t := 0.0
var _sector := 0
var fixtures: Node            ## lockers, the same on both PCs
var _machine_t := 0.0
var _burnt := 0.0

func _ready() -> void:
	budget = 12
	super()
	fixtures = Fixtures.new()
	fixtures.name = "Fixtures"
	fixtures.streamer = streamer
	add_child(fixtures)
	var dark := Blackout.new()
	dark.name = "Blackout"
	dark.streamer = streamer
	add_child(dark)

func route() -> PushRoute:
	return streamer.gen as PushRoute

func tier() -> int:
	return mini(PushRoute.sector_of(hall_index()) - 1, 2)

func _hall_at(idx: int) -> int:
	# Turning round to look at the last hall is not a new one: the count only goes up.
	return maxi(_hall, route().hall_of(idx))

func _plan_for(idx: int, p: ChunkGenerator.Placed, recovery: bool) -> Dictionary:
	var piece: Dictionary = route().info[idx]
	if piece.link and LINK_POSTS.has(p.def.id):
		# A few commons of the hall it belongs to, no special and no bounty.
		var few := Rules.plan(route().seed_, piece.hall, DIFFICULTY.scale(get_tree(), &"density"), recovery)
		few.want = mini(int(few.want), int(LINK_POSTS[p.def.id]))
		few.hot = false
		few.bounty_slot = -1
		few.bounty_points = 0
		return few
	if piece.link:
		return {"hall": piece.hall, "tier": 0, "want": 0, "kinds": [], "compact_slot": -1, "hot": false, "bounty_slot": -1, "bounty_points": 0}
	return Rules.plan(route().seed_, piece.hall, DIFFICULTY.scale(get_tree(), &"density"), recovery)

func _quota(p: ChunkGenerator.Placed, plan: Dictionary) -> int:
	return mini(int(plan.want), maxi(4, p.def.spawn_slots.size() + 2)) if int(plan.bounty_slot) < 0 else int(plan.want)

## The next hall is complete before anybody posts in the one behind it.
func _fill_rank(a: Dictionary) -> int:
	return a.depth * 100 + a.spawned

func _physics_process(dt: float) -> void:
	super(dt)
	if not enabled or streamer.gen == null or streamer.player == null:
		return
	if NetShare.guest() or people().is_empty():
		return
	_track_hall(dt)
	_track_hunters(dt)
	_let_run(dt)
	_machines(dt)

## Everybody on his feet.
func people() -> Array[Node]:
	return NetShare.players(get_tree()).filter(func(p: Node) -> bool: return not p.get("dead") and not NetShare.down(p))

func _nearest_distance(spot: Vector3) -> float:
	var best := INF
	for p in people():
		best = minf(best, (p as Node3D).global_position.distance_to(spot))
	return best

# --- halls and sectors ----------------------------------------------------------------------------------------------
var _clock_hall := 0

func _track_hall(dt: float) -> void:
	var cur := streamer.cur
	var here: Dictionary = route().info[cur]
	if _hall != _clock_hall:
		_clock_hall = _hall
		hall_time = 0.0
		hunts = 0
		_pending_hunters.clear()
		_next_hunt = Rules.hunt_delay(_hall)
		for h in hunters:
			_dismiss(h)
		hunters.clear()
		var sector := PushRoute.sector_of(_hall)
		if sector != _sector:
			_sector = sector
			sector_entered.emit(sector, route().theme_name(cur if cur > 0 else mini(1, route().info.size() - 1)), Rules.news(sector))
		elif PushRoute.is_elite(_hall):
			elite_entered.emit(_hall)
	if cur == 0:
		return                                         # nobody hunts in the start room
	var before := hall_time
	if int(here.hall) == _hall:
		hall_time += dt
	var warn := _next_hunt - Rules.HUNT_WARN
	if hunts == 0 and before < warn and hall_time >= warn:
		hunters_coming.emit(Rules.HUNT_WARN)
	if hall_time >= _next_hunt:
		_next_hunt += Rules.HUNT_AGAIN
		hunts += 1
		hunters = hunters.filter(func(h: Variant) -> bool: return is_instance_valid(h) and not h.is_dead())     # a freed one is no Rifleman any more
		if hunters.size() + _pending_hunters.size() + Rules.HUNT_GROUP <= Rules.HUNT_ALIVE:
			_pending_hunters.append_array(Rules.HUNTERS)
			hunters_arrived.emit(hunts)
			hunter_log.append({"hall": _hall, "t": snappedf(hall_time, 0.1), "n": Rules.HUNT_GROUP})

# --- running through --------------------------------------------------------------------------------------------------
const RUN_LOOK := 0.2         ## s between two looks at the halls
var _run_t := 0.0
var _ran := 99.0              ## s since somebody ran
var _left_for := 0.0          ## s since the last one of the players left the piece before
var _rear := 0                ## piece of the player furthest back

## Whoever runs on fights the hall he is in, not three at once: a hall wakes man by man when somebody comes in or shoots into it, and
## lets him go when he is out.
func _let_run(dt: float) -> void:
	_left_for += dt
	_run_t -= dt
	if _run_t > 0.0:
		return
	_run_t = RUN_LOOK
	var rear := 1 << 30
	var front := 0                                     # piece of the player furthest ahead
	var runs := false
	for who in people():
		var body := who as Node3D
		var at := streamer._room_at(body.global_position)
		if at < 0:
			at = streamer.cur
		front = maxi(front, at)
		rear = mini(rear, at)
		runs = runs or Vector2(body.velocity.x, body.velocity.z).length() > Rules.RUN_SPEED
	if rear != _rear:
		_rear = rear
		_left_for = 0.0
	_ran = 0.0 if runs else _ran + RUN_LOOK
	runs = _ran < Rules.RUN_HOLD
	SquadBoard.shooter_cap = Rules.shooters(_hall, runs)
	SquadBoard.shooter_gap = Rules.quiet(_hall) if runs else 0.0
	var gone := false
	for idx: int in armed:
		var link: bool = route().info[idx].link
		var behind := idx < rear if link else route().hall_of(idx) < route().hall_of(rear)
		var a: Dictionary = armed[idx]
		var asleep: Array[Rifleman] = []
		var awake := 0
		for node: Node in a.container.get_children():
			var e := node as Rifleman
			if e == null or e.is_dead():
				continue
			e.stays = behind
			if e.waits or not e.has_meta(&"push_turn"):
				if e.brain.state != EnemyBrain.State.IDLE or e.mode != Rifleman.Mode.ALIVE:
					e.waits = false                    # somebody came too near, or shot at him
				else:
					e.waits = true
					asleep.append(e)
				e.set_meta(&"push_turn", true)
			awake += int(not e.waits)
			if not e.waits and not behind and idx <= front and float(a.get("open", 0.0)) > Rules.LOOK_AFTER and not e.has_meta(&"push_looked"):
				e.set_meta(&"push_looked", true)
				if e.brain.state == EnemyBrain.State.IDLE:
					_call(e)                           # nobody hides in a corner for long
			if behind and not gone and _left_for > Rules.LET_GO_AFTER and e.mode == Rifleman.Mode.ALIVE \
					and _nearest_distance(e.global_position) > Rules.LET_GO_FROM and not _seen(e):
				gone = true                            # one per look, the bounty of an elite hall as well: he is past it
				e.queue_free()
		if behind or (idx > front and awake == 0):
			continue
		a["open"] = float(a.get("open", 0.0)) + RUN_LOOK * (1.0 if runs else Rules.STOPS)
		var hall := route().hall_of(idx)
		var first := 0 if idx > front else (2 if link else Rules.first_awake(hall))
		var turns := maxi(first + int(a.open / Rules.wakes_every(hall)) - awake - int(a.kills), first - 1 - awake)      # nearly all down: the next ones at once
		if turns <= 0:
			continue
		asleep.sort_custom(func(x: Rifleman, y: Rifleman) -> bool: return _nearest_distance(x.global_position) < _nearest_distance(y.global_position))
		for e in asleep.slice(0, turns):
			e.waits = false
			if link:                                   # from the court he cannot see the bridge: he heard the steps and comes out
				_call(e)

func _call(e: Rifleman) -> void:
	var prey := NetShare.nearest(get_tree(), e.global_position)
	if prey != null:
		e.brain.clue(prey.global_position.snapped(Vector3(1.5, 0.5, 1.5)), 1.0)

# --- hunters --------------------------------------------------------------------------------------------------------
func _track_hunters(dt: float) -> void:
	_hunt_retry -= dt
	if not _pending_hunters.is_empty() and _hunt_retry <= 0.0 and not _spawned:
		_hunt_retry = 0.35                             # one body per third of a second through the door
		var at := _door_behind()
		if at.is_finite():
			_send_hunter(_pending_hunters.pop_front(), at)
	_call_t -= dt
	if _call_t <= 0.0:
		_call_t = 0.6
		for h in hunters:
			if is_instance_valid(h) and not h.is_dead() and not h.sees_player:
				var prey := NetShare.nearest(get_tree(), h.global_position)
				if prey != null:
					h.brain.clue(prey.global_position.snapped(Vector3(1.5, 0.5, 1.5)), 9.0)
	_let_go -= dt
	if _let_go <= 0.0:
		_let_go = LET_GO
		for h: Rifleman in _old_hunters.duplicate():
			if not is_instance_valid(h) or h.is_dead() or h.mode != Rifleman.Mode.ALIVE:
				_old_hunters.erase(h)
			elif not _seen(h):
				_old_hunters.erase(h)
				h.queue_free()
				return

func hunters_alive() -> int:
	return hunters.filter(func(h: Variant) -> bool: return is_instance_valid(h) and not h.is_dead()).size()

## A place behind the entry door of this hall that the player cannot see: just behind the frame, else deeper.
func _door_behind() -> Vector3:
	var gate := route().first_of(streamer.cur)
	var fallback := Vector3.INF
	var far := 0.0
	for back in 2:
		var idx := gate - 1 - back
		var room := streamer.live.get(idx) as ChunkBase
		if room == null or room._ext.is_empty():
			break
		var port: ConnectorDef = room._ext[0]
		for depth: float in [2.2, 4.5, 7.5, 11.0]:
			for side: float in [0.0, 1.1, -1.1]:
				var local := port.pos - port.facing * depth + Vector3.RIGHT * side
				var nav := room.get_node_or_null("Nav") as NavigationRegion3D
				if nav == null or NavigationServer3D.map_get_iteration_id(nav.get_navigation_map()) == 0:
					return Vector3.INF
				var spot := NavigationServer3D.region_get_closest_point(nav.get_rid(), room.to_global(local))
				if spot.distance_to(room.to_global(local)) > 1.6 or not _free_floor(spot):
					continue
				var away := _nearest_distance(spot)
				if away < 7.0:
					continue
				if not _point_seen(spot):
					return spot
				if away > far:
					far = away
					fallback = spot
	# Somebody who stares at the door still gets company, from as far back as the hall allows.
	return fallback if hall_time > _next_hunt - Rules.HUNT_AGAIN + 4.0 else Vector3.INF

func _free_floor(spot: Vector3) -> bool:
	var space := streamer.player.get_world_3d().direct_space_state
	if space.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 0.4, spot - Vector3.UP * 0.5, 1)).is_empty():
		return false
	var body := PhysicsShapeQueryParameters3D.new()
	body.shape = _spawn_body
	body.collision_mask = 1 | 8
	body.transform.origin = spot + Vector3.UP * (_spawn_body.height * 0.5 + 0.06)
	return space.intersect_shape(body, 1).is_empty()

## Does anybody have this place in view? The partner's PC draws his picture, so his view is taken from his head and aim.
func _point_seen(spot: Vector3) -> bool:
	var space := streamer.player.get_world_3d().direct_space_state
	for who in people():
		var cam := who.get_node_or_null("CameraRig/Camera3D") as Camera3D
		var eye := cam.global_position if cam != null else (who as Node3D).global_position + Vector3.UP * 1.6
		var ahead := -cam.global_basis.z if cam != null else -(who as Node3D).global_basis.z
		for h: float in [0.3, 1.0, 1.7]:
			var p := spot + Vector3.UP * h
			var framed := cam.is_position_in_frustum(p) if cam != null and cam.current else ahead.dot((p - eye).normalized()) > 0.45
			if framed and space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, p, 1)).is_empty():
				return true
	return false

func _seen(h: Rifleman) -> bool:
	return _point_seen(h.global_position)

func _send_hunter(kind: StringName, at: Vector3) -> void:
	var idx := route().first_of(streamer.cur)
	var room := streamer.live.get(idx) as ChunkBase
	if room == null:
		return
	var box := room.get_node_or_null("Hunters") as Node3D
	if box == null:
		box = Node3D.new()
		box.name = "Hunters"
		room.add_child(box)
	var e := RIFLEMAN.instantiate() as Rifleman
	e.in_parts = true
	e.variant = kind
	e.equipment_seed = hash([route().seed_, _hall, hunts, _pending_hunters.size()])
	e.set_meta(&"no_points", true)
	e.set_meta(&"hunter", true)
	box.add_child(e)
	e.config.drop_weapon = false
	e.config.walk_speed = maxf(e.config.walk_speed, e.config.run_speed * 0.62)   # they know where to go
	e.global_position = at
	e.home = at
	var prey := NetShare.nearest(get_tree(), at)
	var toward := (prey.global_position if prey != null else streamer.player.global_position) - at
	e.rotation.y = atan2(-toward.x, -toward.z)
	hunters.append(e)
	total_spawned += 1
	_spawned = true
	Sfx.play_at(e, at + Vector3.UP * 1.5, &"enemy_spotted", &"", 0.05, -2.0)

## The player left the hall: the group gives up at the door and leaves as soon as nobody looks.
func _dismiss(h: Rifleman) -> void:
	if not is_instance_valid(h) or h.is_dead():
		return
	h.config.sight_range = 0.1
	h.config.engage_range = 0.1
	h.config.peripheral_range = 0.1
	h.home = h.global_position
	h.brain.reset()
	_old_hunters.append(h)

func _on_releasing(idx: int, node: Node3D) -> void:
	var box := node.get_node_or_null("Hunters")
	if box != null:
		SquadBoard._boards.erase(box.get_instance_id())
		node.remove_child(box)
		box.free()
	super(idx, node)

# --- live machines --------------------------------------------------------------------------------------------------
## From sector 3 a running press, fan or fence hurts whoever stands in its mouth, not only thrown enemies.
func _machines(dt: float) -> void:
	_burnt = maxf(0.0, _burnt - dt)
	_machine_t -= dt
	if _machine_t > 0.0:
		return
	_machine_t = 0.1
	if _sector < Rules.LIVE_MACHINES_FROM or _burnt > 0.0:
		return
	for who in people():
		var chest := (who as Node3D).global_position + Vector3.UP * 0.9
		for body in get_tree().get_nodes_in_group(&"hazard"):
			var trap := body as EnvHazard
			if trap == null or not trap.active or trap.kill_zone_size == Vector3.ZERO \
					or trap.global_position.distance_squared_to(chest) > 64.0:
				continue
			var off := (trap.to_local(chest) - trap.kill_zone_offset).abs()
			var reach := trap.kill_zone_size * 0.5 + Vector3(0.2, 0.8, 0.2)
			if off.x > reach.x or off.y > reach.y or off.z > reach.z:
				continue
			_burnt = Rules.MACHINE_GAP
			who.health.damageable.take_damage(Rules.MACHINE_DAMAGE, {"source": "hazard_touch", "environment": trap.hazard_type,
					"point": trap.global_position, "dir": (chest - trap.global_position).normalized(), "impulse": 0.0, "tags": []})
			break
