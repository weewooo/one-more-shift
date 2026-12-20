extends ChunkBase
## World purchases for the current run. Coordinates and facing are local to
## the compound. Positive normals point from the drawing into playable space.

signal purchase(item: String, price: int, success: bool, door: bool)
var _prompt: Dictionary = {}
var _paired := false

func prompt() -> Dictionary:
	return _prompt

# id, point cost, location, outward normal. The two paid wings share their
# station numbers with their shutters so the quote cannot bypass a locked gate.
const GUNS := {
	0: [&"smg", 300, Vector3(-3.5, 1.55, -0.53), Vector3.FORWARD],
	-1: [&"pump", 450, Vector3(-6.57, 1.6, 6.565), Vector3.FORWARD],
	1: [&"ar", 650, Vector3(6.57, 2.26, 6.565), Vector3.FORWARD],
	3: [&"carbine", 750, Vector3(0, 1.55, -35.97), Vector3.BACK],
	4: [&"dmr", 1000, Vector3(-12.97, 5.6, -19), Vector3.RIGHT],
	5: [&"lmg", 1450, Vector3(12.97, 5.6, -19), Vector3.LEFT],
	8: [&"kiln_arc", 1750, Vector3(12.97, 5.6, -25.72), Vector3.LEFT],
	9: [&"kiln_scatter", 1650, Vector3(-12.97, 1.55, -26), Vector3.RIGHT],
	12: [&"sniper", 1500, Vector3(-1.23, 1.55, 12), Vector3.LEFT],
	13: [&"revolver", 550, Vector3(1.23, 1.55, 12), Vector3.RIGHT],
}
const WINGS := {-1: ["FOUNDRY", 400], 1: ["SECURITY", 600]}
const CASTING := -2
const DISPATCH := 10
const LINK := 11
const Annex := preload("res://game/world/kiln_annex.gd")
const District := preload("res://game/world/kiln_district.gd")
const Windows := preload("res://game/world/kiln_annex_windows.gd")
const GATE_BITS := [-1, 1, CASTING, DISPATCH, LINK, -3, 20, -4, 21, -5, 22, 23, 24, 25]
const BRANCH := [[-1, CASTING, -3, -4, -5], [1, DISPATCH, 20, 21, 22]]
const LINKS := [LINK, 23, 24, 25]
const CROSS_Z := [20.0, 38.0, 55.0, 72.0]
const DOOR_Z := [6.8, 24.0, 41.0, 58.0]
const NAMES := [["CASTING", "SMELTER", "TOOL LOFT", "QUENCH WORKS"],
	["DISPATCH", "FREIGHT SCALE", "SWITCH ROOM", "KILN CROWN"]]
const COSTS := [[950, 1300, 1650, 2000], [1150, 1300, 1650, 2000]]
var _opened := 0
var _windows: Array[Dictionary] = []
var _requires := {FORGE: -1, SALVAGE: 1, -1: -1, 1: 1, 12: CASTING, 13: DISPATCH, 14: CASTING, 15: DISPATCH}
var _offers: Dictionary = WINGS.duplicate()
const REFILL := 150
const AMMO := 2
const SALVAGE := 6
const FORGE := 7
const Forge := preload("res://game/world/survival_forge.gd")
const Kiln := preload("res://game/weapons/kiln_arsenal.gd")
const Salvage := preload("res://game/world/survival_salvage.gd")
const HOLD_TIME := 0.32
const REACH := 3.2
var _salvage: Salvage
var _forge := Forge.new()
var _holding: Array = []
var _held_time := 0.0
var _run: Node
var _holder: Node
var _gates := {}
var _guns := {}
var _stations: Array[Dictionary] = []
var _focus: Dictionary = {}
var _directory: Array[Label3D] = []

func setup(run: Node) -> void:
	_run = run
	_holder = run._player.weapon_holder
	_build(run._room_node)
	var full: AABB = run._room_node.bounds.merge(bounds).grow(0.5)
	run._clip.queue_free()
	run._clip = FallGuard.add_clip_box(run.arena, full)

func setup_network(room: Node3D) -> void:
	set_physics_process(false)
	_build(room)

