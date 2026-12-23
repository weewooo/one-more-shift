class_name Grapple
extends Node
## Resolve the hook target once per press. Pull a visible target or attach to static
## world geometry, then Locomotion applies MovementMath.rope_step each tick. Hold the grapple action to stay attached;
## release = detach keeping full velocity. Group "no_grapple" excludes a surface. No cooldown: a miss can refire at once.

enum Phase { IDLE, FLYING, ATTACHED, RETRACT }

signal fired
signal attached
signal released(reason: StringName)   ## reason: release, jump, obstructed, moved, lost, mantle, cancel
signal missed

const WORLD_MASK := 1
const NO_GRAPPLE := &"no_grapple"

@export var player: CharacterBody3D
@export var camera: Camera3D
@export var tuning: MovementTuning

var phase := Phase.IDLE
var anchor := Vector3.ZERO
var anchor_normal := Vector3.UP
var rope_len := 0.0
var taut := false
var hook_pos := Vector3.ZERO
var since_release := 99.0   ## s since the rope last let go (soft cap grace)
var _dir := Vector3.FORWARD
var _travel := 0.0
var _age := 0.0
var _held_prev := false
var _retract_t := 0.0
var _retract_from := Vector3.ZERO
var _collider: Node3D
var _xf0 := Transform3D.IDENTITY
var _blocked_t := 0.0
var _vis: RopeVisual
var _sag := 0.0
var pull_target: Callable
var _trail := Vector3.ZERO    ## lagging view direction: what the crosshair just passed over (HookAssist)
var _want := 0.0              ## s a press is still waiting to be fired
var _let_go := false          ## the key let a loaded rope go in this tick (Locomotion adds the launch)
var assisted := false         ## the running shot was turned toward a near miss
var _creak_t := 0.0

func is_attached() -> bool: return phase == Phase.ATTACHED
func is_active() -> bool: return phase == Phase.FLYING or phase == Phase.ATTACHED

## Soft-cap override while roped / just after release.
func cap_active() -> bool:
	return is_active() or since_release < _t().grapple_cap_grace

func _t() -> MovementTuning:
	if tuning == null:
		tuning = load("res://game/data/default_movement.tres")
	return tuning

func _ready() -> void:
	_vis = RopeVisual.new()
	add_child(_vis)

## Player centre used for rope maths.
func body_center(body: Node3D) -> Vector3:
	return body.global_position + Vector3(0.0, 0.9, 0.0)

## Called by Locomotion at the start of every physics tick.
func physics_tick(body: CharacterBody3D, dt: float, allow_fire := true) -> void:
	since_release += dt
	_age += dt
	var held := InputSource.cmd_of(body).held(InputCmd.B.GRAPPLE) and CombatRules.current().hook
	var edge := held and not _held_prev
	_held_prev = held
	_follow_view(body, dt)
	_want = _t().grapple_press_buffer if edge else (maxf(0.0, _want - dt) if held else 0.0)
	_let_go = false
	if allow_fire and _want > 0.0 and (phase == Phase.IDLE or phase == Phase.RETRACT):
		_want = 0.0
		if pull_target.is_valid() and pull_target.call():
			phase = Phase.IDLE
		else:
			_fire()
	match phase:
		Phase.FLYING:
			if not held and _age > _t().grapple_min_hold:
				_retract(&"cancel")
			else:
				_fly(dt)
		Phase.ATTACHED:
			if not held and _age > _t().grapple_min_hold:
				_let_go = taut or rope_len - body_center(body).distance_to(anchor) < 0.6
				detach(&"release")
			else:
				_check_anchor(body, dt)
		Phase.RETRACT:
			_retract_t -= dt
			if _retract_t <= 0.0:
				phase = Phase.IDLE

