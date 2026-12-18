class_name ElectricHazard
extends EnvHazard
## Live electrics (fuse cabinet, high-voltage fence). Telegraph: humming, a flickering blue arc light and random spark
## spits at `arc_points`. Kill: loud zap, spark burst, light flash, the body convulses (HazardKit.twitch) before going
## limp. Model from blender/hazards/build_*.py, materials via HazardMats.

@export var model_path := ""
@export var arc_points: Array[Vector3] = []          ## local points where sparks spit (telegraph)
@export var arc_interval := Vector2(0.9, 2.6)        ## random seconds between spark spits
@export var arc_color := Color(0.62, 0.8, 1.0)
@export var hum_db := -10.0
@export var twitch_time := 0.9
@export var collision_boxes: Array[AABB] = []        ## local boxes (position = centre, size)

var model: Node3D
var _emissive := {}
var _light: OmniLight3D
var _hum: AudioStreamPlayer3D
var _next_arc := 0.5
var _flash := 0.0
var _t := 0.0

func _build() -> void:
	for b in collision_boxes:
		add_box_shape(b.size, b.position)
	if model_path != "":
		model = instance_model(model_path)
		if model:
			_emissive = HazardMats.apply(model)
	var p: Vector3 = arc_points[0] if not arc_points.is_empty() else Vector3(0, 1, 0)
	_light = add_light(p, arc_color, 0.0, 3.5)
	_hum = HazardKit.loop_player(self, "hazard_electric_hum", hum_db)

func _active_changed(v: bool) -> void:
	if _hum:
		_hum.stream_paused = not v
	if _light and not v:
		_light.light_energy = 0.0
	for key in _emissive:
		for m in _emissive[key]:
			(m as StandardMaterial3D).emission_energy_multiplier = 0.0 if not v else 3.0

func _process(dt: float) -> void:
	if not active:
		return
	_t += dt
	_flash = maxf(0.0, _flash - dt * 4.0)
	var reduced := bool(FxQuality.read_setting(&"flash_reduction"))
	var flick := 0.65 if reduced else 0.65 + 0.35 * sin(_t * 14.0) * sin(_t * 9.0 + 1.3)
	var pulse := _flash * (0.075 if reduced else 1.0)
	var signal_energy := 1.5 if reduced else 1.9 + 1.6 * sin(_t * 5.2)
	if _light:
		_light.light_energy = 0.35 * flick + pulse * 4.2
	for m in _emissive.get(&"emit_blue", []):
		(m as StandardMaterial3D).emission_energy_multiplier = 1.55 + 2.1 * flick + pulse * 7.0
	for m in _emissive.get(&"emit_red", []):
		(m as StandardMaterial3D).emission_energy_multiplier = signal_energy
	for m in _emissive.get(&"emit_amber", []):
		(m as StandardMaterial3D).emission_energy_multiplier = signal_energy
	_next_arc -= dt
	if _next_arc <= 0.0 and not arc_points.is_empty():
		_next_arc = randf_range(arc_interval.x, arc_interval.y)
		var p := to_global(arc_points[randi() % arc_points.size()])
		if _light:
			_light.global_position = p
		_flash = 0.35
		if not reduced:
			HazardKit.fx(get_tree(), "spark", p, global_basis.z, 0.5)
		HazardKit.sfx(self, p, "hazard_zap", -14.0, 0.15)

func _on_kill(target: Node, info: Dictionary) -> void:
	var p: Vector3 = info.get("point", global_position)
	var socket := _nearest_point(p)
	var closest := INF
	for local in arc_points:
		var q := to_global(local)
		var distance := q.distance_squared_to(p)
		if distance < closest:
			socket = q
			closest = distance
	_flash = 1.0
	_next_arc = maxf(_next_arc, twitch_time)
	if _light:
		_light.global_position = p
	HazardKit.sfx(self, p, "hazard_zap", 1.0, 0.08)
	if not bool(FxQuality.read_setting(&"flash_reduction")):
		HazardKit.fx(get_tree(), "spark", socket, global_basis.z, 0.6)
		HazardKit.fx(get_tree(), "spark", p, global_basis.z, 0.88)
		HazardKit.fx(get_tree(), "blast_spark", p, global_basis.z, 0.31)
	HazardKit.twitch(target, twitch_time, 2.2, self, socket, p)
	HazardKit.noise(get_tree(), p, 14.0)

func _nearest_point(p: Vector3) -> Vector3:
	var best := global_position
	var bd := INF
	for b in collision_boxes:
		var l := to_local(p)
		var q := to_global(l.clamp(b.position - b.size * 0.5, b.position + b.size * 0.5))
		if q.distance_to(p) < bd:
			bd = q.distance_to(p)
			best = q
	return best
