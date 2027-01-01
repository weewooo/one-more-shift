class_name Lash
extends Node
## Hook pull. Finds a Launchable / lashable prop in a forgiving cone (~4 deg, 35 m, line of sight), yanks it along an arc
## toward a point ~3 m in front of the camera. On arrival it is NOT stopped: it keeps flying along the pull direction at a
## capped carry speed in target-local slow motion (LocalTime ~0.2 for ~1.6 s). World time is untouched.
## An enemy keeps his slow motion for its whole time, whatever the player does meanwhile (owner 2026-12-31: a step forward or
## aside must not end the combo). Once the player has passed him his drift calms down, and at the end he drops close by.
## A loose prop still leaves the slow motion when it passes the player and flies on with the full yank velocity (HOOK-2).
## Several lashes can be active at once; a target can be re-yanked up to lash_max_per_flight times per flight.
## Key kept down on somebody or something loose: see "held on the hook" below and LashGrip. A tap is decided by the release:
## until then the target already jerks and lifts, and the pull makes up for that time, so it arrives when it always did.
## Numbers: CombatTuning.

signal lashed(target: Node3D)
signal missed
signal gripped(grip: LashGrip)
signal let_go(target: Node3D, speed: float, freed: bool)

var player: CharacterBody3D
var magnet: HazardMagnet
var punch: CombatPunch
var past_view := Callable()   ## (on: bool) set by the net layer: pick targets where a remote player saw them
var _held_input := false
var _press_age := 99.0   ## s since the hook key went down
var camera: Camera3D
var tuning: CombatTuning
var cooldown := 0.0
var haul := Vector3.ZERO     ## pull of a held body on the fist, view space, about -1 to 1 (LashFeel sets it, the arms read it)
var active: Array = []   ## {target, t, pull, held, dest, forward, beam, yank (true arrival velocity)}, lift = undecided, grip = held
var _through := {}       ## enemy the player may walk through -> his bodies (see _open_way)
var _flights := {}       ## target instance id -> lashes since it last stood (anti-abuse)

const RUN_MODS := preload("res://game/modes/run_modifiers.gd")
const ARRIVAL_GRACE := 0.06
func _m() -> RefCounted:
	return RUN_MODS.of(get_tree())

func _t() -> CombatTuning:
	if tuning == null:
		tuning = load("res://game/data/default_combat.tres")
	return tuning

func _ready() -> void:
	set_process_input(false)

func _physics_process(dt: float) -> void:
	cooldown = maxf(0.0, cooldown - dt)
	_forget_recovered()
	_close_way()
	_watch_release(dt)
	for e in active.duplicate():
		e["t"] += dt
		var tgt: Variant = e["target"]
		if e.has("grip"):
			_hold(e, dt)
			continue
		if not is_instance_valid(tgt) or not tgt.is_inside_tree() or not live_target(tgt):
			_end(e)
			continue
		if e.get("lift", false):
			if not e["press"]:
				_fly(e)
			elif _held_input and _press_age >= _t().lash_tap_time:
				_begin_grip(e)
			continue
		if e.get("caught", false):
			# This pull ends in a hazard. The rope only has to show who is reeling.
			if e["t"] >= e["pull"] or (e["t"] > 0.05 and not magnet.is_steering(tgt)):
				_end(e)
			continue
		if not e["held"] and _arrived(e):
			_catch(e)
		if e["t"] >= e["pull"] + 0.15:
			_finish_beam(e)
		if e["held"]:
			e["passed"] = e["passed"] or Launch.passed_player(Launch.point_of(tgt), camera.global_position, e["forward"], _t().lash_pass_margin)
			if e["t"] >= e["until"]:
				_release(e)
				_end(e)
			elif e["passed"] and tgt is RigidBody3D:
				_release(e)
				Launch.clear_slowmo(tgt, &"suspend")
				_end(e)
			elif not tgt is RigidBody3D and _too_near(e):
				_make_room(tgt, dt)
			elif e["passed"]:
				_slow_drift(tgt, _t().lash_passed_speed, 1.0 - exp(-_t().lash_passed_brake * dt))