func _build(room: Node3D) -> void:
	add_to_group(&"survival_shop")
	_paired = room.get("chunk_id") == &"survival_compound"
	build_static()
	if _paired:
		_retain_yard_boundary()
	_nav_floor(-3.2, 3.2)
	_link(Vector3(0, 0, -1.5), Vector3(0, 0, 1.25))
	for side: int in WINGS:
		_shutter(side)
	_install_annex()
	_install_directory()
	for side: int in GUNS:
		_mount(side)
	_station(Vector3(2.42, 1.1, 5.99), PI, AMMO, false)
	_install_salvage()
	_forge.machine = get_node_or_null("KilnMachine")
	_station(Forge.TARGET, PI / 2, FORGE, false)

## Expanding the perimeter for the wider district must not expose the
## unsupported strip outside the original yard walls or the shop roof.
func _retain_yard_boundary() -> void:
	var guard := StaticBody3D.new()
	guard.name = "YardBoundary"
	guard.collision_layer = FallGuard.CLIP_LAYER
	guard.collision_mask = 0
	for x: float in [-13.65, 0, 13.65]:
		var shape := BoxShape3D.new()
		var slab := CollisionShape3D.new()
		shape.size = Vector3(27.5, 6, 0.3) if x == 0 else Vector3(0.3, 12, 36.5)
		slab.position = Vector3(0, 9, -0.25) if x == 0 else Vector3(x, 5, -18.25)
		slab.shape = shape
		guard.add_child(slab)
	add_child(guard)

func _install_salvage() -> void:
	_salvage = Salvage.new()
	_salvage.position = Salvage.BASE
	add_child(_salvage)
	_station(Salvage.TARGET, PI, SALVAGE, false)

func _layout() -> void:
	set_bounds(-16.25, 16.25, -0.5, 8.5, 0, 75.25)
	floor_(-10, 10, 0, 7, 0, &"concrete")
	floor_(-10, 10, 0, 7, 4.5, &"steel")
	wall_z(6.8, -4, 4, 0, 4, [], &"panel_blue", 0.4)
	Annex.build(self)
	District.build(self)
	Salvage.plinth(self)
	if not _paired:
		box(Vector3(0, 0, -42), Vector3(3, 3.5, 0.16), &"corrugated_rust")
	preload("res://game/world/survival_dress.gd").shop(self)
	for side: float in [-1, 1]:
		wall_x(9.8 * side, 0, 6.6, 0, 4, [], &"steel", 0.4)
		colbox(Vector3(side * 9.25, 0, 3.325), Vector3(0.7, 3.15, 6.25))
		wall_x(4 * side, 0, 6.6, 0, 4, [3.4], &"panel_green", 0.4, false, 2.8, 3.15)
		# Splay the return wall so sliding along a closed shutter carries the
		# player back toward the open yard instead of into a blind pocket.
		var a := Vector3(1.84 * side, 0, 0.02)
		var b := Vector3(3.83 * side, 0, 1.87)
		var basis_wall := Basis.looking_at(a.direction_to(b), Vector3.UP)
		boxx(Transform3D(basis_wall, (a + b) * 0.5 + Vector3.UP * 1.97),
			Vector3(0.24, 3.94, a.distance_to(b) + 0.12), &"panel_green", true)
		vbar(a + Vector3.UP * 0.84, b + Vector3.UP * 0.84, 0.28, &"hazard", 0.23)
		vbox(Vector3(4 * side, 3.16, 3.4), Vector3(0.5, 0.12, 3), &"lamp_warm")
	for x in [-7, 0, 7]:
		vbox(Vector3(x, 3.86, 3.4), Vector3(3, 0.14, 0.35), &"lamp_white")
		var light_node := OmniLight3D.new()
		light_node.position = Vector3(x, 3.5, 3.5)
		light_node.omni_range = 5
		light_node.light_energy = 1.15
		add_child(light_node)

func _shutter(side: int) -> void:
	_gates[side] = []
	_panel(side, Vector3(4 * side, 1.575, 3.4), Vector3(0.32, 3.15, 2.8), -side * PI / 2)
	if _paired:
		_panel(side, Vector3(7 * side, 1.4, -0.25), Vector3(3.3, 2.8, 0.48), PI)

