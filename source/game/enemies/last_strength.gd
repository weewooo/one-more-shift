extends RefCounted
## The last strength of a falling body. Arms never just hang: they go out for balance, to the wound, or down to the floor to catch the
## fall. The trunk keeps its tension while they do. It is a bounded pull at the arm bones that fades out and is then gone for good, so it can
## neither carry nor move a body. Used by the dying (corpse_body.gd) and by the living who lose a leg (EnemyPhysical.tumble).

enum Do { LIMP, WIDE, WOUND, FLOOR, THROWN, PROP }
const GAIN := 15.0              ## how eagerly an arm follows, 1/s
const TURN := 11.0              ## rad/s an arm reaches at most

const ARM_REACH := 0.60         ## m from shoulder to palm
const LOOK_AHEAD := 0.16       ## s of travel a reaching arm can anticipate
const PROBE_PERIOD := 0.06     ## local s, one shared ray for both hands
const BRACE_ACCEL := 120.0     ## rad/s^2, an impact may overpower the reflex

var left := 0.0                 ## s of strength left
var span := 1.0
var age := 0.0
var plan := {"Left": Do.WIDE, "Right": Do.WIDE}
var wound := ""                 ## bone the hand goes to
var wound_at := Vector3.ZERO    ## in that bone's space
var way := Vector3.ZERO         ## where he falls to
var trunk := Vector3.ZERO       ## where the chest is drawn to, zero = nowhere
var trunk_for := 0.0            ## s
var lower := "Left"             ## arm that stays lower
var tilt := Vector3.ZERO        ## how far the weight is beside the feet (balance.gd), the arms swing the other way
var prop := Vector3.ZERO        ## place on a wall that takes a hand
var delay := 0.0                ## s until the arms answer

var _probe_at := 0.0
var _surface := Vector3.ZERO
var _normal := Vector3.ZERO

func start(seconds: float, going: Vector3) -> void:
	span = seconds
	left = seconds
	age = 0.0
	_probe_at = 0.0
	_normal = Vector3.ZERO
	way = going.slide(Vector3.UP).normalized()

func hold_wound(side: String, body: EnemyPhysical, bone: String, point: Vector3) -> void:
	var pb := body.by_name.get(bone) as PhysicalBone3D
	if pb == null:
		return
	wound = bone
	wound_at = pb.global_transform.affine_inverse() * point
	plan[side] = Do.WOUND

func power() -> float:
	return clampf(left / maxf(span * 0.5, 0.01), 0.0, 1.0) if age >= delay else 0.0

