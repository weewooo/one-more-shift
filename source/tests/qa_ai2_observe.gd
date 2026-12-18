extends Node
## AI-2 observation harness: real Endless run (real chunks, real spawns, real squads), god-mode player driven like a human,
## and a per-enemy log every 0.25 s of what the enemy actually does. Measures what the owner sees, not a synthetic setup.
##   GUI (screenshots):  .\tools\bg.ps1 res://tests/qa_ai2_observe.tscn -- --seed=42 --mode=stand --tag=before
##   headless (numbers): godot --headless --path . res://tests/qa_ai2_observe.tscn -- --seed=42 --mode=bot
## Modes: stand = teleport to the entry of the chunk with the most enemies, then stand (0-15 s), strafe (15-30 s),
## back out of sight (30-45 s), push in and shoot (45-60 s); bot = the TestBot plays (moves, shoots, hooks), god mode.
## Writes docs/reports/AI-2/<tag>_<mode>_s<seed>.json (summary + samples) and shots/<tag>_<mode>_s<seed>_<t>.jpg.

const P := "mixamorig_"
const SAMPLE := 0.25
const SHOT_TIMES := [3.0, 8.0, 14.0, 22.0, 28.0, 40.0, 50.0, 57.0]

var endless: Node
var player: Player
var rig: CameraRig
var cam: Camera3D
var seed_ := 42
var mode := "stand"
var tag := "run"
var secs := 60.0
var t := -1.0
var _sample_t := 0.0
var _entry := Vector3.ZERO
var _fwd := Vector3.FORWARD
var _ids := {}          ## enemy instance id -> short index
var samples: Array = []
var shots: Array = []
var player_hits := 0
var player_dmg := 0.0
var _shot_i := 0
var _strafe := 1.0
var _strafe_t := 0.0
var _rest := {}         ## enemy id -> rest head-above-shoulders (m)
var _bot: Node
var _fire := false

static func arg(key: String, def := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key + "="):
			return a.substr(key.length() + 1)
	return def

func _ready() -> void:
	seed_ = int(arg("--seed", "42"))
	mode = arg("--mode", "stand")
	tag = arg("--tag", "run")
	secs = float(arg("--secs", "60"))
	endless = (load("res://game/world/gen/endless.tscn") as PackedScene).instantiate()
	endless.set("seed_override", seed_)
	add_child(endless)
	for i in 30:
		await get_tree().physics_frame
	player = endless.get("player") as Player
	rig = player.camera_rig
	cam = rig.camera
	var dmg := player.health.damageable
	dmg.max_health = 1.0e7
	dmg.reset()
	dmg.damaged.connect(func(a: float, info: Dictionary) -> void:
		if str(info.get("source", "")) == "enemy":
			player_hits += 1
			player_dmg += a)
	# let the encounters arm and fill chunks 1-3 ahead (one spawn per tick)
	for i in 600:
		await get_tree().physics_frame
	if mode == "bot":
		_bot = TestBot.new()
		_bot.name = "TestBot"
		_bot.set("duration", secs + 30.0)
		_bot.set("autoquit", false)
		get_tree().root.add_child(_bot)
	else:
		_go_to_busiest()
		for i in 5:
			await get_tree().physics_frame
	print("AI2 start seed=%d mode=%s enemies=%d" % [seed_, mode, _enemies().size()])
	t = 0.0

func _enemies() -> Array:
	var out: Array = []
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if e is Rifleman and is_instance_valid(e) and not (e as Rifleman).is_dead():
			out.append(e)
	return out

## Entry connector of the armed chunk with the most live enemies, facing into the chunk (where a human would walk in).
func _go_to_busiest() -> void:
	var enc: ChunkEncounters = endless.get("encounters")
	var s: ChunkStreamer = endless.get("streamer")
	var best := -1
	var best_n := 0
	for idx in enc.armed:
		var c: Node = enc.armed[idx]["container"]
		if not is_instance_valid(c):
			continue
		var n := 0
		for e in c.get_children():
			if e is Rifleman and not e.is_dead():
				n += 1
		if n > best_n:
			best_n = n
			best = idx
	if best < 0:
		print("AI2 no armed chunk with enemies")
		return
	var p := s.gen.placed[best] as ChunkGenerator.Placed
	var e: ConnectorDef = p.def.entries[0]
	_fwd = GenMath.rot(-e.facing, p.q)
	_entry = s.chunk_world_pos(best, e.pos) + _fwd * 1.0 + Vector3(0, 0.2, 0)
	player.global_position = _entry
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	rig.yaw = atan2(-_fwd.x, -_fwd.z)
	rig.pitch = 0.0
	print("AI2 chunk %d %s enemies %d entry %s" % [best, p.def.id, best_n, _entry])