## At the catch point, or about as close to the player as that point was meant to be: he may have run toward the target
## meanwhile, and without the first check an enemy would only slow down behind his back.
func _arrived(e: Dictionary) -> bool:
	var point := Launch.point_of(e["target"])
	if not e["target"] is RigidBody3D and Launch.passed_player(point, camera.global_position, e["forward"], e["near"]):
		return true
	if e["t"] < e["pull"]:
		return false
	# Drag can leave long pulls short. Allow up to 60 ms to enter the hold zone.
	return e["t"] >= e["pull"] + ARRIVAL_GRACE or (point - Vector3(e["dest"])).dot(e["forward"]) <= 0.3

## The slow motion begins.
func _catch(e: Dictionary) -> void:
	var tgt: Node3D = e["target"]
	var time: float = _t().lash_hold_time * _m().slowmo_window_mult
	e["held"] = true
	e["yank"] = Launch.lash_velocity(tgt).limit_length(e.get("pace", INF))
	if tgt is Rifleman:
		tgt.physical.end_reel()
	e["until"] = e["t"] + time
	Launch.suspend(tgt, time)
	if not tgt is RigidBody3D:
		_open_way(tgt)

## A floating enemy is a wall at chest height for as long as he hangs there. The player runs through him instead of getting stuck.
func _open_way(tgt: Node3D) -> void:
	if _through.has(tgt):
		return
	var root := Launch._lash_body(tgt)
	if root == null:
		return
	_through[tgt] = Launch._bodies(tgt, root).duplicate()
	for part: PhysicsBody3D in _through[tgt]:
		player.add_collision_exception_with(part)

## Solid again once the pull is over and the two no longer stand in each other.
func _close_way(at_once := false) -> void:
	for tgt: Variant in _through.keys():
		var there := is_instance_valid(tgt)
		if there and not at_once and (is_pulling(tgt, true) or (Launch.point_of(tgt) - player.global_position).slide(Vector3.UP).length() < 1.2):
			continue
		for part: Variant in _through[tgt]:
			if is_instance_valid(part):
				player.remove_collision_exception_with(part)
		_through.erase(tgt)

## The player stands in him or comes back to him: he would look out of the enemy's helmet. Only who runs through him for the first
## time pushes nothing, otherwise he would shove him along.
func _too_near(e: Dictionary) -> bool:
	var gap := Launch.point_of(e["target"]) - camera.global_position
	e["behind"] = e["behind"] or gap.dot(e["forward"]) < -_t().lash_pass_margin
	return gap.slide(Vector3.UP).length() < _t().lash_elbow_room and (e["behind"] or player.velocity.slide(Vector3.UP).length() < _t().lash_elbow_pace)

func _make_room(tgt: Node3D, dt: float) -> void:
	var out := (Launch.point_of(tgt) - camera.global_position).slide(Vector3.UP)
	var way := out.normalized() if out.length() > 0.1 else (-camera.global_basis.z).slide(Vector3.UP).normalized()
	# In the player's time, so the push is as quick as it looks whatever the slow motion does.
	var pace := (_t().lash_elbow_room - out.length()) * _t().lash_elbow_push / maxf(Launch._body_scale(tgt, Launch._lash_body(tgt)), 0.05)
	Launch.add_velocity(tgt, (way * pace - Launch.body_velocity(tgt).slide(Vector3.UP)) * (1.0 - exp(-20.0 * dt)))

## Takes `share` of what he is faster than `most` (true m/s, level). He still floats and flails, a frozen body looks broken.
func _slow_drift(tgt: Node3D, most: float, share := 1.0) -> void:
	var level := Launch.body_velocity(tgt).slide(Vector3.UP)
	if level.length() > most + 0.05:
		Launch.add_velocity(tgt, (level.limit_length(most) - level) * share)

## The enemy hanging in slow motion in front of the player, or null.
func held_target() -> Node3D:
	for e in active:
		if e["held"] and is_instance_valid(e["target"]) and live_target(e["target"]) and HazardMagnet.steers(e["target"]):
			return e["target"]
	return null

## Hazard under the crosshair that a held enemy would reach. {} when there is none.
func sling_plan() -> Dictionary:
	var n := hanging() if hanging() != null else held_target()
	if n == null or magnet == null:
		return {}
	var fwd := -camera.global_basis.z
	return magnet.find(n, fwd * _t().sling_speed * CombatRules.current().sling_speed_mult, &"sling", camera.global_position, fwd)

