class_name TestBot
extends Node
const _ML := preload("res://game/core/mouse_lock.gd")
## Silent test-player bot (T3.9). Enabled by user arg `--bot[=seconds]`. Drives the real player ONLY through input events
## (Input actions via InputEventAction, look via InputEventMouseMotion); it reads world state for decisions (route, enemies, anchors).
## Walks the Endless route forward (chunk exits from the generator edges, path from NavigationServer3D), sprints/slides/jumps/double-jumps,
## hooks (Q) enemies and ceiling anchors, shoots visible enemies with human-like aim error, kicks close enemies/barrels, reloads, swaps weapons.
## Writes JSON to user://bot/ and (when `--bot-out=<file>` or running from the editor) docs/reports/bot/latest.json.
## Exit code 1 when stuck > 30% of the run or fewer than 2 chunks of progress. The bot lives under the root so it survives scene reloads.

const OUT_DIR := "user://bot/"
const SENS_BASE := 0.0022            ## CameraRig.RAD_PER_PIXEL
const MOVE_ACTIONS: Array[StringName] = [&"move_forward", &"move_back", &"move_left", &"move_right"]

var duration := 180.0
var out_path := ""
var rng := RandomNumberGenerator.new()

var t := 0.0
var player: Player
var rig: CameraRig
var scene: Node                        ## current Endless scene (has `streamer`) or null
var streamer: ChunkStreamer
var _scene_id := 0
var _held := {}                        ## action -> strength currently applied
var _frames := PackedFloat32Array()
var _done := false
var autoquit := true                  ## false: a test harness reads report() itself

# stats
var kills := 0
var deaths := 0
var awards := 0
var award_points := 0
var falls := 0
var shots := 0
var kicks := 0
var hooks := 0
var jumps := 0
var double_jumps := 0
var slides := 0
var wallruns := 0
var mantles := 0
var reloads := 0
var weapon_swaps := 0
var errors: Array = []
var stuck_events: Array = []
var best_depth := 0
var seeds_seen: Array = []
var chunks_seen := {}                  ## "seed:idx" -> true
var chunk_types := {}                  ## def id -> times entered
var connector_types := {}              ## connector type -> times crossed
var distance := 0.0
var _last_pos := Vector3.ZERO
var _last_progress_t := 0.0
var _last_cur := -1

# stuck
var _sample_t := 0.0
var _sample_pos := Vector3.ZERO
var _stuck_t := 0.0                    ## current continuous stuck time
var stuck_total := 0.0
var _stuck_open := false

# behaviour timers
var _path: PackedVector3Array = PackedVector3Array()
var _path_t := 0.0
var _waypoint := 1
var _dodge := Vector3.ZERO
var _dodge_t := 0.0
var _target := Vector3.ZERO
var _target_ok := false
var _direct := false                   ## no nav connection: walk straight + jump gaps
var _aim_noise := Vector3.ZERO
var _aim_noise_t := 0.0
var _fire_phase := 0.0
var _slide_t := 0.0
var _slide_cd := 4.0
var _jump_cd := 3.0
var _hook_t := 0.0
var _hook_cd := 6.0
var _hook_target := Vector3.ZERO
var _kick_cd := 0.0
var _swap_cd := 15.0
var _reload_cd := 0.0
var _engage_t := 0.0
var _engage_block := 0.0
var _air_t := 0.0
var _dj_done := false
var _look_yaw := 0.0
var _look_pitch := 0.0
var _dead_t := 0.0
var _jump_hold := 0.0
var _wall_try_cd := 5.0
var _phase := "boot"
var _last_event_chunk := ""

static func wanted() -> bool:
	if not OS.is_debug_build():
		return false
	for a in OS.get_cmdline_user_args():
		if a == "--bot" or a.begins_with("--bot="):
			return true
	return false

