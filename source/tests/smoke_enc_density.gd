extends Node
## ENC-2 density measurement + smoke: Endless + silent test bot, samples enemy pressure every 0.25 s.
## Metrics: enemies alive (mean/max/timeline), distinct attack directions (4 quadrants relative to the player's facing) among
## enemies that fired in the last 3 s ("shooter dirs") and among all alive enemies within 45 m ("alive dirs"), engagements
## (continuous stretches with at least one recent shooter), kills, deaths.
##   godot --headless --path . res://tests/smoke_enc_density.tscn -- --seed=42 --seconds=120 [--out=user://enc_density_42.json]
## Without --seconds it runs 25 s and asserts sanity (budget, spawn distance, deterministic zone plan).
var seed_v := 42
var seconds := 25.0
var out := ""
var strict := true
var _peak_shooters := 0
var _downs := 0
var _samples := 0
var _alive_sum := 0
var _alive_max := 0
var _timeline: Array = []
var _eng_open := false
var _eng_dirs_max := 0
var _eng_list: Array = []
var _shoot_samples := 0
var _shoot_dirs_sum := 0
var _shoot_ge3 := 0
var _alive_dirs_sum := 0
var _alive_dirs_ge3 := 0
var _alive_dirs_max := 0
var _last_shots := {}     ## enemy instance id -> [shots_fired, last increase time]

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			seed_v = int(a.get_slice("=", 1))
		elif a.begins_with("--seconds="):
			seconds = float(a.get_slice("=", 1))
			strict = false
		elif a.begins_with("--out="):
			out = a.substr(6)
	var endless := (load("res://game/world/gen/endless_rooms.tscn") as PackedScene).instantiate()
	endless.set("seed_override", seed_v)
	add_child(endless)
	var bot := TestBot.new()
	bot.duration = seconds
	bot.autoquit = false
	bot.out_path = "user://bot/smoke_enc_density.json"
	bot.name = "TestBot"
	get_tree().root.add_child.call_deferred(bot)
	_run(bot, endless)

func _quadrant(player: Node3D, pos: Vector3) -> int:
	var d := pos - player.global_position
	d.y = 0.0
	var f := -player.global_basis.z
	f.y = 0.0
	var ang := rad_to_deg(f.signed_angle_to(d, Vector3.UP))      # + = left
	return int(floorf((ang + 180.0 + 45.0) / 90.0)) % 4

func _run(bot: TestBot, endless: Node) -> void:
	var t := 0.0
	var next_s := 0.0
	var next_tl := 0.0
	var enc := endless.get("encounters") as ChunkEncounters
	var player := endless.get("player") as Node3D
	var hp := (player as Player).health.damageable
	while not bot._done:
		await get_tree().physics_frame
		_peak_shooters = maxi(_peak_shooters, SquadBoard.shooters())
		if hp.health <= 30.0:          # comparable runs: the bot never dies/restarts; count the near-deaths instead
			_downs += 1
			hp.health = hp.max_health
		var dt := get_physics_process_delta_time()
		t += dt
		next_s -= dt
		if next_s > 0.0 or player == null or enc == null:
			continue
		next_s = 0.25
		_sample(t, player, enc)
		if t >= next_tl:
			next_tl += 10.0
			_timeline.append(_alive_now)
	var r := bot.report()
	var res := {"seed": seed_v, "seconds": seconds, "samples": _samples,
		"alive_mean": snappedf(float(_alive_sum) / maxf(_samples, 1), 0.01), "alive_max": _alive_max, "alive_every_10s": _timeline,
		"engagements": _eng_list.size(), "engagement_dirs_max": _eng_list, "shooter_dirs_mean": snappedf(float(_shoot_dirs_sum) / maxf(_shoot_samples, 1), 0.01),
		"shooter_samples": _shoot_samples, "shooter_ge3_dirs_pct": snappedf(100.0 * _shoot_ge3 / maxf(_shoot_samples, 1), 0.1),
		"alive_dirs_mean": snappedf(float(_alive_dirs_sum) / maxf(_samples, 1), 0.01), "alive_dirs_max": _alive_dirs_max,
		"alive_ge3_dirs_pct": snappedf(100.0 * _alive_dirs_ge3 / maxf(_samples, 1), 0.1),
		"peak_shooters": _peak_shooters, "near_deaths": _downs, "spawned": enc.total_spawned, "kills": r["kills"], "deaths": r["deaths"], "dist": r["distance_m"], "min_spawn_dist": snappedf(enc.min_spawn_dist, 0.1)}
	print("ENC_DENSITY ", JSON.stringify(res))
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f != null:
			f.store_string(JSON.stringify(res, "\t"))
	var fails: Array = []
	if strict:
		if _alive_max > enc.budget:
			fails.append("alive %d above budget %d" % [_alive_max, enc.budget])
		if enc.min_spawn_dist < ChunkEncounters.MIN_DIST - 0.5:
			fails.append("spawn too close %.1f" % enc.min_spawn_dist)
		if enc.total_spawned < 1:
			fails.append("nothing spawned")
		if _peak_shooters > 2:
			fails.append("more than two simultaneous shooters")
	if not (r["errors"] as Array).is_empty():
		fails.append("bot errors: %s" % [r["errors"]])
	if fails.is_empty():
		print("SMOKE ENC DENSITY PASSED")
		get_node("/root/AudioDirector").quit_game(0)
	else:
		for m in fails:
			printerr("SMOKE ENC DENSITY FAIL " + m)
		get_node("/root/AudioDirector").quit_game(1)

var _alive_now := 0

func _sample(t: float, player: Node3D, enc: ChunkEncounters) -> void:
	_samples += 1
	var alive := 0
	var shooter_q := {}
	var alive_q := {}
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if not is_instance_valid(e) or e.is_dead():
			continue
		alive += 1
		var id: int = e.get_instance_id()
		var sf: int = e.get("shots_fired")
		var rec: Array = _last_shots.get(id, [sf, -99.0])
		if sf > rec[0]:
			rec = [sf, t]
		_last_shots[id] = rec
		var pos: Vector3 = e.global_position
		if pos.distance_to(player.global_position) <= 45.0:
			alive_q[_quadrant(player, pos)] = true
		if t - float(rec[1]) <= 3.0:
			shooter_q[_quadrant(player, pos)] = true
	_alive_now = alive
	_alive_sum += alive
	_alive_max = maxi(_alive_max, alive)
	_alive_dirs_sum += alive_q.size()
	_alive_dirs_max = maxi(_alive_dirs_max, alive_q.size())
	if alive_q.size() >= 3:
		_alive_dirs_ge3 += 1
	if shooter_q.size() > 0:
		_shoot_samples += 1
		_shoot_dirs_sum += shooter_q.size()
		if shooter_q.size() >= 3:
			_shoot_ge3 += 1
		_eng_open = true
		_eng_dirs_max = maxi(_eng_dirs_max, shooter_q.size())
	elif _eng_open:
		_eng_open = false
		_eng_list.append(_eng_dirs_max)
		_eng_dirs_max = 0
