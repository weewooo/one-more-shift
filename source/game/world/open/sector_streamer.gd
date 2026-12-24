class_name SectorStreamer
extends Node3D
## Streams the open world around the player (docs/OPEN_WORLD.md): 5 x 5 sectors of static world (L1), built on worker threads
## and attached in small steps; interactive props (L3) only in the 3 x 3 around the player; the far field (L2) beyond.
## Never more than 25 live sectors, never releases the sector the player is in or next to. Origin rebasing every 2500 m,
## in whole sectors, so sector borders stay on exact coordinates. Fall safety: the plan knows the ground height everywhere.

signal sector_attached(key: Vector2i, node: SectorCanvas)
signal sector_released(key: Vector2i, node: SectorCanvas)
signal sector_activated(key: Vector2i, node: SectorCanvas)      ## interactive layer and markers are complete
signal sector_deactivated(key: Vector2i, node: SectorCanvas)
signal player_entered_sector(key: Vector2i)
signal respawned(pos: Vector3)
signal rebased(shift: Vector3)
## Co-op hook: hazards of a freshly activated sector that wait for the host's state (they stay locked until `replicated`).
signal hazards_need_sync(key: Vector2i, hazards: Array)

const S := WorldPlan.SECTOR
const FarField := preload("res://game/world/open/far_field.gd")
const MAX_LIVE := 25
const ANCHOR_MARGIN := 8.0             ## the window follows only after the player is this far into the next sector
const STEP_BUDGET_US := 1100           ## attach / release work per frame (at least one step runs)
const DYN_BUDGET_US := 500             ## interactive props per frame
const NONE := Vector2i(1 << 30, 0)
const EDGE_MARGIN := 1.6

@export var radius := 2                ## live window: (2r + 1)^2 sectors
@export var active_radius := 1         ## interactive window
@export var threaded := true
@export var max_pending := 3
@export var cache_cap := 10            ## detached sectors kept for a quick return
@export var rebase_distance := 2500.0
@export var far_enabled := true

var plan: WorldPlan
var player: Node3D
var offset := Vector3.ZERO             ## generation space = world + offset (multiples of 80 m)
var anchor := Vector2i.ZERO            ## centre sector of the live window
var live := {}                         ## Vector2i -> SectorCanvas (fully attached)
var pending := {}                      ## Vector2i -> {task, node}
var attaching := {}                    ## Vector2i -> {node, parts}
var cache := {}                        ## Vector2i -> SectorCanvas (detached, complete)
var active := {}                       ## Vector2i -> 1 building, 2 complete (interactive layer)
var records := {}                      ## Vector2i -> {gone: {spec index: true}, cleared: bool}: survives streaming
var far: Node3D
var stats := {"built": 0, "cached": 0, "released": 0, "falls": 0, "rebases": 0, "forced": 0}
var max_step_ms := 0.0                 ## worst main-thread streaming time in one frame after warm-up
var avg_step_ms := 0.0
var max_build_ms := 0.0                ## worst static build on a worker
var _steps := 0
var _frame := -1
var _cache_order: Array = []
var _ops: Array = []                   ## [name, Callable] small main-thread steps, in order
var _dyn_cur := NONE
var _dyn_queue: Array = []
var _safe := Vector3.INF               ## last supported position, generation space
var _safe_t := 0.0
var _fall_t := 0.0

func _ready() -> void:
	SectorCanvas.warm()
	# Sector navmeshes end exactly on the sector border. The margin joins border edges that do not share both corners
	# and absorbs the height error of two independently simplified terrain meshes.
	NavigationServer3D.map_set_edge_connection_margin(get_world_3d().navigation_map, EDGE_MARGIN)
	if far_enabled:
		far = FarField.new()
		far.name = "FarField"
		add_child(far)

## Main thread only. A worker that asks the rendering server for a value (mesh arrays, a bounding box) sleeps until the
## main thread serves the server's queue. A plain wait never does, and the rendered game hangs for good.
static func wait_group(group: int) -> void:
	while not WorkerThreadPool.is_group_task_completed(group):
		RenderingServer.force_sync()
		OS.delay_usec(500)
	WorkerThreadPool.wait_for_group_task_completion(group)

static func wait_task(task: int) -> void:
	while not WorkerThreadPool.is_task_completed(task):
		RenderingServer.force_sync()
		OS.delay_usec(500)
	WorkerThreadPool.wait_for_task_completion(task)