## Pressing the hook key again while a tapped enemy still floats in front of the player throws him into the hazard under
## the crosshair. Without such a hazard nothing happens and he keeps drifting.
func try_sling() -> bool:
	var found := sling_plan()
	if found.is_empty():
		return false
	var n := held_target()
	Launch.launch(n, found["velocity"], {"tags": Launch.merge_tags(["lash", "sling"], Launch.player_tags(player)), "source": "sling"})
	magnet.track(n, found)
	Launch.slowmo(n, &"sling", _t().sling_slow_scale, _t().sling_slow_time)
	if punch != null:
		punch.sling()
	return true

## Tap or hold is decided by time alone. A release before lash_tap_time is the ordinary pull.
func _watch_release(dt: float) -> void:
	var down := InputSource.cmd_of(player).held(InputCmd.B.GRAPPLE)
	_press_age = _press_age + dt if down and _held_input else (0.0 if down else 99.0)
	if _held_input and not down:
		for e in active.duplicate():
			e["press"] = false
			if e.has("grip"):
				if GameSettings.get_value(&"hook_hold_toggle") == true:
					e["grip"].latched = true
				else:
					_let_go(e)
	_held_input = down

# ---------------------------------------------------------------- held on the hook (key kept down)

func grip_now() -> LashGrip:
	for e in active:
		if e.has("grip") and is_instance_valid(e["target"]):
			return e["grip"]
	return null

func hanging() -> Node3D:
	var grip := grip_now()
	return grip.n if grip != null else null

func _can_hang(n: Node3D) -> bool:
	var rules := CombatRules.current()
	return LashGrip.holds(n) and (rules.strong_can_hang or not rules.is_strong(n))

## Undecided: he jerks toward the player and leaves the floor.
func _lift(e: Dictionary) -> void:
	var n: Node3D = e["target"]
	var way := Launch.point_of(n).direction_to(e["dest"])
	Launch.launch(n, way * _t().grip_lift.x + Vector3.UP * _t().grip_lift.y, _info())
	e["lift"] = true

func _info() -> Dictionary:
	return {"tags": Launch.merge_tags(["lash"], Launch.player_tags(player)), "source": "lash"}

func _begin_grip(e: Dictionary) -> void:
	var n: Node3D = e["target"]
	if magnet != null:
		magnet.forget(n)
	if n is Rifleman:
		n.physical.end_reel()
	for id: StringName in [&"suspend", &"sling", &"lash_follow", &"kick"]:
		Launch.clear_slowmo(n, id)
	e.erase("lift")
	var grip := LashGrip.start(n, player, camera, _t(), e["span"], _t().lash_range * _m().lash_range_mult)
	e.merge({"grip": grip, "held": true, "caught": false}, true)
	set_process_input(true)
	if is_instance_valid(e["beam"]):
		(e["beam"] as LashBeam).grip = grip
	gripped.emit(grip)

func _hold(e: Dictionary, dt: float) -> void:
	var grip: LashGrip = e["grip"]
	if not grip.fit():
		_end(e)
		return
	_reel_by_pad(grip, dt)
	grip.step(dt)
	if not active.has(e):
		return                                   # what he hit has thrown him off the rope
	if grip.blocked > _t().grip_block_time:
		_drop(e, true)                           # really stuck behind something: heard and seen like a rope that tears
	elif not grip.fit() or grip.lost():
		_drop(e, false)
	elif grip.spent():
		_drop(e, true)

func _reel_by_pad(grip: LashGrip, dt: float) -> void:
	if not _own_hands():
		return
	for pad in Input.get_connected_joypads():
		var way := int(Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_DOWN)) - int(Input.is_joy_button_pressed(pad, JOY_BUTTON_DPAD_UP))
		if way != 0:
			grip.nearer(way * _t().grip_pad_reel * dt)

func _own_hands() -> bool:
	var source: Variant = player.get("input")
	return source is InputSource and (source as InputSource).handles_events and InputSource.cmd_of(player).live

## The wheel and the d-pad belong to the rope while somebody hangs on it, otherwise they change the weapon as always.
func _input(event: InputEvent) -> void:
	var grip := grip_now()
	if grip == null:
		set_process_input(false)
		return
	if not (event is InputEventMouseButton or event is InputEventJoypadButton) or not event.is_pressed() or not _own_hands():
		return
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		grip.nearer(_t().grip_wheel * (1.0 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1.0))
	elif not (event is InputEventJoypadButton and event.button_index in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]):
		return
	get_viewport().set_input_as_handled()

