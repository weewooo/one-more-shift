class_name MagAnim
extends ViewAnim
## SMG / AR: the authored magazine leaves the well, rides in the support hand, drops and seats again.
## The gun body also jolts per shot, dips when the magazine is pulled and shifts back with the charging handle.

var shot_back := 0.004      ## model-space metres of the per-shot jolt
const MAG_OUT_DIP := -0.006
const MAG_IN_POP := 0.007
const CHARGE_BACK := 0.012
const MAG_FALL := 0.55        ## s the dropped magazine stays visible
const GRAVITY := 9.0

var handle: Node3D
var _handle_z := 0.0
var _trigger: Node3D
var _trigger_z := 0.0
var _home := Vector3.ZERO
var _shake := 0.0
var _cycle_t := 99.0
var _carrier := 0.0
var _plan: Array[float] = []
var _charge := 0.0
var _t := -1.0
var mag: MeshInstance3D = null       ## the magazine in the well / hand
var spent: MeshInstance3D = null     ## the old magazine falling away
var _style := &""
var grab := Vector3(0, -0.07, -0.16)  ## model-space point the support hand takes the magazine at
var _grab := Transform3D.IDENTITY    ## hand -> magazine at the moment of the grab
var _have_grab := false
var _spent_vel := Vector3.ZERO
var _spent_age := 99.0
var _dropped := false

## The moving grip rides the recessed side slot of the original V2 receivers.
static func attach_handle(model: Node3D, anchor: Vector3) -> void:
	var body := model.find_child("Body", true, false) as MeshInstance3D
	if body == null or model.find_child("ChargingHandle", true, false) != null:
		return
	var knob := MeshInstance3D.new()
	knob.name = "ChargingHandle"
	var grip := CylinderMesh.new()
	grip.height = 0.024
	grip.top_radius = 0.008
	grip.bottom_radius = 0.009
	grip.radial_segments = 12
	grip.material = body.mesh.surface_get_material(1)
	knob.mesh = grip
	knob.position = anchor
	var stem := MeshInstance3D.new()
	var shaft := BoxMesh.new()
	shaft.size = Vector3(0.023, 0.010, 0.012)
	shaft.material = body.mesh.surface_get_material(0)
	stem.mesh = shaft
	stem.position.x = 0.011
	knob.add_child(stem)
	model.add_child(knob)

func _init(r: Node3D, interval: float, style := &"") -> void:
	root = r
	fire_interval = interval
	_home = root.position
	_style = style if style != &"" else StringName(r.name)
	if _style == &"smg":
		grab.z = -0.2
	handle = part("ChargingHandle")
	_trigger = part("Trigger")
	if handle:
		_handle_z = handle.position.z
	if _trigger:
		_trigger_z = _trigger.position.z
	mag = root.find_child("Magazine", true, false) as MeshInstance3D
	if mag == null:
		return
	spent = mag.duplicate() as MeshInstance3D
	spent.name = "SpentMagazine"
	spent.visible = false
	mag.get_parent().add_child(spent)

func on_fire() -> void:
	_cycle_t = 0.0
	_shake = 1.0

func begin_reload(_n: int, _mag_before: int, _total: float, times: Array[float]) -> void:
	_plan = times.duplicate()
	_have_grab = false
	_dropped = false

## 0..1 charging handle racked (the view rocks the gun with it).
func charge_amount() -> float:
	return _charge

## Reload choreography key times from the sound plan [mag_out, mag_in, (charge)].
## Returns [grab (mag leaves the well), drop (old mag released at the pouch), raise (fresh mag leaves the pouch), seat, charge or -1].
static func key_times(plan: Array) -> Array[float]:
	var a := float(plan[0])
	var b := float(plan[1])
	var span := b - a
	var drop := a + minf(0.24, span * 0.3)
	var raise := maxf(drop + 0.12, b - minf(0.5, span * 0.45))
	return [a, drop, raise, b, float(plan[2]) if plan.size() > 2 else -1.0]

