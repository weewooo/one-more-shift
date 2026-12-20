extends ChunkBase
## Survival-only annex behind the warehouse entrance. Inventory and opened
## shutters last for this run. No loadout or account progression is modified.

const GUNS := {
	0: [&"smg", 300, "res://assets/models/weapons_v2/smg_v2.glb"],
	-1: [&"pump", 450, "res://assets/models/weapons_v2/pump_v2.glb"],
	1: [&"ar", 650, "res://assets/models/weapons_v2/ar_v2.glb"],
}
const WINGS := {-1: ["FOUNDRY", 400], 1: ["SECURITY", 600]}
const REFILL := 150
const REACH := 3.2
var _run: Node
var _holder: Node
var _gates := {}
var _guns := {}
var _stations: Array[Dictionary] = []
var _focus: Label3D

func setup(run: Node) -> void:
	_run = run
	_holder = run._player.weapon_holder
	build_static()
	var bounds: AABB = run._room_node.bounds.grow(0.5)
	bounds = bounds.expand(Vector3(0, 0, 7.5))
	run._clip.queue_free()
	run._clip = FallGuard.add_clip_box(run.arena, bounds)
	_nav_floor(-3.2, 3.2)
	_link(Vector3(0, 0, -1.5), Vector3(0, 0, 1.25))
	for side: int in WINGS:
		_shutter(side)
	for side: int in GUNS:
		_mount(side)

func _layout() -> void:
	floor_(-10, 10, 0, 7, 0, &"concrete")
	floor_(-10, 10, 0, 7, 4.5, &"steel")
	wall_z(6.8, -10, 10, 0, 4, [], &"panel_blue", 0.4)
	# The far warehouse exit used to look directly into the void.
	box(Vector3(0, 0, -42), Vector3(3, 3.5, 0.16), &"corrugated_rust")
	for side: float in [-1, 1]:
		wall_x(9.8 * side, 0, 6.6, 0, 4, [], &"steel", 0.4)
		wall_x(4 * side, 0, 6.6, 0, 4, [3.4], &"panel_green", 0.4, false, 2.8, 3.15)
		vbox(Vector3(4 * side, 3.16, 3.4), Vector3(0.5, 0.12, 3), &"lamp_warm")
		vbox(Vector3(1.25 * side, 0.005, 3.3), Vector3(0.065, 0.008, 6.5), &"paint_yellow")
	for x in [-7, 0, 7]:
		vbox(Vector3(x, 3.86, 3.4), Vector3(3, 0.14, 0.35), &"lamp_white")
		vbox(Vector3(x, 0.48, 6.54), Vector3(3.2, 2.55, 0.12), &"trim")
		vbox(Vector3(x, 2.86, 6.46), Vector3(3.05, 0.07, 0.05), &"lamp_green")
		var light_node := OmniLight3D.new()
		light_node.position = Vector3(x, 3.5, 3.5)
		light_node.omni_range = 5
		light_node.light_energy = 1.8
		add_child(light_node)

func _shutter(side: int) -> void:
	var gate := StaticBody3D.new()
	gate.position = Vector3(4 * side, 1.575, 3.4)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.32, 3.15, 2.8)
	col.shape = shape
	gate.add_child(col)
	var mesh := BoxMesh.new()
	mesh.size = shape.size
	mesh.material = ChunkMats.get_mat(&"corrugated_rust")
	var panel := MeshInstance3D.new()
	panel.mesh = mesh
	gate.add_child(panel)
	add_child(gate)
	_gates[side] = gate
	_station(gate.position - Vector3.RIGHT * side * 0.18, -side * PI / 2, side, true)

func _mount(side: int) -> void:
	var at := Vector3(side * 7, 1.65, 6.30)
	var model := (load(GUNS[side][2]) as PackedScene).instantiate() as Node3D
	var size := model_aabb(model).size
	if size.z > size.x:
		model.rotate_y(PI / 2)
	model.scale *= 1.65 / maxf(size.x, size.z)
	model.position += at - model_aabb(model).get_center()
	add_child(model)
	_station(at - Vector3.BACK * 0.14, PI, side, false)

func _station(at: Vector3, yaw: float, side: int, door: bool) -> void:
	var label := Label3D.new()
	label.position = at + Vector3.UP * (0.25 if door else 0.77)
	label.rotation.y = yaw
	label.font = UiStyle.head_font()
	label.font_size = 60
	label.pixel_size = 0.0032
	label.outline_size = 5
	label.modulate = Color("ffe7a2")
	add_child(label)
	var item := {"at": at, "label": label, "side": side, "door": door}
	_stations.append(item)
	_caption(item, false)