## Adds a bot under the root when `--bot` is given (once). Returns the bot or null.
static func attach(tree: SceneTree) -> TestBot:
	if not wanted() or tree.root.has_node("TestBot"):
		return tree.root.get_node_or_null("TestBot") as TestBot
	var b := TestBot.new()
	b.name = "TestBot"
	tree.root.add_child.call_deferred(b)
	return b

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -50
	rng.seed = 424242
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bot="):
			duration = float(a.get_slice("=", 1))
		elif a.begins_with("--bot-out="):
			out_path = a.substr(10)
	if out_path == "" and OS.has_feature("editor"):
		out_path = ProjectSettings.globalize_path("res://docs/reports/bot/latest.json")
	Events.killed.connect(_on_killed)
	Events.skillshot.connect(func(a: Dictionary) -> void:
		awards += 1
		award_points += int(a.get("points", 0)))
	Events.player_died.connect(func() -> void: deaths += 1)
	Events.shot_fired.connect(func(_w: Resource) -> void: shots += 1)
	print("BOT start duration=%.0f out=%s" % [duration, out_path])

func _on_killed(target: Node, info: Dictionary) -> void:
	if is_instance_valid(target) and target.is_in_group(&"enemy") and info.get("source") != "enemy":
		kills += 1

# ---------------------------------------------------------------------------------------------- input helpers

func _act(action: StringName, strength: float) -> void:
	var cur: float = _held.get(action, 0.0)
	if is_equal_approx(cur, strength):
		return
	_held[action] = strength
	var e := InputEventAction.new()
	e.action = action
	e.pressed = strength > 0.0
	e.strength = strength
	Input.parse_input_event(e)

func _tap(action: StringName) -> void:
	_act(action, 1.0)
	_act(action, 0.0)

func _release_all() -> void:
	for a in _held.keys():
		_act(a, 0.0)

func _sens() -> float:
	return SENS_BASE * float(GameSettings.get_value(&"sensitivity"))

## Moves the view toward (yaw, pitch) using only mouse motion; max turn rate keeps it human-like.
func _look_toward(yaw: float, pitch: float, dt: float, rate := 9.0) -> float:
	var ey := wrapf(yaw - rig.yaw, -PI, PI)
	var ep := pitch - rig.pitch
	var k := 1.0 - exp(-rate * dt)
	var dy := clampf(ey * k, -rate * dt, rate * dt)
	var dp := clampf(ep * k, -rate * dt * 0.7, rate * dt * 0.7)
	var s := _sens() * (rig.assist.sens_scale if rig.assist != null else 1.0)
	var ev := InputEventMouseMotion.new()
	ev.relative = Vector2(-dy / s, -dp / s)
	ev.position = Vector2(640, 360)
	Input.parse_input_event(ev)
	return maxf(absf(ey), absf(ep))

static func yaw_of(d: Vector3) -> float:
	return atan2(-d.x, -d.z)

static func pitch_of(d: Vector3) -> float:
	return asin(clampf(d.normalized().y, -1.0, 1.0))

## World-space wish direction -> move actions relative to the current view yaw.
func _move_world(dir: Vector3, strength := 1.0) -> void:
	dir.y = 0.0
	if dir.length() < 0.01:
		for a in MOVE_ACTIONS:
			_act(a, 0.0)
		return
	dir = dir.normalized()
	var fwd := Vector3(-sin(rig.yaw), 0, -cos(rig.yaw))
	var right := Vector3(cos(rig.yaw), 0, -sin(rig.yaw))
	var f := dir.dot(fwd) * strength
	var r := dir.dot(right) * strength
	_act(&"move_forward", clampf(f, 0.0, 1.0) if f > 0.15 else 0.0)
	_act(&"move_back", clampf(-f, 0.0, 1.0) if f < -0.15 else 0.0)
	_act(&"move_right", clampf(r, 0.0, 1.0) if r > 0.15 else 0.0)
	_act(&"move_left", clampf(-r, 0.0, 1.0) if r < -0.15 else 0.0)

# ---------------------------------------------------------------------------------------------- scene tracking