func update(dt: float, _cock: float, reloading: bool, elapsed: float) -> void:
	var fired := _cycle_t == 0.0
	_cycle_t += dt * action_rate
	var phase := _cycle_t / maxf(fire_interval, 0.001)
	if fired and dt < 0.1:
		phase = minf(phase, 0.24)
	var compact := _style == &"smg"
	var peak := 0.24 if compact else 0.30
	_carrier = smooth(0.0, peak, phase) * (1.0 - smooth(peak + 0.07, 0.84, phase))
	_shake = 1.0 - smooth(0.14, 0.60, phase)
	var close := smooth(0.68, 0.81, phase) * (1.0 - smooth(0.81, 1.0, phase))
	var off := Vector3(0.0, 0.0, shot_back * (_shake - 0.23 * close))
	_charge = 0.0
	_t = elapsed if reloading else -1.0
	if reloading and _plan.size() >= 2:
		var k := key_times(_plan)
		var a := k[0]
		var b := k[3]
		var c := k[4]
		off.y += MAG_OUT_DIP * smooth(a, a + 0.06, elapsed) * (1.0 - smooth(a + 0.06, a + 0.3, elapsed))
		off.y += MAG_IN_POP * smooth(b - 0.04, b + 0.02, elapsed) * (1.0 - smooth(b + 0.02, b + 0.2, elapsed))
		if c > 0.0:
			_charge = smooth(c - 0.14, c - 0.02, elapsed) * (1.0 - smooth(c - 0.02, c + 0.12, elapsed))
			off.z += CHARGE_BACK * _charge
	root.position = _home + off
	if handle:
		var travel := 0.016 if compact else 0.024
		handle.position.z = _handle_z + maxf(0.050 * _charge, travel * _carrier)
	if _trigger:
		_trigger.position.z = _trigger_z + 0.003 * _shake
	if spent != null:
		if _spent_age < MAG_FALL:
			_spent_age += dt
			_spent_vel.y -= GRAVITY * dt
			spent.position += _spent_vel * dt
			spent.rotation += Vector3(2.5, 0.0, 1.2) * dt
			spent.visible = _spent_age < MAG_FALL
		else:
			spent.visible = false
	if not reloading and mag != null:
		mag.transform = Transform3D.IDENTITY
		mag.visible = true

## Model-space point on the magazine where the support hand holds it (the arms aim the glove at it).
func body_offset() -> Vector3:
	return root.position - _home

func grip_point() -> Vector3:
	return grab

## Follow the reload grip independently of the hook or mantle. A loose magazine is occluded
## while the other pose owns the support hand. Its transform still advances to the correct handoff.
func carry(hand: Transform3D, occupied := false) -> void:
	if mag == null or _t < 0.0 or _plan.size() < 2:
		return
	var k := key_times(_plan)
	var parent := mag.get_parent() as Node3D
	if not _have_grab and _t >= k[0]:
		# the palm closes round the magazine: remember where it sits relative to the glove
		_grab = hand.affine_inverse() * parent.global_transform
		_have_grab = true
	var carried := Transform3D.IDENTITY
	if _have_grab:
		carried = parent.global_transform.affine_inverse() * (hand * _grab)
	var t := _t
	if t < k[0]:
		mag.transform = Transform3D.IDENTITY
		mag.visible = true
	elif t < k[1]:
		mag.transform = _mix(Transform3D.IDENTITY, carried, smooth(k[0], k[0] + 0.14, t))
		mag.visible = not occupied
	elif t < k[2]:
		if not _dropped:
			_dropped = true
			if not occupied:
				spent.transform = mag.transform
				_spent_vel = Vector3(0.05, -0.25, 0.1)
				_spent_age = 0.0
				spent.visible = true
		mag.transform = carried
		mag.visible = not occupied and t > k[1] + 0.04
	elif t < k[3]:
		mag.visible = not occupied
		mag.transform = _mix(carried, Transform3D.IDENTITY, smooth(k[3] - 0.22, k[3], t))
	else:
		mag.transform = Transform3D.IDENTITY
		mag.visible = true

static func _mix(a: Transform3D, b: Transform3D, w: float) -> Transform3D:
	return Transform3D(a.basis.slerp(b.basis, w), a.origin.lerp(b.origin, w))
