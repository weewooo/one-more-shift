class_name ChunkStreamer
extends Node3D
## Streams the generated layout around the player: ~`ahead` chunks of route depth in front, `behind` behind. Chunk geometry is built
## on WorkerThreadPool threads (nodes are created off-tree) and attached one per frame; unloaded chunks go to a small pool and come back
## clean (dynamic nodes are rebuilt). Never unloads the chunk the player is in or near. Kill plane respawns the player on the current chunk.

signal chunk_loaded(idx: int)
signal chunk_unloaded(idx: int)
signal chunk_releasing(idx: int, node: Node3D)
signal respawned(pos: Vector3)
signal player_entered_chunk(idx: int, chunk: Node3D)   ## the chunk the player stands in changed (fx biome crossfade listens)

@export var ahead := 3
@export var behind := 2
@export var threaded := true
@export var pool_cap := 2
@export var kill_margin := 14.0
@export var rebase_distance := 2500.0
@export var placeholder_dummies := false
@export var straight := false              ## Push: the straight chain of halls (push_route.gd) instead of the route with forks
const PushRoute := preload("res://game/world/gen/push_route.gd")
const RoomPrep := preload("res://game/world/gen/room_prep.gd")
const Budget := preload("res://game/data/chunks/streaming_budget.gd")
@export var budget: Budget = Budget.new()

const START_LOCAL := Vector3(0, 0.2, -4)
const MAX_PENDING := 2

var gen: ChunkGenerator
var player: Node3D
var offset := Vector3.ZERO                 ## origin rebasing: world = generation space - offset
var live := {}                             ## placed idx -> ChunkBase
var _dyn_queue: Array = []
var _last_us := 0
var pending := {}                          ## idx -> {task, node}
var pool := {}                             ## def id -> Array[ChunkBase]
var _pool_size := 0
var _pool_limit := 0
var _low_profile := false
var _pressure := false
var _recovered := 0
var _sample_at := 0
var cur := 0                                ## the room the run is about. For two players the one of whoever is ahead
var own := 0                                ## the room of the player of this PC
var rear := 0                               ## for two: the host decides what is closed behind both
var _entered_once := false
var last_regen_ms := 0.0
var max_finalize_ms := 0.0
var stats := {"built": 0, "pooled": 0, "unloaded": 0, "kills": 0, "rebases": 0}
var falls: Array = []                      ## [{at (world), from_chunk, local (chunk space), vel, t}] one entry per kill-plane respawn
var _nogro_t := 0.0                        ## seconds falling with nothing below at all
var _void_t := 0.0                         ## seconds the player has been outside every live chunk and falling
var _scenes := {}
var _to_read: Array[StringName] = []       ## Push: rooms further down the chain whose files are read while the run goes on
var _reading := &""
var _sky_jobs := {}                        ## idx of a live room -> task that builds its backdrop anew
var _sky_seen := {}                        ## idx -> _layout_mark() its backdrop was decided for
var _sky_checked := []                     ## layout fully checked for all currently attached rooms
var _leaving: Array = []                   ## rooms on their way out: [def id, node, parts already taken off]
var _registry_ready := false
var _rim: StaticBody3D
var _safe_idx := 0
var _clearance := CapsuleShape3D.new()
var _safe_pos := Vector3.ZERO
var _safe_t := 0.0
var _unload_t := 0
var _dummy_scene: PackedScene
var max_step_ms := 0.0                     ## worst main-thread time of one streamer physics step (attach / dynamic build / unload), after warm-up
var _steps := 0
var _stream_frame := -1
var _lookahead_tail: ChunkGenerator.Placed
var _lookahead_depth := -1
var _lookahead_ahead := -1
var _lookahead_target := 0
var _lookahead_bonus := 0
var _requested_through := -1
var _attached_tick := false                ## a chunk was attached this tick: no other heavy work on the same tick
var _dyn_cur := -1                         ## idx whose interactive nodes are being built a few per tick
var _pw: Node3D                            ## shader / pipeline prewarm cubes in front of the camera (a few frames)
var _pw_frames := 0
const SLICE_US := 400
const LOOKAHEAD_M := 132.0                 ## LVL-2: keep at least this much route (m) loaded in front on every branch
const MAX_AHEAD := 6
const MAX_LIVE := 16
const MIN_BEHIND := 2
const MAX_BEHIND := 3
const RouteSeal := preload("res://game/world/chunks/route_seal.gd")
var _safe_depth := 0                       ## Furthest supported depth on this run.
var _rear_depth := 0                       ## First traversable depth, after all its rear shutters have been placed.
var _first_idx := 0                        ## Skip retired generation records; whole forks are stored lane by lane.
var _seals := {}                           ## idx -> temporary seals, never carried into pooled room instances.

func _ready() -> void:
	_sample_budget()
	var t := GenProf.t()
	ChunkMats.warm()
	GenProf.mark("load.materials", t)
	t = GenProf.t()
	preload("res://game/world/dress/vegetation.gd").warm()   # load + tune every plant mesh now: the first street chunk would parse glTF mid-run (~196 ms)
	ChunkBase.hold_resources()
	ChunkLvl.warm_hazards()
	HvFence.prepare_collision(self)
	GenProf.mark("load.plants_hazards", t)
	if GenProf.on:
		var events := get_node("/root/Events")
		events.shot_fired.connect(func(_w) -> void: GenProf.note("shot"))
		events.hit.connect(func(_t, _i) -> void: GenProf.note("hit"))
		events.killed.connect(func(_t, _i) -> void: GenProf.note("killed"))
		events.skillshot.connect(func(_a) -> void: GenProf.note("skillshot"))
		events.noise_made.connect(func(_p, _l) -> void: GenProf.note("noise"))
	t = GenProf.t()
	_scenes = RoomPrep.take_scenes()
	if not straight:                            # Push knows its chain and reads the files one after the other
		for id in ChunkLibrary.IDS:
			_scene_of(id)
	GenProf.mark("load.room_scenes", t)
	t = GenProf.t()
	if ChunkLibrary.all(_retain_static).size() != ChunkLibrary.IDS.size():
		return
	GenProf.mark("load.room_registry", t)
	_registry_ready = true
	_clearance.height = 1.8
	_clearance.radius = Locomotion.RADIUS
	_dummy_scene = load("res://game/world/dummy.tscn")
	t = GenProf.t()
	ChunkLibrary.bake_all_nav()
	GenProf.mark("load.navigation", t)
	# navmesh edges stop ~0.5 m before each connector plane (agent radius): bridge both sides
	NavigationServer3D.map_set_edge_connection_margin(get_world_3d().navigation_map, 1.5)

func _stop_run(reason: String) -> void:
	push_error(reason)
	set_physics_process(false)
	if player:
		player.process_mode = Node.PROCESS_MODE_DISABLED
	var ui := get_parent().get_node_or_null("UI")
	if ui and ui.has_method(&"go_title"):
		ui.call_deferred(&"go_title")

