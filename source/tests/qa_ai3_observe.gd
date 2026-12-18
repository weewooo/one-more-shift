extends "res://tests/qa_ai2_observe.gd"
## AI-3 tactical observation harness (real Endless run, real chunks/spawns/squads, god-mode player). Extends the AI-2
## harness (same scripted player / TestBot drive) with tactical metrics per enemy, an overhead observer camera and a
## frame sheet. Measures tactical failures including standing in the open, no cover, bunching, shooting
## through allies, getting stuck, ignoring being shot, no flanks, running past the player.
##   numbers: godot --headless --path . --audio-driver Dummy res://tests/qa_ai3_observe.tscn -- --seed=42 --mode=bot --tag=before
##   frames:  .\tools\bg.ps1 res://tests/qa_ai3_observe.tscn -- --seed=42 --mode=stand --tag=before
## Writes docs/reports/AI-3/<tag>_<mode>_s<seed>.json and, with a GPU, docs/reports/AI-3/<tag>_<mode>_s<seed>_sheet.jpg
## (top row: player view, bottom row: overhead observer at the same moment).

const AI3_SHOTS := [4.0, 10.0, 16.0, 22.0, 30.0, 38.0, 46.0, 54.0]

var _over: SubViewport
var _over_cam: Camera3D
var _frames: Array = []           ## [player img, overhead img] per shot time
var _shot3 := 0
var _hist := {}                   ## id -> Array of [t, pos] (last 2 s)
var _hurt := {}                   ## id -> pending hurt event {t, health_frac, exposed}
var _resp: Array = []             ## s from a hit to a response (cover / return fire / move), 9 = none within 2 s
var _low_hurt := 0                ## hits that left the enemy under its cover threshold
var _low_hurt_cover := 0          ## ...that were followed by cover within 1.5 s
var _per := {}                    ## id -> per-enemy counters
var _shots_ally := 0
var _shots_hit := 0
var _flank_starts := 0
var _flank_ok := 0                ## flank ended with LOS from a bearing >= 45 deg off the start bearing
var _flank_from := {}
var _prev_state := {}
var _grenades := 0
var _callouts := {}
var _hit_keys := {}

func _ready() -> void:
	SquadBoard.reset_all()
	if DisplayServer.get_name() != "headless":
		_over = SubViewport.new()
		_over.size = Vector2i(640, 360)
		_over.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(_over)
		_over_cam = Camera3D.new()
		_over_cam.fov = 70.0
		_over.add_child(_over_cam)
	await super._ready()
	if _over != null:
		_over.world_3d = get_viewport().world_3d
	var hb := player.health.damageable
	hb.damaged.connect(func(_a: float, info: Dictionary) -> void:
		var s: Object = info.get("shooter")
		if s != null and is_instance_valid(s) and s is Rifleman:
			var key := "%d_%d" % [s.get_instance_id(), Engine.get_physics_frames()]
			if not _hit_keys.has(key):     # shotgun pellets of one shot count once
				_hit_keys[key] = true
				_c(s as Rifleman, "hits", 1))

func _c(e: Rifleman, k: String, v: float) -> void:
	var id: int = _ids.get(e.get_instance_id(), -1)
	if id < 0:
		return
	if not _per.has(id):
		_per[id] = {"v": String(e.variant)}
	_per[id][k] = float(_per[id].get(k, 0.0)) + v

func _physics_process(dt: float) -> void:
	if t >= 0.0 and _over_cam != null:
		var pp := player.global_position
		var back := Vector3(-sin(rig.yaw), 0, -cos(rig.yaw))
		_over_cam.global_position = pp - back * 7.0 + Vector3(0, 16.0, 0)
		_over_cam.look_at(pp + back * 6.0, Vector3.UP)
	if t >= 0.0 and _shot3 < AI3_SHOTS.size() and t + dt >= AI3_SHOTS[_shot3]:
		_shot3 += 1
		_grab()
	super._physics_process(dt)

func _screenshot(_nm: String) -> void:
	pass      # AI-2 shots replaced by _grab (player + overhead pair)

func _grab() -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var a := get_viewport().get_texture().get_image()
	var b := _over.get_texture().get_image() if _over != null else null
	if a == null or a.is_empty():
		return
	a.resize(640, 360, Image.INTERPOLATE_BILINEAR)
	if b != null and not b.is_empty():
		b.convert(a.get_format())
		b.resize(640, 360, Image.INTERPOLATE_BILINEAR)
	_frames.append([a, b])