func _find_scene() -> void:
	var cs := get_tree().current_scene
	var pl := get_tree().get_first_node_in_group(&"player") as Player
	if pl == null or cs == null:
		player = null
		return
	if player != pl or _scene_id != cs.get_instance_id():
		player = pl
		rig = pl.camera_rig
		scene = cs
		_scene_id = cs.get_instance_id()
		streamer = cs.get("streamer") as ChunkStreamer
		if streamer == null:
			for c in cs.get_children():
				if c.get("streamer") is ChunkStreamer:
					streamer = c.get("streamer") as ChunkStreamer
					scene = c
		_last_pos = pl.global_position
		_path_t = 0.0
		_target_ok = false
		_dodge_t = 0.0
		_path = PackedVector3Array()
		_held.clear()
		_stuck_t = 0.0
		_stuck_open = false
		_last_cur = -1
		_hook_t = 0.0
		pl.locomotion.wallrun_started.connect(func() -> void: wallruns += 1)
		pl.locomotion.mantled.connect(func() -> void: mantles += 1)
		pl.locomotion.slide_started.connect(func() -> void: slides += 1)
		pl.locomotion.jumped.connect(func() -> void: jumps += 1)
		pl.grapple.fired.connect(func() -> void: hooks += 1)
		if streamer != null:
			streamer.respawned.connect(func(_p: Vector3) -> void: falls += 1)
			if streamer.gen != null and not seeds_seen.has(streamer.gen.seed_):
				seeds_seen.append(streamer.gen.seed_)
		_phase = "play"
		print("BOT scene ", cs.name, " seed ", streamer.gen.seed_ if streamer != null and streamer.gen != null else -1)

# ---------------------------------------------------------------------------------------------- main loop

func _physics_process(dt: float) -> void:
	if _done:
		return
	t += dt
	_find_scene()
	if player == null:
		return
	if t >= duration:
		_finish()
		return
	if player.health.damageable.health <= 0.0:
		_release_all()
		_dead_t += dt
		if _dead_t > 2.0:
			_dead_t = 0.0
			var ui := scene.get_node_or_null("UI")
			if ui != null and ui.has_method("restart"):
				ui.call("restart")
			else:
				get_tree().reload_current_scene()
		return
	_dead_t = 0.0
	if not _ML.is_captured() and DisplayServer.get_name() != "headless":
		if errors.size() < 20 and not errors.has("mouse not captured (look input ignored)"):
			errors.append("mouse not captured (look input ignored)")
		_ML.capture()
	_tick_timers(dt)
	_route(dt)
	_track(dt)

func _process(dt: float) -> void:
	if not _done:
		_frames.append(dt * 1000.0)

func _tick_timers(dt: float) -> void:
	_slide_cd -= dt
	_jump_cd -= dt
	_hook_cd -= dt
	_kick_cd -= dt
	_swap_cd -= dt
	_reload_cd -= dt
	_engage_block -= dt
	_wall_try_cd -= dt
	_aim_noise_t -= dt
	if _aim_noise_t <= 0.0:
		_aim_noise_t = 0.35
		var m := 0.08
		_aim_noise = Vector3(rng.randf_range(-m, m), rng.randf_range(-m, m) * 1.4, rng.randf_range(-m, m))

## Prefer a loaded, nearby exit. Once a branch is chosen, keep it unless its route breaks.
func _route_targets() -> Array[Vector3]:
	if streamer == null or streamer.gen == null:
		return [player.global_position + Vector3(0, 0, -20).rotated(Vector3.UP, rig.yaw)]
	var g := streamer.gen
	var cur := streamer.cur
	var targets: Array[Vector3] = []
	if cur < 0 or cur >= g.placed.size():
		return targets
	var p := g.placed[cur] as ChunkGenerator.Placed
	var best := INF
	for e in g.edges:
		if e["a"] != cur:
			continue
		var c := p.def.exits[e["a_exit"]] as ConnectorDef
		var dest := streamer.chunk_world_pos(cur, c.pos) + GenMath.rot(c.facing, p.q) * 2.0
		connector_types[String(c.type)] = connector_types.get(String(c.type), 0)
		var cost := 0.0 if dest == _target else player.global_position.distance_squared_to(dest)
		if streamer.live.has(e["b"]) and cost < best:
			targets.push_front(dest)
			best = cost
		else:
			targets.append(dest)
	if targets.is_empty() and g.frontier.get("from", -1) == cur:
		targets.append((g.frontier["pos"] as Vector3) - streamer.offset + (g.frontier["facing"] as Vector3) * 2.0)
	return targets