## Build the start and its far doorway synchronously. Further rooms use the normal streaming budget.
func regenerate(seed_value: int, rooms: Array = []) -> float:
	if not _registry_ready:
		_stop_run("Cannot start Endless with an incomplete room registry.")
		return -1.0
	var t0 := Time.get_ticks_usec()
	_drain_pending()
	_dyn_queue.clear()
	_dyn_cur = -1
	_entered_once = false
	for idx in live.keys():
		_release(idx)
	while _leave_step(1 << 40):
		pass
	live.clear()
	_sky_seen.clear()
	_safe_depth = 0
	_rear_depth = 0
	_first_idx = 0
	_unload_t = 0
	offset = Vector3.ZERO
	gen = PushRoute.lay(seed_value) if straight else ChunkGenerator.new(seed_value)
	if straight:
		_to_read = RoomPrep.order(seed_value, RoomPrep.LOOK)
	if (not rooms.is_empty() and not gen.build_route(rooms)) or not gen.ensure_depth(ahead + 3):
		_stop_run("Cannot generate the opening route.")
		return -1.0
	cur = 0
	own = 0
	rear = 0
	NetShare.sync(self, &"streamer", [&"rear"])
	for idx in gen.placed.size():
		if (gen.placed[idx] as ChunkGenerator.Placed).depth <= 1:
			var room := _acquire(idx)
			if room == null:
				_stop_run("Cannot load the opening route.")
				return -1.0
			_attach(idx, room)
	for idx: int in live:
		(live[idx] as ChunkBase).skyline_avoid(_rooms_around(idx))
		_sky_seen[idx] = _layout_mark()
	while not _dyn_queue.is_empty():
		var di: int = _dyn_queue.pop_front()
		var dn := live.get(di) as ChunkBase
		if dn != null:
			dn.build_dynamic()
			_after_dynamic(di, dn)
	gen.commit_depth(1)
	_stream_frame = Engine.get_process_frames()
	_safe_idx = 0
	_nogro_t = 0.0
	_void_t = 0.0
	_safe_t = 0.0
	_safe_pos = chunk_world_pos(0, START_LOCAL)
	if player != null:
		_teleport(_safe_pos)
	last_regen_ms = (Time.get_ticks_usec() - t0) / 1000.0
	return last_regen_ms

func chunk_world_pos(idx: int, local: Vector3) -> Vector3:
	var p := gen.placed[idx] as ChunkGenerator.Placed
	return GenMath.rot(local, p.q) + p.origin - offset

func chunk_world_aabb(idx: int) -> AABB:
	var a := (gen.placed[idx] as ChunkGenerator.Placed).aabb
	a.position -= offset
	return a

## Spawn slots of a placed chunk in world space: [{pos, role, kind, chunk}]. `kind` follows EnemyArena.mix_for by route depth.
func get_spawn_slots(idx: int) -> Array:
	var p := gen.placed[idx] as ChunkGenerator.Placed
	var mix := EnemyArena.mix_for(1 + p.depth / 5)
	var out: Array = []
	var i := 0
	for s in p.def.spawn_slots:
		out.append({"pos": chunk_world_pos(idx, s["pos"]), "role": s["role"], "kind": mix[i % mix.size()], "chunk": idx})
		i += 1
	return out