func _follow_view(body: CharacterBody3D, dt: float) -> void:
	var cmd := InputSource.cmd_of(body)
	var now := Basis(Vector3.UP, cmd.yaw) * Basis(Vector3.RIGHT, cmd.pitch) * Vector3.FORWARD
	if _trail.length_squared() < 0.5:
		_trail = now
	var next := _trail.lerp(now, 1.0 - exp(-dt / HookAssist.tuning().assist_sweep_time))
	_trail = next.normalized() if next.length_squared() > 0.05 else now

## Where the rope would go if it was fired now. {} = nothing in reach.
func choose() -> Dictionary:
	if camera == null or player == null or not CombatRules.current().hook:
		return {}
	return HookAssist.geometry(player, camera.global_position, camera.global_transform.basis, _trail, _t().grapple_range,
			HookAssist.strength(InputSource.cmd_of(player).assist))

func trail() -> Vector3:
	return _trail

func _fire() -> void:
	var cam := camera
	if cam == null:
		return
	var origin := cam.global_position
	_dir = -cam.global_transform.basis.z.normalized()
	var choice := choose()
	assisted = not choice.is_empty() and not choice["direct"]
	if assisted:
		_dir = origin.direction_to(choice["point"])
	hook_pos = origin
	_travel = 0.0
	_age = 0.0
	phase = Phase.FLYING
	fired.emit()

func _fly(dt: float) -> void:
	var t := _t()
	var step := minf(t.hook_speed * dt, t.grapple_range - _travel)
	var to := hook_pos + _dir * step
	var space := player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(hook_pos, to, WORLD_MASK)
	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		var col: Object = hit["collider"]
		if col is StaticBody3D and not (col as Node).is_in_group(NO_GRAPPLE):
			_attach(hit)
		else:
			hook_pos = hit["position"]
			_retract(&"blocked")
		return
	hook_pos = to
	_travel += step
	if _travel >= t.grapple_range - 0.001:
		_retract(&"range")

func _attach(hit: Dictionary) -> void:
	_collider = hit["collider"] as Node3D
	_xf0 = _collider.global_transform
	anchor_normal = hit["normal"]
	anchor = hit["position"] + anchor_normal * 0.03
	hook_pos = anchor
	rope_len = maxf(body_center(player).distance_to(anchor), _t().rope_min_length)
	phase = Phase.ATTACHED
	_age = 0.0
	_blocked_t = 0.0
	taut = false
	attached.emit()

func _retract(reason: StringName) -> void:
	_retract_from = hook_pos
	_retract_t = _t().grapple_retract_time
	phase = Phase.RETRACT
	if reason != &"cancel":
		missed.emit()

func detach(reason: StringName) -> void:
	if phase != Phase.ATTACHED:
		if phase == Phase.FLYING:
			_retract(&"cancel")
		return
	_retract_from = hook_pos
	_retract_t = _t().grapple_retract_time
	phase = Phase.RETRACT
	since_release = 0.0
	_collider = null
	if _vis != null:
		_vis.recoil(1.0, (camera.global_basis * Vector3.UP) if camera != null else Vector3.UP)
	released.emit(reason)

func rebase(shift: Vector3) -> void:
	if phase == Phase.IDLE:
		return
	hook_pos -= shift
	if phase == Phase.ATTACHED:
		anchor -= shift
		_xf0.origin -= shift
	elif phase == Phase.RETRACT:
		_retract_from -= shift
	_vis.rebase(shift)

## A disabled player cannot keep animating the retraction.
func interrupt(reason: StringName = &"cancel") -> void:
	detach(reason)
	_held_prev = InputSource.cmd_of(player).held(InputCmd.B.GRAPPLE)
	since_release = _t().grapple_cap_grace
	phase = Phase.IDLE
	taut = false
	_sag = 0.0
	_vis.hide_all()

