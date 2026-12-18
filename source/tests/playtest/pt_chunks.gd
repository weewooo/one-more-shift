extends Node
## Playtest probe: walk EVERY chunk type on its own, like a player would, and catch fall-throughs.
## Routes per chunk: (1) navmesh path entry -> every exit, walking and sprinting, (2) every stair/ramp slab walked straight up and
## straight down at centre and both edges, walking and sprinting (no steering: "I just hold W"), (3) random navmesh routes with jumps.
## Detectors (every physics tick): THROUGH_FLOOR = player origin crossed from above a floor/slab top surface to > 0.45 m below it
## while inside its footprint (tunnelling), OUT_OF_MAP = below the chunk's lowest bound, BIG_DROP = landed > 2.5 m below the
## surface it walked on (fell off an edge/landing), STUCK = no progress for 4 s, MISSED_EXIT = nav route ended away from the exit.
## Run: godot --headless --path . --fixed-fps 120 --audio-driver Dummy res://tests/playtest/pt_chunks.tscn [-- --chunk=<id>]
## Writes docs/reports/playtest/chunks.json. Exit code 1 when any THROUGH_FLOOR or OUT_OF_MAP was found.

const U := preload("res://tests/playtest/pt_util.gd")
const DT := 1.0 / 120.0

var player: Player
var root: Node3D
var chunk: ChunkBase
var def: ChunkDef
var surfaces: Array = []            ## {c (top centre), up, side, fwd, w, l, slope, name}
var routes: Array = []
var issues: Array = []
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	rng.seed = 1717
	var only := U.arg("--chunk", "")
	var t0 := Time.get_ticks_msec()
	ChunkLibrary.bake_all_nav()
	var ids: Array = []
	for d in ChunkLibrary.all():
		if only == "" or String(d.id) == only:
			ids.append(d)
	for d in ids:
		await _probe(d)
	var through := issues.filter(func(i: Dictionary) -> bool: return i["kind"] in ["THROUGH_FLOOR", "OUT_OF_MAP"])
	var report := {"probe": "chunks", "chunks": ids.size(), "routes": routes.size(), "issues": issues,
			"counts": _counts(), "seconds_wall": (Time.get_ticks_msec() - t0) / 1000.0, "route_log": routes}
	var path := U.write_json("chunks", report)
	print("PT CHUNKS routes=%d issues=%d through=%d -> %s" % [routes.size(), issues.size(), through.size(), path])
	for i in issues:
		print("PT ISSUE ", JSON.stringify(i))
	get_tree().quit(1 if not through.is_empty() else 0)

func _counts() -> Dictionary:
	var c := {}
	for i in issues:
		c[i["kind"]] = int(c.get(i["kind"], 0)) + 1
	return c

# ---------------------------------------------------------------- setup per chunk

func _probe(d: ChunkDef) -> void:
	def = d
	root = Node3D.new()
	root.name = "Probe_" + String(d.id)
	add_child(root)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	root.add_child(sun)
	chunk = (load(d.scene_path) as PackedScene).instantiate() as ChunkBase
	root.add_child(chunk)
	chunk.build_static()
	chunk.build_dynamic()
	ChunkLibrary.bake_nav(d)
	var reg := NavigationRegion3D.new()
	reg.navigation_mesh = d.nav_mesh
	root.add_child(reg)
	player = (load("res://game/player/player.tscn") as PackedScene).instantiate() as Player
	player.name = "Player"
	root.add_child(player)
	await U.frames(self, 4)
	_collect_surfaces()
	var e0: ConnectorDef = d.entries[0] if not d.entries.is_empty() else null
	var start := (e0.pos - e0.facing * 1.5 if e0 != null else Vector3(0, 0, -2)) + Vector3(0, 0.1, 0)
	# (1) nav routes entry -> exits
	for x in d.exits:
		var goal: Vector3 = (x as ConnectorDef).pos - (x as ConnectorDef).facing * 1.0
		for mode in ["walk", "sprint"]:
			await _nav_route("nav_exit", mode, start, goal, true)
	# (2) slopes straight up/down
	for s in surfaces:
		if not s["slope"] or s["l"] < 1.5:
			continue
		var offs := [0.0]
		if s["w"] > 1.6:
			offs = [0.0, -(s["w"] * 0.5 - 0.45), s["w"] * 0.5 - 0.45]
		for o in offs:
			for dir in ["up", "down"]:
				for mode in ["walk", "sprint"]:
					await _slope_run(s, o, dir, mode)
	# (3) random routes
	var map := root.get_world_3d().navigation_map
	for k in int(U.arg("--random", "6")):
		var a := NavigationServer3D.map_get_random_point(map, 1, false)
		var b := NavigationServer3D.map_get_random_point(map, 1, false)
		if a.distance_to(b) > 4.0:
			await _nav_route("random", "sprint_jump", a + Vector3(0, 0.1, 0), b, false)
	root.queue_free()
	await U.frames(self, 2)