func cover_points(idx: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	for c in (gen.placed[idx] as ChunkGenerator.Placed).def.cover_points:
		out.append(chunk_world_pos(idx, c))
	return out

func _process(_dt: float) -> void:
	_prewarm_step()
	if straight and _steps > 60:
		_read_ahead()
	if GenProf.on:
		var now := Time.get_ticks_usec()
		GenProf.frame_check((now - _last_us) / 1000.0)
		_last_us = now

func _physics_process(dt: float) -> void:
	if gen == null:
		return
	var _tp := GenProf.t()
	var _t_step := Time.get_ticks_usec()
	_update_current()
	var frame := Engine.get_process_frames()
	if _stream_frame != frame:
		_stream_frame = frame
		_stream_step()
	_safe_t += dt
	if player != null:
		_kill_plane_check()
		if _safe_t >= (0.1 if cur_depth() > _safe_depth else 0.4):
			_safe_t = 0.0
			_remember_ground()
		if player.global_position.length() > rebase_distance:
			rebase()
	GenProf.mark("streamer.total", _tp, 2.0)
	_steps += 1
	if _steps > 30:
		max_step_ms = maxf(max_step_ms, (Time.get_ticks_usec() - _t_step) / 1000.0)

## Catch-up physics ticks share one render-frame budget. Fall checks still run every tick.
func _stream_step() -> void:
	_attached_tick = false
	if Time.get_ticks_msec() >= _sample_at:
		_sample_budget()
	var target := _target_depth()
	# Post the closest missing rooms first. Jobs also prepare an extra depth
	# off-tree, so reaching a doorway does not trigger a cold static build.
	var tr := GenProf.t()
	var speculative := 0 if _pressure or _low_profile else 1
	_request_loads(mini(target + speculative, maxi(cur_depth(), _safe_depth) + MAX_AHEAD))
	GenProf.mark("request_loads", tr)
	_unload_t += 1
	_poll_pending(target)
	if _attached_tick or _advance_rear() or _show_skylines() or _leave_step(_slice_us()):
		return
	# A release, a layout extension and an interactive slice never share a frame.
	if _unload_t >= 6:
		_unload_t = 0
		var tu := GenProf.t()
		var count := live.size()
		_unload_far()
		GenProf.mark("unload_far", tu)
		if live.size() != count:
			return
		if _pool_size > _pool_limit and _dyn_cur < 0 and _dyn_queue.is_empty():
			_trim_one_cached_room()
			return
	if gen.max_depth() < target + 3 or gen.request_ceiling() < target:
		var tg := GenProf.t()
		var advanced := gen.ensure_depth(gen.max_depth() + 1)
		GenProf.mark("gen.ensure_depth", tg)
		if not advanced:
			_stop_run("Cannot safely extend seed %d beyond depth %d." % [gen.seed_, gen.max_depth()])
		return
	_build_dynamic_next()

## Every room the player can look into from here stands and is complete.
func settled() -> bool:
	if gen == null or not is_physics_processing():
		return true
	var target := _target_depth()
	for idx in range(_first_idx, gen.placed.size()):
		var depth := (gen.placed[idx] as ChunkGenerator.Placed).depth
		if depth >= _rear_depth and depth <= target and not live.has(idx):
			return false
	return gen.max_depth() >= target and _dyn_queue.is_empty() and _dyn_cur < 0 and _sky_jobs.is_empty() and not live.keys().any(func(idx: int) -> bool: return _sky_seen.get(idx) != _layout_mark())

func cur_depth() -> int:
	return (gen.placed[cur] as ChunkGenerator.Placed).depth

func _update_current() -> void:
	if player == null:
		return
	var best := _room_at(player.global_position)
	if best >= 0 and (best != own or not _entered_once):
		own = best
		_sync_rim()
		var town := not (live[own] as ChunkBase).open_country()
		for idx: int in live:
			(live[idx] as ChunkBase).show_towers(town)
	if NetShare.online() and NetShare.host():
		for other in NetShare.players():
			var room := _room_at((other as Node3D).global_position) if other != player else -1
			if room >= 0 and (best < 0 or _depth(room) > _depth(best)):
				best = room
	if best >= 0 and (best != cur or not _entered_once):
		_entered_once = true
		cur = best
		player_entered_chunk.emit(best, live[best])

func _depth(idx: int) -> int:
	return (gen.placed[idx] as ChunkGenerator.Placed).depth

## The loaded room around or below a point, -1 outside of all.
func _room_at(pos: Vector3) -> int:
	var best := -1
	var best_d := INF
	var airborne := -1
	var highest := -INF
	for idx in live:
		if (gen.placed[idx] as ChunkGenerator.Placed).depth < _rear_depth:
			continue
		var a := chunk_world_aabb(idx).grow(0.05)
		a.position.y -= 2.0
		a.size.y += 6.0
		if a.has_point(pos):
			var d: float = (a.get_center() - pos).length_squared()
			if d < best_d:
				best_d = d
				best = idx
		elif pos.y > a.end.y and a.end.y > highest and pos.x >= a.position.x and pos.x <= a.end.x and pos.z >= a.position.z and pos.z <= a.end.z:
			# A grapple can carry the player above an open roof while crossing to the next deck.
			airborne = idx
			highest = a.end.y
	return best if best >= 0 else airborne

## Only change scheduling. Velocity must never consume the layout RNG or
## select a different socket. Nearest depth remains the primary priority.
static func motion_bonus(speed: float) -> int:
	return 32 if speed >= 18.0 else (16 if speed >= 8.0 else 0)

func _travel() -> Vector3:
	var body := player as CharacterBody3D
	return body.velocity if body != null and body.velocity.is_finite() else Vector3.ZERO

static func prefer_room(a: ChunkGenerator.Placed, b: ChunkGenerator.Placed, prediction: Vector3) -> bool:
	if a.depth != b.depth:
		return a.depth < b.depth
	if prediction.is_finite():
		var da := _entry_distance_squared(a, prediction)
		var db := _entry_distance_squared(b, prediction)
		if da != db:
			return da < db
	return a.id < b.id

static func _entry_distance_squared(room: ChunkGenerator.Placed, prediction: Vector3) -> float:
	if room.def == null or room.def.entries.is_empty():
		return room.aabb.get_center().distance_squared_to(prediction)
	var best := INF
	for port: ConnectorDef in room.def.entries:
		var entrance := room.origin + GenMath.rot(port.pos, room.q)
		best = minf(best, entrance.distance_squared_to(prediction))
	return best

func _request_loads(target: int) -> void:
	target = mini(target, gen.request_ceiling())
	# A pending room becomes live without opening a gap. Only a new depth,
	# cancellation or removal inside the active window needs another scan.
	if target <= _requested_through:
		return
	var capacity := mini(MAX_PENDING - pending.size(), MAX_LIVE - live.size() - pending.size())
	if capacity <= 0:
		return
	# A complete A lane precedes the B lane in placed[]. Request by depth so both
	# visible exits receive a worker before either lane's second room.
	var candidates: Array[int] = []
	for idx in range(_first_idx, gen.placed.size()):
		var p := gen.placed[idx] as ChunkGenerator.Placed
		# A later B lane can go back at most LANE_MAX - 1 depths.
		if p.depth >= target + ChunkGenerator.LANE_MAX:
			break
		if p.depth < _rear_depth or p.depth > target or live.has(idx) or pending.has(idx):
			continue
		candidates.append(idx)
	if candidates.size() <= capacity:
		_requested_through = mini(target, gen.max_depth())
	if candidates.is_empty():
		return
	var travel := _travel()
	var prediction := Vector3.INF
	if player != null:
		prediction = player.global_position + offset + travel * 0.85
	candidates.sort_custom(func(i: int, j: int) -> bool:
		return prefer_room(gen.placed[i], gen.placed[j], prediction))
	for i in mini(capacity, candidates.size()):
		var idx := candidates[i]
		gen.commit_depth((gen.placed[idx] as ChunkGenerator.Placed).depth)
		_start_build(idx)

## One file at a time, by the engine's loader. A room that is needed earlier is read at once.
func _read_ahead() -> void:
	if _reading != &"":
		if ResourceLoader.load_threaded_get_status(ChunkLibrary.scene_path(_reading)) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			var t := GenProf.t()
			_take_read()
			GenProf.mark("read_ahead", t)
		return
	while not _to_read.is_empty() and _scenes.has(_to_read[0]):
		_to_read.pop_front()
	if not _to_read.is_empty() and ResourceLoader.load_threaded_request(ChunkLibrary.scene_path(_to_read[0])) == OK:
		_reading = _to_read.pop_front()

func _take_read() -> void:
	_scenes[_reading] = ResourceLoader.load_threaded_get(ChunkLibrary.scene_path(_reading)) as PackedScene
	_reading = &""

func _scene_of(id: StringName) -> PackedScene:
	if not _scenes.has(id):
		var path := ChunkLibrary.scene_path(id)
		_scenes[id] = ResourceLoader.load_threaded_get(path) if id == _reading else load(path)
		if id == _reading:
			_reading = &""
	return _scenes[id]

func _start_build(idx: int) -> void:
	var def := (gen.placed[idx] as ChunkGenerator.Placed).def
	var pooled := _take_pool(def.id)
	# `out` belongs to the thread until its task is done. Two threads writing into one dictionary bring the game down.
	var rec := {"task": -1, "node": null, "fresh": pooled == null, "parts": [], "out": {}}
	pending[idx] = rec
	var scene: PackedScene = _scenes.get(def.id)      # not read yet: the thread reads it, here it held the picture for 50 ms
	var others := _rooms_around(idx)
	_sky_seen[idx] = _layout_mark()
	if threaded:
		rec["task"] = WorkerThreadPool.add_task(_prepare_room.bind(scene, def, pooled, rec["out"], others))
	else:
		_prepare_room(scene, def, pooled, rec["out"], others)

## Static boxes never animate or need individual node callbacks. Transfer the
## exact same shape resources and local transforms to the original two bodies
## while detached. This keeps wallrun, seams and collision queries unchanged
## without hundreds of child enter/exit notifications per corridor crossing.
static func _prepare_room(scene: PackedScene, def: ChunkDef, pooled: ChunkBase, out: Dictionary, others: Array) -> void:
	if scene == null and pooled == null:
		scene = load(ChunkLibrary.scene_path(def.id))
	out["scene"] = scene
	var room := pooled if pooled != null else ChunkLibrary.build_node(scene)
	if room == null:
		return
	room.skyline_avoid(others)
	_give_nav(room, def)
	if not room.has_meta(&"packed_collision"):
		_pack_collision(room)
	var parts := room.get_children()
	for part in parts:
		room.remove_child(part)
	out["parts"] = parts
	out["node"] = room

static func _give_nav(room: ChunkBase, def: ChunkDef) -> void:
	if room.get_node_or_null("Nav") == null:
		ChunkLibrary.bake_nav(def)
		var region := NavigationRegion3D.new()
		region.name = "Nav"
		region.navigation_mesh = def.nav_mesh
		room.add_child(region)

static func _pack_collision(room: ChunkBase) -> void:
	for body: StaticBody3D in [room._solid, room._wall]:
		var shapes := body.get_children()
		for i in range(shapes.size() - 1, -1, -1):
			var shape := shapes[i] as CollisionShape3D
			if shape and shape.shape and not shape.disabled:
				body.remove_child(shape)
		for child in shapes:
			var shape := child as CollisionShape3D
			if shape == null or shape.get_parent() != null:
				continue
			var owner_id := body.create_shape_owner(body)
			body.shape_owner_set_transform(owner_id, shape.transform)
			body.shape_owner_add_shape(owner_id, shape.shape)
			shape.free()
	room.set_meta(&"packed_collision", true)

func _poll_pending(target: int = 2147483647) -> void:
	for idx in pending.keys():
		if (gen.placed[idx] as ChunkGenerator.Placed).depth > target:
			continue
		var rec: Dictionary = pending[idx]
		var t: int = rec["task"]
		if t >= 0 and not WorkerThreadPool.is_task_completed(t):
			continue
		_collect(idx, rec)
		var p := gen.placed[idx] as ChunkGenerator.Placed
		if p.depth < _rear_depth:
			pending.erase(idx)
			_give_back(p.def.id, rec)
			continue
		var t0 := Time.get_ticks_usec()
		if rec["node"] == null:
			_attach(idx, null)
			return
		if _join(idx, rec, _slice_us() * (8 if p.depth <= cur_depth() + 1 else 1)):
			pending.erase(idx)
			_attach(idx, rec["node"])
		_attached_tick = true
		max_finalize_ms = maxf(max_finalize_ms, (Time.get_ticks_usec() - t0) / 1000.0)
		return        # one room at a time

## Takes over what the thread has made. Waits for it when it is not done yet.
func _collect(idx: int, rec: Dictionary) -> void:
	if rec["out"].is_empty() and int(rec["task"]) < 0:
		return
	if int(rec["task"]) >= 0:
		WorkerThreadPool.wait_for_task_completion(rec["task"])
		rec["task"] = -1
	var out: Dictionary = rec["out"]
	rec["out"] = {}
	rec["node"] = out.get("node")
	rec["parts"] = out.get("parts", [])
	if out.get("scene") != null:
		_scenes[(gen.placed[idx] as ChunkGenerator.Placed).def.id] = out["scene"]
	if rec["fresh"]:
		stats["built"] += 1

## Main thread time for one slice of streaming: the same share of a frame on a fast and on a slow PC, or the slow one would never be ready in time.
func _slice_us() -> int:
	return clampi(int(get_process_delta_time() * 1000000.0 / 12.0), SLICE_US, SLICE_US * 6)

## A room enters the scene part by part. Whole it cost 5 to 20 ms in one frame. True when everything hangs in the tree.
func _join(idx: int, rec: Dictionary, us: int) -> bool:
	var t0 := Time.get_ticks_usec()
	var node := rec["node"] as ChunkBase
	if node.get_parent() == null:
		_place(idx, node)
		add_child(node)
	var parts: Array = rec["parts"]
	while not parts.is_empty():
		var t := GenProf.t()
		var part: Node = parts.pop_front()
		node.add_child(part)
		if GenProf.on:
			GenProf.mark("join.%s" % part.name, t)
		if Time.get_ticks_usec() - t0 >= us:
			break
	return parts.is_empty()

## A room nobody needs any more, however far it has come: into the pool or away.
func _give_back(id: StringName, rec: Dictionary) -> void:
	var node := rec["node"] as ChunkBase
	if node == null:
		return
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	for part: Node in rec.get("parts", []):
		node.add_child(part)
	if not _retain_static(id, node):
		node.free()

func _acquire(idx: int) -> ChunkBase:
	var def := (gen.placed[idx] as ChunkGenerator.Placed).def
	var n := _take_pool(def.id)
	if n == null:
		n = ChunkLibrary.build_node(_scene_of(def.id))
		stats["built"] += 1
	if n != null:
		_give_nav(n, def)
	return n

## The registry, regular unloads and cancelled workers transfer ownership through this cap.
func _retain_static(id: StringName, node: ChunkBase) -> bool:
	var stock: Array = pool.get(id, [])
	if stock.size() >= pool_cap or _pool_size >= _pool_limit:
		return false
	stock.append(node)
	_pool_size += 1
	pool[id] = stock
	return true

func _take_pool(id: StringName) -> ChunkBase:
	var arr: Array = pool.get(id, [])
	while not arr.is_empty():
		var n := arr.pop_back() as ChunkBase
		_pool_size -= 1
		if is_instance_valid(n):
			stats["pooled"] += 1
			return n
	return null

var _memory := {"available": -1}
var _memory_task := -1

## Asking Windows takes 3 to 4 ms.
static func _ask_memory(into: Dictionary) -> void:
	into.available = int(OS.get_memory_info().get("available", -1))

func _sample_budget() -> void:
	_sample_at = Time.get_ticks_msec() + 1000
	if _memory_task >= 0:
		if not WorkerThreadPool.is_task_completed(_memory_task):
			return
		WorkerThreadPool.wait_for_task_completion(_memory_task)
	else:
		_ask_memory(_memory)
	var available: int = _memory.available
	_memory_task = WorkerThreadPool.add_task(_ask_memory.bind(_memory), false, "free memory")      # for the next look
	var mib := available >> 20 if available >= 0 else -1
	_recovered = budget.recovery_count(mib, _recovered)
	_pressure = budget.under_pressure(mib, _pressure, _recovered)
	_low_profile = FxQuality.preset_key() == "low"
	_pool_limit = budget.reserve_limit(_low_profile, _pressure)
	stats["pressure"] = _pressure
	stats["pool_limit"] = _pool_limit

## Detached nodes only. Prefer trimming a duplicate, then an ID with no near use.
## Trim just one on an otherwise idle frame when a settings or RAM change lowers the cap.
func _trim_one_cached_room() -> void:
	var upcoming := {}
	var limit := maxi(cur_depth(), _safe_depth) + MAX_AHEAD
	for idx in range(_first_idx, gen.placed.size()):
		var p := gen.placed[idx] as ChunkGenerator.Placed
		if p.depth >= limit + ChunkGenerator.LANE_MAX:
			break
		if p.depth <= limit and not live.has(idx) and not pending.has(idx):
			upcoming[p.def.id] = true
	var selected := &""
	var score := -1
	for id in pool:
		var stock: Array = pool[id]
		if stock.is_empty():
			continue
		var priority := (2 if stock.size() > 1 else 0) + (0 if upcoming.has(id) else 1)
		if priority > score:
			score = priority
			selected = id
	if score >= 0:
		var old := (pool[selected] as Array).pop_front() as ChunkBase
		_pool_size -= 1
		old.queue_free()

## Everything that has to be right before the room enters the tree.
func _place(idx: int, node: ChunkBase) -> void:
	var p := gen.placed[idx] as ChunkGenerator.Placed
	node.name = "Chunk%d_%s" % [idx, p.def.id]
	node.transform = GenMath.xform(p.origin - offset, p.q)

func _attach(idx: int, node: ChunkBase) -> void:
	if node == null:
		_stop_run("A streamed room failed to build. Its entrance remains sealed.")
		return
	var _ta := GenProf.t()
	var p := gen.placed[idx] as ChunkGenerator.Placed
	if node.get_parent() == null:
		_place(idx, node)
		add_child(node)
	node.show_towers(not live.has(own) or not (live[own] as ChunkBase).open_country())
	live[idx] = node
	_sky_checked = []
	if _rear_depth > 0 and p.depth == _rear_depth:
		_close_rear(idx)
	_sync_rim()
	GenProf.note("attach " + String(p.def.id))
	_dyn_queue.append(idx)         # interactive props are built on a later frame (one per frame)
	chunk_loaded.emit(idx)
	GenProf.mark("attach.total", _ta)

## The backdrop of a room keeps clear of every other room of the plan (a route that turns back past an earlier hall). The plan grows while
## the run goes on, so every live room looks again after each new piece. Deciding and building the meshes takes 2 to 5 ms for each
## room in sight: that happens on other threads, here the finished meshes are only handed over, one room per frame.
func _show_skylines() -> bool:
	for idx: int in _sky_jobs:
		if WorkerThreadPool.is_task_completed(_sky_jobs[idx]):
			_end_skyline(idx)
			return true
	# The plan can replace its tail without growing. Do not rescan unchanged
	# rooms on every tick, but revisit a partial pass after a worker finishes.
	if _sky_jobs.is_empty() and _sky_checked.size() == 2 and _sky_checked[0] == gen.placed.size() \
			and _sky_checked[1] == (gen.placed.back() as ChunkGenerator.Placed).get_instance_id():
		return false
	var mark := _layout_mark()
	for idx: int in live:
		if _sky_jobs.size() >= MAX_PENDING:
			break
		if _sky_seen.get(idx) != mark and not _sky_jobs.has(idx):
			_sky_seen[idx] = mark
			if not (live[idx] as ChunkBase)._sky_groups.is_empty():
				_sky_jobs[idx] = WorkerThreadPool.add_task((live[idx] as ChunkBase).skyline_think.bind(_rooms_around(idx)), false, "backdrop")
	if _sky_jobs.is_empty():
		_sky_checked = mark
	return false

func _end_skyline(idx: int) -> void:
	if _sky_jobs.has(idx):
		WorkerThreadPool.wait_for_task_completion(_sky_jobs[idx])
		_sky_jobs.erase(idx)
		(live[idx] as ChunkBase).skyline_show()

## Changes with every room that is planned.
func _layout_mark() -> Array:
	return [gen.placed.size(), (gen.placed.back() as ChunkGenerator.Placed).get_instance_id()]

## The boxes of all other rooms of the plan as this one sees them.
func _rooms_around(idx: int) -> Array:
	var me := gen.placed[idx] as ChunkGenerator.Placed
	var inv := GenMath.xform(me.origin, me.q).affine_inverse()
	var others: Array = []
	for j in gen.placed.size():
		if j != idx:
			others.append(inv * (gen.placed[j] as ChunkGenerator.Placed).aabb)
	return others

## Builds the interactive nodes (glass, doors, barrels, hazards) of freshly attached chunks: one chunk at a time, _slice_us() per
## physics tick (a barrel or glass pane is the unit), and never on the tick that attached a chunk.
func _build_dynamic_next() -> void:
	if _dyn_cur < 0:
		while not _dyn_queue.is_empty() and _dyn_cur < 0:
			var idx: int = _dyn_queue.pop_front()
			var node := live.get(idx) as ChunkBase
			if node == null:
				continue
			node.build_dynamic_begin()
			_dyn_cur = idx
		if _dyn_cur < 0:
			return
	var cur_node := live.get(_dyn_cur) as ChunkBase
	if cur_node == null:
		_dyn_cur = -1
		return
	var td := GenProf.t()
	var done := cur_node.build_dynamic_step(_slice_us() * (8 if _depth(_dyn_cur) <= cur_depth() + 1 else 1))
	GenProf.mark("attach.build_dynamic", td)
	if done:
		GenProf.note("dynamic")
		_after_dynamic(_dyn_cur, cur_node)
		_dyn_cur = -1

func _after_dynamic(idx: int, node: ChunkBase) -> void:
	if placeholder_dummies and (gen.placed[idx] as ChunkGenerator.Placed).depth >= 2:
		_add_dummies(idx, node)

func _add_dummies(idx: int, node: ChunkBase) -> void:
	var holder := Node3D.new()
	holder.name = "Placeholders"
	node.add_child(holder)
	var n := 0
	for s in (gen.placed[idx] as ChunkGenerator.Placed).def.spawn_slots:
		if s["role"] == &"entrance" or n >= 3:
			continue
		var d := _dummy_scene.instantiate() as Node3D
		d.position = s["pos"]
		holder.add_child(d)
		n += 1

func _release(idx: int) -> void:
	var node := live.get(idx) as ChunkBase
	if node == null:
		return
	var _tl := GenProf.t()
	_end_skyline(idx)
	_sky_seen.erase(idx)
	if idx == _dyn_cur:
		_dyn_cur = -1
	chunk_releasing.emit(idx, node)
	GenProf.note("release")
	live.erase(idx)
	if (gen.placed[idx] as ChunkGenerator.Placed).depth >= _rear_depth:
		_requested_through = -1
	_sync_rim()
	if _seals.has(idx):
		for panel in _seals[idx]:
			panel.free()
		_seals.erase(idx)
	var ph := node.get_node_or_null("Placeholders")
	if ph != null:
		node.remove_child(ph)
		ph.queue_free()
	if is_instance_valid(node._dyn):
		node._dyn.process_mode = Node.PROCESS_MODE_DISABLED     # they go one after the other: none may touch one that has gone
	_leaving.append([(gen.placed[idx] as ChunkGenerator.Placed).def.id, node, []])
	stats["unloaded"] += 1
	chunk_unloaded.emit(idx)
	GenProf.mark("release", _tl)

## Takes the room that left last out of the scene, a few parts per frame, closed off behind its shutters. False when none is waiting.
func _leave_step(us: int) -> bool:
	if _leaving.is_empty():
		return false
	var t0 := Time.get_ticks_usec()
	var tl := GenProf.t()
	var node := _leaving[0][1] as ChunkBase
	var parts: Array = _leaving[0][2]
	var props := node._dyn if is_instance_valid(node._dyn) else null
	while Time.get_ticks_usec() - t0 < us:
		if props != null and props.get_child_count() > 0:
			props.get_child(-1).free()          # freed inside the tree: a prop outside of it would still get signals
		elif props != null:
			node.clear_dynamic()
			props = null
		elif node.get_child_count() > 0:
			var part := node.get_child(-1)
			node.remove_child(part)
			parts.append(part)
		elif node.get_parent() != null:
			remove_child(node)
		else:
			parts.reverse()
			for part: Node in parts:
				node.add_child(part)
			if not _retain_static(_leaving[0][0], node):
				node.queue_free()
			_leaving.pop_front()
			break
	GenProf.mark("leave", tl)
	return true

func _drain_pending() -> void:
	for idx in pending.keys():
		var rec: Dictionary = pending[idx]
		_collect(idx, rec)
		_give_back((gen.placed[idx] as ChunkGenerator.Placed).def.id if gen != null else &"", rec)
	pending.clear()
	_requested_through = -1

## A supported landing (including the last few centimetres of a step) advances the
## window. Crossing a threshold in mid-air alone never retires the escape route.
func _remember_ground() -> void:
	var feet := player.global_position
	var spot := _standing_spot(own, feet)
	if spot == Vector3.INF:
		return
	if absf(spot.y - feet.y) > 0.25 and not (player.has_method(&"is_on_floor") and player.is_on_floor()):
		return
	_safe_idx = own
	_safe_pos = spot
	_safe_depth = maxi(_safe_depth, _depth(own))

## Backtracking from a three-room merge should also reach the first pair of bays.
## Prefer putting the shutter one floor farther back over sealing an exposed deck.
func _return_depth() -> int:
	var keep := clampi(behind, MIN_BEHIND, MAX_BEHIND)
	var goal := _safe_depth - keep
	if goal <= _rear_depth or keep == MAX_BEHIND or _pressure or live.size() + pending.size() > MAX_LIVE - MAX_PENDING:
		return goal
	for idx in live:
		var placed := gen.placed[idx] as ChunkGenerator.Placed
		if placed.depth != goal:
			continue
		if not placed.lane.is_empty():
			for prev in placed.prevs:
				if (gen.placed[prev] as ChunkGenerator.Placed).lane == placed.lane:
					return goal - 1
		else:
			for port: ConnectorDef in placed.def.entries:
				if port.stream_boundary != &"door":
					return goal - 1
	return goal

## Keep both lanes through a fork, including the previous two complete depths.
## Close every entry of the new rear boundary before releasing anything behind it.
func _advance_rear() -> bool:
	if NetShare.guest():
		return _follow_rear()
	var goal := _return_depth()
	# The second player can only move the proposed boundary farther back.
	if goal <= _rear_depth or cur_depth() < _safe_depth:
		return false
	for other in NetShare.players(get_tree()):
		var room := _room_at((other as Node3D).global_position) if other != player else -1
		if room >= 0:
			goal = mini(goal, _depth(room) - MIN_BEHIND)     # nobody gets a shutter in his face
	if goal <= _rear_depth:
		return false
	var cam := player.get_node_or_null("CameraRig/Camera3D") as Camera3D if player else null
	for depth in range(goal, _rear_depth, -1):
		var boundary: Array[int] = []
		var ready := true
		for idx in range(_first_idx, gen.placed.size()):
			var p := gen.placed[idx] as ChunkGenerator.Placed
			if p.depth >= depth + ChunkGenerator.LANE_MAX:
				break
			if p.depth != depth:
				continue
			var room := live.get(idx) as ChunkBase
			if room == null or room._dyn_state != 2 or _rear_visible(room, cam):
				ready = false
				break
			boundary.append(idx)
		if not ready or boundary.is_empty():
			continue
		for idx in boundary:
			_close_rear(idx)
		_rear_depth = depth
		rear = depth
		while _first_idx < gen.placed.size() and (gen.placed[_first_idx] as ChunkGenerator.Placed).depth < _rear_depth:
			_first_idx += 1
		_sync_rim()
		return true
	return false

## Guest: closes what the host has closed as soon as those rooms stand here.
func _follow_rear() -> bool:
	if rear <= _rear_depth or _depth(own) < rear:
		return false
	for idx in live:
		if _depth(idx) == rear and (live[idx] as ChunkBase)._dyn_state == 2 and not _seals.has(idx):
			_close_rear(idx)
	_rear_depth = rear
	while _first_idx < gen.placed.size() and _depth(_first_idx) < _rear_depth:
		_first_idx += 1
	_sync_rim()
	return true

## While looking back down a short, straight corridor, retain an extra section rather
## than dropping a shutter in front of the player. A bend or an occluder hides the swap.
func _rear_visible(room: ChunkBase, cam: Camera3D) -> bool:
	if cam == null:
		return false
	for port: ConnectorDef in room._ent:
		var point := room.to_global(port.pos + Vector3.UP * 1.6)
		if cam.global_position.distance_squared_to(point) > 48.0 * 48.0 or not cam.is_position_in_frustum(point):
			continue
		var ray := PhysicsRayQueryParameters3D.create(cam.global_position, point, 1)
		if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			return true
	return false

func _close_rear(idx: int) -> void:
	var room := live[idx] as ChunkBase
	var panels := []
	for port: ConnectorDef in room._ent:
		var panel := RouteSeal.new()
		panel.name = "RouteSeal%d" % panels.size()
		room.add_child(panel)
		panel.setup(port)
		# The mesh and shot/grapple blocker share the exact same connector transform.
		# The player-only perimeter covers the higher and lower edges of open rooftops.
		var size := Vector3(ChunkBase.DOOR_W, ChunkBase.DOOR_H, 0.25)
		match port.type:
			ConnectorDef.STREET: size = Vector3(16, 6, 0.25)
			ConnectorDef.ROOFTOP: size = Vector3(8, 4, 0.25)
		var stop := StaticBody3D.new()
		stop.name = "Block"
		stop.collision_layer = 1
		stop.collision_mask = 0
		stop.add_to_group(&"surface_metal")
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		cs.position = Vector3(0, size.y, size.z) * 0.5
		stop.add_child(cs)
		panel.add_child(stop)
		panels.append(panel)
	_seals[idx] = panels

## Retire one old instance per budgeted step. Never retire forward rooms on a return walk.
func _unload_far() -> void:
	for idx in live.keys():
		var p := gen.placed[idx] as ChunkGenerator.Placed
		if p.depth >= _rear_depth or idx == cur or idx == own or _sky_jobs.has(idx):
			continue
		_release(idx)
		return

## A single active perimeter avoids blocking other floors when the route doubles back overhead.
## No lid or interior walls. Only the player sees these shapes, never bullets, AI or the hook.
func _sync_rim() -> void:
	var room := live.get(own) as ChunkBase
	if is_instance_valid(_rim) and _rim.get_parent() != room:
		_rim.collision_layer = 0
		_rim = null
	if room == null:
		return
	var def := (gen.placed[own] as ChunkGenerator.Placed).def
	if not is_instance_valid(_rim):
		_rim = room.get_node_or_null("PlayerClip") as StaticBody3D
		if _rim == null:
			_rim = _make_rim(def)
			room.add_child(_rim)
		_rim.collision_layer = FallGuard.CLIP_LAYER
	var opened := 0
	for edge in gen.edges:
		if edge.a == own and live.has(edge.b):
			opened |= 1 << (def.entries.size() + int(edge.a_exit))
		elif edge.b == own and not _seals.has(own) and live.has(edge.a):
			opened |= 1 << int(edge.b_entry)
	for i in def.entries.size() + def.exits.size():
		var gate := _rim.get_node("Gate%d" % i) as CollisionShape3D
		var connected := (opened & (1 << i)) != 0
		if gate.disabled != connected:
			gate.disabled = connected

static func _make_rim(def: ChunkDef) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "PlayerClip"
	body.collision_layer = FallGuard.CLIP_LAYER
	body.collision_mask = 0
	var ports := def.entries + def.exits
	var bounds := def.bounds
	var bottom := bounds.position.y - 1.0
	var top := maxf(48.0, bounds.end.y + 32.0)
	for axis: int in [0, 2]:
		var across := 2 - axis
		for side: int in [-1, 1]:
			var plane: float = bounds.position[axis] if side < 0 else bounds.end[axis]
			var cursor: float = bounds.position[across]
			var face: Array[int] = []
			for i in ports.size():
				if (ports[i] as ConnectorDef).facing[axis] == side:
					face.append(i)
			face.sort_custom(func(i: int, j: int) -> bool: return ports[i].pos[across] < ports[j].pos[across])
			for i in face:
				var port := ports[i] as ConnectorDef
				var half_width := ChunkBase.DOOR_W * 0.5
				var lintel := port.pos.y + ChunkBase.DOOR_H
				if port.type == ConnectorDef.STREET or port.type == ConnectorDef.ROOFTOP:
					# Sidewalks extend beyond the roadway. The roof landing is eight metres across.
					half_width = 8.0 if port.type == ConnectorDef.STREET else 4.0
					lintel = top
				var left: float = port.pos[across] - half_width
				var right: float = port.pos[across] + half_width
				var sill := port.pos.y - 0.45
				_rim_box(body, axis, plane, cursor, left, bottom, top)
				_rim_box(body, axis, plane, left, right, bottom, sill)
				_rim_box(body, axis, plane, left, right, sill, lintel, i)
				_rim_box(body, axis, plane, left, right, lintel, top)
				cursor = right
			_rim_box(body, axis, plane, cursor, bounds.end[across], bottom, top)
	return body

static func _rim_box(body: StaticBody3D, axis: int, plane: float, left: float, right: float, bottom: float, top: float, gate := -1) -> void:
	if right <= left or top <= bottom:
		return
	var shape := BoxShape3D.new()
	var centre := Vector3(0, (bottom + top) * 0.5, 0)
	var span := Vector3(0, top - bottom, 0)
	centre[axis] = plane
	centre[2 - axis] = (left + right) * 0.5
	span[axis] = 0.16
	span[2 - axis] = right - left
	shape.size = span
	var cs := CollisionShape3D.new()
	if gate >= 0:
		cs.name = "Gate%d" % gate
	cs.shape = shape
	cs.position = centre
	body.add_child(cs)

## Safety respawn. Two triggers: (1) below every live chunk by kill_margin; (2) outside every live chunk's AABB (+1 m) while
## falling for 0.6 s (fell through a floor/seam into the void, even above the lowest chunk). Logs each fall for QA.
func _kill_plane_check() -> void:
	var low := INF
	var pos := player.global_position
	var inside := false
	for idx in live:
		var a := chunk_world_aabb(idx)
		low = minf(low, a.position.y)
		if not inside and a.grow(1.0).has_point(pos):
			inside = true
	var vy: float = player.velocity.y if "velocity" in player else 0.0
	if not inside and vy < -1.0:
		_void_t += get_physics_process_delta_time()
	else:
		_void_t = 0.0
	# no collision anywhere below while dropping (through a floor, gap with nothing under it): back to safe ground after 0.4 s
	if vy < -3.0 and not (player.has_method("is_on_floor") and player.is_on_floor()):
		var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 0.3, 0), pos - Vector3(0, 150.0, 0), 1)
		if player.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			_nogro_t += get_physics_process_delta_time()
		else:
			_nogro_t = 0.0
	else:
		_nogro_t = 0.0
	if pos.y < low - kill_margin or _void_t > 0.6 or _nogro_t > 0.4:
		_nogro_t = 0.0
		_void_t = 0.0
		stats["kills"] += 1
		var rec := {"at": pos, "from_chunk": String((gen.placed[own] as ChunkGenerator.Placed).def.id) if gen != null else "",
			"local": (live[own] as Node3D).to_local(pos) if live.has(own) else Vector3.ZERO,
			"vel": player.velocity if "velocity" in player else Vector3.ZERO, "t": Time.get_ticks_msec() / 1000.0}
		if falls.size() < 64:
			falls.append(rec)
		push_warning("fall respawn: %s" % rec)
		var to := _respawn_pos()
		if to == Vector3.INF:
			_stop_run("No supported, unoccupied respawn position in the loaded route.")
			return
		_teleport(to)
		_update_current()
		respawned.emit(to)

