class_name ChipperHazard
extends TrapHazard
## Towed wood chipper (environment:chipper), 2 x 3 m. The feed roller takes the body, the chute at the back throws out
## what is left for `grind_time` s. Blood only with the gore setting on, otherwise chips and sparks.

const THROAT := Vector3(0, 1.02, 0.5)
const CHUTE := Vector3(0, 2.46, -0.86)
@export var grind_time := 1.3
var roller: Node3D
var _spin := 3.0
var _spray := 0.0
var _loop: AudioStreamPlayer3D

func _init() -> void:
	hazard_type = "chipper"
	label = "SHRED"
	cooldown = 2.4
	kill_zone_size = Vector3(1.75, 1.7, 1.7)
	kill_zone_offset = Vector3(0, 1.15, 1.35)

func _build() -> void:
	super._build()
	roller = piece("Roller")
	add_box_shape(Vector3(1.3, 1.5, 1.7), Vector3(0, 0.75, -0.5))
	for s in [-1, 1]:
		add_box_shape(Vector3(0.25, 1.4, 1.0), Vector3(s * 0.8, 1.15, 0.82), Basis(Vector3.UP, s * 0.35))
		add_box_shape(Vector3(0.25, 0.7, 0.75), Vector3(s * 0.85, 0.35, -0.45))
	add_box_shape(Vector3(1.6, 0.14, 1.0), Vector3(0, 0.5, 0.82), Basis(Vector3.RIGHT, 0.25))
	add_box_shape(Vector3(1.6, 0.14, 1.0), Vector3(0, 1.7, 0.82), Basis(Vector3.RIGHT, -0.44))
	_loop = HazardKit.loop_player(self, "hazard_fan_loop", -12.0, 5.0)

func _on_kill(target: Node, info: Dictionary) -> void:
	enter(Phase.ACTIVE)
	_spray = 0.0
	HazardKit.machine_gore(target, info, "roller", to_global(THROAT))
	if not target is Rifleman:
		HazardKit.push(target, (to_global(THROAT) - Launch.point_of(target as Node3D)) * 4.0)
	HazardKit.sfx(self, to_global(THROAT), "hazard_fan_chop", 3.0)
	HazardKit.noise(get_tree(), global_position, 20.0)

func _tick(dt: float) -> void:
	if phase != Phase.ACTIVE:
		return
	_spray -= dt
	if _spray <= 0.0 and phase_t > 0.25:
		_spray = 0.11
		var out := global_basis * Vector3(randf_range(-0.2, 0.2), 0.55, -1.0)
		var p := to_global(CHUTE)
		HazardKit.fx(get_tree(), "debris", p, out, 0.45)
		if FxQuality.gore() > 0.01:
			HazardKit.fx(get_tree(), "blood", p, out, 1.3)
		if int(phase_t * 9.0) % 3 == 0:
			HazardKit.sfx(self, p, "hazard_fan_chop", -5.0, 0.15)
	if phase_t >= grind_time:
		enter(Phase.COOLDOWN)
		HazardKit.fx(get_tree(), "dust", to_global(CHUTE), Vector3.UP, 0.9)

func _animate(dt: float) -> void:
	var want := 0.0
	if active:
		want = 19.0 if phase == Phase.ACTIVE else (5.0 if phase == Phase.READY else 0.6)
	_spin = move_toward(_spin, want, dt * 40.0)
	if roller:
		roller.rotate_x(_spin * dt)
	if _loop:
		_loop.pitch_scale = clampf(0.45 + _spin / 19.0, 0.4, 1.5)
		_loop.stream_paused = not active
	if model:
		var shake := 0.012 if phase == Phase.ACTIVE else 0.0
		model.position = Vector3(randf_range(-shake, shake), randf_range(0.0, shake), 0.0)