func _update_path() -> void:
	var targets := _route_targets()
	_target_ok = not targets.is_empty()
	if not _target_ok:
		return
	var map := player.get_world_3d().navigation_map
	_waypoint = 1
	_direct = true
	_target = targets[0]
	_path.clear()
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return
	var query := NavigationPathQueryParameters3D.new()
	query.map = map
	query.start_position = player.global_position
	query.metadata_flags = 0
	# Global paths may turn back through the other branch at the first step onto a bridge.
	if streamer != null and streamer.live.has(streamer.cur):
		var nav := (streamer.live[streamer.cur] as Node).get_node_or_null("Nav") as NavigationRegion3D
		if nav != null:
			query.included_regions = [nav.get_rid()]
	var result := NavigationPathQueryResult3D.new()
	for dest in targets:
		query.target_position = dest
		NavigationServer3D.query_path(query, result)
		var path := result.path
		if path.size() < 2:
			continue
		if path[-1].distance_to(dest) <= 3.0:
			_direct = false
			_target = dest
			_path = path
			break
		if dest == _target:
			_path = path    # Follow the reachable part before crossing a disconnected seam.

func _next_point() -> Vector3:
	var pos := player.global_position
	var look := 1.4
	for i in range(_waypoint, mini(_path.size(), _waypoint + 4)):
		if _path[i].y - _path[0].y > 0.2:
			look = 0.6    # Compare navmesh heights. A flat mesh also sits above the player's feet.
			break
	# A sprint can pass several points before the next query. Never turn back to a consumed corner.
	while _waypoint < _path.size():
		var p := _path[_waypoint]
		if Vector2(p.x - pos.x, p.z - pos.z).length() > look:
			return p
		_waypoint += 1
	return _target

func _ray(from: Vector3, to: Vector3, mask := 1) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, mask)
	q.exclude = [player.get_rid()]
	return player.get_world_3d().direct_space_state.intersect_ray(q)

func _enemies() -> Array:
	var out: Array = []
	for e in get_tree().get_nodes_in_group(&"enemy"):
		if is_instance_valid(e) and e.has_method("is_dead") and not e.is_dead() and e.has_method("aim_point"):
			out.append(e)
	return out

func _visible(from: Vector3, to: Vector3) -> bool:
	var r := _ray(from, to, 1)
	return r.is_empty() or (r["position"] as Vector3).distance_to(to) < 0.8

## A pillar cannot be cleared with a jump. Hold a strafe long enough to clear the capsule.
func _dodge_wall(pos: Vector3, normal: Vector3, heading: Vector3) -> void:
	var side := normal.cross(Vector3.UP).normalized()
	if side.dot(heading) < 0.0:
		side = -side
	for lateral in [side, -side]:
		var next := pos + (lateral as Vector3) * 1.4
		if _ray(pos + Vector3.UP, next + Vector3.UP).is_empty() and not _ray(next + Vector3.UP, next + Vector3.DOWN * 1.5).is_empty():
			_dodge = lateral
			_dodge_t = 1.4 / player.locomotion.tuning.walk_speed
			return