## Hazard that the present flight would reach. The magnet may turn him a little, it never changes his speed.
func _throw_plan(n: Node3D) -> Dictionary:
	var v := Launch.body_velocity(n)
	if magnet == null or v.length() < _t().grip_drop_speed * 2.0:
		return {}
	var found := magnet.find(n, v, &"sling", Launch.point_of(n), v)
	if not found.is_empty():
		found["profile"].min_speed = 0.0
	return found

## Key up: he flies on with exactly the speed he has. Standing still he just falls.
func _let_go(e: Dictionary) -> void:
	if not (e["grip"] as LashGrip).fit():
		_end(e)
		return
	var n: Node3D = e["target"]
	var v := Launch.body_velocity(n)
	if v.length() < _t().grip_drop_speed:
		_drop(e, false)
		return
	if v.length() > _t().grip_throw_most:        # torn back under the crosshair just now
		Launch.add_velocity(n, v.limit_length(_t().grip_throw_most) - v)
		v = Launch.body_velocity(n)
	var found := _throw_plan(n)
	_end(e)
	cooldown = CombatRules.current().sling_cooldown * _m().lash_cooldown_mult
	_mark_flight(n, v)
	if magnet != null and not found.is_empty():
		magnet.track(n, found)
	let_go.emit(n, v.length(), false)

## A new flight without a new impulse: limbs keep their own motion.
func _mark_flight(n: Node3D, v: Vector3) -> void:
	var info := {"tags": Launch.merge_tags(["lash", "sling"], Launch.player_tags(player)), "source": "sling"}
	if Launch._copy(n) != null or (n is LashableProp and NetShare.guest() and n.has_meta(&"net_hash")):
		Launch.launch(n, v, info)                # the host has to hear of it
		return
	for key: StringName in [&"launch_tags", &"tags"]:
		var old: Variant = n.get(key)
		if old is Array:
			# A body that already knocked somebody over may do it again on this flight.
			n.set(key, Launch.merge_tags((old as Array).filter(func(tag: Variant) -> bool: return str(tag) not in ["domino_sent", "dummy_collision"]), info["tags"]))
			break
	LashGrip.stay_up(n)

## Dropped, cut off by a corner, or torn free.
func _drop(e: Dictionary, freed: bool) -> void:
	var n: Variant = e["target"]
	_end(e)
	cooldown = maxf(cooldown, CombatRules.current().sling_cooldown * _m().lash_cooldown_mult * (1.0 if freed else 0.4))
	if is_instance_valid(n):
		let_go.emit(n, 0.0, freed)

## Direction of a throw from `from` so that it meets the crosshair, with the drop taken into account.
func throw_velocity(n: Node3D, swing := Vector3.ZERO) -> Vector3:
	var origin := camera.global_position
	var fwd := -camera.global_basis.z
	var from := Launch.point_of(n)
	var reach := _t().sling_aim_range
	var ray := PhysicsRayQueryParameters3D.create(origin, origin + fwd * reach, 1)
	var hit := player.get_world_3d().direct_space_state.intersect_ray(ray)
	var goal: Vector3 = hit["position"] if not hit.is_empty() else origin + fwd * reach
	var offset := goal - from
	if offset.dot(fwd) < 0.5:
		offset = fwd * reach
	var speed := _t().sling_speed * CombatRules.current().sling_speed_mult
	var time := offset.length() / speed
	var lift := Vector3.UP * (0.5 * Launch.effective_gravity(n, _t().ragdoll_gravity) * time * time)
	var side := (swing - fwd * swing.dot(fwd)) * _t().sling_carry
	return (offset + lift).normalized() * speed + Vector3(side.x, maxf(side.y, 0.0) * 0.3, side.z)

func _toward(n: Node3D, goal: Vector3, speed: float) -> Vector3:
	var offset := goal - Launch.point_of(n)
	var time := offset.length() / maxf(speed, 1.0)
	return (offset + Vector3.UP * (0.5 * Launch.effective_gravity(n, _t().ragdoll_gravity) * time * time)).normalized() * speed

