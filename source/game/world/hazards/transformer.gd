class_name TransformerHazard
extends TrapHazard
## Torn-open substation transformer (environment:transformer), 2 x 2 m. Whoever is thrown against it conducts: the first
## victim convulses at the bars, then arcs jump to up to `arc_targets` more enemies near him (tag arc_chain).

const ARC := Vector3(0, 2.38, -0.12)
@export var arc_range := 4.8
@export var arc_targets := 3
@export var arc_step := 0.14
var _queue: Array[Node3D] = []
var _from := Vector3.ZERO     ## local
var _light: OmniLight3D
var _hum: AudioStreamPlayer3D
var _flash := 0.0
var _spit := 0.6

func _init() -> void:
	hazard_type = "transformer"
	label = "SHOCK"
	omni = true
	cooldown = 5.0
	kill_zone_size = Vector3(2.3, 2.1, 2.2)
	kill_zone_offset = Vector3(0, 1.15, 0.05)

func _build() -> void:
	super._build()
	add_box_shape(Vector3(1.9, 0.16, 1.8), Vector3(0, 0.08, 0))
	add_box_shape(Vector3(1.72, 1.65, 1.06), Vector3(0, 0.98, -0.02))
	add_box_shape(Vector3(1.0, 0.55, 0.3), Vector3(0, 2.05, -0.12))
	_light = add_light(Vector3(0, 1.3, 0.9), Color("b9d5ff"), 0.4, 4.5)
	_hum = HazardKit.loop_player(self, "hazard_electric_hum", -8.0, 5.0)

func _entered(p: int) -> void:
	if _hum:
		_hum.stream_paused = p == Phase.COOLDOWN or not active
	if p == Phase.READY and active:
		HazardKit.sfx(self, global_position + Vector3.UP * 1.5, "hazard_zap", -12.0)

func _on_kill(target: Node, info: Dictionary) -> void:
	var p: Vector3 = info.get("point", global_position)
	var local := to_local(p)
	var socket := to_global(Vector3(clampf(local.x, -0.3, 0.3), clampf(local.y, 0.75, 1.4), 0.6) if local.z > 0.3 else ARC)
	_shock(target, socket, p)
	if phase == Phase.ACTIVE:
		return
	enter(Phase.ACTIVE)
	_from = to_local(Launch.point_of(target as Node3D))
	_queue = victims_near(to_global(_from), arc_range, true, target)
	_queue.resize(mini(_queue.size(), arc_targets))
	HazardKit.noise(get_tree(), p, 18.0)

func _shock(target: Node, socket: Vector3, p: Vector3) -> void:
	_flash = 1.0
	HazardKit.sfx(self, p, "hazard_zap", 1.0, 0.08)
	spark(socket, global_basis.z, 0.9)
	ArcBolt.strike(self, socket, p, 0.4, 0.05)
	HazardKit.pose(target, "electric")
	HazardKit.twitch(target, 0.9, 2.2, self, socket, p)

func _tick(_dt: float) -> void:
	if phase != Phase.ACTIVE or phase_t < arc_step:
		return
	phase_t = 0.0
	while not _queue.is_empty():
		var next: Variant = _queue.pop_front()
		if not is_instance_valid(next) or not (next as Node3D).is_inside_tree():
			continue
		var at := Launch.point_of(next)
		var from := to_global(_from)
		if force_kill(next, at, ["arc_chain"]):
			ArcBolt.strike(self, from, at, 0.45, 0.06)
			_from = to_local(at)
			return
	enter(Phase.COOLDOWN)

func _animate(dt: float) -> void:
	_flash = maxf(0.0, _flash - dt * 3.0)
	var calm := reduced_flash()
	var live := active and phase != Phase.COOLDOWN
	var flick := 0.7 if calm else 0.65 + 0.35 * sin(_pulse * 14.0) * sin(_pulse * 9.0 + 1.3)
	set_glow(&"emit_blue", (0.35 + 0.35 * flick + _flash * (0.2 if calm else 1.6)) if live else 0.05)
	_light.light_energy = (0.12 * flick + _flash * (0.2 if calm else 1.8)) if live else 0.0
	_spit -= dt
	if live and _spit <= 0.0 and not calm:
		_spit = randf_range(0.7, 2.0)
		var i := randi() % 2
		var a := to_global(Vector3(-0.38 + i * 0.38, 2.42, -0.12))
		ArcBolt.strike(self, a, to_global(Vector3(i * 0.38, 2.42, -0.12)), 0.18, 0.022)
		HazardKit.sfx(self, a, "hazard_zap", -15.0, 0.15)