func _route(dt: float) -> void:
	var pl := player
	var loco := pl.locomotion
	var pos := pl.global_position
	var eye := rig.camera.global_position
	var on_floor := pl.is_on_floor()
	_path_t -= dt
	if _path_t <= 0.0 or (streamer != null and streamer.cur != _last_cur):
		_path_t = 0.25
		_update_path()
	var wp := _next_point() if _target_ok else pos
	var to_wp := wp - pos
	var to_h := Vector3(to_wp.x, 0, to_wp.z)
	var hdist := to_h.length()
	var hspeed := Vector2(pl.velocity.x, pl.velocity.z).length()

	# --- hook timing (hold Q); release after a while
	if _hook_t > 0.0:
		_hook_t -= dt
		if _hook_t <= 0.0:
			_act(&"grapple", 0.0)
			if not on_floor:
				_tap(&"jump")

	# --- enemies
	var tgt: Node = null
	var tgt_d := INF
	for e in _enemies():
		var ap: Vector3 = e.aim_point()
		var d := eye.distance_to(ap)
		if d < 38.0 and d < tgt_d and _visible(eye, ap):
			tgt = e
			tgt_d = d
	var engaging := tgt != null and _engage_block <= 0.0 and not loco.is_grappling()
	if engaging:
		_engage_t += dt
		if _engage_t > 14.0:
			_engage_block = 8.0
			_engage_t = 0.0
	else:
		_engage_t = maxf(0.0, _engage_t - dt)

	# --- look
	var look_dir := to_h.normalized() if hdist > 0.05 else Vector3(-sin(rig.yaw), 0, -cos(rig.yaw))
	var look_pitch := 0.0
	var aim_err := 99.0
	var firing_ok := false
	if _hook_t > 0.0:
		var hd := _hook_target - eye
		_look_toward(yaw_of(hd), pitch_of(hd), dt, 14.0)
	elif engaging:
		# Compensate for the view's exponential tracking lag while strafing.
		const TRACK_RATE := 15.0
		var relative: Vector3 = (tgt.velocity if tgt is CharacterBody3D else Vector3.ZERO) - pl.velocity
		var d: Vector3 = tgt.aim_point() + _aim_noise + relative / TRACK_RATE - eye
		aim_err = rad_to_deg(_look_toward(yaw_of(d), pitch_of(d), dt, TRACK_RATE))
		# Four degrees can miss by metres at range. Check the actual crosshair before firing.
		if aim_err < 8.0:
			var q := PhysicsRayQueryParameters3D.create(eye, eye - rig.camera.global_basis.z * 40.0, 3 | EnemyPhysical.CORPSE_LAYER)
			q.collide_with_areas = true
			var hit := pl.get_world_3d().direct_space_state.intersect_ray(q)
			var zone := hit.get("collider") as Hitbox
			firing_ok = zone != null and zone.damageable != null and zone.damageable.get_parent() == tgt
	else:
		if not _direct and to_wp.y > 0.5:
			look_pitch = 0.2
		aim_err = _look_toward(yaw_of(look_dir), look_pitch, dt, 8.0)

	# --- movement
	var stuck_lvl := _stuck_level()
	var wish := to_h
	if _dodge_t > 0.0:
		_dodge_t -= dt
		wish = _dodge
	elif stuck_lvl >= 2:
		wish = to_h.rotated(Vector3.UP, 0.9 if int(_stuck_t) % 2 == 0 else -0.9)
	elif hdist < 0.4:
		wish = Vector3.ZERO
	_move_world(wish)
	var facing_ok := not engaging or tgt_d > 14.0
	var sprint_on: bool = on_floor and aim_err < 0.6 and facing_ok and hdist > 2.0 or (not on_floor and ToggleState.active(&"sprint"))
	if not engaging and hdist > 2.0:
		sprint_on = true
	sprint_on = sprint_on and _slide_t <= 0.0 and _dodge_t <= 0.0
	if ToggleState.enabled.get(&"sprint", false):
		sprint_on = sprint_on != bool(ToggleState.latched.get(&"sprint", false))
	_act(&"sprint", 1.0 if sprint_on else 0.0)

	# --- slide: sprinting at speed, clear ahead
	if _slide_t > 0.0:
		_slide_t -= dt
		if _slide_t <= 0.0:
			_act(&"crouch", 0.0)
			# A missed slide leaves toggle crouch latched. Release it via a second press.
			if ToggleState.enabled.get(&"crouch", false) and ToggleState.active(&"crouch"):
				_tap(&"crouch")
	elif on_floor and _slide_cd <= 0.0 and hspeed >= loco.tuning.slide_min_speed and hdist > 7.0 and not _direct and _dodge_t <= 0.0:
		var hv := Vector3(pl.velocity.x, 0, pl.velocity.z).normalized()
		if _ray(pos + Vector3(0, 1.0, 0), pos + Vector3(0, 1.0, 0) + hv * 6.0).is_empty():
			_slide_t = 0.6
			_slide_cd = rng.randf_range(7.0, 11.0)
			_act(&"crouch", 1.0)

	# --- jump / double jump / gaps
	if on_floor:
		_air_t = 0.0
		_dj_done = false
		if _jump_hold > 0.0:
			_jump_hold -= dt
		else:
			_act(&"jump", 0.0)
		var want_jump := false
		if _jump_cd <= 0.0 and hspeed > 5.0 and hdist > 6.0 and _slide_t <= 0.0:
			want_jump = true
			_jump_cd = rng.randf_range(4.0, 8.0)
		# The navmesh permits a step onto a ramp from the side. The player capsule
		# cannot step up, so jump on contact when the path above the lip is clear.
		if hdist > 0.4 and hspeed < 2.0 and _jump_hold <= 0.0 and _slide_t <= 0.0 and _dodge_t <= 0.0:
			var heading := wish.normalized()
			for i in pl.get_slide_collision_count():
				var normal := pl.get_slide_collision(i).get_normal()
				if absf(normal.y) < 0.2 and normal.dot(heading) < -0.5:
					var chest := pos + Vector3.UP * 1.15
					want_jump = _ray(chest, chest + heading * 0.95).is_empty()
					if not want_jump:
						_dodge_wall(pos, normal, heading)
					break
		# Stuck time advances in half-second samples, not individual physics ticks.
		if stuck_lvl >= 1 and _jump_cd <= 0.0:
			_jump_cd = 1.2
			want_jump = true
		if _direct and hspeed > 2.0 and _slide_t <= 0.0 and _dodge_t <= 0.0:
			var dirh := Vector3(pl.velocity.x, 0, pl.velocity.z).normalized()
			var ahead := pos + dirh * 1.6
			if _ray(ahead + Vector3(0, 0.6, 0), ahead + Vector3(0, -2.5, 0)).is_empty() and _ray(pos + Vector3.UP, ahead + Vector3.UP).is_empty():
				want_jump = true
		# wall nearby on the side while sprinting: jump to try a wallrun
		if not want_jump and _wall_try_cd <= 0.0 and hspeed > 6.0 and _slide_t <= 0.0:
			for sd in [-1.0, 1.0]:
				var side: Vector3 = Vector3(cos(rig.yaw), 0, -sin(rig.yaw)) * sd
				if not _ray(pos + Vector3(0, 1.0, 0), pos + Vector3(0, 1.0, 0) + side * 1.1).is_empty():
					want_jump = true
					_wall_try_cd = 8.0
					break
		if want_jump:
			_act(&"jump", 1.0)
			_jump_hold = 0.15
	else:
		_air_t += dt
		if _jump_hold > 0.0:
			_jump_hold -= dt
			if _jump_hold <= 0.0:
				_act(&"jump", 0.0)
		# double jump: falling with no ground below, target still ahead
		if not _dj_done and _air_t > 0.3 and pl.velocity.y < 0.5 and loco.air_jumps_left > 0 and not loco.is_wallrunning() and not loco.is_grappling():
			if _ray(pos + Vector3(0, 0.3, 0), pos + Vector3(0, -3.0, 0)).is_empty() and (hdist > 3.0 or to_wp.y > 1.5):
				_tap(&"jump")
				_dj_done = true
				double_jumps += 1
		if loco.is_wallrunning():
			_act(&"jump", 0.0)

	# --- fire / kick / reload / swap
	var holder := pl.weapon_holder
	var st := holder.state()
	var fire := false
	if engaging and firing_ok and not st.reloading and st.mag > 0:
		if st.def.auto:
			_fire_phase += dt
			fire = fmod(_fire_phase, 0.55) < 0.32
		else:
			fire = st.can_fire() and not Input.is_action_pressed(&"fire")
	else:
		_fire_phase = 0.0
	_act(&"fire", 1.0 if fire else 0.0)
	if _kick_cd <= 0.0 and on_floor:
		var kdir := Vector3(-sin(rig.yaw), 0, -cos(rig.yaw))
		for e in _enemies():
			var dv: Vector3 = (e as Node3D).global_position - pos
			if dv.length() < 2.0 and dv.normalized().dot(kdir) > 0.6:
				_tap(&"kick")
				kicks += 1
				_kick_cd = 1.2
				break
		if _kick_cd <= 0.0:
			for b in get_tree().get_nodes_in_group(&"lashable"):
				if b is ExplosiveBarrel and is_instance_valid(b) and (b as Node3D).global_position.distance_to(pos) < 2.0:
					var bd := ((b as Node3D).global_position - pos).normalized()
					if bd.dot(kdir) > 0.7:
						_tap(&"kick")
						kicks += 1
						_kick_cd = 1.5
						break
	if (st.mag == 0 or (st.mag <= 2 and tgt == null)) and not st.reloading and _reload_cd <= 0.0 and st.reserve > 0:
		_tap(&"reload")
		reloads += 1
		_reload_cd = 3.0
	if _swap_cd <= 0.0 and not st.reloading and tgt == null:
		_swap_cd = rng.randf_range(18.0, 30.0)
		_tap(&"weapon_next")
		weapon_swaps += 1
	elif st.mag == 0 and st.reserve == 0 and holder.states.size() > 1 and _swap_cd < 10.0:
		_swap_cd = 12.0
		_tap(&"weapon_next")
		weapon_swaps += 1

	# --- hook: enemy pull, or ceiling anchor when blocked / needing height
	if _hook_t <= 0.0 and _hook_cd <= 0.0 and not loco.is_grappling():
		if engaging and tgt_d > 9.0 and tgt_d < 26.0 and rng.randf() < 0.01:
			_hook_target = tgt.aim_point()
			_hook_t = 0.9
			_hook_cd = rng.randf_range(10.0, 16.0)
			_act(&"grapple", 1.0)
		elif stuck_lvl >= 3 or (_direct and to_wp.y > 3.0):
			var a := _nearest_anchor(eye)
			if a != Vector3.INF:
				_hook_target = a
				_hook_t = 1.3
				_hook_cd = 4.0
				_act(&"grapple", 1.0)

