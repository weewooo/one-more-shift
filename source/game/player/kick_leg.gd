class_name KickLeg
extends Node3D
## First-person legs. The kicking boot extends for a kick (anticipation, chamber, strike with overshoot, recoil); while
## sliding (and briefly after a hard landing) both legs show, boots forward at the bottom of the frame, and blend out when standing.
## Look and pose values: game/data/default_fp_legs.tres (FpLegsTuning). Geometry: FpLegs.
const KICK_LEN := 0.38
const TUNING := "res://game/data/default_fp_legs.tres"
var since_kick := 99.0   ## s since the last kick (RevolverView reads it for the body counter-motion)
var sliding := false
var locomotion: Locomotion
var tuning: FpLegsTuning
var off: Node3D          ## second leg, only visible during slides / landings
var _slide := 0.0
var _landing := 0.0
var _clock := 0.0
var _contact := false
@onready var _settings := get_node_or_null("/root/GameSettings")

func motion_scale() -> float:
	return float(_settings.get_value(&"motion_scale")) if _settings else 1.0

func interrupt() -> void:
	since_kick = KICK_LEN
	sliding = false
	_slide = 0.0
	_landing = 0.0
	visible = false

func land(speed: float) -> void:
	_landing = clampf((speed - 6.0) / 10.0, 0.0, 1.0) * motion_scale()

func _ready() -> void:
	visible = false
	tuning = _t()
	scale = Vector3.ONE * _t().scale
	FpLegs.build(self, _t().fill)
	off = Node3D.new()
	off.visible = false
	add_child(off)
	FpLegs.build(off, _t().fill)

func _process(dt: float) -> void:
	_landing = move_toward(_landing, 0.0, dt * 3.5)
	since_kick += dt
	if locomotion != null:
		sliding = locomotion.is_sliding()
		if sliding:
			var body := locomotion.get_parent() as CharacterBody3D
			_clock += dt * MovementMath.hspeed(body.get_real_velocity()) / locomotion.tuning.sprint_speed
	_slide = move_toward(_slide, 1.0 if sliding else 0.0, dt * _t().slide_blend)
	visible = since_kick < KICK_LEN or _slide > 0 or _landing > 0
	if visible:
		_pose()

static func _rad(v: Vector3) -> Vector3:
	return Vector3(deg_to_rad(v.x), deg_to_rad(v.y), deg_to_rad(v.z))

func _pose() -> void:
	var extension := maxf(_slide, _landing * 0.85)
	var reach := ViewChoreo.smooth(0.0, 1.0, extension)
	var hidden_rot := Vector3(12.0 + _landing * 12.0, 5.0, 12.0)
	var rest := _t().rest_hidden.lerp(_t().slide_main, reach)
	var tilt := hidden_rot.lerp(_t().slide_rot_main, reach)
	var vibe := _t().slide_vibe * _slide * motion_scale()
	if sliding and locomotion != null:
		tilt.z += rad_to_deg(locomotion.roll_target) * reach * motion_scale()
	rest += Vector3(sin(_clock * 53.0), sin(_clock * 71.0 + 1.0), 0.0) * vibe
	if since_kick >= KICK_LEN:
		position = rest
		rotation = _rad(tilt)
		_pose_off(extension, vibe)
		return
	_kick_pose(since_kick)
	# Blend into the moving slide pose even when the slide starts or ends mid-kick.
	var strike := ViewChoreo.smooth(0.0, 0.09, since_kick) * (1.0 - ViewChoreo.smooth(0.19, KICK_LEN, since_kick))
	var blend := 1.0 - strike
	position = position.lerp(rest, blend)
	rotation = rotation.lerp(_rad(tilt), blend)
	_pose_off(extension, vibe)

## Second leg (camera space): a little behind and apart from the kicking one, arriving slightly later.
func _pose_off(extension: float, vibe: float) -> void:
	var a := ViewChoreo.smooth(0.12, 1.0, extension)
	off.visible = a > 0.01
	if not off.visible:
		return
	var cam_pos := _t().rest_hidden.lerp(_t().slide_off, a)
	cam_pos += Vector3(sin(_clock * 61.0 + 2.0), sin(_clock * 47.0), 0.0) * vibe
	var cam_rot := _rad(Vector3(12.0, 5.0, 12.0).lerp(_t().slide_rot_off, a))
	var cam_t := Transform3D(Basis.from_euler(cam_rot), cam_pos)
	# `off` is a child of this node (scaled, posed): express the camera-space target in that local space.
	var local := Transform3D(Basis.from_euler(rotation) * Basis.from_scale(scale), position).affine_inverse() * cam_t
	off.transform = Transform3D(local.basis.orthonormalized(), local.origin) 

## Kick with weight: a short pull-back (anticipation), the knee chambers (boot rises close to the body, sole tilted),
## the leg snaps out past full extension arcing in from the left (overshoot), holds a beat and drops away
## (ViewChoreo.kick_leg owns the timing).
func _kick_pose(t: float) -> void:
	var e := ViewChoreo.kick_leg(t).x
	var start := _t().kick_start
	var chamber := _t().kick_chamber
	var strike := _t().kick_strike
	var r0 := Vector3(-10.0, -8.0, 0.0)
	var rc := Vector3(-38.0, -6.0, 4.0)
	var rs := Vector3(13.0, -7.0, 5.0)
	var p: Vector3
	var r: Vector3
	var sweep := 0.0
	if e < 0.25:
		var a := clampf(e / 0.25, 0.0, 1.0)
		p = start.lerp(chamber, a)
		r = r0.lerp(rc, a)
		sweep = a
	else:
		var b := (e - 0.25) / 0.75
		# Ease the overshoot into the ankle limit instead of extrapolating past 40 degrees.
		if b > 1.0:
			b = 1.0 + (b - 1.0) / (1.0 + (b - 1.0) * 10.0)
		p = chamber + (strike - chamber) * b
		r = rc + (rs - rc) * b
		sweep = 1.0 - clampf(b, 0.0, 1.0)
		r.x += _t().toe_flex * clampf(b, 0.0, 1.0)
	if _contact:
		# The sole yields on impact and springs back. A miss follows through.
		var compression := ViewChoreo.smooth(0.10, 0.135, t) * (1.0 - ViewChoreo.smooth(0.135, 0.20, t))
		p.z += compression * 0.055
		r.x -= compression * 8.0
	p.x -= _t().side_sweep * (1.0 + sweep)
	r.y -= 16.0 * sweep
	# anticipation: the boot tucks back and the toe dips just before the chamber
	var pull := sin(PI * clampf(t / _t().anticipation_time, 0.0, 1.0))
	p += Vector3(0.0, 0.0, _t().anticipation) * pull
	r.x -= 12.0 * pull
	var drop := ViewChoreo.smooth(0.18, 0.36, t)
	p += Vector3(-0.05, -0.5, 0.2) * drop
	position = p
	rotation = _rad(r)

func contact() -> void:
	_contact = true
	since_kick = maxf(since_kick, 0.06)
	_pose()

func play() -> void:
	_contact = false
	since_kick = 0.0
	visible = true
	_pose()

func _t() -> FpLegsTuning:
	if tuning == null:
		tuning = load(TUNING) as FpLegsTuning
	return tuning