## Starts a world: builds the window around the start synchronously (in parallel on the worker pool) and puts the player there.
func start(seed_value: int) -> float:
	var t0 := Time.get_ticks_usec()
	_reset()
	plan = WorldPlan.new(seed_value)
	var st := plan.start()
	var pos: Vector3 = st.pos
	anchor = WorldPlan.sector_of(pos.x, pos.z)
	offset = Vector3(anchor.x * S, 0, anchor.y * S)
	var keys: Array = _window(anchor, radius)
	var nodes: Array = []
	nodes.resize(keys.size())
	var job := func(i: int) -> void:
		nodes[i] = _build_node(keys[i])
	if threaded:
		wait_group(WorkerThreadPool.add_group_task(job, keys.size(), -1, true, "open world start"))
	else:
		for i in keys.size():
			job.call(i)
	for i in keys.size():
		max_build_ms = maxf(max_build_ms, (nodes[i] as SectorCanvas).build_ms)
		_attach_now(keys[i], nodes[i])
	for key: Vector2i in _window(anchor, active_radius):
		active[key] = 1
		_activate_now(key)
	_safe = pos + Vector3(0, 0.1, 0)
	if player != null:
		_teleport(pos - offset + Vector3(0, 0.15, 0))
		var rig := player.get_node_or_null("CameraRig")
		if rig != null:
			rig.set("yaw", float(st.yaw))
	if far != null:
		far.setup(self)
	player_entered_sector.emit(anchor)
	return (Time.get_ticks_usec() - t0) / 1000.0

func _reset() -> void:
	_drain()
	for key: Vector2i in live.keys():
		var n: SectorCanvas = live[key]
		n.clear_dynamic()
		remove_child(n)
		n.free()
	live.clear()
	for n: SectorCanvas in cache.values():
		n.free()
	cache.clear()
	_cache_order.clear()
	active.clear()
	records.clear()
	_ops.clear()
	_dyn_queue.clear()
	_dyn_cur = NONE

static func _window(center: Vector2i, r: int) -> Array:
	var out: Array = []
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			out.append(center + Vector2i(dx, dz))
	return out

static func ring(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))

func sector_origin(key: Vector2i) -> Vector3:
	return Vector3(key.x * S, 0, key.y * S) - offset

## Player position in generation space.
func player_gen() -> Vector3:
	return player.global_position + offset

func to_gen(world: Vector3) -> Vector3:
	return world + offset

func to_world(gen: Vector3) -> Vector3:
	return gen - offset

## Enemy posts of a live sector in world space: [{pos, role, sector, index}].
func posts(key: Vector2i) -> Array:
	var n := live.get(key) as SectorCanvas
	var out: Array = []
	if n == null:
		return out
	var i := 0
	for s: Dictionary in n.posts():
		out.append({"pos": n.to_global(s.pos), "role": s.role, "sector": key, "index": i})
		i += 1
	return out

func record(key: Vector2i) -> Dictionary:
	if not records.has(key):
		records[key] = {"gone": {}, "cleared": false}
	return records[key]

# ---- worker side ---------------------------------------------------------------------------------------------------------------
## Builds one sector off the tree (any thread) and moves its collision shapes into the two bodies as shape owners:
## hundreds of CollisionShape3D nodes would each cost an enter-tree notification on attach.
func _build_node(key: Vector2i) -> SectorCanvas:
	var c := SectorCanvas.create(plan, key.x, key.y)
	c.build_static()
	for body: StaticBody3D in [c._solid, c._wall]:
		for child in body.get_children():
			var shape := child as CollisionShape3D
			if shape == null or shape.shape == null:
				continue
			body.remove_child(shape)
			var owner_id := body.create_shape_owner(body)
			body.shape_owner_set_transform(owner_id, shape.transform)
			body.shape_owner_add_shape(owner_id, shape.shape)
			shape.free()
	var region := NavigationRegion3D.new()
	region.name = "Nav"
	region.navigation_mesh = c.nav_mesh
	c.add_child(region)
	return c

func _work(key: Vector2i, rec: Dictionary) -> void:
	rec["node"] = _build_node(key)