func _nearest_anchor(eye: Vector3) -> Vector3:
	var best := Vector3.INF
	var bd := 28.0
	for a in get_tree().get_nodes_in_group(&"grapple_anchor"):
		var p: Vector3 = (a as Node3D).global_position
		var d := p.distance_to(eye)
		if d < bd and p.y > eye.y - 1.0 and _visible(eye, p):
			bd = d
			best = p
	return best

func _stuck_level() -> int:
	if _stuck_t < 1.0:
		return 0
	if _stuck_t < 2.5:
		return 1
	if _stuck_t < 4.5:
		return 2
	if _stuck_t < 8.0:
		return 3
	return 4

# ---------------------------------------------------------------------------------------------- progress / stuck tracking

func _track(dt: float) -> void:
	var pos := player.global_position
	var step := Vector2(pos.x - _last_pos.x, pos.z - _last_pos.z).length()
	if step < 5.0:
		distance += step
	_last_pos = pos
	if streamer != null and streamer.gen != null:
		var cur := streamer.cur
		if cur != _last_cur and cur < streamer.gen.placed.size():
			_last_cur = cur
			var p := streamer.gen.placed[cur] as ChunkGenerator.Placed
			var key := "%d:%d" % [streamer.gen.seed_, cur]
			if not chunks_seen.has(key):
				chunks_seen[key] = true
				chunk_types[String(p.def.id)] = chunk_types.get(String(p.def.id), 0) + 1
				_last_progress_t = t
			if p.depth > best_depth:
				best_depth = p.depth
	_sample_t += dt
	if _sample_t >= 0.5:
		var moved := Vector2(pos.x - _sample_pos.x, pos.z - _sample_pos.z).length() + absf(pos.y - _sample_pos.y)
		_sample_t = 0.0
		_sample_pos = pos
		var trying: bool = _held.get(&"move_forward", 0.0) > 0.0 or _held.get(&"move_left", 0.0) > 0.0 or _held.get(&"move_right", 0.0) > 0.0 or _held.get(&"move_back", 0.0) > 0.0
		var engaged_still := _engage_t > 0.5 and moved > 0.0
		if trying and moved < 0.4 and not player.locomotion.is_grappling() and not engaged_still and _target_ok and pos.distance_to(_target) > 2.0:
			_stuck_t += 0.5
			stuck_total += 0.5
			if not _stuck_open and _stuck_t >= 2.0:
				_stuck_open = true
				_log_stuck(pos)
		else:
			if _stuck_open and stuck_events.size() > 0:
				(stuck_events.back() as Dictionary)["duration"] = snappedf(_stuck_t, 0.1)
			_stuck_t = 0.0
			_stuck_open = false
	if _stuck_open and stuck_events.size() > 0:
		(stuck_events.back() as Dictionary)["duration"] = snappedf(_stuck_t, 0.1)