## Another enemy close to the crosshair: the throw goes at him.
func _throw_target(n: Node3D, fwd: Vector3) -> Node3D:
	var amount := HookAssist.strength(InputSource.cmd_of(player).assist)
	if amount <= 0.0:
		return null
	var origin := camera.global_position
	var out: Node3D = null
	var least := INF
	for other in Launch.targets(get_tree()):
		if other == n or not HazardMagnet.steers(other) or not live_target(other):
			continue
		var point := Launch.point_of(other)
		var dist := origin.distance_to(point)
		var miss := Launch.aim_error_deg(origin, fwd, point, Launch.radius_of(other))
		if dist > _t().sling_range or miss > HookAssist.cone(dist, _t().sling_range, amount, _t()) or miss >= least:
			continue
		if player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(origin, point, 1)).is_empty():
			out = other
			least = miss
	return out

## Kick key while somebody hangs: hurled at the crosshair, whatever he was doing. A hazard beside the aim catches him.
func hurl() -> bool:
	for e in active:
		if e.has("grip") and (e["grip"] as LashGrip).fit():
			_hurl(e)
			return true
	return false

func _hurl(e: Dictionary) -> void:
	var n: Node3D = e["target"]
	var fwd := -camera.global_basis.z
	var vel := throw_velocity(n, Launch.body_velocity(n))
	var found := magnet.find(n, fwd * vel.length(), &"sling", camera.global_position, fwd) if magnet != null else {}
	if found.is_empty():
		var other := _throw_target(n, fwd)
		if other != null:
			vel = _toward(n, Launch.point_of(other), vel.length())
	_end(e)
	cooldown = CombatRules.current().sling_cooldown * _m().lash_cooldown_mult
	Launch.launch(n, found.get("velocity", vel), {"tags": Launch.merge_tags(["lash", "sling"], Launch.player_tags(player)), "source": "sling"})
	if magnet != null:
		magnet.track(n, found)
	Launch.slowmo(n, &"sling", _t().sling_slow_scale, _t().sling_slow_time)
	let_go.emit(n, 0.0, false)
	if punch != null:
		punch.sling()

## Pull path from `from` to the catch point in front of the camera.
func _pull_dest(from: Vector3, origin: Vector3, fwd: Vector3) -> Vector3:
	# At arm's length the ordinary 3 m catch point would push the target away.
	var ahead := minf(_t().lash_pull_ahead, maxf(_t().lash_pass_margin + 0.2, (from - origin).dot(fwd) - 0.3))
	var dest := origin + fwd * ahead + Vector3(0, -0.15, 0)
	dest.y = maxf(dest.y, minf(from.y, origin.y - 0.15))
	return dest

## Hazard beside the pull path that would swallow `n`.
func _pull_catch(n: Node3D, dest: Vector3) -> Dictionary:
	if magnet == null:
		return {}
	var from := Launch.point_of(n)
	var path := dest - from
	return magnet.find(n, path.normalized() * _t().magnet_pull_speed, &"pull", from, path, dest)

## `choice` = what choose() has just said, for a caller who needs it himself as well.
func pull_preview(choice := {}) -> Dictionary:
	if cooldown > 0.0:
		return {}
	var origin := camera.global_position
	var fwd := -camera.global_basis.z
	if choice.is_empty():
		choice = choose()
	var n: Node3D = choice.get("target")
	return _pull_catch(n, _pull_dest(Launch.point_of(n), origin, fwd)) if n != null else {}

## Slow motion over: an enemy drops close to where he hung, so he is still within reach. A prop gets its full real-time yank
## momentum back and sails on. Skipped when a kick (or a newer lash) relaunched the target.
func _release(e: Dictionary) -> void:
	var tgt: Node3D = e["target"]
	if not is_instance_valid(tgt) or not Launch.is_launched(tgt):
		return
	if tgt is RigidBody3D:
		Launch.restore_motion(tgt, e["yank"])
	else:
		_slow_drift(tgt, _t().lash_drop_speed)

func is_pulling(target: Node3D, include_hold := false) -> bool:
	for e in active:
		if e["target"] == target and (include_hold or not e["held"]):
			return true
	return false

## Only an actual approaching pull may meet a kick pressed before contact.
func arriving(window: float) -> Node3D:
	for e in active:
		if not e["held"] and e["pull"] - e["t"] <= window and is_instance_valid(e["target"]):
			return e["target"]
	return null

