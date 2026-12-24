extends RefCounted
## Headless logic: LocalTime stacking / expiry / easing, launch math, tags, hit feed, and "no Engine.time_scale" source check.

func _scan(dir: String, hits: Array, rx: RegEx) -> void:
	for sub in DirAccess.get_directories_at(dir):
		if not sub.begins_with("."):
			_scan(dir + "/" + sub, hits, rx)
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd") and f not in ["test_local_time.gd", "loading_stills.gd"]:   # the still tool freezes grass and fog for one picture
			var fa := FileAccess.open(dir + "/" + f, FileAccess.READ)
			var n := 0
			while not fa.eof_reached():
				n += 1
				var line := fa.get_line().strip_edges()
				if rx.search(line) != null and not line.begins_with("#"):
					hits.append("%s/%s:%d" % [dir, f, n])

func run() -> Array:
	var f: Array = []
	# --- stacking: lowest wins, expiry in real time, ease
	var lt := LocalTime.new()
	if lt.scale != 1.0 or lt.target_scale() != 1.0:
		f.append("fresh LocalTime must be 1.0")
	lt.push(&"a", 0.5, 1.0)
	lt.push(&"b", 0.2, 0.5)
	if absf(lt.target_scale() - 0.2) > 0.001:
		f.append("stacking must take the minimum (got %.2f)" % lt.target_scale())
	for i in 6:
		lt.tick(0.01)   # 0.06 s: eased part way, not yet at 0.2
	if lt.scale >= 0.99 or lt.scale <= 0.2:
		f.append("scale should be easing between 1 and 0.2 after 0.06 s, is %.3f" % lt.scale)
	for i in 10:
		lt.tick(0.01)   # 0.16 s total
	if absf(lt.scale - 0.2) > 0.001:
		f.append("scale should have eased to 0.2 within ~0.1 s (is %.3f)" % lt.scale)
	for i in 40:
		lt.tick(0.01)   # 0.56 s: effect b (0.5 s) expired, a (0.5) active
	if lt.has_effect(&"b") or absf(lt.target_scale() - 0.5) > 0.001:
		f.append("effect b should have expired leaving a=0.5 (target %.2f)" % lt.target_scale())
	for i in 70:
		lt.tick(0.01)   # past a's 1.0 s
	if lt.has_effect(&"a") or absf(lt.scale - 1.0) > 0.001:
		f.append("all effects expired: scale must be back to 1.0 (is %.3f)" % lt.scale)
	lt.push(&"hold", 0.25)   # open ended until cleared
	lt.tick(5.0)
	if not lt.has_effect(&"hold"):
		f.append("open-ended effect must stay until cleared")
	lt.clear(&"hold")
	if lt.target_scale() != 1.0:
		f.append("clear() must remove the effect")
	if absf(lt.dt(0.1) - 0.1 * lt.scale) > 0.0001:
		f.append("dt() must multiply by scale")
	lt.free()
	# --- body sync: velocity keeps its true value across a scale change, gravity follows scale^2
	var b := RigidBody3D.new()
	var lt2 := LocalTime.new()
	b.linear_velocity = Vector3(10, 0, 0)
	lt2.push(&"x", 0.5, 0.0)
	lt2.scale = 0.5
	lt2.sync_body(b, 2.0)
	if absf(b.linear_velocity.x - 5.0) > 0.001 or absf(b.gravity_scale - 0.5) > 0.001:
		f.append("sync_body: velocity %.2f (want 5), gravity_scale %.2f (want 0.5)" % [b.linear_velocity.x, b.gravity_scale])
	b.free()
	lt2.free()
	# --- arc velocity reaches the destination in T
	var from := Vector3(3, 1, -20)
	var to := Vector3(0, 1.5, -3)
	var g := 19.6
	var v := Launch.arc_velocity(from, to, 0.4, g)
	var p := from + v * 0.4 - Vector3(0, 0.5 * g * 0.16, 0)
	if p.distance_to(to) > 0.001:
		f.append("arc_velocity misses the destination by %.3f" % p.distance_to(to))
	# --- aim cone: ~4 deg forgiving, radius widens it
	var fwd := Vector3(0, 0, -1)
	if Launch.aim_error_deg(Vector3.ZERO, fwd, Vector3(0, 0, -10), 0.5) != 0.0:
		f.append("dead-on aim error must be 0")
	var e1 := Launch.aim_error_deg(Vector3.ZERO, fwd, Vector3(1.2, 0, -10), 0.5)
	var e2 := Launch.aim_error_deg(Vector3.ZERO, fwd, Vector3(1.2, 0, -10), 0.0)
	if e1 >= e2:
		f.append("target radius must reduce aim error")
	if Launch.aim_error_deg(Vector3.ZERO, fwd, Vector3(3.0, 0, -10), 0.5) < 4.0:
		f.append("a target 3 m off at 10 m must be outside the 4 deg cone")
	# --- tags + feed
	var tags := Launch.merge_tags(["kick"], ["airborne", "kick"])
	if tags != ["kick", "airborne"]:
		f.append("merge_tags dedupe/order wrong: %s" % str(tags))
	var feed := HitFeed.new()
	for i in 8:
		feed.push("hit", null, {"tags": ["t%d" % i]})
	if feed.lines.size() != 5 or not feed.lines[4].contains("t7"):
		f.append("hit feed must keep the last 5 events")
	feed.free()
	var tun := load("res://game/data/default_combat.tres") as CombatTuning
	if tun == null or tun.lash_range != 35.0 or tun.kick_range != 2.2:
		f.append("default_combat.tres missing or wrong")
	# --- no global time scale anywhere in game/ or tests/ code
	var hits: Array = []
	var rx := RegEx.create_from_string("Engine\\.time_scale\\s*[-+*/]?=[^=]")   # assignments only (tests may read it)
	_scan("res://game", hits, rx)
	_scan("res://tests", hits, rx)
	if not hits.is_empty():
		f.append("Engine.time_scale used in: %s" % str(hits))
	return f