func _log_stuck(pos: Vector3) -> void:
	var cid := ""
	var seed_v := -1
	var idx := -1
	var gen_pos := pos
	if streamer != null and streamer.gen != null:
		idx = streamer.cur
		seed_v = streamer.gen.seed_
		cid = String((streamer.gen.placed[idx] as ChunkGenerator.Placed).def.id)
		gen_pos = pos + streamer.offset
	var ev := {"t": snappedf(t, 0.1), "seed": seed_v, "chunk_idx": idx, "chunk": cid, "pos": [snappedf(pos.x, 0.01), snappedf(pos.y, 0.01), snappedf(pos.z, 0.01)],
		"gen_pos": [snappedf(gen_pos.x, 0.01), snappedf(gen_pos.y, 0.01), snappedf(gen_pos.z, 0.01)], "yaw": snappedf(rig.yaw, 0.001), "duration": 2.0,
		"target": [snappedf(_target.x, 0.01), snappedf(_target.y, 0.01), snappedf(_target.z, 0.01)], "direct": _direct}
	stuck_events.append(ev)
	print("BOT stuck ", JSON.stringify(ev))

# ---------------------------------------------------------------------------------------------- report

func frame_stats() -> Dictionary:
	var v := _frames.slice(mini(120, _frames.size()))
	if v.size() < 10:
		return {}
	var s := Array(v)
	s.sort()
	var sum := 0.0
	for x in s:
		sum += x
	var tail := s.slice(int(s.size() * 0.99))
	var ts := 0.0
	for x in tail:
		ts += x
	var spikes := 0
	for x in s:
		if x > 33.0:
			spikes += 1
	return {"frames": s.size(), "avg_fps": snappedf(1000.0 / (sum / s.size()), 0.1), "low1_fps": snappedf(1000.0 / (ts / maxf(tail.size(), 1)), 0.1),
		"p99_ms": snappedf(s[mini(int(s.size() * 0.99), s.size() - 1)], 0.01), "max_ms": snappedf(s.back(), 0.01), "spikes_over_33ms": spikes}