## Every solid box whose top faces up (floor, landing, ramp, stair slab) becomes a tunnelling detector.
func _collect_surfaces() -> void:
	surfaces.clear()
	for cs in chunk.find_children("*", "CollisionShape3D", true, false):
		var box := (cs as CollisionShape3D).shape as BoxShape3D
		if box == null or (cs as CollisionShape3D).disabled:
			continue
		var body := (cs as Node).get_parent() as CollisionObject3D
		if body == null or not (body.collision_layer & 1):
			continue
		var xf := (cs as Node3D).global_transform
		var up := xf.basis.y.normalized()
		if up.y < 0.6:
			continue
		var sz := box.size * xf.basis.get_scale()
		var side := xf.basis.x.normalized()
		var fwd := -xf.basis.z.normalized()
		if sz.x < 0.8 or sz.z < 0.8:
			continue
		var tilt := rad_to_deg(acos(clampf(up.y, -1.0, 1.0)))
		surfaces.append({"c": xf.origin + up * sz.y * 0.5, "up": up, "side": side, "fwd": fwd, "w": sz.x, "l": sz.z,
				"thick": sz.y, "slope": tilt > 8.0 and tilt < 50.0, "tilt": tilt, "name": String(body.name)})

func _h(s: Dictionary, p: Vector3) -> float:
	return (p - s["c"]).dot(s["up"])

func _inside(s: Dictionary, p: Vector3, margin: float) -> bool:
	var r: Vector3 = p - s["c"]
	return absf(r.dot(s["side"])) < s["w"] * 0.5 - margin and absf(r.dot(s["fwd"])) < s["l"] * 0.5 - margin

# ---------------------------------------------------------------- route runners

func _begin(kind: String, mode: String, start: Vector3, yaw: float) -> Dictionary:
	U.release_all()
	U.place(player, start, yaw)
	U.godmode(player)
	await U.frames(self, 24)
	var r := {"chunk": String(def.id), "kind": kind, "mode": mode, "start": U.v3(start), "events": [], "settled": player.is_on_floor(),
			"start_drop": snappedf(start.y - player.global_position.y, 0.01)}
	return r

func _watch_tick(r: Dictionary, prev: Vector3, state: Dictionary) -> String:
	var p := player.global_position
	# tunnelling through any up-facing solid
	for i in surfaces.size():
		var s: Dictionary = surfaces[i]
		var hp := _h(s, prev)
		var hn := _h(s, p)
		if hp > -0.15 and hn < -0.45 and hn > -(s["thick"] + 3.0) and _inside(s, p, 0.3) and _inside(s, prev, 0.3):
			_issue(r, "THROUGH_FLOOR", {"surface": s["name"], "slope": s["slope"], "tilt": snappedf(s["tilt"], 0.1), "pos": U.v3(p),
					"prev": U.v3(prev), "vel": U.v3(player.velocity), "depth": snappedf(hn, 0.01)})
			return "through"
	if p.y < def.bounds.position.y - 1.0:
		_issue(r, "OUT_OF_MAP", {"pos": U.v3(p), "vel": U.v3(player.velocity), "bounds_min_y": def.bounds.position.y})
		return "out"
	# drops: remember the last floor height, report landings far below it
	var on := player.is_on_floor()
	if on:
		if not state.get("on", true) and state.get("floor_y", p.y) - p.y > 2.5:
			_issue(r, "BIG_DROP", {"from_y": snappedf(state["floor_y"], 0.01), "to": U.v3(p), "fell": snappedf(state["floor_y"] - p.y, 0.01)})
		state["floor_y"] = p.y
	state["on"] = on
	return ""

func _issue(r: Dictionary, kind: String, data: Dictionary) -> void:
	data["kind"] = kind
	data["chunk"] = r["chunk"]
	data["route"] = "%s/%s" % [r["kind"], r["mode"]]
	if r.has("slope"):
		data["slope_route"] = r["slope"]
	(r["events"] as Array).append(data)
	issues.append(data)

