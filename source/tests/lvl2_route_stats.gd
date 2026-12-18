extends SceneTree
## LVL-2 route statistics (headless): godot --headless --path . -s tests/lvl2_route_stats.gd -- [seeds] [chunks] [old]
## Along the main route (forks follow lane A) of each layout:
##  forks/10  = fork bundles per 10 route chunks; hubs/10 = multi-level rooms (in-room route choice) per 10 route chunks
##  gap       = route chunks between the previous merge and the next fork
##  run_m     = route metres between junctions (fork / merge), run_min = shortest such run
##  len_m     = mean chunk length along the route; conn_m = mean length of a connective segment (consecutive chunks < 14 m)
##  stubs/10  = connective segments shorter than 14 m (one lone corridor/elbow between two rooms) per 10 route chunks
##  chains3/10= runs of >= 3 consecutive short chunks outside fork lanes
## "old" restricts the library to the pre-LVL-2 chunk ids (baseline library; the generator is the current one).

const OLD := [&"start_room", &"warehouse_hall", &"warehouse_fork", &"warehouse_merge", &"factory_floor", &"factory_fork", &"factory_merge",
	&"street_segment", &"street_gate", &"loading_dock", &"stairwell_up", &"stairwell_down", &"corridor_straight", &"service_tunnel",
	&"lab_corridor", &"corridor_elbow_r", &"corridor_elbow_l", &"roof_access", &"rooftop_run_a", &"rooftop_run_b", &"roof_descent",
	&"shaft_up", &"shaft_top"]
const SHORT := 14.0

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var n_seeds := int(a[0]) if a.size() > 0 else 200
	var n_chunks := int(a[1]) if a.size() > 1 else 40
	var old := a.size() > 2 and a[2] == "old"
	ChunkMats.warm()
	var lib: Array = ChunkLibrary.all()
	if old:
		lib = lib.filter(func(d: ChunkDef) -> bool: return OLD.has(d.id))
	var s := stats(lib, n_seeds, n_chunks)
	print("ROUTESTATS %s seeds=%d chunks=%d forks/10=%.2f hubs/10=%.2f gap=%.2f max_gap=%d over_3=%d run_m=%.1f run_min=%.0f len_m=%.1f conn_m=%.1f stubs/10=%.2f chains3/10=%.2f fail=%d backtracks=%d" % [
		"old" if old else "new", n_seeds, n_chunks, s["forks10"], s["hubs10"], s["gap"], s["max_gap"], s["over_3"], s["run_m"], s["run_min"], s["len_m"], s["conn_m"],
		s["stubs10"], s["chains10"], s["fail"], s["back"]])
	print("gap_histogram=", s["histogram"], " late_rooms=", s["late"], " unfinished_over_3=", s["unfinished"])
	quit(1 if s["fail"] or s["over_3"] or s["histogram"].has(0) or s["unfinished"] else 0)

static func main_route(g: ChunkGenerator) -> Array:
	var nxt := {}
	for e in g.edges:
		var k: int = e["a"]
		if not nxt.has(k) or int(e["a_exit"]) == 0:
			nxt[k] = e["b"]
	var out: Array = [0]
	var i := 0
	while nxt.has(i):
		i = nxt[i]
		out.append(i)
	return out

static func stats(lib: Array, n_seeds: int, n_chunks: int) -> Dictionary:
	var forks := 0
	var hubs := 0
	var steps := 0
	var gaps: Array = []
	var histogram := {}
	var late := {}
	var unfinished := 0
	var runs: Array = []
	var conns: Array = []
	var lens := 0.0
	var stubs := 0
	var chains := 0
	var fail := 0
	var back := 0
	for sd in range(1, n_seeds + 1):
		var g := ChunkGenerator.new(sd, lib)
		if not g.generate_chunks(n_chunks):
			fail += 1
			continue
		back += g.failures
		var route := main_route(g)
		var since := 0
		var run := 0.0
		var sc := 0
		var conn := 0.0
		for idx in route.slice(1):
			var pl := g.placed[idx] as ChunkGenerator.Placed
			var d := pl.def
			var l := ChunkGenerator.route_len(d)
			steps += 1
			lens += l
			run += l
			if l < SHORT:
				conn += l
				if pl.lane == "":
					sc += 1
					if sc == 3:
						chains += 1
			else:
				if conn > 0.0:
					conns.append(conn)
					if conn < SHORT:
						stubs += 1
				conn = 0.0
				sc = 0
			if d.has_tag("hub") and not d.is_fork() and not d.is_merge():
				hubs += 1
			if d.is_fork():
				forks += 1
				gaps.append(since)
				histogram[since] = histogram.get(since, 0) + 1
				since = 0
			elif d.is_merge():
				since = 0
			elif pl.lane == "":
				since += 1
				if since > 3:
					late[d.id] = late.get(d.id, 0) + 1
			if d.is_fork() or d.is_merge():
				runs.append(run)
				run = 0.0
		if since > 3:
			unfinished += 1
	var rmin := INF
	for r in runs.slice(1):
		rmin = minf(rmin, r)
	return {"forks10": 10.0 * forks / maxf(1, steps), "hubs10": 10.0 * hubs / maxf(1, steps), "gap": _mean(gaps), "max_gap": gaps.max() if gaps else 0,
		"histogram": histogram, "late": late, "unfinished": unfinished,
		"over_3": gaps.filter(func(gap: int) -> bool: return gap > 3).size(), "run_m": _mean(runs),
		"run_min": rmin, "len_m": lens / maxf(1, steps), "conn_m": _mean(conns), "stubs10": 10.0 * stubs / maxf(1, steps),
		"chains10": 10.0 * chains / maxf(1, steps), "fail": fail, "back": back}

static func _mean(a: Array) -> float:
	var t := 0.0
	for v in a:
		t += v
	return t / maxf(1, a.size())