func _panel(side: int, center: Vector3, size: Vector3, yaw: float) -> void:
	var gate := StaticBody3D.new()
	gate.position = center
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	gate.add_child(col)
	var mesh := BoxMesh.new()
	mesh.size = shape.size
	mesh.material = ChunkMats.get_mat(&"corrugated_rust")
	var panel := MeshInstance3D.new()
	panel.mesh = mesh
	gate.add_child(panel)
	add_child(gate)
	_gates[side].append(gate)
	_station(center + Vector3.BACK.rotated(Vector3.UP, yaw) * (minf(size.x, size.z) * 0.5 + 0.03), yaw, side, true)

func _available(item: Dictionary) -> bool:
	return _can_open(item.side) if item.door else _unlocked(item.side)

func _unlocked(side: int) -> bool:
	return not _requires.has(side) or _is_open(_requires[side])

func _is_open(gate: int) -> bool:
	var bit := GATE_BITS.find(gate)
	return bit >= 0 and (_opened & (1 << bit)) != 0

func _can_open(gate: int) -> bool:
	if not _gates.has(gate):
		return false
	var i := LINKS.find(gate)
	if i >= 0:
		return annex_open(-i - 1) and annex_open(i + 1)
	return gate in WINGS or _unlocked(gate)

func annex_open(side: int) -> bool:
	return absi(side) in [1, 2, 3, 4] and _is_open(BRANCH[int(side > 0)][absi(side)])

func annex_windows() -> Array[Dictionary]:
	return _windows

func add_window(center: Vector3, inward: Vector3, side: int) -> void:
	_windows.append(Windows.install(self, center, inward, side))

func gate_mask() -> int:
	return _opened

func _install_directory() -> void:
	for side: int in [-1, 0, 1]:
		var column := Label3D.new()
		column.position = Vector3(side * 1.81, 3.32, 6.378)
		column.rotation.y = PI
		column.font = UiStyle.head_font()
		column.font_size = 56
		column.pixel_size = 0.00225
		column.outline_size = 0
		column.modulate = Color("ffce88") if side < 0 else (Color("a2d9ff") if side > 0 else Color("daebdb"))
		column.visibility_range_end = 12.0
		column.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(column)
		_directory.append(column)
	_update_directory()

func _update_directory() -> void:
	if _directory.is_empty():
		return
	for branch in 2:
		var rows := PackedStringArray()
		for i in range(4, -1, -1):
			var gate: int = BRANCH[branch][i]
			var status := "OPEN" if _is_open(gate) else (str(_offers[gate][1]) if _can_open(gate) else "LOCKED")
			rows.append("%s    %s" % [_offers[gate][0], status])
		_directory[branch * 2].text = "\n".join(rows)
	var links := PackedStringArray()
	for i in range(3, -1, -1):
		var gate: int = LINKS[i]
		links.append("—  OPEN  —" if _is_open(gate) else ("—  700  —" if _can_open(gate) else "LINK LOCKED"))
	links.append("YARD")
	_directory[1].text = "\n".join(links)

func apply_open(mask: int) -> void:
	# Parent gates precede every dependant. Ignore orphaned bits and replay.
	for i in GATE_BITS.size():
		if mask & (1 << i):
			open_gate(GATE_BITS[i])

func _install_annex() -> void:
	for i in 4:
		var link: int = LINKS[i]
		_gates[link] = []
		_offers[link] = ["CROSS PASSAGE", 700]
		for branch in 2:
			var side := -1 if branch == 0 else 1
			var gate: int = BRANCH[branch][i + 1]
			_requires[gate] = BRANCH[branch][i]
			_offers[gate] = [NAMES[branch][i], COSTS[branch][i]]
			_gates[gate] = []
			for x: float in ([5.0, 8.14] if i == 0 else [4.0, 12.0]):
				_panel(gate, Vector3(side * x, 1.625, DOOR_Z[i]), Vector3(1.56 if i == 0 else 2.4, 3.25, 0.4), PI)
			_panel(link, Vector3(side, 1.625, CROSS_Z[i]), Vector3(0.4, 3.25, 2.4), side * PI / 2)
			if i > 0:
				var ammo_id := 26 + (i - 1) * 2 + branch
				_requires[ammo_id] = gate
				_station(Vector3(side * 1.51, 1.35, DOOR_Z[i] + 6.0), side * PI / 2, ammo_id, false)
	_station(Vector3(-9.45, 1.35, 23.48), PI, 14, false)
	_station(Vector3(9, 1.35, 23.14), PI, 15, false)

