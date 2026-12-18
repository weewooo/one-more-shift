class_name RecoilSnap
extends RefCounted
## Viewmodel shot snap (WFEEL): every shot adds a deterministic kick (WeaponFeel.shot_kick) that follows WeaponFeel.envelope:
## a fast snap back / up, return within snap_recover, small undershoot. Overlapping shots of automatic fire are summed and
## soft-clamped to snap_stack single kicks, so a held trigger reads as a steady buzz instead of winding up. Pure, no nodes.

const MAX_SHOTS := 6
const ROT_RISE := 1.5      ## rotation peaks this much later than the position (muzzle rise follows the push)
const ROT_RECOVER := 1.15

var feel: WeaponFeel
var shots := 0                       ## shots fired through this snap (pattern index, never reset)
var _age: Array[float] = []
var _pos: Array[Vector3] = []
var _rot: Array[Vector3] = []
var pos := Vector3.ZERO              ## current offset (m): x side, y up, z back toward the eye
var rot := Vector3.ZERO              ## current rotation (deg): pitch up, yaw, roll

func _init(f: WeaponFeel = null) -> void:
	feel = f if f != null else WeaponFeel.new()

## `scale`: 1 at the hip, WeaponFeel.snap_ads when aimed (callers blend).
func fire(scale: float) -> void:
	var k := feel.shot_kick(shots)
	shots += 1
	_age.append(0.0)
	_pos.append(k[0] * scale)
	_rot.append(k[1] * scale)
	if _age.size() > MAX_SHOTS:
		_age.pop_front()
		_pos.pop_front()
		_rot.pop_front()

func step(dt: float) -> void:
	var f := feel
	var p := Vector3.ZERO
	var r := Vector3.ZERO
	var i := 0
	while i < _age.size():
		_age[i] += dt
		var a := _age[i]
		if a > (f.snap_rise * ROT_RISE + f.snap_recover * ROT_RECOVER) * 2.5:
			_age.remove_at(i)
			_pos.remove_at(i)
			_rot.remove_at(i)
			continue
		# A short rise can fall entirely between two rendered frames. Show that peak once,
		# then return to the real elapsed time so a low frame rate never extends recovery.
		var pt := f.snap_rise if a - dt < f.snap_rise and a >= f.snap_rise else a
		var turn := f.snap_rise * ROT_RISE
		var rt := turn if a - dt < turn and a >= turn else a
		p += _pos[i] * WeaponFeel.envelope(pt, f.snap_rise, f.snap_recover, f.snap_wobble)
		r += _rot[i] * WeaponFeel.envelope(rt, turn, f.snap_recover * ROT_RECOVER, f.snap_wobble)
		i += 1
	var one_p := Vector3(f.snap_side, f.snap_up, f.snap_back)
	var one_r := Vector3(f.snap_pitch * 1.15, f.snap_yaw, f.snap_roll)
	pos = _soft(p, one_p, one_p * f.snap_stack)
	rot = _soft(r, one_r, one_r * f.snap_stack)

## Holstering drops pending impulses without restarting the deterministic shot sequence.
func clear() -> void:
	_age.clear()
	_pos.clear()
	_rot.clear()
	pos = Vector3.ZERO
	rot = Vector3.ZERO

func settled() -> bool:
	return _age.is_empty()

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
