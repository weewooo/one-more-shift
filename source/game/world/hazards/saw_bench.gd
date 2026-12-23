class_name SawBenchHazard
extends TrapHazard
## Table saw without its guard (environment:saw_bench), 2.5 x 1.5 m. Drags the body over the blade and throws the halves out.

const BLADE := Vector3(0, 0.95, 0)
const DRAG := 0.17
var blade: Node3D
var _spin := 26.0
var _loop: AudioStreamPlayer3D
var _chips := 0.0
var _drag := 0.0
var _victim: WeakRef
var _info := {}

func _init() -> void:
	hazard_type = "saw_bench"
	label = "SAW"
	cooldown = 1.8
	kill_zone_size = Vector3(2.4, 1.6, 1.7)
	kill_zone_offset = Vector3(0, 1.2, 0.2)

func _build() -> void:
	super._build()
	blade = piece("Blade")
	add_box_shape(Vector3(2.45, 0.83, 1.4), Vector3(0, 0.415, 0))
	add_box_shape(Vector3(0.12, 0.6, 1.1), Vector3(0, 1.1, 0))
	add_box_shape(Vector3(1.95, 0.65, 0.1), Vector3(0, 1.12, -0.64))
	_loop = HazardKit.loop_player(self, "hazard_fan_loop", -10.0, 4.0)

func _on_kill(target: Node, info: Dictionary) -> void:
	enter(Phase.COOLDOWN)
	_drag = DRAG
	_victim = weakref(target)
	_info = info
	HazardKit.sfx(self, to_global(BLADE), "hazard_fan_chop", -4.0)
	HazardKit.noise(get_tree(), to_global(BLADE), 16.0)

## The teeth pull the body over the table first, then cut and throw it out.
func _cut(target: Node) -> void:
	_spin = 7.0
	_chips = 0.5
	var p := to_global(BLADE + Vector3(0, 0.3, 0.1))
	HazardKit.sfx(self, p, "hazard_fan_chop", 2.0)
	HazardKit.machine_gore(target, _info, "fan", p)
	for b in HazardKit.bodies_of(target):
		b.linear_velocity *= 0.1
	HazardKit.push(target, global_basis * Vector3(randf_range(-1.5, 1.5), 3.6, 3.0), 9.0)

func _tick(dt: float) -> void:
	if _drag > 0.0:
		_drag -= dt
		var target := _victim.get_ref() as Node3D
		if target == null or not target.is_inside_tree():
			_drag = 0.0
		elif _drag <= 0.0:
			_cut(target)
		else:
			var goal := to_global(BLADE + Vector3(0, 0.55, 0.1))
			for b in HazardKit.bodies_of(target):
				b.linear_velocity = (goal - Launch.point_of(target)).limit_length(1.0) * 9.0
	if _chips > 0.0:
		var before := _chips
		_chips -= dt
		if int(before * 10.0) != int(_chips * 10.0):
			spark(to_global(BLADE + Vector3(0, 0.35, 0.3)), global_basis * Vector3(0, 0.7, 1), 0.7)

func _animate(dt: float) -> void:
	var want := 26.0 if active and phase == Phase.READY else 6.0 * float(active)
	_spin = move_toward(_spin, want, dt * 22.0)
	if blade:
		blade.rotate_x(_spin * dt)
	if _loop:
		_loop.pitch_scale = clampf(0.6 + _spin / 26.0, 0.6, 1.6)
		_loop.stream_paused = not active
	set_glow(&"emit_red", 0.6 if phase == Phase.READY else 0.05)