## A new launch supersedes any pending arrival, even on the last pull tick.
func cancel_pull(target: Node3D) -> void:
	for e in active:
		if e["target"] == target:
			# Preserve a brief overlap for the next impulse. Never carry the
			# cable's world velocity over a kick, slide or second launch.
			if target is Rifleman and target.local_time.is_slowed() and _t().lash_pull_time_min > 0.0:
				target.local_time.push(&"lash_follow", target.local_time.target_scale(), _t().lash_pull_time_min)
			_end(e)
			return

func rebase(shift: Vector3) -> void:
	for e in active:
		e["dest"] -= shift
		if e.has("grip"):
			e["grip"].rebase(shift)
	for beam in get_children():
		if beam is LashBeam:
			beam.end_point -= shift
			beam.rebase(shift)

## The player disables this node on death, including hooks already reeling in.
func interrupt() -> void:
	for e in active:
		var target: Variant = e["target"]
		if is_instance_valid(target) and target is Rifleman:
			target.physical.end_reel()
		if e.has("grip"):
			e["grip"].finish()
		elif e["held"] and is_instance_valid(target) and live_target(target):
			_release(e)
			Launch.clear_slowmo(target, &"suspend")
	active.clear()
	_close_way(true)
	_flights.clear()
	_held_input = false
	for beam in get_children():
		if beam is LashBeam:
			beam.queue_free()

func _finish_beam(e: Dictionary) -> void:
	if is_instance_valid(e["beam"]):
		(e["beam"] as LashBeam).finish()
	e["beam"] = null

func _end(e: Dictionary) -> void:
	var target: Variant = e["target"]
	if is_instance_valid(target) and target is Rifleman:
		target.physical.end_reel()
	if e.has("grip"):
		e["grip"].finish()
		e.erase("grip")
	_finish_beam(e)
	active.erase(e)

## Targets back on their feet (or gone) may be lashed again.
func _forget_recovered() -> void:
	for id in _flights.keys():
		var n := instance_from_id(id) as Node
		if n == null or not Launch.is_launched(n):
			_flights.erase(id)

static func live_target(n: Node) -> bool:
	if n.is_queued_for_deletion() or (n is LashableProp and n.broken):
		return false
	var health: Variant = n.get("damageable")
	return not health is Damageable or health.alive

## Anti-abuse: false once a target was lashed lash_max_per_flight times without standing up in between.
func can_lash(n: Node) -> bool:
	if not live_target(n) or LashGrip.taken(n, player):
		return false
	return int(_flights.get(n.get_instance_id(), 0)) < _t().lash_max_per_flight or not Launch.is_launched(n)

## Best target in the aim cone with line of sight, or null.
func find_target(origin: Vector3, fwd: Vector3, cone := INF) -> Node3D:
	var best: Node3D = null
	var best_score := INF
	var space := player.get_world_3d().direct_space_state
	for n in Launch.targets(get_tree()):
		if not can_lash(n):
			continue
		var p := Launch.point_of(n)
		var dist := origin.distance_to(p)
		if dist > _t().lash_range * _m().lash_range_mult or dist < 0.8:
			continue
		var err := Launch.aim_error_deg(origin, fwd, p, Launch.radius_of(n))
		if err > minf(cone, _t().lash_cone_deg):
			continue
		var score := err + dist * 0.02
		if score >= best_score:
			continue
		var q := PhysicsRayQueryParameters3D.create(origin, p, 1)
		if n is CollisionObject3D:
			q.exclude = [(n as CollisionObject3D).get_rid()]
		if not space.intersect_ray(q).is_empty():
			continue
		best = n
		best_score = score
	return best

## A target in cooldown still consumes this press so it cannot attach to the wall behind it.
func try_pull() -> bool:
	for e in active:
		if e.has("grip"):                        # option "toggle": the second press throws
			_let_go(e)
			return true
	if try_sling():
		return true
	if past_view.is_valid():
		past_view.call(true)
	var found := choose()
	if past_view.is_valid():
		past_view.call(false)
	if found.is_empty():
		return false
	match found["kind"]:
		HookAssist.Kind.ENEMY:
			try_fire(found["target"])
			return true
		HookAssist.Kind.HAZARD:
			_trigger(found)
			return true
		HookAssist.Kind.PART:
			_rip(found["part"])
			return true
	return false

const EXACT := 1.5   ## deg of the plain aim, without any assist