# ---- main thread ---------------------------------------------------------------------------------------------------------------
func _physics_process(dt: float) -> void:
	if plan == null or player == null:
		return
	_update_anchor()
	var frame := Engine.get_process_frames()
	if frame != _frame:
		_frame = frame
		var t0 := Time.get_ticks_usec()
		_stream_step()
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		_steps += 1
		if _steps > 60:
			max_step_ms = maxf(max_step_ms, ms)
			avg_step_ms += (ms - avg_step_ms) / float(_steps - 60)
	_fall_guard(dt)
	if Vector2(player.global_position.x, player.global_position.z).length() > rebase_distance:
		rebase()

func _update_anchor() -> void:
	var p := player_gen()
	var lx := p.x - anchor.x * S
	var lz := p.z - anchor.y * S
	if lx >= -ANCHOR_MARGIN and lx < S + ANCHOR_MARGIN and lz >= -ANCHOR_MARGIN and lz < S + ANCHOR_MARGIN:
		return
	anchor = WorldPlan.sector_of(p.x, p.z)
	player_entered_sector.emit(anchor)
	if far != null:
		far.moved()

func _stream_step() -> void:
	var t3 := GenProf.t()
	_request()
	_collect()
	_plan_releases()
	GenProf.mark("sector.plan", t3, 2.0)
	var t0 := Time.get_ticks_usec()
	var ran := false
	while not _ops.is_empty() and (not ran or Time.get_ticks_usec() - t0 < STEP_BUDGET_US):
		var op: Array = _ops.pop_front()
		var t1 := GenProf.t()
		(op[1] as Callable).call()
		GenProf.mark("sector." + op[0], t1, 2.0)
		ran = true
	if not ran:
		_dynamic_step()
	# The sector under the player must be solid: finish it at once if the player got ahead of the stream.
	var p := player_gen()
	var here := WorldPlan.sector_of(p.x, p.z)
	if not live.has(here):
		var t2 := GenProf.t()
		_force(here)
		GenProf.mark("sector.force", t2, 0.0)

## Starts worker builds for missing sectors of the window: nearest to where the player is heading first.
func _request() -> void:
	var p := player_gen()
	var body := player as CharacterBody3D
	var ahead := p + (body.velocity * 1.5 if body != null and body.velocity.is_finite() else Vector3.ZERO)
	var missing: Array = []
	for key: Vector2i in _window(anchor, radius):
		if not live.has(key) and not pending.has(key) and not attaching.has(key):
			missing.append(key)
	if missing.is_empty():
		return
	missing.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var da := Vector2((a.x + 0.5) * S - ahead.x, (a.y + 0.5) * S - ahead.z).length_squared()
		var db := Vector2((b.x + 0.5) * S - ahead.x, (b.y + 0.5) * S - ahead.z).length_squared()
		return da < db if da != db else (a.x < b.x if a.x != b.x else a.y < b.y))
	for key: Vector2i in missing:
		if cache.has(key):
			var n: SectorCanvas = cache[key]
			cache.erase(key)
			_cache_order.erase(key)
			stats["cached"] += 1
			_begin_attach(key, n)
			continue
		if pending.size() >= max_pending:
			continue
		var rec := {"task": -1, "node": null}
		pending[key] = rec
		if threaded:
			rec["task"] = WorkerThreadPool.add_task(_work.bind(key, rec), false, "open world sector")
		else:
			_work(key, rec)

func _collect() -> void:
	for key: Vector2i in pending.keys():
		var rec: Dictionary = pending[key]
		var t: int = rec["task"]
		if t >= 0:
			if not WorkerThreadPool.is_task_completed(t):
				continue
			WorkerThreadPool.wait_for_task_completion(t)
		pending.erase(key)
		var n := rec["node"] as SectorCanvas
		if n == null:
			push_error("Open world: sector %s failed to build" % key)
			continue
		stats["built"] += 1
		max_build_ms = maxf(max_build_ms, n.build_ms)
		if ring(key, anchor) > radius:
			_to_cache(key, n)          # the player turned away while it was building
		else:
			_begin_attach(key, n)