func report() -> Dictionary:
	var stuck_frac := stuck_total / maxf(t, 1.0)
	var enemies := get_tree().get_nodes_in_group(&"enemy").size()
	var code := 0
	var verdict: Array = []
	if stuck_frac > 0.3:
		code = 1
		verdict.append("stuck %.0f%% > 30%%" % (stuck_frac * 100.0))
	if chunks_seen.size() < 2 and streamer != null:
		code = 1
		verdict.append("no chunk progress")
	return {"seconds": snappedf(t, 0.1), "seeds": seeds_seen, "distance_m": snappedf(distance, 0.1), "chunks_passed": chunks_seen.size(), "best_depth": best_depth,
		"chunk_types": chunk_types, "kills": kills, "deaths": deaths, "awards": awards, "award_points": award_points, "falls": falls, "fall_log": _fall_log(), "shots": shots,
		"kicks": kicks, "hooks": hooks, "jumps": jumps, "double_jumps": double_jumps, "slides": slides, "wallruns": wallruns, "mantles": mantles,
		"reloads": reloads, "weapon_swaps": weapon_swaps, "stuck_fraction": snappedf(stuck_frac, 0.001), "stuck_count": stuck_events.size(),
		"stuck_events": stuck_events, "frame": frame_stats(), "errors": errors, "enemies_alive_end": enemies, "verdict": verdict, "exit_code": code,
		"mem_static_mb": snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 1.0),
		"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), "draw_calls": int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))}

func write_report() -> int:
	var r := report()
	var txt := JSON.stringify(r, "  ")
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	for path in [OUT_DIR + "bot_%s.json" % stamp, OUT_DIR + "latest.json", out_path]:
		if path == "":
			continue
		if not path.begins_with("user://"):
			DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f != null:
			f.store_string(txt)
	return int(r["exit_code"])

func _finish() -> void:
	_done = true
	_release_all()
	var code := write_report()
	print("BOT done exit=%d %s" % [code, JSON.stringify({"dist": distance, "chunks": chunks_seen.size(), "kills": kills, "deaths": deaths, "stuck": stuck_total, "frame": frame_stats()})])
	if autoquit:
		get_node("/root/AudioDirector").quit_game(code)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and not _done:
		_done = true
		write_report()

func _exit_tree() -> void:
	if not _done and t > 1.0:
		_done = true
		write_report()

func _fall_log() -> Array:
	var out: Array = []
	if streamer == null:
		return out
	for f in streamer.falls:
		out.append({"chunk": f["from_chunk"], "local": str(f["local"]), "vel": str(f["vel"])})
	return out