## What a press would grab now: an enemy, a loose prop or a point for the rope.
func choose() -> Dictionary:
	if not CombatRules.current().hook:
		return {}
	var amount := HookAssist.strength(InputSource.cmd_of(player).assist)
	var rope: Grapple = player.get("grapple")
	var enemy := HookAssist.target(player, self, camera.global_position, -camera.global_basis.z, rope.trail(), amount, EXACT)
	if not enemy.is_empty() and not enemy["direct"] and cooldown > 0.0:
		enemy = {}   # a near miss must not swallow the press while the hook is not ready for enemies
	var part := HookAssist.part(player, self, camera.global_position, -camera.global_basis.z, rope.trail(), amount, EXACT)
	if not part.is_empty() and enemy.get("target") == (part["part"] as RipPart).bearer:
		enemy = {}   # aiming at the front of the bearer means what he holds in front of him
	return HookAssist.best([part, enemy, _hook_hazard(amount), rope.choose()].filter(func(o: Dictionary) -> bool: return not o.is_empty()))

## The part flies to a point just in front of the player and drops there. The bearer reacts to RipPart.ripped.
func _rip(part: RipPart) -> void:
	if cooldown > 0.0:
		return
	var origin := camera.global_position
	var from := part.hook_point()
	var level := HazardMagnet.flat(from - origin)
	var dest := player.global_position + Vector3.UP * 0.7 + level * minf(_t().rip_short, origin.distance_to(from) * 0.5)
	var time := maxf(0.15, from.distance_to(dest) / _t().rip_speed)
	var info := {"source": "lash", "point": from, "dir": -level, "tags": Launch.merge_tags(["lash"], Launch.player_tags(player)),
		"time": time, "velocity": Launch.arc_velocity(from, dest, time, Launch.gravity() * _t().ragdoll_gravity)}
	var prop := part.rip(info)
	if prop == null:
		return
	cooldown = _t().lash_cooldown * _m().lash_cooldown_mult
	var b := _beam(prop)
	get_tree().create_timer(minf(time, _t().rip_beam_time)).timeout.connect(b.finish)   # a beam that is gone by then simply drops the connection
	if player.get("net_role") != 2:
		Sfx.play_or(&"lash_fire", &"grapple_fire", 0.06, 2.0)
	if punch != null:
		punch.rip(from, -level)

## Hooking the hazard itself: `hook_trigger(info: Dictionary) -> bool` on the collider or its parent (optional). A hanging
## load that waits for a shot on its pin is released the same way. Doors and barrels are ordinary lashable props.
func _hooked(collider: Object) -> Node3D:
	var n := collider as Node
	for i in 2:
		if n is Node3D and (n.has_method("hook_trigger") or (n.has_method("apply_hit") and n.get("triggered") == false)):
			return n
		n = n.get_parent() if n != null else null
	return null

## Hookable hazard at or just beside the crosshair, found with rays, so nothing behind a wall counts.
func _hook_hazard(amount: float) -> Dictionary:
	var origin := camera.global_position
	var view := camera.global_basis
	var space := player.get_world_3d().direct_space_state
	var reach := _t().lash_range * float(_m().lash_range_mult)
	var tight := _t().hook_trigger_cone
	var wide := maxf(tight, HookAssist.cone(reach * 0.4, reach, amount, _t()))
	for k in 17:
		# Straight first, then a tight ring, then the assist ring.
		var ring := 0.0 if k == 0 else (tight if k < 9 else wide)
		var spin := k * TAU / 8.0
		var out := deg_to_rad(ring)
		var dir := (view * Vector3(sin(out) * cos(spin), sin(out) * sin(spin), -cos(out))).normalized()
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(origin, origin + dir * reach, 1))
		var trap := _hooked(hit.get("collider"))
		if trap != null:
			return {"kind": HookAssist.Kind.HAZARD, "trap": trap, "point": hit["position"], "normal": hit["normal"], "dir": dir, "direct": k == 0,
				"score": -10.0 if k == 0 else ring / wide * 0.6 + _t().assist_anchor_bias}
	return {}