func tick(body: EnemyPhysical, delta: float) -> void:
	if left <= 0.0:
		return
	var s := body.lt.scale
	left -= delta * s
	age += delta * s
	var strength := power()
	if strength <= 0.0:
		return
	var hips := body.by_name["Hips"] as PhysicalBone3D
	var chest := body.by_name["Spine2"] as PhysicalBone3D
	var lean := chest.global_position - hips.global_position
	var line := lean.normalized()
	var v := chest.linear_velocity / maxf(s, 0.02)
	var going := way if v.slide(Vector3.UP).length() < 0.8 else v.slide(Vector3.UP).normalized()
	var falling := line.y < 0.72 or v.y < -1.8
	var reaching: bool = plan["Left"] == Do.FLOOR or plan["Right"] == Do.FLOOR
	if (reaching or falling or v.length_squared() > 1.8 * 1.8) and not body.is_pinned():
		_probe(body, chest.global_position, v)
	else:
		_normal = Vector3.ZERO
	if age < trunk_for and not trunk.is_zero_approx():
		# Folds over the wound, arches from a shot in the back, dives out of a run.
		var k := strength * (1.0 - age / trunk_for)
		_pull(chest, trunk, k * 0.6, delta, s)
		_pull(body.by_name["Spine"] as PhysicalBone3D, trunk, k * 0.45, delta, s)
	for side: String in ["Left", "Right"]:
		var upper := body.by_name.get(side + "Arm") as PhysicalBone3D
		var fore := body.by_name.get(side + "ForeArm") as PhysicalBone3D
		if upper == null or fore == null or body.gone.has(side + "Arm"):
			continue
		var other := body.by_name.get("RightArm" if side == "Left" else "LeftArm") as PhysicalBone3D
		var out := (upper.global_position - (other.global_position if other != null else chest.global_position)).normalized()
		var act: int = plan[side]
		if falling and (act != Do.WOUND or line.y < 0.45) and act != Do.LIMP:
			act = Do.FLOOR
		# Only a free arm can intercept a wall. A hand on a wound stays until the trunk tips far enough.
		if act in [Do.WIDE, Do.FLOOR] and plan[side] != Do.THROWN and not body.gone.has(side + "ForeArm") and not _normal.is_zero_approx():
			var gap := (upper.global_position - _surface).dot(_normal)
			var reach := brace_reach(_normal, gap, v, lean, out)
			if not reach.is_zero_approx():
				var elbow := reach + out.slide(_normal) * 0.13
				var palm := upper.global_position + reach
				_pull(upper, elbow.normalized(), strength, delta, s, true)
				_pull(fore, (palm - fore.global_position).normalized(), strength, delta, s, true)
				continue
		var a := Vector3.ZERO
		var b := Vector3.ZERO
		match act:
			Do.WIDE:
				# Out for balance, bent at the elbow, and held there: arms that go round and round look like a fit. The arm on the side he tips
				# to goes down and out, the other one up. Straight ahead or back one leads, one trails.
				var over := clampf(tilt.dot(out) * 7.0, -1.0, 1.0) if absf(tilt.dot(out)) > 0.03 else (0.55 if side == lower else -0.25)
				a = out * lerpf(0.75, 0.5, absf(over)) + Vector3.UP * (-over * (0.75 if over > 0.0 else 0.6) - 0.3) + going * (0.45 if over > 0.0 else -0.35)
				b = a * 0.75 + Vector3.UP * (0.05 if over > 0.0 else 0.4) + going * (0.3 if over > 0.0 else -0.1)
			Do.THROWN:
				a = out * 0.75 + Vector3.UP * 0.8 - going * 0.3
				b = out * 0.3 + Vector3.UP
			Do.FLOOR:
				a = going * 0.75 + Vector3.DOWN * 0.7 + out * 0.4
				b = going * 0.35 + Vector3.DOWN
			Do.WOUND:
				var at := (body.by_name[wound] as PhysicalBone3D).global_transform * wound_at
				b = at - fore.global_position
				# The elbow goes out so that the hand can come in.
				a = (at - upper.global_position).normalized() * 0.7 + out * 0.5 + Vector3.DOWN * 0.35
			Do.PROP:
				a = prop + Vector3.UP * 0.1 - upper.global_position
				b = prop - fore.global_position
			_:
				continue
		_pull(upper, a.normalized(), strength, delta, s)
		if not body.gone.has(side + "ForeArm"):
			_pull(fore, b.normalized(), strength, delta, s)

## Predict a single contact plane in the direction the chest is accelerating towards.
func _probe(body: EnemyPhysical, chest: Vector3, v: Vector3) -> void:
	if age < _probe_at:
		return
	_probe_at = age + PROBE_PERIOD
	var gravity := float(ProjectSettings.get_setting("physics/3d/default_gravity")) * body.cfg.ragdoll_gravity
	var path := v + Vector3.DOWN * (0.5 * gravity * LOOK_AHEAD)
	if path.is_zero_approx():
		_normal = Vector3.ZERO
		return
	var hit := body._ray(chest, path.normalized(), ARM_REACH + minf(path.length() * LOOK_AHEAD, ARM_REACH))
	_normal = hit.get("normal", Vector3.ZERO)
	_surface = hit.get("position", Vector3.ZERO)

## Place the palm ahead of the tipping torso. Only the motion parallel to the plane moves the contact point.
static func brace_reach(normal: Vector3, gap: float, v: Vector3, lean: Vector3, out: Vector3) -> Vector3:
	var closing := -normal.dot(v)
	if normal.y < -0.5 or closing <= 0.0 or gap <= 0.0 or gap > ARM_REACH + closing * LOOK_AHEAD:
		return Vector3.ZERO
	var lead := (lean * 0.5 + v * minf(LOOK_AHEAD, gap / closing)).slide(normal).limit_length(ARM_REACH * 0.5)
	return (lead + out.slide(normal) * 0.08 - normal * gap).limit_length(ARM_REACH)

static func brace_spin(current: Vector3, target: Vector3, strength: float, delta: float, s: float) -> Vector3:
	return current.move_toward(target, BRACE_ACCEL * delta * s * s * strength)

static func _pull(pb: PhysicalBone3D, want: Vector3, strength: float, delta: float, s: float, bracing := false) -> void:
	var now := pb.global_basis.y.normalized()
	var axis := now.cross(want)
	var angle := now.angle_to(want)
	if angle < 0.03 or axis.length_squared() < 1e-6:
		return
	var spin := axis.normalized() * minf(angle * GAIN, TURN) * s
	if bracing:
		pb.angular_velocity = brace_spin(pb.angular_velocity, spin, strength, delta, s)
		return
	pb.angular_velocity = pb.angular_velocity.lerp(spin, clampf(delta * 26.0 * strength, 0.0, 1.0))