func _nav_route(kind: String, mode: String, start: Vector3, goal: Vector3, must_reach: bool) -> void:
	var map := root.get_world_3d().navigation_map
	var path := NavigationServer3D.map_get_path(map, start, goal, true)
	var r: Dictionary = await _begin(kind, mode, start, U.yaw_of(goal - start))
	r["goal"] = U.v3(goal)
	if path.size() < 2:
		r["no_path"] = true
		if must_reach:
			_issue(r, "NO_NAV_PATH", {"start": U.v3(start), "goal": U.v3(goal)})
		routes.append(r)
		return
	var length := 0.0
	for i in range(1, path.size()):
		length += path[i - 1].distance_to(path[i])
	var limit := length / 2.5 + 12.0
	var t := 0.0
	var wp := 1
	var prev := player.global_position
	var prog_t := 0.0
	var prog_pos := prev
	var state := {"floor_y": prev.y, "on": true}
	var result := "timeout"
	U.act(&"move_forward", true)
	if mode != "walk":
		U.act(&"sprint", true)
	while t < limit:
		var p := player.global_position
		while wp < path.size() - 1 and U.flat(path[wp] - p).length() < 0.7:
			wp += 1
		var to := path[wp] - p
		if U.flat(to).length() > 0.05:
			player.camera_rig.yaw = U.yaw_of(to)
		if mode == "sprint_jump" and rng.randf() < 0.004:
			U.tap(&"jump")
		await get_tree().physics_frame
		t += DT
		U.godmode(player)
		var w := _watch_tick(r, prev, state)
		prev = player.global_position
		if w != "":
			result = w
			break
		if U.flat(player.global_position - goal).length() < 1.2 and absf(player.global_position.y - goal.y) < 1.6:
			result = "reached"
			break
		if player.global_position.distance_to(prog_pos) > 0.6:
			prog_pos = player.global_position
			prog_t = t
		elif t - prog_t > 1.5 and t - prog_t < 1.5 + DT * 1.5:
			U.tap(&"jump")     # a human hops when blocked
		elif t - prog_t > 4.0:
			_issue(r, "STUCK", {"pos": U.v3(player.global_position), "waypoint": U.v3(path[wp])})
			result = "stuck"
			break
	U.release_all()
	r["result"] = result
	r["time"] = snappedf(t, 0.01)
	r["path_len"] = snappedf(length, 0.1)
	if must_reach and result in ["timeout"]:
		_issue(r, "MISSED_EXIT", {"end": U.v3(player.global_position), "goal": U.v3(goal)})
	routes.append(r)

func _slope_run(s: Dictionary, lateral: float, dir: String, mode: String) -> void:
	var fwd: Vector3 = s["fwd"]
	var e1: Vector3 = s["c"] + fwd * s["l"] * 0.5 + s["side"] * lateral
	var e2: Vector3 = s["c"] - fwd * s["l"] * 0.5 + s["side"] * lateral
	var low := e1 if e1.y < e2.y else e2
	var high := e2 if e1.y < e2.y else e1
	var hd := U.flat(high - low).normalized()
	var a := low - hd * 1.2 + Vector3(0, 0.15, 0) if dir == "up" else high + hd * 1.0 + Vector3(0, 0.15, 0)
	var b := high + hd * 1.5 if dir == "up" else low - hd * 1.5
	var r: Dictionary = await _begin("slope", mode, a, U.yaw_of(b - a))
	r["slope"] = {"surface": s["name"], "tilt": snappedf(s["tilt"], 0.1), "len": snappedf(s["l"], 0.1), "w": snappedf(s["w"], 0.1),
			"lateral": snappedf(lateral, 0.01), "dir": dir}
	if not r["settled"] or r["start_drop"] > 1.0:
		r["result"] = "start_invalid"
		routes.append(r)
		return
	var yaw := U.yaw_of(b - a)
	var limit := U.flat(b - a).length() / (2.5 if mode == "walk" else 5.0) + 3.0
	var t := 0.0
	var prev := player.global_position
	var state := {"floor_y": prev.y, "on": true}
	var result := "timeout"
	var max_dev := 0.0
	U.act(&"move_forward", true)
	if mode == "sprint":
		U.act(&"sprint", true)
	while t < limit:
		player.camera_rig.yaw = yaw       # hold W, no steering
		await get_tree().physics_frame
		t += DT
		U.godmode(player)
		var w := _watch_tick(r, prev, state)
		prev = player.global_position
		if _inside(s, prev, 0.0):
			max_dev = maxf(max_dev, absf(_h(s, prev)))
		if w != "":
			result = w
			break
		if U.flat(prev - a).length() >= U.flat(b - a).length() - 0.3:
			result = "reached"
			break
	U.release_all()
	r["result"] = result
	r["time"] = snappedf(t, 0.01)
	r["max_surface_gap"] = snappedf(max_dev, 0.01)
	routes.append(r)