static func is_ammo(side: int) -> bool:
	return side in [AMMO, 14, 15] or (side >= 26 and side <= 31)

func stations() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item in _stations:
		if not _available(item):
			continue
		var copy: Dictionary = item.duplicate()
		if is_inside_tree():
			copy.at = to_global(item.at)
			copy.normal = global_basis * item.normal
		result.append(copy)
	return result

func _mount(side: int) -> void:
	var spec: Array = GUNS[side]
	var normal: Vector3 = spec[3]
	var yaw := atan2(normal.x, normal.z)
	var outline := MeshInstance3D.new()
	outline.name = "Chalk_%s" % spec[0]
	# The interaction ray stops short of the wall. Keep the chalk itself
	# flush except for a few millimetres of depth clearance.
	outline.position = spec[2] - normal * (0.03 if side in WINGS else 0.025)
	outline.rotation.y = yaw
	outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	outline.mesh = _chalk(spec[0])
	add_child(outline)
	_station(spec[2], yaw, side, false)

func _station(at: Vector3, yaw: float, side: int, door: bool) -> void:
	var item := {"at": at, "normal": Vector3.BACK.rotated(Vector3.UP, yaw), "side": side, "door": door}
	if not door and side in GUNS:
		item.id = GUNS[side][0]
	_stations.append(item)

static func refill_quote(state: WeaponState, slot: int) -> Dictionary:
	var count := mini(state.mag_cap(), state.def.reserve_max - state.reserve)
	var price := ceili(float(REFILL * count) / state.mag_cap())
	var title := state.def.display_name + ("  +%d" % count if count > 0 else "  FULL")
	return {"name": title, "cost": price, "slot": slot, "count": count}

func quote(side: int, door: bool) -> Dictionary:
	if door:
		return {"name": _offers[side][0], "cost": _offers[side][1]} if _can_open(side) else {}
	if not _unlocked(side):
		return {}
	if side == SALVAGE:
		return {} if _gates.has(1) or not _salvage else _salvage.offer(_holder)
	if side == FORGE:
		return {} if _gates.has(-1) else _forge.offer(_holder)
	if is_ammo(side):
		var refill := refill_quote(_holder.states[_holder.current], _holder.current)
		refill.name = "AMMO\n" + refill.name
		return refill
	if side in _gates or side not in GUNS:
		return {}
	if not _guns.has(side):
		_guns[side] = Kiln.stock(GUNS[side][0])
	var gun: WeaponDef = _guns[side]
	for i in _holder.states.size():
		var state: WeaponState = _holder.states[i]
		if state.def.id == gun.id:
			return refill_quote(state, i)
	return {"name": gun.display_name, "cost": GUNS[side][1], "gun": gun}

func open_gate(side: int) -> bool:
	if not _can_open(side):
		return false
	for gate: StaticBody3D in _gates[side]:
		gate.collision_layer = 0
		gate.queue_free()
	_gates.erase(side)
	_opened |= 1 << GATE_BITS.find(side)
	_update_directory()
	var shortcut := LINKS.find(side)
	if shortcut >= 0:
		_link(Vector3(-2, 0, CROSS_Z[shortcut]), Vector3(2, 0, CROSS_Z[shortcut]))
		return true
	if not side in WINGS:
		var direction := signi(side)
		var depth: int = BRANCH[int(direction > 0)].find(side)
		if depth == 1:
			Annex.open_nav(self, direction)
		else:
			District.open_nav(self, direction, depth)
		var z: float = DOOR_Z[depth - 1]
		for x: float in ([5.0, 8.14] if depth == 1 else [4.0, 12.0]):
			var lane := x * direction
			_link(Vector3(lane, 0, z - 1.4), Vector3(lane, 0, z + 1.4))
		return true
	# Keep the 0.4 m navigation radius clear of the press face at x=-8.56.
	_nav_floor(-8.1 if side < 0 else 4.8, -4.8 if side < 0 else 8.3)
	_link(Vector3(3 * side, 0, 3.4), Vector3(5 * side, 0, 3.4))
	if _paired:
		_link(Vector3(7 * side, 0, -1.65), Vector3(7 * side, 0, 1.25))
	return true

