class_name RecoilSnap
extends RefCounted
## Viewmodel shot snap (WFEEL): every shot adds a deterministic kick (WeaponFeel.shot_kick) that follows WeaponFeel.envelope:
## a fast snap back / up, return within snap_recover, small undershoot. Overlapping shots of automatic fire are summed and
## soft-clamped to snap_stack single kicks, so a held trigger reads as a steady buzz instead of winding up. Pure, no nodes.

const MAX_SHOTS := 6
const ROT_RISE := 1.5      ## rotation peaks this much later than the position (muzzle rise follows the push)
const ROT_RECOVER := 1.15
## Held trigger at the hip. Single kicks are made for one shot; ten a second swing a long gun up and all the way down again each time and
## the whole gun shakes. From the second shot of a string on a gun swings no further than the Midge (the owner's reference), the
## turns less the further its muzzle reaches out. A share of what is cut off stays in the gun: pushed back and up until the trigger lets go.
const STRING_GAP := Vector2(0.125, 0.17)   ## s between two shots: below x a full string, above y single shots
const STRING_IN: Array[float] = [0.0, 0.6, 0.85, 1.0]   ## share for the n-th shot, the first keeps its whole blow
const SWING_POS := Vector3(0.012, 0.008, 0.045)
const SWING_ROT := Vector3(5.6, 3.5, 4.0)
const SWING_REACH := 0.23                  ## m from the hand to the muzzle these turns belong to
const HELD_POS := Vector3(0.0, 0.4, 0.7)
const HELD_ROT := Vector3(0.35, 0.0, 0.0)
const HELD_IN := 22.0                      ## 1/s
const HELD_OUT := 14.0                     ## 1/s, back at rest about a fifth of a second after the last shot

var feel: WeaponFeel
var shots := 0                       ## shots fired through this snap (pattern index, never reset)
var _age: Array[float] = []
var _pos: Array[Vector3] = []
var _rot: Array[Vector3] = []
var _scale: Array[float] = []
var pos := Vector3.ZERO              ## current offset (m): x side, y up, z back toward the eye
var rot := Vector3.ZERO              ## current rotation (deg): pitch up, yaw, roll
var heave_pos := Vector3.ZERO        ## slow push of the whole gun after the snap (WeaponFeel "Weight")
var heave_rot := Vector3.ZERO
var reach := SWING_REACH             ## m from the hand to the muzzle of this gun
var hip := 1.0                       ## 1 at the hip, 0 aimed: aiming has its own rules (snap_ads, ads_show)
var held := 0.0                      ## 0..1 the gun is kept back by a held trigger
var _since := 99.0
var _gap := 99.0
var _string := 0
var _hold := 0.0

func _init(f: WeaponFeel = null) -> void:
	feel = f if f != null else WeaponFeel.new()

## `scale`: 1 at the hip, WeaponFeel.snap_ads when aimed (callers blend).
func fire(scale: float) -> void:
	var k := feel.shot_kick(shots)
	shots += 1
	var fast := 1.0 - smoothstep(STRING_GAP.x, STRING_GAP.y, _since)
	_string = _string + 1 if fast > 0.0 else 0
	_gap = _since
	_since = 0.0
	_hold = fast * STRING_IN[mini(_string, STRING_IN.size() - 1)]
	var cut := _hold * hip
	_age.append(0.0)
	_pos.append(k[0] * scale * Vector3.ONE.lerp(_share(_one_pos(), SWING_POS), cut))
	var most := Vector3.ONE * lerpf(1.0, feel.hip_turn, hip)
	_rot.append(k[1] * scale * most.lerp(_share(_one_rot(), _swing_rot()).min(most), cut))
	_scale.append(scale)
	if _age.size() > MAX_SHOTS:
		_age.pop_front()
		_pos.pop_front()
		_rot.pop_front()
		_scale.pop_front()

