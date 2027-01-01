class_name AimAssist
extends Node
## Aim assist. Mouse: setting aim_assist (default off). Gamepad (last look input from the right stick, rig.pad_look): setting
## aim_assist_pad (default on), wider cones and an extra rotation-magnetism term that follows a moving target while the
## player is steering. Strength: aim_assist_strength 0..1 (default 0.35). Subtle by design:
## 1. friction: mouse sensitivity drops while the crosshair is over or just beside an enemy hitbox,
## 2. magnetism: a slow pull toward the hitbox centre, only inside a small cone. Never snaps, never moves the view faster than a few deg/s.
## Targets are Hitbox nodes in group "aim_target" (dummies and later enemies add their hitboxes to it).

const GROUP := &"aim_target"
const FRICTION_CONE_DEG := 2.0   ## angular distance outside the hitbox edge where friction fades to nothing
const MAGNET_CONE_DEG := 2.5     ## angle to the hitbox centre inside which the pull acts
const MAGNET_RATE_DEG := 5.0     ## deg/s at strength 1 right at the centre line (fades to 0 at the cone edge)
const MIN_SENS := 0.35           ## friction never slows the mouse below this fraction
const PITCH_LIMIT := deg_to_rad(89.0)
const PAD_FRICTION_CONE_DEG := 4.5   ## gamepad: slowdown zone around the hitbox edge
const PAD_MAGNET_CONE_DEG := 5.0
const PAD_MAGNET_RATE_DEG := 8.0
const PAD_MIN_SENS := 0.45
const PAD_TRACK := 0.55              ## gamepad: fraction of a moving target's angular velocity the view follows (at strength 1)
const PAD_TRACK_MAX_DEG := 45.0      ## deg/s cap of that follow

var rig: Node3D   # the CameraRig (untyped here: avoids a script cycle); needs yaw, pitch, camera
var sens_scale := 1.0            ## read by the rig's mouse look
var _pull_dir := Vector2.ZERO    ## unit (yaw, pitch) direction toward the target, radians space
var _pull_rate := 0.0            ## rad/s
var _pull_left := 0.0            ## rad still to travel (never overshoots the centre)
var _track := Vector2.ZERO       ## rad/s (yaw, pitch) follow of a moving target (gamepad only)
var _track_id := 0
var _track_dir := Vector2.ZERO   ## last (yaw, pitch) of the tracked target

static func friction_scale(err_deg: float, strength: float, pad := false) -> float:
	var f := clampf(1.0 - err_deg / (PAD_FRICTION_CONE_DEG if pad else FRICTION_CONE_DEG), 0.0, 1.0)
	return maxf(PAD_MIN_SENS if pad else MIN_SENS, 1.0 - 0.9 * clampf(strength, 0.0, 1.0) * f)

static func pull_rate_deg(center_deg: float, strength: float, pad := false) -> float:
	var f := clampf(1.0 - center_deg / (PAD_MAGNET_CONE_DEG if pad else MAGNET_CONE_DEG), 0.0, 1.0)
	return (PAD_MAGNET_RATE_DEG if pad else MAGNET_RATE_DEG) * clampf(strength, 0.0, 1.0) * f

## Gamepad rotation magnetism: follow `ang_vel` (rad/s, the target's angular motion seen from the eye) by PAD_TRACK x strength,
## capped. Only while the player is steering (stick held), so it never aims on its own. Pure.
static func track_rate(ang_vel: Vector2, strength: float, steering: bool) -> Vector2:
	if not steering:
		return Vector2.ZERO
	return (ang_vel * PAD_TRACK * clampf(strength, 0.0, 1.0)).limit_length(deg_to_rad(PAD_TRACK_MAX_DEG))

## Settings are read through the /root node so this script also compiles in the headless unit runner (no autoload globals there).
func _setting(key: StringName) -> Variant:
	var gs := get_node_or_null("/root/GameSettings")
	return gs.call("get_value", key) if gs != null else null

func _pad() -> bool:
	return rig != null and bool(rig.get("pad_look"))

## Mouse uses aim_assist (off by default); the gamepad uses aim_assist_pad (on by default, true when the key is missing).
func _enabled() -> bool:
	if _pad():
		var v: Variant = _setting(&"aim_assist_pad")
		return true if v == null else v == true
	return _setting(&"aim_assist") == true