func buy(side: int, door: bool) -> bool:
	if side == FORGE:
		return false # only a continuous, sight-checked hold can upgrade
	var offer := quote(side, door)
	if offer.is_empty():
		return false
	var at := to_global(_focus.at) if not _focus.is_empty() else Vector3.ZERO
	if side == SALVAGE:
		if offer.action == "WAIT":
			return false
		if offer.action == "DRAW" and _run.points >= offer.cost:
			return _salvage.draw(_holder.states, _run.points)
	if offer.cost <= 0 or not _run.spend_points(offer.cost):
		purchase.emit(offer.name, offer.cost, false, door)
		if is_inside_tree():
			Sfx.survival_cue(self, at, &"denied")
		return false
	if door:
		open_gate(side)
	elif offer.has("slot"):
		_holder.states[offer.slot].add_reserve(offer.count)
		_holder._publish_ammo()
	else:
		_holder.survival_buy(offer.gun)
		if side == SALVAGE:
			_salvage.clear_offer()
	purchase.emit(offer.gun.display_name if offer.has("gun") else offer.name, offer.cost, true, door)
	if is_inside_tree():
		Sfx.survival_cue(self, at, &"door" if door else &"buy")
	_prompt = {}
	_focus = {}
	return true

# Reject targets behind the wall, on another floor or outside a narrow aim
# cone before asking physics for a line-of-sight ray.
static func aim_score(offset: Vector3, forward: Vector3, normal: Vector3) -> float:
	var dist := offset.length()
	if dist < 0.01 or dist > REACH or offset.dot(normal) >= -0.05:
		return -1.0
	var alignment := forward.dot(offset / dist)
	return alignment if alignment >= 0.94 else -1.0

func focus_from(eye: Vector3, forward: Vector3, doors_only := false) -> Dictionary:
	var picked := {}
	var best := -1.0
	for item in _stations:
		if (doors_only and not item.door) or not _available(item):
			continue
		var target := to_global(item.at)
		var score := aim_score(target - eye, forward, global_basis * item.normal)
		if score <= best:
			continue
		var ray := PhysicsRayQueryParameters3D.create(eye, target, 1)
		if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			picked = item
			best = score
	return picked

func _physics_process(dt: float) -> void:
	_prompt = {}
	_focus = {}
	if not is_instance_valid(_holder) or not is_instance_valid(_run) or not is_instance_valid(_run._player) or _run._player.dead:
		_cancel_hold()
		return
	if _forge.advance(dt):
		Sfx.play_at(self, to_global(Forge.TARGET), &"forge_ready", &"buy")
	if _salvage:
		_salvage.advance(dt, _holder.states)
	var cmd := InputSource.cmd_of(_run._player)
	if not cmd.live or _holder.pickup_candidate() != null:
		_cancel_hold()
		return
	var camera: Camera3D = _holder.rig.camera
	_focus = focus_from(camera.global_position, -camera.global_basis.z)
	if _focus.is_empty():
		_cancel_hold()
		return
	var offer := quote(_focus.side, _focus.door)
	if offer.is_empty():
		_cancel_hold()
		return
	if _focus.side == FORGE:
		_holding.clear()
		_forge_input(offer, cmd, dt)
		return
	_forge.cancel()
	var action: String = offer.get("action", "OPEN" if _focus.door else "BUY")
	var key := [_focus.at, action, offer.name, offer.cost, _holder.current, _holder.states[_holder.current]]
	var actionable: bool = action != "WAIT" and offer.cost > 0
	var progress := hold_step(key, actionable and cmd.pressed(InputCmd.B.PICKUP), actionable and cmd.held(InputCmd.B.PICKUP), dt)
	_prompt = {"name": offer.name, "cost": offer.cost, "door": _focus.door, "binding": Keybinds.prompt(&"weapon_pickup"),
		"action": action, "hold": progress, "seconds": offer.get("seconds", 0),
		"max_cost": offer.get("max_cost", offer.cost)}
	if progress >= 1.0:
		buy(_focus.side, _focus.door)