func step(dt: float) -> void:
	var f := feel
	var p := Vector3.ZERO
	var r := Vector3.ZERO
	var i := 0
	var lean := 0.0
	var life := (f.snap_rise * ROT_RISE + f.snap_recover * ROT_RECOVER) * 2.5 + f.snap_hold
	if f.heave_back != 0.0 or f.heave_pitch != 0.0:
		life = maxf(life, f.heave_time * 5.0)
	while i < _age.size():
		_age[i] += dt
		var a := _age[i]
		if a > life:
			_age.remove_at(i)
			_pos.remove_at(i)
			_rot.remove_at(i)
			_scale.remove_at(i)
			continue
		# A short rise can fall entirely between two rendered frames. Show that peak once,
		# then return to the real elapsed time so a low frame rate never extends recovery.
		var pt := f.snap_rise if a - dt < f.snap_rise and a >= f.snap_rise else a
		var turn := f.snap_rise * ROT_RISE
		var rt := turn if a - dt < turn and a >= turn else a
		p += _pos[i] * WeaponFeel.envelope(pt, f.snap_rise, f.snap_recover, f.snap_wobble, f.snap_hold)
		r += _rot[i] * WeaponFeel.envelope(rt, turn, f.snap_recover * ROT_RECOVER, f.snap_wobble, f.snap_hold)
		lean += _scale[i] * WeaponFeel.heave(a, f.heave_time)
		i += 1
	var one_p := _one_pos()
	var one_r := _one_rot()
	pos = _soft(p, one_p, one_p * f.snap_stack)
	rot = _soft(r, one_r, one_r * f.snap_stack)
	_since += dt
	var firing := _since < _gap * 1.15 + minf(dt, 0.02)
	held = lerpf(held, _hold * hip if firing else 0.0, 1.0 - exp(-(HELD_IN if firing else HELD_OUT) * dt))
	if not firing and held < 0.001:
		held = 0.0
	var left_p := (one_p - SWING_POS).max(Vector3.ZERO) * HELD_POS
	if f.heave_back != 0.0:
		left_p.z = 0.0      # this gun leans back by itself
	pos += left_p * held
	rot += (one_r - _swing_rot()).max(Vector3.ZERO) * HELD_ROT * held
	lean = minf(lean, f.snap_stack + 0.5)
	heave_pos = Vector3(0.0, 0.0, f.heave_back) * lean
	heave_rot = Vector3(f.heave_pitch, 0.0, 0.0) * lean

## Holstering drops pending impulses without restarting the deterministic shot sequence.
func clear() -> void:
	_age.clear()
	_pos.clear()
	_rot.clear()
	_scale.clear()
	pos = Vector3.ZERO
	rot = Vector3.ZERO
	heave_pos = Vector3.ZERO
	heave_rot = Vector3.ZERO
	held = 0.0
	_since = 99.0
	_string = 0

func settled() -> bool:
	return _age.is_empty() and held == 0.0

## One single kick at its largest.
func _one_pos() -> Vector3:
	return Vector3(feel.snap_side, feel.snap_up, feel.snap_back)

func _one_rot() -> Vector3:
	return Vector3(feel.snap_pitch * 1.15, feel.snap_yaw, feel.snap_roll)

func _swing_rot() -> Vector3:
	return SWING_ROT * minf(1.0, SWING_REACH / maxf(reach, 0.01))

## What is left of a kick so that it stays within `most`, per axis.
static func _share(one: Vector3, most: Vector3) -> Vector3:
	var o := Vector3.ONE
	for i in 3:
		if one[i] > most[i]:
			o[i] = most[i] / one[i]
	return o

## Per-axis soft clamp: unchanged up to one single kick (`one`), then eases toward `lim` and never passes it.
static func _soft(v: Vector3, one: Vector3, lim: Vector3) -> Vector3:
	var o := v
	for i in 3:
		var a := absf(v[i])
		var room := lim[i] - one[i]
		if a > one[i] and room > 0.00001:
			o[i] = signf(v[i]) * (one[i] + room * tanh((a - one[i]) / room))
		elif a > lim[i]:
			o[i] = signf(v[i]) * lim[i]
	return o