func _physics_process(dt: float) -> void:
	if t < 0.0:
		return
	t += dt
	if mode == "stand":
		_drive(dt)
	_sample_t -= dt
	if _sample_t <= 0.0:
		_sample_t = SAMPLE
		_sample()
	if _shot_i < SHOT_TIMES.size() and t >= SHOT_TIMES[_shot_i]:
		_shot_i += 1
		_screenshot("%04.1f" % t)
	if t >= secs:
		t = -1.0
		_finish()

# ------------------------------------------------------------------ scripted player (input like a human)

func _press(a: StringName, on: bool) -> void:
	if on and not Input.is_action_pressed(a):
		Input.action_press(a)
	elif not on and Input.is_action_pressed(a):
		Input.action_release(a)

func _visible_enemy() -> Rifleman:
	var best: Rifleman = null
	var bd := INF
	for e in _enemies():
		var r := e as Rifleman
		var d := cam.global_position.distance_to(r.aim_point())
		if d < bd and _clear(cam.global_position, r.aim_point()):
			bd = d
			best = r
	return best

func _clear(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	return player.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _drive(dt: float) -> void:
	var tgt := _visible_enemy()
	var want_yaw := atan2(-_fwd.x, -_fwd.z)
	var want_pitch := 0.0
	if tgt != null:
		var d := tgt.aim_point() - cam.global_position
		want_yaw = atan2(-d.x, -d.z)
		want_pitch = asin(clampf(d.normalized().y, -1.0, 1.0))
	var k := 1.0 - exp(-6.0 * dt)       # human-ish tracking, not a snap
	rig.yaw = lerp_angle(rig.yaw, want_yaw, k)
	rig.pitch = lerpf(rig.pitch, want_pitch, k)
	var fwd := Vector3(-sin(rig.yaw), 0, -cos(rig.yaw))
	var move := Vector3.ZERO
	if t >= 15.0 and t < 30.0:
		_strafe_t -= dt
		if _strafe_t <= 0.0:
			_strafe_t = 1.5
			_strafe = -_strafe
		move = fwd.cross(Vector3.UP) * _strafe
	elif t >= 30.0 and t < 45.0:
		var back := _entry - _fwd * 5.0 - player.global_position
		back.y = 0.0
		move = back if back.length() > 0.5 else Vector3.ZERO
	elif t >= 45.0:
		if tgt != null and tgt.global_position.distance_to(player.global_position) > 7.0:
			move = (tgt.global_position - player.global_position)
		elif tgt == null:
			move = _fwd
	_move_world(move)
	_fire = t >= 45.0 and tgt != null and fmod(t, 1.2) < 0.5
	_press(&"fire", _fire)

func _move_world(dir: Vector3) -> void:
	dir.y = 0.0
	var f := 0.0
	var r := 0.0
	if dir.length() > 0.01:
		dir = dir.normalized()
		f = dir.dot(Vector3(-sin(rig.yaw), 0, -cos(rig.yaw)))
		r = dir.dot(Vector3(cos(rig.yaw), 0, -sin(rig.yaw)))
	_press(&"move_forward", f > 0.3)
	_press(&"move_back", f < -0.3)
	_press(&"move_right", r > 0.3)
	_press(&"move_left", r < -0.3)

# ------------------------------------------------------------------ measurement

func _bone(e: Rifleman, nm: String) -> Vector3:
	var i := e.skeleton.find_bone(P + nm)
	return e.skeleton.global_transform * e.skeleton.get_bone_global_pose(i).origin if i >= 0 else e.global_position

static func _yaw_err(fwd: Vector3, to: Vector3) -> float:
	var a := Vector2(fwd.x, fwd.z)
	var b := Vector2(to.x, to.z)
	if a.length() < 0.001 or b.length() < 0.001:
		return 0.0
	return absf(rad_to_deg(a.angle_to(b)))

## Visible head forward: the head bone's rotation from its rest pose applied to the body's forward.
func _head_fwd(e: Rifleman) -> Vector3:
	var sk := e.skeleton
	var i := sk.find_bone(P + "Head")
	var pose := sk.get_bone_global_pose(i).basis.orthonormalized()
	var rest := sk.get_bone_global_rest(i).basis.orthonormalized()
	var fwd_skel := (sk.global_basis.inverse() * (-e.global_basis.z)).normalized()
	return sk.global_basis * (pose * rest.inverse() * fwd_skel)

func _shoulder_fwd(e: Rifleman) -> Vector3:
	var right := _bone(e, "RightArm") - _bone(e, "LeftArm")
	return Vector3.UP.cross(right).normalized()

func _sample() -> void:
	var pp := player.global_position
	var chest := pp + Vector3(0, 1.0, 0)
	for e0 in _enemies():
		var e := e0 as Rifleman
		var id := e.get_instance_id()
		if not _ids.has(id):
			_ids[id] = _ids.size()
			_rest[id] = -1.0
			e.shot.connect(_on_shot)
		var to := chest - e.eye()
		var sh := (_bone(e, "LeftArm") + _bone(e, "RightArm")) * 0.5
		var head_up := _bone(e, "HeadTop_End").y - sh.y
		var head_fwd_off := (_bone(e, "Head") - sh).dot(-e.global_basis.z)
		var wall := -1.0
		var q := PhysicsRayQueryParameters3D.create(e.eye(), e.eye() + (-e.global_basis.z) * 2.0, 1)
		var hit := e.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			wall = e.eye().distance_to(hit["position"])
		var vis := cam.is_position_in_frustum(e.aim_point()) and _clear(cam.global_position, e.aim_point())
		samples.append({
			"t": snappedf(t, 0.01), "id": _ids[id], "v": String(e.variant), "st": e.state_name(), "mode": int(e.mode),
			"sees": e.sees_player, "los": e.los(e.eye(), chest) or e.los(e.eye(), pp + Vector3(0, 1.55, 0)),
			"vis": vis, "d": snappedf(e.global_position.distance_to(pp), 0.1),
			"body": snappedf(_yaw_err(-e.global_basis.z, to), 0.1),
			"sho": snappedf(_yaw_err(_shoulder_fwd(e), to), 0.1),
			"head": snappedf(_yaw_err(_head_fwd(e), to), 0.1),
			"aim": snappedf(e.aim_error_deg, 0.1), "aim_w": snappedf(e._aim_w, 0.01), "lean": snappedf(e.head_lean_deg, 0.1),
			"head_up": snappedf(head_up, 0.01), "head_fwd": snappedf(head_fwd_off, 0.01),
			"wall": snappedf(wall, 0.01), "spd": snappedf(e._hv.length(), 0.01), "cover": e.in_cover(),
			"lod": e.anim_lod(), "shots": e.shots_fired, "clip": e.anim.current_state(),
			"anim": String(e._anim_state), "react": snappedf(e.brain.reaction_left, 0.01), "pause": snappedf(e._pause, 0.01),
			"burst": e._burst_left, "tele": snappedf(e._tele_t, 0.01), "dy": snappedf(e.global_position.y - pp.y, 0.01), "hd": snappedf(Vector2(e.global_position.x - pp.x, e.global_position.z - pp.z).length(), 0.01), "fy": snappedf((-e.global_basis.z).y, 0.01), "ord": e.order, "spot": e._has_spot,
		})

func _on_shot(e: Rifleman, from: Vector3, to: Vector3) -> void:
	var tgt := player.global_position + Vector3(0, 1.15, 0)
	var dir := (to - from).normalized()
	var barrel := (-e._gear.global_basis.z).normalized() if e._gear != null else dir
	var body := -e.global_basis.z
	shots.append({"t": snappedf(t, 0.01), "id": _ids.get(e.get_instance_id(), -1), "v": String(e.variant),
		"dir_err": snappedf(rad_to_deg(dir.angle_to((tgt - from).normalized())), 0.1),
		"barrel_err": snappedf(rad_to_deg(barrel.angle_to(dir)), 0.1),
		"body_err": snappedf(_yaw_err(body, tgt - e.global_position), 0.1),
		"d": snappedf(from.distance_to(tgt), 0.1), "blocked": to.distance_to(tgt) > 1.5 and from.distance_to(to) < from.distance_to(tgt) - 1.0})

func _screenshot(nm: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		return
	if img.get_width() > 1280:
		img.resize(1280, int(1280.0 * img.get_height() / img.get_width()), Image.INTERPOLATE_BILINEAR)
	var dir := ProjectSettings.globalize_path("res://docs/reports/AI-2/shots")
	DirAccess.make_dir_recursive_absolute(dir)
	img.save_jpg(dir.path_join("%s_%s_s%d_%s.jpg" % [tag, mode, seed_, nm]), 0.85)

# ------------------------------------------------------------------ summary

static func _median(a: Array) -> float:
	if a.is_empty():
		return -1.0
	a.sort()
	return snappedf(float(a[a.size() / 2]), 0.1)

static func _frac(n: int, d: int) -> float:
	return snappedf(float(n) / maxf(d, 1), 0.01)

func summary() -> Dictionary:
	var states := {}
	var n := samples.size()
	var vis_idle := 0
	var vis_n := 0
	var hostile_see := 0
	var body_e: Array = []
	var sho_e: Array = []
	var head_e: Array = []
	var aim_e: Array = []
	var body_bad := 0
	var head_bad := 0
	var wall_stare := 0
	var wall_n := 0
	var head_low := 0
	var head_ups: Array = []
	var covers := 0
	var first_vis := {}
	var first_host := {}
	var hostile_see_s := 0.0
	var fight_n := 0
	var back_n := 0
	var fast_n := 0
	var idle_aware_back := 0
	for s in samples:
		states[s["st"]] = int(states.get(s["st"], 0)) + 1
		var id: int = s["id"]
		var hostile: bool = s["st"] in ["ALERT", "ENGAGE", "COVER", "FLANK"]
		if s["vis"] and s["los"] and s["d"] < 45.0:
			vis_n += 1
			if not first_vis.has(id):
				first_vis[id] = s["t"]
			if s["st"] == "IDLE":
				vis_idle += 1
		if s["st"] in ["ENGAGE", "COVER", "FLANK"]:
			fight_n += 1
			if s["body"] > 90.0:
				back_n += 1
			if s["spd"] > 3.0:
				fast_n += 1
		if s["st"] in ["IDLE", "SEARCH"] and first_host.has(id) and s["d"] < 25.0 and s["body"] > 90.0:
			idle_aware_back += 1
		if hostile and not first_host.has(id):
			first_host[id] = s["t"]
		if hostile and s["sees"]:
			hostile_see += 1
			hostile_see_s += SAMPLE
			body_e.append(s["body"])
			sho_e.append(s["sho"])
			head_e.append(s["head"])
			aim_e.append(s["aim"])
			if s["sho"] > 30.0:
				body_bad += 1
			if s["head"] > 30.0:
				head_bad += 1
		if s["spd"] < 0.3 and s["st"] in ["IDLE", "SEARCH"]:
			wall_n += 1
			if s["wall"] > 0.0 and s["wall"] < 1.2:
				wall_stare += 1
		head_ups.append(s["head_up"])
		if s["cover"]:
			covers += 1
	var notice: Array = []
	for id in first_vis:
		notice.append(maxf(0.0, float(first_host.get(id, 999.0)) - float(first_vis[id])))
	var dir_e: Array = []
	var bar_e: Array = []
	var blocked := 0
	for s in shots:
		dir_e.append(s["dir_err"])
		bar_e.append(s["barrel_err"])
		if s["blocked"]:
			blocked += 1
	var hu := head_ups.duplicate()
	hu.sort()
	var states_f := {}
	for k in states:
		states_f[k] = _frac(states[k], n)
	return {"seed": seed_, "mode": mode, "tag": tag, "secs": secs, "enemies": _ids.size(), "samples": n,
		"state_frac": states_f,
		"visible_to_player_samples": vis_n, "visible_but_idle_frac": _frac(vis_idle, vis_n),
		"notice_latency_s": notice, "notice_median_s": _median(notice.duplicate()),
		"hostile_seeing_s": hostile_see_s,
		"shoulder_err_med": _median(sho_e), "shoulder_err_gt30_frac": _frac(body_bad, hostile_see),
		"body_err_med": _median(body_e), "head_err_med": _median(head_e), "head_err_gt30_frac": _frac(head_bad, hostile_see),
		"aim_err_med": _median(aim_e),
		"shots": shots.size(), "shots_per_hostile_seeing_s": snappedf(shots.size() / maxf(hostile_see_s, 0.01), 0.01),
		"shot_dir_err_med": _median(dir_e), "shot_barrel_err_med": _median(bar_e), "shots_blocked_frac": _frac(blocked, shots.size()),
		"player_hits": player_hits, "player_dmg": snappedf(player_dmg, 0.1),
		"fight_samples": fight_n, "fight_back_turned_frac": _frac(back_n, fight_n), "fight_too_fast_to_fire_frac": _frac(fast_n, fight_n),
		"after_fight_back_turned_near_samples": idle_aware_back,
		"idle_wall_stare_frac": _frac(wall_stare, wall_n), "cover_frac": _frac(covers, n),
		"head_up_p05": snappedf(float(hu[hu.size() / 20]) if not hu.is_empty() else -1.0, 0.01),
		"head_up_med": snappedf(float(hu[hu.size() / 2]) if not hu.is_empty() else -1.0, 0.01)}

func _finish() -> void:
	_press(&"fire", false)
	for a in [&"move_forward", &"move_back", &"move_left", &"move_right"]:
		_press(a, false)
	var sm := summary()
	var dir := ProjectSettings.globalize_path("res://docs/reports/AI-2")
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join("%s_%s_s%d.json" % [tag, mode, seed_])
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"summary": sm, "shots": shots, "samples": samples}))
	f.close()
	print("AI2 SUMMARY ", JSON.stringify(sm))
	get_tree().quit(0)