func _cancel_hold() -> void:
	_holding.clear()
	_forge.cancel()

func _forge_input(offer: Dictionary, cmd: InputCmd, dt: float) -> void:
	var event := _forge.interact(_holder, _run, offer, cmd.pressed(InputCmd.B.PICKUP), cmd.held(InputCmd.B.PICKUP), dt)
	_prompt = {"name": offer.name, "cost": offer.cost, "door": false, "action": offer.action,
		"binding": Keybinds.prompt(&"weapon_pickup"), "hold": _forge.elapsed / Forge.HOLD_SECONDS,
		"cooldown": _forge.cooldown, "maxed": offer.maxed}
	if event == &"":
		return
	Sfx.play_at(self, to_global(Forge.TARGET), event, &"buy" if event == &"forge_claim" else &"")
	if event != &"forge_start":
		purchase.emit(offer.name, offer.cost, event == &"forge_claim", false)
		if event == &"forge_claim":
			_prompt.clear()

# A new press is mandatory after a transaction, loss of sight, or a switch
# of either the offer or the weapon being replaced.
func hold_step(key: Array, pressed: bool, held: bool, dt: float) -> float:
	if pressed:
		_holding = key.duplicate()
		_held_time = 0.0
	if not held or _holding != key:
		_holding.clear()
		return 0.0
	_held_time += dt
	if _held_time >= HOLD_TIME:
		_holding.clear()
		return 1.0
	return _held_time / HOLD_TIME

# Place walkable areas only behind paid shutters so enemies can pursue buyers.
func _nav_floor(left: float, right: float) -> void:
	var region := NavigationRegion3D.new()
	var mesh := NavigationMesh.new()
	mesh.vertices = PackedVector3Array([Vector3(left,0,0.65), Vector3(right,0,0.65), Vector3(right,0,5.48), Vector3(left,0,5.48)])
	if left < 0 and right > 0:
		mesh.vertices = PackedVector3Array([Vector3(-1.35,0,0.65), Vector3(1.35,0,0.65),
			Vector3(right,0,2.38), Vector3(right,0,5.48), Vector3(left,0,5.48), Vector3(left,0,2.38)])
		mesh.add_polygon(PackedInt32Array([0,1,2,3,4,5]))
	else:
		mesh.add_polygon(PackedInt32Array([0,1,2,3]))
	region.navigation_mesh = mesh
	add_child(region)

func _link(a: Vector3, b: Vector3) -> void:
	var link := NavigationLink3D.new()
	link.start_position = a
	link.end_position = b
	add_child(link)