func _sample() -> void:
	super._sample()
	var pp := player.global_position
	var alive := _enemies()
	for e0 in alive:
		var e := e0 as Rifleman
		var iid := e.get_instance_id()
		var id: int = _ids[iid]
		if not _per.has(id):
			_per[id] = {"v": String(e.variant)}
			e.damageable.damaged.connect(_on_enemy_hurt.bind(e))
		var st := e.state_name()
		var hostile := st in ["ENGAGE", "COVER", "FLANK"]
		var exposed := e.los(e.eye(), pp + Vector3(0, 1.3, 0))
		var firing := e._burst_left > 0 or e._tele_t > 0.0
		var spd := e._hv.length()
		if e._hv.length() > 0.4 and e.anim_lod() == 0 and e.foot.locked_feet > 0:
			_c(e, "moving_pin_s", SAMPLE)
		if hostile:
			_c(e, "hostile_s", SAMPLE)
			if e.in_cover():
				_c(e, "cover_s", SAMPLE)
			elif exposed:
				_c(e, "open_s", SAMPLE)
				if spd < 0.4 and not firing:
					_c(e, "open_idle_s", SAMPLE)
			# bunching: another hostile ally within 2 m
			for o0 in alive:
				var o := o0 as Rifleman
				if o != e and o.brain.is_hostile() and o.global_position.distance_to(e.global_position) < 2.0:
					_c(e, "bunched_s", SAMPLE)
					break
			var hd := Vector2(e.global_position.x - pp.x, e.global_position.z - pp.z).length()
			if e.config.melee_range <= 0.0 and hd < 3.0:
				_c(e, "too_close_s", SAMPLE)
		# stuck: meant to travel (flank / spot / search / to cover) but moved < 0.4 m in 2 s
		var h: Array = _hist.get(id, [])
		h.append([t, e.global_position])
		while h.size() > 0 and t - float(h[0][0]) > 2.0:
			h.pop_front()
		_hist[id] = h
		var travelling: bool = st == "FLANK" and e._has_spot or st == "SEARCH" or (st == "ENGAGE" and e._has_spot) \
				or (st == "COVER" and e._cover != null and not e.in_cover())
		if travelling and h.size() >= 7 and (h[0][1] as Vector3).distance_to(e.global_position) < 0.4:
			_c(e, "stuck_s", SAMPLE)
		# flank bookkeeping
		var prev: String = _prev_state.get(id, "")
		if st == "FLANK" and prev != "FLANK":
			_flank_starts += 1
			_flank_from[id] = atan2(e.global_position.z - pp.z, e.global_position.x - pp.x)
			_c(e, "flanks", 1)
		elif prev == "FLANK" and st != "FLANK" and _flank_from.has(id):
			var now := atan2(e.global_position.z - pp.z, e.global_position.x - pp.x)
			if absf(angle_difference(now, float(_flank_from[id]))) > deg_to_rad(45.0) and exposed:
				_flank_ok += 1
			_flank_from.erase(id)
		_prev_state[id] = st
		# damage response bookkeeping
		if _hurt.has(id):
			var ev: Dictionary = _hurt[id]
			var dt_h := t - float(ev["t"])
			var resp := e.in_cover() or (st == "COVER" and spd > 1.0) or e.shots_fired > int(ev["shots"]) or spd > 1.8
			if resp:
				_resp.append(snappedf(dt_h, 0.05))
				if bool(ev["low"]) and st == "COVER" and dt_h <= 1.5:
					_low_hurt_cover += 1
				_hurt.erase(id)
			elif dt_h > 2.0:
				_resp.append(9.0)
				_hurt.erase(id)
	_grenades = 0
	for e0 in alive:
		_grenades += (e0 as Rifleman).grenades_thrown

func _on_enemy_hurt(amount: float, info: Dictionary, e: Rifleman) -> void:
	if t < 0.0 or not is_instance_valid(e) or e.is_dead() or info.get("lethal", false):
		return
	var id: int = _ids.get(e.get_instance_id(), -1)
	if id < 0 or _hurt.has(id):
		return
	var low := e.damageable.health / e.damageable.max_health <= e.config.cover_health_frac
	if low:
		_low_hurt += 1
	_hurt[id] = {"t": t, "shots": e.shots_fired, "low": low}
	_c(e, "hurt", 1)

