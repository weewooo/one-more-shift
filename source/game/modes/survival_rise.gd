extends Node3D
## Six service covers, one shared moving assembly. This is presentation only.
## Neither the sliding leaves nor the fragments alter the traversable floor.
const Wave := preload("res://game/modes/survival_wave.gd")
const WARNING := 1.35
const EMERGENCE := 1.0
const CLEARANCE := 1.5
const CENTERS := [
	Vector3(-1.5, 0, -7.5), Vector3(1.5, 0, -7.5),
	Vector3(-1.5, 0, -19), Vector3(1.5, 0, -19),
	Vector3(-1.5, 0, -30.5), Vector3(1.5, 0, -30.5),
]

var _covers: Array[MeshInstance3D] = []
var _assembly: Node3D
var _glow: OmniLight3D
var _leaves: Array[Node3D] = []
var _shards: Array[Node3D] = []
var _lamps: Array[Node3D] = []
var _probe := CylinderShape3D.new()
var _selected := -1
var _cursor := 0
var _ready_after := 0.0
var _age := 0.0
var _burst := false

static func eligible(wave: int, index: int) -> bool:
	# Leave the first pack to the barricades. A breach replaces an ordinary
	# walker and never competes with the boss introduction or a runner.
	return wave >= 2 and index % 10 == 4 and not Wave.elite_wave(wave) and not Wave.runner(wave, index)

static func safe_distance(player: Vector3, floor_point: Vector3) -> bool:
	# Test horizontally as well so a player above on the gantry is protected.
	var delta := player - floor_point
	delta.y = 0.0
	return delta.length_squared() >= pow(Wave.TUNE.minimum_distance + CLEARANCE, 2)

func setup(room: Node3D, seed_value: int) -> void:
	name = "ServiceHatches"
	room.add_child(self)
	_cursor = posmod(seed_value, CENTERS.size())
	_probe.radius = CLEARANCE
	_probe.height = 2.2
	var lid := _box(Vector3(1.28, 0.028, 1.38), &"steel")
	for point: Vector3 in CENTERS:
		_covers.append(_part(self, lid, point + Vector3.UP * 0.036))
	_assembly = Node3D.new()
	add_child(_assembly)
	_assembly.hide()
	_glow = OmniLight3D.new()
	_glow.light_color = Color("ff7137")
	_glow.omni_range = 2.8
	_glow.position = Vector3.UP * 0.54
	_glow.shadow_enabled = false
	_assembly.add_child(_glow)
	var leaf := _box(Vector3(0.625, 0.045, 1.35), &"steel")
	var lip := _box(Vector3(0.105, 0.024, 1.24), &"hazard")
	var lamp := _box(Vector3(1.31, 0.035, 0.075), &"lamp_red")
	_part(_assembly, _box(Vector3(1.32, 0.02, 1.4), &"cable"), Vector3.UP * 0.026)
	for sign_x: float in [-1, 1]:
		var hinge := Node3D.new()
		hinge.position = Vector3(sign_x * 0.64, 0.064, 0)
		_assembly.add_child(hinge)
		_leaves.append(hinge)
		_part(hinge, leaf, Vector3(-sign_x * 0.32, 0, 0))
		_part(hinge, lip, Vector3(-sign_x * 0.52, 0.025, 0))
		_lamps.append(_part(_assembly, lamp, Vector3(0,0.06,sign_x * 0.73)))
	var gravel := PrismMesh.new()
	gravel.size = Vector3(0.12, 0.07, 0.085)
	gravel.material = ChunkMats.get_mat(&"concrete_dark")
	for i in 9:
		_shards.append(_part(_assembly, gravel, Vector3.ZERO))

func _box(size: Vector3, material: StringName) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = ChunkMats.get_mat(material)
	return mesh

func _part(parent: Node3D, mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

func _clear(player: Node3D, floor_point: Vector3) -> bool:
	if not safe_distance(player.global_position, floor_point):
		return false
	var world := get_world_3d()
	var map := world.navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return false
	var nav := NavigationServer3D.map_get_closest_point(map, floor_point)
	if nav.distance_to(floor_point) > 0.65:
		return false
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _probe
	query.transform.origin = floor_point + Vector3.UP * 1.2
	query.collision_mask = 1 | 2 | 4 | 8 | 16
	query.collide_with_areas = true
	return world.direct_space_state.intersect_shape(query, 1).is_empty()

func reserve(player: Node3D, now: float) -> Dictionary:
	if _selected != -1 or now < _ready_after:
		return {}
	# Prefer a readable warning near the player's route. Rotating the start
	# index breaks ties without changing the map's gameplay RNG stream.
	var best := INF
	var choice := -1
	for attempt in CENTERS.size():
		var i := (_cursor + attempt) % CENTERS.size()
		var candidate := to_global(CENTERS[i])
		var distance := player.global_position.distance_to(candidate)
		if distance < best and _clear(player, candidate):
			best = distance
			choice = i
	if choice < 0:
		return {}
	_selected = choice
	_cursor = (choice + 1) % CENTERS.size()
	_covers[choice].hide()
	_assembly.position = CENTERS[choice]
	_assembly.show()
	_assembly.reset_physics_interpolation()
	var settings := get_node_or_null("/root/GameSettings")
	_glow.visible = settings != null and not bool(settings.get_value(&"flash_reduction"))
	_age = 0.0
	_burst = false
	animate(0.0)
	var floor_point := _assembly.global_position
	Sfx.play_at(self, floor_point, &"panel_rattle", &"impact_metal", 0.05)
	return {"kind": &"rise", "outside": floor_point, "inside": floor_point, "height": 0.0,
		"sill": 0.0, "warning": WARNING, "duration": WARNING + EMERGENCE, "due": now + WARNING}

func release(player: Node3D, now: float) -> bool:
	if _selected < 0 or _burst:
		return false
	_ready_after = now + maxf(Wave.TUNE.window_reset, EMERGENCE)
	if not _clear(player, _assembly.global_position):
		cancel()
		return false
	_burst = true
	_age = 0.0
	Sfx.survival_cue(self, _assembly.global_position, &"breach")
	animate(0.0)
	return true

func cancel() -> void:
	if _selected >= 0:
		_covers[_selected].show()
	_selected = -1
	if _assembly:
		_assembly.hide()
	_burst = false

func animate(dt: float) -> void:
	if _selected < 0:
		return
	_age += dt
	if _burst and _age >= EMERGENCE + 0.3:
		cancel()
		return
	var windup := clampf(_age / WARNING, 0.0, 1.0)
	_glow.light_energy = 1.8 * (1.0 - smoothstep(0.0, 0.6, _age) if _burst else smoothstep(0.0, 1.0, windup))
	var angle := (0.04 + windup * 0.17) * absf(sin(_age * 17.0))
	if _burst:
		angle = lerpf(0.15, 1.38, smoothstep(0, 0.18, _age)) * (1.0 - smoothstep(EMERGENCE, EMERGENCE + 0.3, _age))
	for i in 2:
		_leaves[i].rotation.z = angle if i == 0 else -angle
		_lamps[i].scale.x = 1.0 if _burst else 0.26 + 0.74 * windup
	for i in _shards.size():
		var shard := _shards[i]
		var speed := 2.5 + 0.3 * (i % 5)
		var y := 0.085 + speed * _age - 4.9 * _age * _age
		shard.visible = _burst and y > 0.0
		if shard.visible:
			var dir := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / _shards.size())
			shard.position = dir * (0.23 + _age * (0.75 + 0.12 * i)) + Vector3.UP * y
			shard.rotation = Vector3(_age * speed, float(i), _age * 9.0)