func _strength() -> float:
	var v: Variant = _setting(&"aim_assist_strength")
	return clampf(float(v), 0.0, 1.0) if v != null else 0.35

## Rough angular radius of a hitbox: sphere radius, or half the capsule height (covers a standing body).
static func _extent(hb: Hitbox) -> float:
	for c in hb.get_children():
		if c is CollisionShape3D and c.shape != null:
			if c.shape is SphereShape3D:
				return c.shape.radius
			if c.shape is CapsuleShape3D:
				return c.shape.height * 0.5
	return 0.3

static func _yaw_pitch(dir: Vector3) -> Vector2:
	return Vector2(atan2(-dir.x, -dir.z), asin(clampf(dir.y, -1.0, 1.0)))

func reset() -> void:
	sens_scale = 1.0
	_pull_left = 0.0
	_track = Vector2.ZERO
	_track_id = 0

func _physics_process(dt: float) -> void:
	sens_scale = 1.0
	_pull_rate = 0.0
	_pull_left = 0.0
	_track = Vector2.ZERO
	if rig == null or not _enabled() or not rig.camera.is_inside_tree():
		_track_id = 0
		return
	var pad := _pad()
	if pad and not rig.get("pad_steering"):
		_track_id = 0
		return
	var cone := PAD_FRICTION_CONE_DEG if pad else FRICTION_CONE_DEG
	var strength := _strength()
	var cam: Camera3D = rig.camera
	var origin := cam.global_position
	var fwd := -cam.global_basis.z
	var space := cam.get_world_3d().direct_space_state
	var best_err := 1e9
	var best_center := 0.0
	var best_dir := Vector3.ZERO
	var best_id := 0
	for n in get_tree().get_nodes_in_group(GROUP):
		var hb := n as Hitbox
		if hb == null or hb.collision_layer == 0 or not hb.is_inside_tree():
			continue
		var to := hb.global_position - origin
		var dist := to.length()
		if dist < 0.5 or dist > 80.0:
			continue
		var ang := rad_to_deg(fwd.angle_to(to))
		var err := maxf(0.0, ang - rad_to_deg(asin(clampf(_extent(hb) / dist, 0.0, 1.0))))
		if err >= best_err or err > cone:
			continue
		var q := PhysicsRayQueryParameters3D.create(origin, hb.global_position, 0b11)
		q.collide_with_areas = true
		var hit := BulletRay.cast(space, q)
		if hit.is_empty() or hit["collider"] != hb:
			continue
		best_err = err
		best_center = ang
		best_dir = to / dist
		best_id = hb.get_instance_id()
	if best_err > cone:
		_track_id = 0
		return
	sens_scale = friction_scale(best_err, strength, pad)
	var t_dir := _yaw_pitch(best_dir)
	if pad and dt > 0.0:
		if best_id == _track_id:
			var ang_vel := Vector2(angle_difference(_track_dir.x, t_dir.x), t_dir.y - _track_dir.y) / dt
			_track = track_rate(ang_vel, strength, true)
		_track_id = best_id
		_track_dir = t_dir
	var rate := pull_rate_deg(best_center, strength, pad)
	if rate <= 0.0:
		return
	# yaw/pitch of the target direction relative to the current look
	var d := Vector2(angle_difference(rig.yaw, t_dir.x), t_dir.y - rig.pitch)
	if d.length() < 0.00005:
		return
	_pull_left = d.length()
	_pull_dir = d / _pull_left
	_pull_rate = deg_to_rad(rate)

## Called by the rig every rendered frame: moves yaw/pitch a fraction toward the target (only within the magnet cone) and,
## on the gamepad, along with a moving target.
func apply_pull(delta: float) -> void:
	if _track != Vector2.ZERO:
		rig.yaw += _track.x * delta
		rig.pitch = clampf(rig.pitch + _track.y * delta, -PITCH_LIMIT, PITCH_LIMIT)
	if _pull_rate <= 0.0 or _pull_left <= 0.0:
		return
	var step := minf(_pull_rate * delta, _pull_left)
	_pull_left -= step
	rig.yaw += _pull_dir.x * step
	rig.pitch = clampf(rig.pitch + _pull_dir.y * step, -PITCH_LIMIT, PITCH_LIMIT)