## Splits the attach into steps: visuals, solid body, wallrun body + navigation. Each is one entry of the step queue.
func _begin_attach(key: Vector2i, n: SectorCanvas) -> void:
	var parts: Array = []
	for part: Node in [n._solid, n._wall, n.get_node_or_null("Nav")]:
		if part != null and part.get_parent() == n:
			n.remove_child(part)
		parts.append(part)
	attaching[key] = {"node": n, "parts": parts}
	n.position = sector_origin(key)
	_ops.append(["attach", func() -> void:
		if attaching.has(key) and n.get_parent() == null:
			add_child(n)])
	_ops.append(["collision", func() -> void:
		if attaching.has(key) and (parts[0] as Node).get_parent() == null:
			n.add_child(parts[0])])
	_ops.append(["walls and paths", func() -> void:
		if attaching.has(key):
			for i in [1, 2]:
				if parts[i] != null and (parts[i] as Node).get_parent() == null:
					n.add_child(parts[i])
			_attached(key, n)])

func _attached(key: Vector2i, n: SectorCanvas) -> void:
	attaching.erase(key)
	live[key] = n
	if far != null:
		far.set_near(key, true)
	sector_attached.emit(key, n)

func _attach_now(key: Vector2i, n: SectorCanvas) -> void:
	n.position = sector_origin(key)
	add_child(n)
	_attached(key, n)

## The player outran the stream (teleport, extreme speed): complete this sector immediately.
func _force(key: Vector2i) -> void:
	stats["forced"] += 1
	if attaching.has(key):
		var rec: Dictionary = attaching[key]
		var n: SectorCanvas = rec.node
		if n.get_parent() == null:
			add_child(n)
		for part in rec.parts:
			if part != null and (part as Node).get_parent() == null:
				n.add_child(part)
		_attached(key, n)
		return
	var node: SectorCanvas
	if pending.has(key):
		var rec: Dictionary = pending[key]
		if int(rec["task"]) >= 0:
			wait_task(rec["task"])
		pending.erase(key)
		node = rec["node"]
	elif cache.has(key):
		node = cache[key]
		cache.erase(key)
		_cache_order.erase(key)
	else:
		node = _build_node(key)
	if node != null:
		_attach_now(key, node)

## Queues the release of sectors outside the window, and of the interactive layer outside the inner window.
func _plan_releases() -> void:
	for key: Vector2i in live.keys():
		var d := ring(key, anchor)
		if d > active_radius and active.has(key):
			_deactivate(key)
		if d > radius:
			var n: SectorCanvas = live[key]
			live.erase(key)
			if far != null:
				far.set_near(key, false)
			sector_released.emit(key, n)
			stats["released"] += 1
			_ops.append(["release", func() -> void:
				if is_instance_valid(n) and n.get_parent() == self:
					remove_child(n)
					_to_cache(key, n)])
		elif d <= active_radius and not active.has(key):
			active[key] = 1
			_dyn_queue.append(key)

func _to_cache(key: Vector2i, n: SectorCanvas) -> void:
	if cache_cap <= 0:
		n.queue_free()
		return
	cache[key] = n
	_cache_order.append(key)
	while _cache_order.size() > cache_cap:
		var old: Vector2i = _cache_order.pop_front()
		var dead := cache.get(old) as SectorCanvas
		cache.erase(old)
		if dead != null:
			dead.queue_free()

# ---- interactive layer (L3) ----------------------------------------------------------------------------------------------------
func _dynamic_step() -> void:
	if _dyn_cur == NONE:
		while not _dyn_queue.is_empty():
			var key: Vector2i = _dyn_queue.pop_front()
			var n := live.get(key) as SectorCanvas
			if n == null or active.get(key, 0) != 1:
				continue
			n.gone = record(key).gone
			n.build_dynamic_begin()
			_dyn_cur = key
			break
		if _dyn_cur == NONE:
			return
	var node := live.get(_dyn_cur) as SectorCanvas
	if node == null or not active.has(_dyn_cur):
		_dyn_cur = NONE
		return
	if node.build_dynamic_step(DYN_BUDGET_US):
		_activated(_dyn_cur, node)
		_dyn_cur = NONE

func _activated(key: Vector2i, n: SectorCanvas) -> void:
	active[key] = 2
	var t1 := GenProf.t()
	n.set_markers(true)
	_release_hazards(key, n)
	sector_activated.emit(key, n)
	GenProf.mark("sector.activated", t1, 2.0)

func _activate_now(key: Vector2i) -> void:
	var n := live.get(key) as SectorCanvas
	if n == null:
		return
	n.gone = record(key).gone
	n.build_dynamic()
	_activated(key, n)

