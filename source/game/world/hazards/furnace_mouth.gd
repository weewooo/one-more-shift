class_name FurnaceMouthHazard
extends TrapHazard
## Open furnace (environment:furnace_mouth), 3 x 1.5 m. Swallows the body, belches fire and drops its gate until it is
## hot again. The gate is the state: up and glowing = armed.

const MOUTH := Vector3(0, 1.1, 0.55)
const LIFT := 1.28
var gate: Node3D
var _gate_shape: CollisionShape3D
var _light: OmniLight3D
var _loop: AudioStreamPlayer3D
var _open := 1.0
var _heat := 0.0
var _embers := 0.5

func _init() -> void:
	hazard_type = "furnace_mouth"
	label = "BURN"
	cooldown = 3.2
	kill_zone_size = Vector3(1.8, 1.7, 1.5)
	kill_zone_offset = Vector3(0, 1.1, 0.75)

func _build() -> void:
	super._build()
	gate = piece("Gate")
	add_box_shape(Vector3(3.0, 0.5, 1.46), Vector3(0, 0.25, 0))
	for s in [-1, 1]:
		add_box_shape(Vector3(0.55, 2.0, 1.2), Vector3(s * 1.12, 1.4, 0))
	add_box_shape(Vector3(2.8, 0.6, 1.24), Vector3(0, 2.2, 0))
	add_box_shape(Vector3(2.7, 2.1, 0.14), Vector3(0, 1.3, -0.62))
	_gate_shape = add_box_shape(Vector3(1.74, 1.0, 0.08), Vector3(0, 1.16, 0.64))
	_gate_shape.disabled = true
	_light = add_light(Vector3(0, 1.15, 0.85), Color("ffce93"), 0.4, 3.5)
	_loop = HazardKit.loop_player(self, "hazard_fan_loop", -20.0, 3.0)
	if _loop:
		_loop.pitch_scale = 0.42

func _on_kill(target: Node, info: Dictionary) -> void:
	enter(Phase.COOLDOWN)
	_heat = 1.0
	var mouth := to_global(MOUTH)
	HazardKit.pose(target, "void")
	for b in HazardKit.bodies_of(target):
		b.linear_velocity *= 0.2
		var to := to_global(Vector3(0, 0.95, -0.15)) - (b as Node3D).global_position
		b.linear_velocity += to.limit_length(1.2) * 5.0
	preload("res://game/world/hazards/burn_response.gd").attach(target, 2.6)
	FlamePuff.burst(self, mouth, global_basis * Vector3(0, 0.35, 1), 1.2, 4.5)
	FlamePuff.burst(self, to_global(MOUTH + Vector3(0, 0.3, 0)), global_basis * Vector3(0, 1.2, 0.5), 0.8, 3.0)
	HazardKit.fx(get_tree(), "smoke_column", mouth + Vector3.UP * 0.6, Vector3.UP, 0.4)
	spark(mouth, global_basis.z, 1.1)
	HazardKit.sfx(self, mouth, "hazard_void_whoosh", 3.0)
	HazardKit.sfx(self, mouth, "hazard_press_hiss", 0.0)
	HazardKit.noise(get_tree(), mouth, 14.0)

func _tick(dt: float) -> void:
	# The gate waits for the body to be inside, then falls. It lifts during the last second.
	var want := 1.0
	if phase == Phase.COOLDOWN and phase_t > 0.45:
		want = clampf((phase_t - cooldown + 1.0), 0.0, 1.0)
	if not active:
		want = 0.0
	var was := _open
	_open = move_toward(_open, want, dt * (6.0 if want < _open else 1.4))
	if was > 0.02 and _open <= 0.02 and active:
		HazardKit.sfx(self, to_global(MOUTH), "hazard_press_slam", -6.0)
	_gate_shape.disabled = _open > 0.3

func _animate(dt: float) -> void:
	_heat = maxf(0.0, _heat - dt * 0.8)
	var breath := 1.0 + 0.16 * sin(_pulse * 5.1) * sin(_pulse * 3.3)
	var lit := float(active)
	if gate:
		gate.position.y = 1.16 + LIFT * _open
	set_glow(&"coal", lit * (0.42 * breath + 0.4 * _heat))
	_light.light_energy = lit * (0.08 + 0.3 * _open) * breath + _heat * (0.2 if reduced_flash() else 0.8)
	_embers -= dt
	if active and _embers <= 0.0 and _open > 0.8:
		_embers = randf_range(0.8, 1.9)
		spark(to_global(Vector3(randf_range(-0.5, 0.5), 0.7, 0.3)), global_basis * Vector3(0, 0.9, 0.5), 0.35)