## A doorway seam extends 0.6 m beyond the room. Never save a checkpoint on that lip,
## a moving prop, a hazard, an unsupported ledge or somewhere a standing player cannot fit.
func _standing_spot(idx: int, pos: Vector3) -> Vector3:
	var room := live.get(idx) as ChunkBase
	if room == null or not pos.is_finite() or (gen.placed[idx] as ChunkGenerator.Placed).depth < _rear_depth:
		return Vector3.INF
	var a := chunk_world_aabb(idx)
	if pos.x < a.position.x + 0.5 or pos.x > a.end.x - 0.5 or pos.z < a.position.z + 0.5 or pos.z > a.end.z - 0.5:
		return Vector3.INF
	var space := get_world_3d().direct_space_state
	var floor_y := 0.0
	for dir: Vector3 in [Vector3.ZERO, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var probe := pos + dir * 0.3
		var ray := PhysicsRayQueryParameters3D.create(probe + Vector3.UP * 0.35, probe + Vector3.DOWN * 0.6, 1)
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or (hit.collider != room._solid and hit.collider != room._wall) or hit.normal.y < 0.85:
			return Vector3.INF
		if dir == Vector3.ZERO:
			floor_y = hit.position.y
		elif absf(hit.position.y - floor_y) > 0.15:
			return Vector3.INF
	var feet := Vector3(pos.x, floor_y + 0.07, pos.z)
	var local := room.to_local(feet)
	for hazard in room._hazards:
		if local.distance_squared_to(hazard.pos) < 2.56:
			return Vector3.INF
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _clearance
	query.transform.origin = feet + Vector3.UP * (_clearance.height * 0.5)
	query.collision_mask = 1 | 8 | FallGuard.CLIP_LAYER
	if not space.intersect_shape(query, 1).is_empty():
		return Vector3.INF
	return feet

## Recheck dynamic clearance on every rescue. Search backwards along live predecessors only,
## so a fall can never skip forward to a different encounter or jump between fork lanes.
func _respawn_pos() -> Vector3:
	var saved := _standing_spot(_safe_idx, _safe_pos)
	if saved != Vector3.INF:
		return saved
	var candidates := [own]
	var seen := {}
	while not candidates.is_empty():
		var idx: int = candidates.pop_front()
		if seen.has(idx) or not live.has(idx) or (gen.placed[idx] as ChunkGenerator.Placed).depth < _rear_depth:
			continue
		seen[idx] = true
		var placed := gen.placed[idx] as ChunkGenerator.Placed
		var positions: Array[Vector3] = []
		if idx == 0:
			positions.append(START_LOCAL)
		for port: ConnectorDef in placed.def.entries + placed.def.exits:
			positions.append(port.pos - port.facing * 1.6)
		for slot in placed.def.spawn_slots:
			positions.append(slot.pos)
		for local in positions:
			var spot := _standing_spot(idx, chunk_world_pos(idx, local))
			if spot != Vector3.INF:
				_safe_idx = idx
				_safe_pos = spot
				return spot
		candidates.append_array(placed.prevs)
	return Vector3.INF

func _teleport(pos: Vector3) -> void:
	if player.has_method(&"reset_traversal"):
		player.reset_traversal()
	player.global_position = pos
	player.reset_physics_interpolation()
	if "velocity" in player:
		player.velocity = Vector3.ZERO

## Origin rebasing: shifts every live chunk and the player so the player sits near the engine origin.
func rebase() -> void:
	var d := player.global_position
	d.y = 0.0
	offset += d
	var rooms := live.values()
	for rec: Dictionary in pending.values():
		if int(rec["task"]) < 0 and rec["node"] != null and (rec["node"] as Node).is_inside_tree():
			rooms.append(rec["node"])               # still entering part by part
	rooms.append_array(_leaving.map(func(gone: Array) -> Node3D: return gone[1]).filter(func(n: Node3D) -> bool: return n.is_inside_tree()))
	for room: Node3D in rooms:
		room.global_position -= d
		room.reset_physics_interpolation()
	player.global_position -= d
	if player.has_method(&"rebase_traversal"):
		player.rebase_traversal(d)
	player.reset_physics_interpolation()
	# Child transforms already moved with the rooms. Only shift cached world-space targets.
	for enemy in get_tree().get_nodes_in_group(&"enemy"):
		if is_ancestor_of(enemy) and enemy.has_method(&"rebase_world"):
			enemy.rebase_world(d)
	SquadBoard.rebase_world(d)
	var fx := get_node_or_null("/root/FxDirector")
	if fx and fx.has_method(&"rebase_world"):
		fx.rebase_world(d)
	_safe_pos -= d
	stats["rebases"] += 1


## Draws one tiny cube per chunk material right in front of the camera for a few frames at the start, so every material's shader
## pipeline is compiled before the first chunk using it comes into view (first-use compile = visible hitch). Specks are < 1 px.
func _prewarm_step() -> void:
	if _pw_frames < 0:
		return
	if _pw == null:
		var cam := get_viewport().get_camera_3d()
		if cam == null or gen == null:
			return
		_pw = Node3D.new()
		_pw.name = "MaterialPrewarm"
		cam.add_child(_pw)
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE * 0.003
		var i := 0
		for k in ChunkMats.keys():
			var mi := MeshInstance3D.new()
			mi.mesh = bm
			mi.material_override = ChunkMats.get_mat(k)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.position = Vector3((i % 8) * 0.006 - 0.02, (i / 8) * 0.006 - 0.01, -0.5)
			_pw.add_child(mi)
			i += 1
		_pw_frames = 0
		return
	_pw_frames += 1
	if _pw_frames >= 4:
		_pw.queue_free()
		_pw = null
		_pw_frames = -1

func _exit_tree() -> void:
	_drain_pending()
	for idx: int in _sky_jobs:
		WorkerThreadPool.wait_for_task_completion(_sky_jobs[idx])
	_sky_jobs.clear()
	if _memory_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_memory_task)
	for gone: Array in _leaving:                # the node itself still hangs here and goes with the streamer
		for part: Node in gone[2]:
			part.free()
		if (gone[1] as Node).get_parent() == null:
			gone[1].free()
	_leaving.clear()
	if _reading != &"":
		_take_read()
	for stock in pool.values():
		for node in stock:
			node.free()
	pool.clear()
	_pool_size = 0