func _deactivate(key: Vector2i) -> void:
	var n := live.get(key) as SectorCanvas
	var state: int = active.get(key, 0)
	active.erase(key)
	if key == _dyn_cur:
		_dyn_cur = NONE
	if n == null:
		return
	if state == 2:
		sector_deactivated.emit(key, n)
	record(key).gone = n.take_gone()
	n.set_markers(false)
	_ops.append(["clear props", func() -> void:
		if is_instance_valid(n) and not active.has(key):
			n.clear_dynamic()])

## New hazard kinds stay locked until the world says their state is authoritative. Solo and host: at once.
## A co-op client leaves them locked and announces them (hazards_need_sync) for the net layer to apply the host state.
func _release_hazards(key: Vector2i, n: SectorCanvas) -> void:
	var dyn := n.get_node_or_null("Dynamic")
	if dyn == null:
		return
	var net := get_node_or_null("/root/Net")
	var client: bool = net != null and net.get("active") == true and net.has_method(&"is_host") and not net.is_host()
	var waiting: Array = []
	for h in dyn.get_children():
		if "replicated" in h:
			if client:
				waiting.append(h)
			else:
				h.set("replicated", true)
	if not waiting.is_empty():
		hazards_need_sync.emit(key, waiting)

# ---- safety --------------------------------------------------------------------------------------------------------------------
func _fall_guard(dt: float) -> void:
	var p := player_gen()
	var on_floor: bool = player.has_method(&"is_on_floor") and player.is_on_floor()
	_safe_t += dt
	if on_floor and _safe_t > 0.4:
		_safe_t = 0.0
		_safe = p
	var ground := plan.ground_y(p.x, p.z)
	if p.y < ground - 3.0:
		_fall_t += dt
	else:
		_fall_t = 0.0
	if _fall_t > 0.15 or p.y < ground - 30.0:
		_fall_t = 0.0
		stats["falls"] += 1
		push_warning("Open world: fall rescue at %s (ground %.2f)" % [p, ground])
		var to := _safe
		if to == Vector3.INF or not live.has(WorldPlan.sector_of(to.x, to.z)) or Vector2(to.x - p.x, to.z - p.z).length() > 60.0:
			to = Vector3(p.x, ground + 1.0, p.z)
		_teleport(to - offset + Vector3(0, 0.1, 0))
		respawned.emit(to - offset)

func _teleport(pos: Vector3) -> void:
	if player.has_method(&"reset_traversal"):
		player.reset_traversal()
	player.global_position = pos
	player.reset_physics_interpolation()
	if "velocity" in player:
		player.velocity = Vector3.ZERO

## Origin rebasing in whole sectors: every live sector and the player shift, the plan's coordinates stay.
func rebase() -> void:
	var p := player.global_position
	var d := Vector3(roundf(p.x / S) * S, 0, roundf(p.z / S) * S)
	if d == Vector3.ZERO:
		return
	offset += d
	for n: SectorCanvas in live.values():
		n.position -= d
		n.reset_physics_interpolation()
	for rec: Dictionary in attaching.values():
		(rec.node as Node3D).position -= d
	player.global_position -= d
	if player.has_method(&"rebase_traversal"):
		player.rebase_traversal(d)
	player.reset_physics_interpolation()
	for enemy in get_tree().get_nodes_in_group(&"enemy"):
		if is_ancestor_of(enemy) and enemy.has_method(&"rebase_world"):
			enemy.rebase_world(d)
	SquadBoard.rebase_world(d)
	var fx := get_node_or_null("/root/FxDirector")
	if fx != null and fx.has_method(&"rebase_world"):
		fx.rebase_world(d)
	if far != null:
		far.rebased(d)
	stats["rebases"] += 1
	rebased.emit(d)

func _drain() -> void:
	for key: Vector2i in pending.keys():
		var rec: Dictionary = pending[key]
		if int(rec["task"]) >= 0:
			wait_task(rec["task"])
		var n := rec["node"] as SectorCanvas
		if n != null:
			n.free()
	pending.clear()
	for rec: Dictionary in attaching.values():
		var n: SectorCanvas = rec.node
		for part in rec.parts:
			if part != null and is_instance_valid(part) and (part as Node).get_parent() == null:
				(part as Node).free()
		if n.get_parent() == self:
			remove_child(n)
		n.free()
	attaching.clear()

func _exit_tree() -> void:
	_drain()
	for n: SectorCanvas in cache.values():
		if is_instance_valid(n):
			n.free()
	cache.clear()
