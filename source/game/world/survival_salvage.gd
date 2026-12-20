extends Node3D
## A preview costs nothing. The shop charges only for a confirmed handover.
const BASE := Vector3(30.57, 0, 6.21)
const TARGET := BASE + Vector3(0, 1.1, -0.37)
const PRICE := 850
const SPECIAL_PRICE := 1450
const Kiln := preload("res://game/weapons/kiln_arsenal.gd")
const DRAW_TIME := 1.35
const CLAIM_TIME := 10.0
const SPECIAL := [&"kiln_arc", &"kiln_scatter"]
const POOL := [&"carbine", &"dmr", &"lmg", &"sniper", &"kiln_arc", &"kiln_scatter"]
var gun: WeaponDef
var elapsed := 0.0
var _last := &""
var _rng := RandomNumberGenerator.new()
var _lid: Node3D
var _tray: Node3D
var _model: Node3D

# The plinth and guide rails are baked into the room's existing material batches.
static func plinth(c: ChunkBase) -> void:
	c.colbox(BASE, Vector3(1.46, 0.9, 0.7))
	c.vbox(BASE, Vector3(1.42, 0.87, 0.66), &"steel")
	c.vbox(BASE + Vector3(0, 0.13, -0.334), Vector3(1.1, 0.48, 0.028), &"trim")
	for i in 5:
		c.vbox(BASE + Vector3(0, 0.19 + i * 0.074, -0.352), Vector3(0.94, 0.026, 0.025), &"cable")
	for s: float in [-1, 1]:
		c.vbox(BASE + Vector3(0.64*s, 0, 0), Vector3(0.11, 0.9, 0.7), &"rust")
		c.vbox(BASE + Vector3(0.44*s, 0.69, -0.35), Vector3(0.09, 0.18, 0.04), &"pipe_brass")
	c.vbox(BASE + Vector3(0, 0.83, 0), Vector3(1.46, 0.065, 0.7), &"trim_light")
	c.vbox(BASE + Vector3(0, 0.65, -0.34), Vector3(0.66, 0.075, 0.03), &"hazard")

func _ready() -> void:
	_rng.randomize()
	_lid = Node3D.new()
	_lid.position = Vector3(0, 0.94, 0.315)
	add_child(_lid)
	_part(_lid, Vector3(0, 0, -0.32), Vector3(1.45, 0.09, 0.66), &"paint_yellow")
	_part(_lid, Vector3(0, 0.05, -0.32), Vector3(1.24, 0.018, 0.49), &"steel")
	_part(_lid, Vector3(0, 0, -0.665), Vector3(0.42, 0.055, 0.06), &"trim")
	_tray = Node3D.new()
	_tray.position.y = 0.55
	add_child(_tray)
	_part(_tray, Vector3.ZERO, Vector3(1.34, 0.032, 0.48), &"cable")
	for s: float in [-1, 1]:
		_part(_tray, Vector3(0.46*s, -0.115, 0), Vector3(0.055, 0.22, 0.15), &"steel_light")

func _part(parent: Node3D, at: Vector3, size: Vector3, finish: StringName) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = ChunkMats.get_mat(finish)
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	parent.add_child(part)

static func owns(states: Array, id: StringName) -> bool:
	for slot: WeaponState in states:
		if slot.def.id == id:
			return true
	return false

func draw(states: Array, budget := SPECIAL_PRICE) -> bool:
	if gun != null:
		return false
	var choices: Array[StringName] = []
	for id: StringName in POOL:
		var price := SPECIAL_PRICE if id in SPECIAL else PRICE
		if budget >= price and not owns(states, id):
			choices.append(id)
	if choices.is_empty():
		return false
	if choices.size() > 1:
		choices.erase(_last)
	_last = choices[_rng.randi_range(0, choices.size() - 1)]
	gun = Kiln.stock(_last)
	elapsed = 0
	if _tray:
		# Reuse the game's receiver and actual sight configuration, with world materials.
		var view = load("res://game/weapons/revolver_view.gd")
		_model = view.weapon_model(gun.id)
		view.apply_sights(_model, gun.id, gun.optic)
		_model.rotate_y(PI / 2)
		var bounds := ChunkBase.model_aabb(_model)
		_model.scale *= minf(1.0, 1.26 / maxf(0.01, bounds.size.x))
		bounds = ChunkBase.model_aabb(_model)
		_model.position += Vector3(0, bounds.size.y * 0.5 + 0.018, 0) - bounds.get_center()
		_model.visible = false
		_tray.add_child(_model)
	return true

func offer(holder: Node) -> Dictionary:
	if gun == null:
		return {"name": "Salvage", "action": "DRAW", "cost": PRICE, "max_cost": SPECIAL_PRICE}
	if elapsed < DRAW_TIME:
		return {"name": "Salvaging", "action": "WAIT", "cost": 0}
	if owns(holder.states, gun.id):
		return {}
	var title := gun.display_name
	if holder.states.size() >= 2:
		title += " / replaces " + holder.states[holder.current].def.display_name
	return {"name": title, "action": "CLAIM", "cost": SPECIAL_PRICE if gun.id in SPECIAL else PRICE, "gun": gun,
		"seconds": ceili(DRAW_TIME + CLAIM_TIME - elapsed)}

func advance(dt: float, states: Array) -> void:
	if gun:
		elapsed += dt
		if elapsed >= DRAW_TIME + CLAIM_TIME or owns(states, gun.id):
			clear_offer()
	if _tray:
		var lift := smoothstep(0.48, DRAW_TIME, elapsed)
		_tray.position.y = move_toward(_tray.position.y, 0.55 + lift * 0.52, dt * 1.4)
		if _model:
			_model.visible = elapsed >= 0.53
		var open := smoothstep(0.12, 0.63, elapsed)
		_lid.rotation.x = move_toward(_lid.rotation.x, open * 1.54, dt * 4.0)

func clear_offer() -> void:
	gun = null
	elapsed = 0.0
	if _model:
		_model.queue_free()
		_model = null