# ---- LVL-2 route lookahead           -----------------------------------------------------------------------------------------
## Route depth to keep loaded: `ahead` depths minimum, more while the next depths are short (keeps >= LOOKAHEAD_M of route in front,
## so long sightlines through big rooms never show an unloaded door). Every branch shares depths, so this covers all open lanes.
func _target_depth() -> int:
	var d0 := maxi(cur_depth(), _safe_depth)
	# The generator only appends rooms or replaces an uncommitted suffix.
	# A new tail object also invalidates this result after backtracking or a restart.
	var tail := gen.placed.back() as ChunkGenerator.Placed
	var travel := _travel()
	var bonus := 0
	if player != null and cur_depth() == d0:
		var room := gen.placed[cur] as ChunkGenerator.Placed
		var pos := player.global_position + offset
		for port: ConnectorDef in room.def.exits:
			var toward := room.origin + GenMath.rot(port.pos, room.q) - pos
			var closing := travel.dot(toward.normalized())
			var extra := budget.port_bonus(toward.length(), closing, port.prefetch_m)
			bonus = maxi(bonus, motion_bonus(closing) + extra)
	if tail == _lookahead_tail and d0 == _lookahead_depth and ahead == _lookahead_ahead and bonus == _lookahead_bonus:
		return _lookahead_target
	_lookahead_tail = tail
	_lookahead_depth = d0
	_lookahead_ahead = ahead
	_lookahead_bonus = bonus
	var lens := {}
	for i in range(gen.placed.size() - 1, -1, -1):
		var p := gen.placed[i] as ChunkGenerator.Placed
		if p.depth <= d0:
			if p.depth < d0 - 4:
				break
			continue
		lens[p.depth] = minf(lens.get(p.depth, INF), ChunkGenerator.route_len(p.def))
	var t := d0
	var dist := 0.0
	while t < d0 + MAX_AHEAD and (t < d0 + ahead or dist < LOOKAHEAD_M + bonus):
		t += 1
		dist += lens.get(t, 12.0)
	_lookahead_target = t
	return t
