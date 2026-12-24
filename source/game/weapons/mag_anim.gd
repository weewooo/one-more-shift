class_name MagAnim
extends ViewAnim
## SMG / AR: the magazine follows the keys of ReloadMoves, the support hand holds on to it (first_person_arms.gd).
## The gun body also jolts per shot.

var shot_back := 0.004      ## model-space metres of the per-shot jolt
const CHARGE_TRAVEL := 0.050

var handle: Node3D
var _handle_z := 0.0
var _trigger: Node3D
var _trigger_z := 0.0
var _home := Vector3.ZERO
var _shake := 0.0
var _cycle_t := 99.0
var _carrier := 0.0
var _charge := 0.0
var mag: MeshInstance3D = null       ## the magazine in the well / hand
var _style := &""
var _seat := Transform3D.IDENTITY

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
	handle = part("ChargingHandle")
	_trigger = part("Trigger")
	if handle:
		_handle_z = handle.position.z
	if _trigger:
		_trigger_z = _trigger.position.z
	mag = root.find_child("Magazine", true, false) as MeshInstance3D
	if mag != null:
		_seat = mag.transform

func on_fire() -> void:
	_cycle_t = 0.0
	_shake = 1.0

## 0..1 charging handle racked (the view rocks the gun with it).
func charge_amount() -> float:
	return _charge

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
	_charge = moves.pull_at(elapsed) if reloading and moves != null else 0.0
	root.position = _home + off
	if handle:
		var travel := 0.016 if compact else 0.024
		handle.position.z = _handle_z + maxf(CHARGE_TRAVEL * _charge, travel * _carrier)
	if _trigger:
		_trigger.position.z = _trigger_z + 0.003 * _shake
	if mag == null:
		return
	mag.transform = _seat
	mag.visible = true
	if reloading and moves != null:
		moves.carry(mag, _seat, mag.get_aabb().get_center(), unit, elapsed)
		mag.visible = moves.mag_shown(elapsed) and (hand_free or moves.mag_at(elapsed).origin.is_zero_approx())

func body_offset() -> Vector3:
	return root.position - _home
