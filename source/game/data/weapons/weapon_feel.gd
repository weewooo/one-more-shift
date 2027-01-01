class_name WeaponFeel
extends Resource
## Per-weapon shot feel (WFEEL): viewmodel snap, camera punch, body jolt. Visual only except cam_snap_* (that part moves the
## camera and with it the shot ray, like the WeaponDef recoil, and always returns to the original aim point by itself).
## Every random-looking sign/size comes from shot_noise(n, salt): the same shot index always gives the same kick.

@export_group("Viewmodel snap")
@export var snap_back := 0.03        ## m the gun comes back toward the eye at the peak
@export var snap_up := 0.006         ## m the gun lifts
@export var snap_side := 0.002       ## m +- sideways
@export var snap_pitch := 6.0        ## deg muzzle rise
@export var snap_yaw := 1.0          ## deg +- yaw
@export var snap_roll := 3.0         ## deg roll (mostly toward the ejection side, sometimes the other way)
@export var snap_rise := 0.018       ## s from the shot to the peak (position; rotation peaks 1.5x later)
@export var snap_recover := 0.12     ## s from the peak back to rest (~3 % left)
@export_range(0.0, 0.5) var snap_wobble := 0.1  ## small undershoot after the return (fraction of the peak)
@export var snap_stack := 1.5        ## sustained fire: the summed kick stays below this many single kicks (soft clamp)
@export_range(0.0, 1.0) var snap_ads := 0.45    ## kick scale while aimed
@export_range(0.0, 1.0) var ads_roll := 0.5     ## share of the roll kept while aimed (rolls about the sight line, sight stays centred)
@export_range(0.0, 1.0) var ads_show := 0.3     ## share of lift and muzzle rise left while aimed. The gun turns about the sight, automatic guns stay within ~1 % of the picture
@export var snap_hold := 0.0         ## s the gun stands at the peak before it comes back
@export var body_jolt := 0.004       ## m model-space jolt of the receiver (smg / ar)
@export_group("Weight")
@export var heave_back := 0.0        ## m of a slow push into the shoulder that follows the snap
@export var heave_pitch := 0.0       ## deg the whole gun rides up with it (negative = the muzzle sinks)
@export var heave_time := 0.12       ## s until the push is at its deepest
@export_group("Rhythm")
@export var rhythm: PackedFloat32Array = []    ## share of recoil_pitch of the n-th shot of a string, the last value stays (empty = even)
@export var side_path: PackedFloat32Array = [] ## deg sideways of the n-th shot, starts over at the end
@export_group("Hip fire")
## At the hip the view climbs with every shot and the gun rides along with it. A view that is back before the next shot only nods on the spot,
## then the gun seems to shake in the hand.
@export var hip_rhythm: PackedFloat32Array = [] ## `rhythm` at the hip (empty = the same)
@export var hip_recovery := 0.0      ## 1/s the view sinks while the shots go on, after the last one WeaponDef.recoil_recovery (0 = always that)
@export var hip_turn := 1.0          ## share of the turn of the gun in the hand (snap_pitch, yaw, roll) at the hip, the rest is up to the view
@export var hip_snap := 1.0          ## share of the camera punch below at the hip: it returns with every shot and does not climb
@export_group("Hit")
@export var hit_stop := 0.0          ## s the struck figure alone freezes (its LocalTime), full strength up close
@export_group("Handling")
@export var aim_time := 0.0          ## s until the sight is up (0 = default of the model)
@export var ready_time := 0.0        ## s after a swap until the gun fires. A press in between waits, it is never lost
@export_group("Camera punch")
@export var cam_snap_pitch := 0.5    ## deg peak of the fast aim snap (returns to the aim point within ~0.15 s)
@export var cam_snap_yaw := 0.0      ## deg +- of the fast snap
@export var cam_snap_freq := 5.0     ## Hz of the critically damped snap (peak after 1 / (2 pi f) s)
@export var cam_roll := 0.5          ## deg camera roll punch (visual only: rolls about the aim axis)
@export var cam_fov_ads := 0.5       ## FOV pop scale while aimed (WeaponDef.fov_punch is the hip value)
@export var cam_push := 0.0          ## m the eye is thrown back at once, it settles about six times slower
@export var flash_size := 1.0        ## muzzle flash in the hand, on top of the size of the model
@export var action_beat := 0.0       ## second beat: how hard pump or bolt move gun and view (0 = only the part itself)
@export var seed := 1

func rhythm_at(n: int, ads := true) -> float:
	var row := rhythm if ads or hip_rhythm.is_empty() else hip_rhythm
	return 1.0 if row.is_empty() else row[mini(n, row.size() - 1)]

func side_at(n: int) -> float:
	return 0.0 if side_path.is_empty() else side_path[n % side_path.size()]

## Slow push: 0 -> 1 at `peak` seconds, then it leaves just as calmly.
static func heave(t: float, peak: float) -> float:
	var u := maxf(t, 0.0) / maxf(peak, 0.001)
	return u * u * exp(2.0 * (1.0 - u))

## Shot envelope 0..1: fast ease-out rise to 1 at `rise`, `hold`, exponential return over `recover`, then a small undershoot.
static func envelope(t: float, rise: float, recover: float, wobble: float, hold := 0.0) -> float:
	if t <= 0.0:
		return 0.0
	if t < rise:
		var u := t / rise
		return 1.0 - (1.0 - u) * (1.0 - u)
	var s := maxf(0.0, t - rise - hold)
	var base := exp(-3.5 * s / recover)
	return base - wobble * sin(PI * clampf(s / (1.6 * recover), 0.0, 1.0)) * (1.0 - base)

## Deterministic noise in -1..1 for shot `n` (salt picks the channel).
func shot_noise(n: int, salt: int) -> float:
	var x := sin(float(n * 7919 + salt * 104729 + seed * 13) * 12.9898) * 43758.5453
	return (x - floorf(x)) * 2.0 - 1.0

## Roll sign of shot n: mostly +1 (toward the ejection side), about one shot in four the other way.
func roll_sign(n: int) -> float:
	return -1.0 if shot_noise(n, 5) < -0.5 else 1.0

## Peak kick of shot n (unscaled): [position (m), rotation (deg pitch, yaw, roll)].
func shot_kick(n: int) -> Array[Vector3]:
	return [Vector3(snap_side * shot_noise(n, 1), snap_up, snap_back),
		Vector3(snap_pitch * (0.85 + 0.15 * shot_noise(n, 2)), snap_yaw * shot_noise(n, 3), snap_roll * roll_sign(n) * (0.7 + 0.3 * absf(shot_noise(n, 4))))]