func _trigger(found: Dictionary) -> void:
	if cooldown > 0.0:
		return
	var trap: Node3D = found["trap"]
	var info := {"source": "lash", "player_shot": true, "point": found["point"], "normal": found["normal"], "dir": found["dir"], "tags": ["lash"]}
	var done := bool(trap.call("hook_trigger", info)) if trap.has_method("hook_trigger") else false
	if not done and trap.has_method("apply_hit") and trap.get("triggered") == false:
		trap.call("apply_hit", 1.0, info)
		done = trap.get("triggered") == true
	if not done:
		return
	cooldown = _t().lash_cooldown * _m().lash_cooldown_mult
	var b := _beam(null)
	b.end_point = found["point"]
	get_tree().create_timer(0.2).timeout.connect(b.finish)   # a beam that is gone by then simply drops the connection
	if punch != null:
		punch.sling()

func try_fire(tgt: Node3D = null) -> bool:
	if not CombatRules.current().hook or cooldown > 0.0 or (tgt != null and not can_lash(tgt)):
		return false
	var origin := camera.global_position
	var fwd := -camera.global_basis.z
	if tgt == null:
		tgt = find_target(origin, fwd)
	if tgt == null:
		cooldown = _t().lash_miss_cooldown
		var b := _beam(null)
		b.end_point = origin + fwd * 14.0
		b.finish()
		missed.emit()
		return false
	cooldown = _t().lash_cooldown * _m().lash_cooldown_mult
	var id := tgt.get_instance_id()
	_flights[id] = (int(_flights.get(id, 0)) if Launch.is_launched(tgt) else 0) + 1
	var from := Launch.point_of(tgt)
	var dest := _pull_dest(from, origin, fwd)
	var pull := clampf(origin.distance_to(from) / _t().lash_pull_speed, _t().lash_pull_time_min, _t().lash_pull_time_max)
	var airborne: bool = tgt is Rifleman and (Launch.is_launched(tgt) or not tgt.is_on_floor() or tgt.local_time.is_slowed())
	var e := {"target": tgt, "t": 0.0, "pull": pull, "held": false, "dest": dest, "forward": fwd, "beam": null, "caught": false, "passed": false, "behind": false,
		"near": (dest - origin).dot(fwd) * _t().lash_catch_share,
		"press": InputSource.cmd_of(player).held(InputCmd.B.GRAPPLE), "airborne": airborne, "span": origin.distance_to(from)}
	if e["press"] and _can_hang(tgt):
		_lift(e)
	else:
		_fly(e)
	e["beam"] = _beam(tgt)
	active.append(e)
	if player.get("net_role") != 2:
		Sfx.play_or(&"lash_fire", &"grapple_fire", 0.06, 2.0)
	lashed.emit(tgt)
	return true

## The pull itself. After a lift it starts `t` seconds late and is that much faster, so he arrives at the same moment and
## goes on with the same speed as without it.
func _fly(e: Dictionary) -> void:
	var n: Node3D = e["target"]
	var late: float = e["t"]
	var lifted: bool = e.has("lift")
	e.erase("lift")
	var from := Launch.point_of(n)
	var dest: Vector3 = e["dest"]
	var found := _pull_catch(n, dest)
	var g := Launch.effective_gravity(n, _t().ragdoll_gravity)
	var whole: float = e["pull"]
	var pull := whole
	if lifted:
		e["pace"] = Launch.arc_velocity(from, dest, whole, g).length()
		pull = maxf(whole - late, maxf(from.distance_to(dest) / _t().grip_tap_speed, 0.03))
	var vel: Vector3 = found.get("velocity", Launch.arc_velocity(from, dest, pull, g))
	if not lifted:
		Launch.launch(n, vel, _info())
	elif Launch._copy(n) != null:
		Launch._copy(n).launched(vel, _info())
	else:
		Launch.restore_motion(n, vel)
	if not found.is_empty():
		var slow := maxf(0.02, _t().sling_slow_time - late)
		magnet.track(n, found)
		Launch.slowmo(n, &"sling", _t().sling_slow_scale, slow)
		pull = from.distance_to(found["point"]) / _t().magnet_pull_speed + slow
		e["caught"] = true
	elif e["airborne"] and n is Rifleman:
		n.physical.begin_reel(vel, n.config.lash_hold_scale, pull + ARRIVAL_GRACE + n.local_time.ease_time)
	e["pull"] = late + pull

func _beam(tgt: Node3D) -> LashBeam:
	var b := LashBeam.new()
	b.camera = camera
	b.target = tgt
	add_child(b)
	return b