func _on_shot(e: Rifleman, from: Vector3, to: Vector3) -> void:
	super._on_shot(e, from, to)
	_c(e, "shots", 1)
	# line of fire through a squad mate (rounds pass through allies, which reads as nonsense)
	for o0 in _enemies():
		var o := o0 as Rifleman
		if o == e:
			continue
		var c := Geometry3D.get_closest_point_to_segment(o.global_position + Vector3(0, 1.1, 0), from, to)
		if c.distance_to(o.global_position + Vector3(0, 1.1, 0)) < 0.45 and from.distance_to(c) > 0.6:
			_shots_ally += 1
			_c(e, "ally_block", 1)
			break

func summary() -> Dictionary:
	var sm := super.summary()
	var tot := {}
	for id in _per:
		for k in _per[id]:
			if k != "v":
				tot[k] = snappedf(float(tot.get(k, 0.0)) + float(_per[id][k]), 0.01)
	var hs := maxf(float(tot.get("hostile_s", 0.0)), 0.01)
	var answered: Array = _resp.filter(func(x: float) -> bool: return x < 9.0)
	var calls := {}
	for b in SquadBoard._boards.values():
		for c in (b as SquadBoard).call_log:
			calls[String(c["kind"])] = int(calls.get(String(c["kind"]), 0)) + 1
	sm["ai3"] = {
		"hostile_s": tot.get("hostile_s", 0.0),
		"open_frac": snappedf(float(tot.get("open_s", 0.0)) / hs, 0.01),
		"open_idle_frac": snappedf(float(tot.get("open_idle_s", 0.0)) / hs, 0.01),
		"cover_frac": snappedf(float(tot.get("cover_s", 0.0)) / hs, 0.01),
		"bunched_frac": snappedf(float(tot.get("bunched_s", 0.0)) / hs, 0.01),
		"too_close_frac": snappedf(float(tot.get("too_close_s", 0.0)) / hs, 0.01),
		"moving_pin_s": tot.get("moving_pin_s", 0.0),
		"stuck_s": tot.get("stuck_s", 0.0),
		"shots": int(tot.get("shots", 0.0)), "hits": int(tot.get("hits", 0.0)),
		"hit_rate": snappedf(float(tot.get("hits", 0.0)) / maxf(float(tot.get("shots", 0.0)), 1.0), 0.01),
		"shots_through_ally": _shots_ally,
		"ally_block_frac": snappedf(_shots_ally / maxf(float(tot.get("shots", 0.0)), 1.0), 0.01),
		"hurt_events": _resp.size(),
		"hurt_resp_med_s": _median(answered.duplicate()),
		"hurt_no_resp_frac": snappedf(1.0 - answered.size() / maxf(_resp.size(), 1.0), 0.01),
		"low_hp_hits": _low_hurt, "low_hp_to_cover": _low_hurt_cover,
		"flank_starts": _flank_starts, "flank_ok": _flank_ok,
		"grenades": _grenades, "callouts": calls,
	}
	sm["per_enemy"] = _per
	return sm

func _finish() -> void:
	_press(&"fire", false)
	for a in [&"move_forward", &"move_back", &"move_left", &"move_right"]:
		_press(a, false)
	var sm := summary()
	var dir := ProjectSettings.globalize_path("res://docs/reports/AI-3")
	DirAccess.make_dir_recursive_absolute(dir)
	var base := "%s_%s_s%d" % [tag, mode, seed_]
	var f := FileAccess.open(dir.path_join(base + ".json"), FileAccess.WRITE)
	f.store_string(JSON.stringify({"summary": sm, "shots": shots, "samples": samples}))
	f.close()
	if not _frames.is_empty():
		var n := _frames.size()
		var sheet := Image.create(640 * n, 720, false, (_frames[0][0] as Image).get_format())
		for i in n:
			sheet.blit_rect(_frames[i][0], Rect2i(0, 0, 640, 360), Vector2i(640 * i, 0))
			if _frames[i][1] != null:
				sheet.blit_rect(_frames[i][1], Rect2i(0, 0, 640, 360), Vector2i(640 * i, 360))
		if sheet.get_width() > 3840:
			sheet.resize(3840, int(720.0 * 3840.0 / sheet.get_width()), Image.INTERPOLATE_BILINEAR)
		sheet.save_jpg(dir.path_join(base + "_sheet.jpg"), 0.82)
	print("AI3 SUMMARY ", JSON.stringify(sm["ai3"]))
	print("AI3 BASE ", JSON.stringify({"shots": sm["shots"], "player_hits": sm["player_hits"], "state_frac": sm["state_frac"], "enemies": sm["enemies"]}))
	get_tree().quit(0)