## Anchor still valid (body alive, not moved) and line of sight clear (else detach after grapple_obstruct_time).
func _check_anchor(body: CharacterBody3D, dt: float) -> void:
	if not is_instance_valid(_collider) or not _collider.is_inside_tree():
		detach(&"lost")
		return
	# Rebasing a distant origin can round a stationary anchor by a fraction of a millimetre.
	if not _collider.global_basis.is_equal_approx(_xf0.basis) or _collider.global_position.distance_squared_to(_xf0.origin) > 0.000001:
		detach(&"moved")
		return
	var from := body_center(body)
	var to := anchor
	var d := from.distance_to(to)
	if d > 0.5:
		var dir := (to - from) / d
		var q := PhysicsRayQueryParameters3D.create(from, to - dir * 0.08, WORLD_MASK)
		if not body.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			_blocked_t += dt
			if _blocked_t > _t().grapple_obstruct_time:
				detach(&"obstructed")
			return
	_blocked_t = 0.0

## Speed after letting a loaded rope go: a push along the motion and a little lift.
func launch_velocity(v: Vector3) -> Vector3:
	var t := _t()
	if not _let_go or v.length() < t.release_min_speed:
		return v
	var room := 1.0 - smoothstep(t.grapple_soft_cap * 0.85, t.grapple_soft_cap * 1.1, v.length())
	return v + v.normalized() * t.release_boost * room + Vector3.UP * t.release_lift * smoothstep(-6.0, 0.0, v.y)

## End of a zip: close to the anchor, still pushing forward, and the anchor is not a ceiling straight above.
func arrived(body: CharacterBody3D, vel: Vector3, push: Vector3) -> bool:
	var to := anchor - body_center(body)
	var level := MovementMath.horizontal(to)
	return phase == Phase.ATTACHED and push != Vector3.ZERO and to.length() < _t().rope_min_length + 0.7 \
			and level.length() > to.length() * 0.25 and level.normalized().dot(push) > 0.3 and vel.dot(to.normalized()) > 4.0

## Upward speed that lifts the feet over the anchor edge. No lift when the way ahead is open under it.
func climb_speed(body: CharacterBody3D, push: Vector3, gravity: float) -> float:
	var blocked := false
	for height_ in [0.15, 0.9]:
		var from: Vector3 = body.global_position + Vector3.UP * height_
		var ray := PhysicsRayQueryParameters3D.create(from, from + push * (_t().rope_min_length + 1.2), WORLD_MASK)
		blocked = blocked or not body.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	if not blocked:
		return -INF
	var height := maxf(0.0, anchor.y + 0.35 - body.global_position.y)
	return clampf(sqrt(2.0 * gravity * height) * 1.15, _t().arrive_pop, _t().arrive_pop * 2.0)

## Rope velocity step (call while attached). Returns the new velocity and updates the rope length.
func apply(vel: Vector3, body: CharacterBody3D, dt: float) -> Vector3:
	var feet := body.global_position + Vector3.UP * 0.1
	var ray := PhysicsRayQueryParameters3D.create(feet, feet + Vector3.DOWN * _t().swing_clearance, WORLD_MASK)
	var low := body.is_on_floor() or not body.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	var r := MovementMath.rope_step(vel, body_center(body), anchor, rope_len, _t(), dt, true, low)
	rope_len = r["length"]
	var was_taut := taut
	taut = r["taut"]
	if taut and not was_taut and _vis != null:
		_vis.recoil(0.45)
	_tension_sound(vel, dt)
	var v: Vector3 = r["vel"]
	if not (is_finite(v.x) and is_finite(v.y) and is_finite(v.z)):
		return vel
	return v

## Tension creak: louder and more frequent the harder the player loads a taut rope.
func _tension_sound(vel: Vector3, dt: float) -> void:
	_creak_t -= dt
	if not taut or _creak_t > 0.0:
		return
	var load := clampf(vel.length() / maxf(_t().grapple_soft_cap, 1.0), 0.0, 1.0)
	if load < 0.3:
		return
	_creak_t = lerpf(0.9, 0.35, load) + randf() * 0.2
	Sfx.play_or(&"rope_creak", &"grapple_attach", 0.12, lerpf(-22.0, -12.0, load))