func quote(side: int, door: bool) -> Dictionary:
	if door:
		return {"name": WINGS[side][0], "cost": WINGS[side][1]} if side in _gates else {}
	if side in _gates:
		return {}
	if not _guns.has(side):
		_guns[side] = Loadout.def_for(GUNS[side][0])
	var gun: WeaponDef = _guns[side]
	for i in _holder.states.size():
		var state: WeaponState = _holder.states[i]
		if state.def.id == gun.id:
			var count := mini(state.mag_cap(), state.def.reserve_max - state.reserve)
			return {"name": "%s  +%d" % [gun.display_name, count] if count > 0 else gun.display_name + "  FULL",
				"cost": REFILL if count > 0 else 0, "slot": i, "count": count}
	return {"name": gun.display_name, "cost": GUNS[side][1], "gun": gun}

func buy(side: int, door: bool) -> bool:
	var offer := quote(side, door)
	if offer.is_empty() or offer.cost <= 0 or not _run.spend_points(offer.cost):
		return false
	if door:
		var gate: StaticBody3D = _gates[side]
		gate.collision_layer = 0
		gate.queue_free()
		_gates.erase(side)
		_nav_floor(-9 if side < 0 else 4.8, -4.8 if side < 0 else 9)
		_link(Vector3(3 * side, 0, 3.4), Vector3(5 * side, 0, 3.4))
	elif offer.has("slot"):
		_holder.states[offer.slot].add_reserve(offer.count)
		_holder._publish_ammo()
	else:
		# Same replacement sequence as WeaponHolder._check_pickup, one loaded magazine.
		var slot: int = _holder.current
		var gun: WeaponDef = offer.gun
		_holder.view.queue_free()
		_holder.defs[slot] = gun
		_holder.states[slot] = WeaponState.new(gun, 0)
		_holder.views[slot] = _holder._make_view(gun, false)
		_holder._reward_carry[slot] = 0.0
		_holder._select(slot)
	for item in _stations:
		_caption(item, false)
	_focus = null
	return true

func _caption(item: Dictionary, active: bool) -> void:
	var offer := quote(item.side, item.door)
	var label: Label3D = item.label
	label.visible = not offer.is_empty()
	if not label.visible:
		return
	var prompt := ""
	if active and offer.cost > 0:
		prompt = "\n[%s] %s" % [Keybinds.prompt(&"weapon_pickup"), "BUY" if _run.points >= offer.cost else "NEED %d" % (offer.cost - _run.points)]
	label.text = offer.name + ("   %d PTS" % offer.cost if offer.cost > 0 else "") + prompt

func _physics_process(_dt: float) -> void:
	if not is_instance_valid(_holder) or not is_instance_valid(_run._player):
		return
	var camera: Camera3D = _holder.rig.camera
	var cmd := InputSource.cmd_of(_run._player)
	var selected := {}
	if cmd.live and _holder.pickup_candidate() == null and camera.global_position.z > -1:
		for item in _stations:
			if not item.label.visible:
				continue
			var offset: Vector3 = item.at - camera.global_position
			if offset.length() > REACH or -camera.global_basis.z.dot(offset.normalized()) < 0.78:
				continue
			var ray := PhysicsRayQueryParameters3D.create(camera.global_position, item.at, 1)
			if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
				selected = item
				break
	for item in _stations:
		if item.label == _focus and item != selected:
			_caption(item, false)
	_focus = selected.get("label")
	if _focus:
		_caption(selected, true)
		if cmd.pressed(InputCmd.B.PICKUP):
			buy(selected.side, selected.door)

# Place walkable areas only behind paid shutters so enemies can pursue buyers.
func _nav_floor(left: float, right: float) -> void:
	var region := NavigationRegion3D.new()
	var mesh := NavigationMesh.new()
	mesh.vertices = PackedVector3Array([Vector3(left,0,0.65), Vector3(right,0,0.65), Vector3(right,0,5.85), Vector3(left,0,5.85)])
	mesh.add_polygon(PackedInt32Array([0,1,2,3]))
	region.navigation_mesh = mesh
	add_child(region)

func _link(a: Vector3, b: Vector3) -> void:
	var link := NavigationLink3D.new()
	link.start_position = a
	link.end_position = b
	add_child(link)