# Original side profiles on a 100-unit grid. First stroke traces the outer
# contour, subsequent strokes pick out the action, sight and magazine.
const PROFILES := {
	&"sniper": [
		[1,6, 14,6, 17,3, 26,3, 28,7, 33,7, 33,10, 26,10, 26,16, 33,16, 36,14, 50,14, 54,17, 61,17, 61,10, 53,10, 50,8, 48,8, 48,6, 64,6, 66,4, 94,4, 94,6, 100,6, 100,0, 94,0, 94,2, 65,2, 64,-2, 47,-2, 46,-11, 38,-11, 38,-5, 31,-5, 27,-14, 21,-13, 24,-4, 18,-2, 4,-9, 1,-9, 1,6],
		[34,10,48,10], [4,2,15,2,5,-4,4,2], [30,3,45,3], [53,3,61,3]],
	&"revolver": [
		[18,7, 24,7, 27,11, 32,10, 32,8, 46,8, 48,6, 78,6, 80,9, 83,9, 83,-2, 51,-2, 47,-5, 41,-5, 39,-11, 30,-11, 28,-8, 23,-20, 12,-17, 18,-4, 17,1, 18,7],
		[28,5,45,5,45,-3,28,-3,28,5], [30,1,43,1], [51,1,77,1], [34,-6,36,-9], [19,-5,25,-5]],
	&"kiln_arc": [
		[0,7, 18,7, 23,5, 28,5, 30,10, 36,10, 36,14, 50,14, 50,10, 58,10, 60,12, 81,12, 84,8, 92,8, 92,10, 100,10, 100,5, 94,5, 94,3, 100,3, 100,-2, 91,-2, 91,0, 83,0, 80,-5, 59,-5, 54,-14, 46,-14, 47,-5, 41,-5, 39,-9, 33,-9, 28,-18, 22,-16, 26,-5, 20,-1, 4,-9, 0,-9, 0,7],
		[5,4, 17,3, 5,-4, 5,4], [28,2, 51,2], [36,8, 50,8], [59,8, 81,8], [59,0, 81,0],
		[59,10, 59,-3], [65,10, 65,-3], [71,10, 71,-3], [77,10, 77,-3], [83,8, 83,0], [50,-8, 54,-8]],
	&"kiln_scatter": [
		[0,6, 14,6, 18,3, 24,3, 27,9, 39,9, 40,12, 45,12, 46,9, 83,9, 85,6, 92,6, 94,9, 96,9, 96,6, 100,6, 100,-1, 85,-1, 84,-8, 61,-8, 60,-4, 56,-4, 58,-10, 56,-16, 51,-20, 43,-20, 38,-16, 36,-10, 37,-6, 30,-6, 27,-11, 21,-10, 23,-3, 17,-3, 3,-12, 0,-12, 0,6],
		[27,5, 41,5], [42,-6, 51,-6, 54,-11, 51,-16, 43,-16, 40,-11, 42,-6], [63,-2, 82,-2],
		[48,3, 50,7], [52,3, 54,7], [56,3, 58,7], [60,3, 62,7], [64,3, 66,7], [68,3, 70,7], [72,3, 74,7], [76,3, 78,7], [65,-4, 65,-7], [71,-4, 71,-7], [77,-4, 77,-7]],
	&"smg": [
		[1,6, 4,6, 4,8, 24,8, 27,11, 33,11, 33,8, 70,8, 73,12, 76,12, 76,6, 87,6, 87,4, 97,4, 97,-1, 84,-1, 83,-5, 65,-5, 67,-23, 58,-24, 56,-6, 50,-6, 49,-11, 39,-11, 36,-20, 28,-19, 32,-5, 25,-4, 24,2, 8,2, 5,-9, 1,-9, 1,6],
		[34,4, 52,4], [41,-5, 45,-7], [58,3, 74,3], [60,-18, 66,-17], [77,4, 77,-4]],
	&"pump": [
		[0,4, 19,5, 27,7, 42,7, 46,6, 87,6, 89,8, 91,6, 99,6, 99,3, 90,3, 90,0, 76,0, 74,-3, 54,-3, 52,0, 43,0, 40,-2, 37,-6, 31,-6, 28,-2, 22,-2, 12,-7, 1,-11, 0,4],
		[28,5, 28,0], [32,4, 41,4, 41,2, 32,2], [57,2, 57,-2], [62,2, 62,-2], [67,2, 67,-2], [72,2, 72,-2]],
	&"ar": [
		[0,6, 17,6, 18,4, 25,4, 26,8, 31,8, 32,11, 35,11, 35,8, 71,8, 75,13, 77,13, 77,5, 93,5, 93,6, 99,6, 99,1, 76,1, 74,-3, 53,-3, 54,-10, 59,-17, 51,-21, 46,-13, 44,-6, 40,-6, 38,-9, 32,-9, 29,-17, 23,-16, 27,-4, 25,-1, 17,-1, 5,-8, 0,-8, 0,6],
		[4,3, 14,3, 5,-3, 4,3], [30,4, 44,4], [52,5, 52,-2], [58,3, 70,3], [49,-12, 53,-14]],
	&"carbine": [
		[1,6, 18,6, 18,4, 25,4, 25,8, 32,8, 33,12, 48,12, 51,8, 76,8, 78,11, 80,11, 80,5, 92,5, 92,7, 99,7, 99,-1, 92,-1, 92,1, 81,1, 79,-5, 57,-5, 54,-18, 45,-17, 46,-6, 41,-6, 39,-9, 32,-9, 30,-17, 23,-16, 27,-5, 23,-1, 15,-1, 7,-9, 1,-9, 1,6],
		[34,8, 47,8], [31,4, 48,4], [57,6, 57,-3], [63,4, 74,4], [62,0, 73,0], [47,-13, 54,-14]],
	&"dmr": [
		[0,5, 8,5, 9,7, 22,7, 23,4, 28,4, 29,7, 34,7, 34,10, 27,10, 27,15, 34,15, 37,14, 42,14, 42,16, 46,16, 46,14, 51,14, 56,17, 61,17, 61,10, 50,11, 48,7, 72,7, 73,4, 94,4, 94,5, 100,5, 100,1, 72,1, 70,-2, 54,-2, 52,-12, 45,-12, 45,-4, 40,-4, 38,-7, 33,-7, 31,-14, 25,-13, 28,-4, 22,-1, 5,-8, 0,-8, 0,5],
		[36,10, 48,10], [4,2, 15,2, 5,-4, 4,2], [32,3, 46,3], [56,3, 68,3]],
	&"lmg": [
		[0,7, 15,7, 18,4, 23,4, 24,9, 32,9, 33,12, 55,12, 58,9, 71,9, 73,6, 82,6, 84,10, 86,10, 86,5, 94,5, 94,7, 100,7, 100,1, 82,1, 79,-3, 69,-3, 72,-12, 69,-12, 65,-4, 61,-4, 61,-17, 57,-20, 42,-20, 39,-17, 39,-6, 34,-8, 30,-8, 28,-16, 22,-15, 25,-5, 20,-1, 13,-1, 5,-9, 0,-9, 0,7],
		[29,7, 54,7], [42,-5, 58,-5, 58,-15, 42,-15, 42,-5], [44,-7, 55,-13], [60,5, 68,5]],
}