## After move_and_slide: pull the body back inside the rope length (collision-safe).
func post_move(body: CharacterBody3D) -> void:
	if phase != Phase.ATTACHED:
		return
	var c := body_center(body)
	var over := MovementMath.rope_overshoot(c, anchor, rope_len)
	if over > 0.02:
		var dir := (anchor - c).normalized()
		body.move_and_collide(dir * minf(over, 0.6))

func _process(delta: float) -> void:
	if _vis == null or camera == null:
		return
	if phase == Phase.IDLE:
		_vis.hide_all()
		return
	var hand := RopeVisual.start_point(camera)
	var tip := hook_pos
	var sag := 0.0
	if phase == Phase.RETRACT:
		var k := 1.0 - clampf(_retract_t / maxf(_t().grapple_retract_time, 0.001), 0.0, 1.0)
		tip = _retract_from.lerp(hand, k * k)
		sag = hand.distance_to(tip) * 0.05
	elif phase == Phase.FLYING:
		sag = hand.distance_to(tip) * 0.03
	else:
		var d := hand.distance_to(anchor)
		# Use the actual unused length. The hand is offset from the physics anchor.
		var slack := maxf(0.0, rope_len - body_center(player).distance_to(anchor))
		var want := 0.0 if taut else minf(MovementMath.rope_sag(d, d + slack), d * 0.17)
		_sag = lerpf(_sag, want, 1.0 - exp((-32.0 if taut else -14.0) * delta))
		sag = _sag
	_vis.show_rope(hand, tip, sag, anchor_normal if phase == Phase.ATTACHED else (hand - tip).normalized(), phase == Phase.ATTACHED)

# --- state export / import (prediction, replay) ------------------------------------
# The anchor collider is a node of this process: import finds it again with a short ray through the anchor point, and
# falls back to IDLE if nothing static is there.

const STATE_KEYS: Array[StringName] = [
	&"phase", &"anchor", &"anchor_normal", &"rope_len", &"taut", &"hook_pos", &"since_release", &"_dir", &"_travel",
	&"_age", &"_trail", &"_want", &"_held_prev", &"_retract_t", &"_retract_from", &"_blocked_t",
]

func export_state() -> PackedByteArray:
	var d := {}
	for k in STATE_KEYS:
		d[k] = get(k)
	return var_to_bytes(d)

func import_state(b: PackedByteArray, body: CharacterBody3D) -> void:
	var d: Variant = bytes_to_var(b)
	if not (d is Dictionary):
		return
	for k in STATE_KEYS:
		if (d as Dictionary).has(k):
			set(k, (d as Dictionary)[k])
	_collider = null
	if phase == Phase.ATTACHED:
		var hit := _probe_anchor(body)
		if hit.is_empty():
			phase = Phase.IDLE
			taut = false
		else:
			_collider = hit["collider"] as Node3D
			_xf0 = _collider.global_transform   # the collider as it stands now (a mover is where this peer has it)

## Finds the static collider that holds the imported anchor. The anchor is a world point; a collider that moves or that this
## peer has at a slightly different pose still counts when a short ray through the point, or through a small ring around
## it, meets a static body within ANCHOR_TOLERANCE.
const ANCHOR_TOLERANCE := 0.25

func _probe_anchor(body: CharacterBody3D) -> Dictionary:
	var space := body.get_world_3d().direct_space_state
	var n := anchor_normal if anchor_normal.length_squared() > 0.0001 else Vector3.UP
	var t1 := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
	var t2 := n.cross(t1).normalized()
	var offsets: Array[Vector3] = [Vector3.ZERO, t1 * 0.1, -t1 * 0.1, t2 * 0.1, -t2 * 0.1]
	for depth in [0.2, ANCHOR_TOLERANCE + 0.2]:
		for o in offsets:
			var q := PhysicsRayQueryParameters3D.create(anchor + n * 0.1 + o, anchor - n * depth + o, WORLD_MASK)
			var hit := space.intersect_ray(q)
			if not hit.is_empty() and hit["collider"] is StaticBody3D:
				return hit
	return {}