static func _chalk(id: StringName) -> ArrayMesh:
	# A broken, dry second pass leaves scuffs alongside the main stroke.
	# Bake once per wall into one opaque surface, without lights or decals.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var pen := SurfaceTool.new()
	pen.begin(Mesh.PRIMITIVE_TRIANGLES)
	var scale_m := 0.0105 if id in [&"ar", &"pump"] else (0.013 if id == &"smg" else 0.016)
	for line: Array in PROFILES[id]:
		var start := Vector3(line[0] - 50, line[1], 0) * scale_m
		for i in range(2, line.size(), 2):
			var stop := Vector3(line[i] - 50, line[i + 1], 0) * scale_m
			var across := start.direction_to(stop).cross(Vector3.BACK)
			var steps := maxi(1, ceili(start.distance_to(stop) / 0.028))
			var a := start
			for n in steps:
				var b := start.lerp(stop, float(n + 1) / steps) + across * rng.randf_range(-0.002, 0.002)
				var width := rng.randf_range(0.006, 0.010)
				_stroke(pen, a, b, across * width, rng.randf_range(0.70, 1.0))
				if rng.randf() < 0.53:
					var scratch := across * width * rng.randf_range(1.3, 1.85)
					_stroke(pen, a + scratch, b + scratch, across * 0.0016, rng.randf_range(0.39, 0.72))
				a = b
			start = stop
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	pen.set_material(mat)
	return pen.commit()

static func _stroke(pen: SurfaceTool, a: Vector3, b: Vector3, half: Vector3, pressure: float) -> void:
	pen.set_color(Color(0.78 * pressure, 0.74 * pressure, 0.63 * pressure))
	for point: Vector3 in [a - half, a + half, b + half, a - half, b + half, b - half]:
		pen.add_vertex(point)
