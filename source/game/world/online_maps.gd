extends ChunkBase
## Four rotationally symmetric layouts in the range shell. No network state, loot
## or moving obstacles. Both peers generate the same collision from the map ID.

const INDUSTRIAL := preload("res://game/world/industrial.gd")
const HVAC := preload("res://game/world/chunks/sw_hvac.gd")
const FREIGHT := 1
const TURBINE := 2
const SKYBRIDGE := 3
const RELAY := 4
const RING := 5             ## what the option "map": 0 means in a duel. The range itself stays for Training.
const IDS := {FREIGHT: &"freight_yard", TURBINE: &"turbine_bay", SKYBRIDGE: &"skybridge", RELAY: &"relay_court", RING: &"last_count"}
const TITLES := {&"freight_yard": "FREIGHT", &"turbine_bay": "TURBINE", &"skybridge": "SKYBRIDGE", &"relay_court": "RELAY COURT"}

static func build(room: Node3D, map_id: int) -> void:
	if map_id not in IDS:
		return
	# Original training props have collision, a separate visual kit, and trim
	# batched together with the industrial roof. Replace all three together.
	for child in room.get_children():
		if child.name in [&"Floor", &"WallN", &"WallS", &"WallE", &"WallW", &"PlayerClip"]:
			continue
		if child is StaticBody3D or child is MultiMeshInstance3D or child.name in [&"RangeFixtures", &"OnlineMap", &"SpikeWall"] or child is TargetDummy or child is ExplosiveBarrel or child is LashableProp:
			room.remove_child(child)
			child.queue_free()
	var shell := INDUSTRIAL.new()
	shell._shell(40.0, 40.0, 8.0)
	shell._flush(room)
	shell.free()
	var layout := (load("res://game/world/duel_ring.gd" if map_id == RING else "res://game/world/online_maps.gd") as GDScript).new() as ChunkBase
	layout.name = "OnlineMap"
	layout.chunk_id = IDS[map_id]
	layout.build_static()
	room.add_child(layout)

func _layout() -> void:
	set_bounds(-20, 20, 0, 15, -20, 20)
	for side: float in [-1.0, 1.0]:
		var coat := &"paint_blue" if side < 0 else &"paint_red"
		ChunkDress.side_wall(self, side * 20, -side, -20, 20, 0, 8, coat, 1.4, 5)
		# A solid screen at each start breaks sightlines. Both exits and the
		# cross aisle behind the screen remain wide enough for a running start.
		var screen := Vector3(0, 0, 10.25 * side)
		box(screen, Vector3(3.8, 2.85, 1.2), &"steel", true)
		if chunk_id in [&"skybridge", &"relay_court"]:
			# Block elevated opening shots without closing either lateral exit.
			box(screen + Vector3.UP * 2.85, Vector3(3.8, 1.45, 1.2), &"panel_green", true)
			for wing: float in [-1, 1]:
				var length := 3.55 if chunk_id == &"relay_court" else 3.0
				box(Vector3(1.76 * wing, 0, (10.85 + length * 0.5) * side), Vector3(0.28, 4.3, length), &"panel_green", true)
				vbox(Vector3(1.76 * wing, 0.6, (10.85 + length) * side), Vector3(0.3, 2.4, 0.04), &"lamp_dim")
		for face: float in [-1.0, 1.0]:
			var front := screen + Vector3.BACK * face * 0.62
			vbox(front + Vector3.UP * 0.18, Vector3(3.58, 2.48, 0.05), coat)
			vbox(front + Vector3.UP * 2.42, Vector3(3.24, 0.065, 0.07), &"lamp_white")
			_sign(TITLES[chunk_id] + "  /  0", side, face, front)
		for lane: float in [-1.0, 1.0]:
			vbox(Vector3(3.2 * lane, 0.005, side * 12.5), Vector3(0.1, 0.008, 8), &"paint_white")
			# Floor arrows point to both ways around the spawn screen.
			for dz: float in [-1.0, 1.0]:
				vbar(Vector3(lane * 1.65, 0.012, side * 14 + dz * 0.48), Vector3(lane * 2.4, 0.012, side * 14), 0.14, &"paint_yellow", 0.008)
		if chunk_id == &"freight_yard":
			_freight(side)
		elif chunk_id == &"turbine_bay":
			_turbine(side)
		elif chunk_id == &"relay_court":
			_relay_house(side, coat)
	if chunk_id == &"freight_yard":
		_gantry(0, 13, 9.0)
	elif chunk_id == &"relay_court":
		box(Vector3(0, 7.4, 0), Vector3(26, 0.34, 0.74), &"paint_yellow")
		for x in [-3, 3]:
			anchor(Vector3(x, 7.35, 0))
			vbox(Vector3(x, 7.34, 0), Vector3(2.4, 0.06, 0.35), &"lamp_warm")
	elif chunk_id == &"skybridge":
		var garden := SkyGarden.new()
		garden.name = "AtriumGarden"
		garden.chunk_id = chunk_id
		garden.position.z = 21.0
		garden.build_static()
		add_child(garden)
	else:
		# Pass underneath at full height or reach the connecting deck from above.
		box(Vector3(0, 3.25, 0), Vector3(5, 0.55, 3.6), &"steel")
		for face: float in [-1.0, 1.0]:
			vbox(Vector3(0, 3.45, face * 1.81), Vector3(5, 0.22, 0.04), &"hazard")

func _sign(prefix: String, side: float, face: float, front: Vector3) -> void:
	var label := Label3D.new()
	label.text = prefix + ("1" if side > 0 else "2")
	label.font = UiStyle.head_font()
	label.font_size = 96
	label.pixel_size = 0.004
	label.outline_size = 0
	label.position = front + Vector3(0, 1.5, 0.04 * face)
	label.rotation.y = PI if face < 0 else 0.0
	label.shaded = true
	add_child(label)

func _kit_cover(id: StringName, p: Vector3, size: Vector3) -> void:
	colbox(p, size)
	ChunkDress.kit(self, id, p, size)

func _gantry(z: float, reach: float, height: float) -> void:
	for end: float in [-reach, reach]:
		box(Vector3(end, 0, z), Vector3(0.8, height, 0.8), &"steel", true)
		vbox(Vector3(end, 0.65, z), Vector3(0.83, 0.55, 0.83), &"hazard")
	box(Vector3(0, height, z), Vector3(2 * reach + 0.8, 0.62, 0.8), &"paint_yellow")
	vbox(Vector3(0, height + 0.52, z), Vector3(2 * reach + 0.9, 0.1, 0.91), &"trim")
	ChunkDress.truss_span(self, -reach, reach, z, height + 1.6, 0.95)
	for x in [-4, 4]:
		vbox(Vector3(x, height - 0.05, z), Vector3(4, 0.05, 0.35), &"lamp_warm")

func _freight(s: float) -> void:
	# Staggered container stacks form a wallrun canyon. The shorter outside
	# containers give a two-stage approach to the crane from either end.
	for tier in 3:
		var outer := tier == 2
		var base := Vector3(11 * s, 0, -6.5 * s) if outer else Vector3(6 * s, tier * 2.6, 2 * s)
		var size := Vector3(2.8, 2.6, 7 if outer else 10)
		var panel := &"panel_sand" if outer else (&"panel_blue" if s < 0 else &"corrugated_rust")
		box(base, size, panel, true)
		ChunkDress.container_detail(self, base, size, -s if outer else s)
	_kit_cover(&"pallet_boxes", Vector3(s * 11, 0, -s * 11.2), Vector3(1.6, 1.25, 1.45))
	_kit_cover(&"ibc_tote", Vector3(s * 10, 0, s * 5), Vector3(1.3, 1.2, 1.15))
	_kit_cover(&"pallet_drums", Vector3(s * 15, 0, s * 9), Vector3(1.8, 1.3, 1.4))
	for z in range(-14, 15, 3):
		vbox(Vector3(8.6 * s, 0.005, z), Vector3(0.13, 0.008, 1.55), &"paint_yellow")

func _turbine(s: float) -> void:
	var x := 5 * s
	box(Vector3(x, 0, 0), Vector3(5, 5.2, 6), &"panel_green", true)
	for face: float in [-1.0, 1.0]:
		HVAC._fan(self, Vector3(x, 2.55, 3.01 * face), Basis(Vector3.RIGHT, face * PI / 2), 2.12)
		vbox(Vector3(x, 4.93, 3.02 * face), Vector3(4.4, 0.1, 0.08), &"lamp_white")
	# Four opposing approaches to two elevated maintenance decks.
	box(Vector3(12 * s, 0, 0), Vector3(4, 2.6, 6), &"steel", true)
	for end: float in [-1.0, 1.0]:
		ramp(Vector3(12 * s, 0, 11 * end), Vector3(12 * s, 2.6, 3 * end), 4, &"steel_light")
		_kit_cover(&"tool_chest", Vector3(7.5 * s, 0, 8 * end), Vector3(1.55, 1, 0.85))
		_kit_cover(&"pallet_boxes", Vector3(16 * s, 0, 5.5 * end), Vector3(1.65, 1.5, 1.3))
	_kit_cover(&"electrical_cabinet_wide", Vector3(13 * s, 2.603, 0), Vector3(1.5, 1.85, 0.75))
	_gantry(6 * s, 8.5, 8)

# Keep the Endless garden bridge and its planting kit in their authored coordinates.
# Shorter galleries leave a clear cross aisle behind the foot of every staircase.
class SkyGarden extends "res://game/world/chunks/chunk_atrium_garden.gd":
	const MID := -21.0

	func _layout() -> void:
		set_bounds(-15, 15, 0, 10, MID - 14, MID + 14)
		_bridge()
		var plants := Vegetation.new(self)
		for side: float in [-1, 1]:
			var x := 11.5 * side
			floor_(x - 3, x + 3, MID - 6, MID + 6, DECK, &"steel", 0.38)
			box(Vector3(14.75 * side, 0, MID), Vector3(0.5, 9, 15), &"concrete", true)
			for end: float in [-1, 1]:
				var foot := Vector3(x, 0, MID + end * 13.75)
				var landing := Vector3(x, DECK, MID + end * 6)
				stairs(foot, landing, 3.2, &"steel")
				var edge := Vector3(8.6 * side, DECK, landing.z)
				railing(edge, edge - Vector3.BACK * end * 3.8)
				pillar(Vector3(9 * side, 0, MID + end * 5.55), 3.62, 0.44)
				var bed := Vector3(5.75 * side, 0, MID + 5.5 * end)
				_bed(plants, bed, 1.45 if end == side else 0.85)
				vboxc(Vector3(side * 14.45, 6.9, MID + 3 * end), Vector3(0.05, 2.85, 5.85), &"pane_cool")
			for y: float in [0.18, 3.25, 4.1]:
				vpipe(Vector3(14.39 * side, y, MID - 7.5), Vector3(14.39 * side, y, MID + 7.5), 0.09, &"pipe_brass")
			# Suspension stays from _bridge meet the two steel cross beams.
			var z := MID + side * 3
			boxc(Vector3(0, 8.42, z), Vector3(29, 0.26, 0.30), &"steel")
			var hook := Vector3(2.7 * side, 8.17, z)
			box(hook, Vector3(1.05, 0.12, 0.48), &"paint_yellow")
			anchor(hook)
			vboxc(hook - Vector3.UP * 0.018, Vector3(0.72, 0.036, 0.24), &"lamp_warm")
			# Solid braces and planting beds keep the outer lanes from dominating.
			box(Vector3(5.75 * side, 0, MID), Vector3(0.65, 3.68, 0.65), &"steel", true)
			_bed(plants, Vector3(15.85 * side, 0, MID - 10 * side), 1.15)
		plants.finish()

	# The dynamic instance has no scene path for ChunkLvl's per-scene support
	# cache. All walkable surfaces above have explicit collision.
	func _support_tops() -> void:
		_vis_tops.clear()

## A through passage on the ground, two opposite flights and an open firing gallery.
## Rotate the whole building 180 degrees for the other team.
func _relay_house(s: float, coat: StringName) -> void:
	var deck := Vector3(9 * s, 3, 4 * s)
	var worklight := OmniLight3D.new()
	worklight.position = deck + Vector3.DOWN * 0.44
	worklight.light_color = Color("ffdb9a")
	worklight.light_energy = 1.65
	worklight.omni_range = 5.7
	add_child(worklight)
	box(deck, Vector3(8, 0.4, 8), &"steel_light")
	box(deck + Vector3.UP * 3.8, Vector3(8, 0.32, 8), &"panel_green")
	for dx: float in [-1, 1]:
		var x := (9 + dx * 3.83) * s
		for z in [0.17, 7.83]:
			box(Vector3(x, 0, z * s), Vector3(0.34, 6.8, 0.34), &"steel", true)
			vbox(Vector3(x, 0.3, z * s), Vector3(0.36, 0.58, 0.36), &"hazard")
		# Offset side doors and high windows leave the cross aisle open at z = 4.
		for z in [1.32, 6.68]:
			box(Vector3(x, 0, z * s), Vector3(0.28, 3, 2.0), &"brick_dark", true)
			box(Vector3(x, 3.4, z * s), Vector3(0.28, 1.05, 2.0), coat)
			vbox(Vector3(x, 4.45, z * s), Vector3(0.35, 0.06, 2), &"steel_light")
		box(Vector3(x, 5.86, 4 * s), Vector3(0.29, 0.94, 7.32), coat)
		for y in [3.05, 6.84]:
			vbox(Vector3(x, y, 4 * s), Vector3(0.41, 0.13, 8.04), &"trim")
		vbox(Vector3(x, 6.05, 4 * s), Vector3(0.31, 0.07, 4.85), &"lamp_dim")
		# The stair on the spawn side climbs on the inside, the other climbs outside.
		var stair_x := (9 - dx * 2) * s
		var edge := (4 + dx * 4) * s
		stairs(Vector3(stair_x, 0, edge + dx * s * 6), Vector3(stair_x, 3.4, edge), 2.6, &"steel")
		vbox(Vector3(stair_x, 3.4, edge - dx * s * 0.13), Vector3(2.6, 0.012, 0.24), &"hazard")
		for y in [0.0, 3.4]:
			var pier := Vector3((9 + dx * 2.65) * s, y, edge - dx * s * 0.17)
			box(pier, Vector3(2.02, 3 if y == 0 else 2.46, 0.29), &"corrugated", true)
		box(Vector3(9 * s, 5.86, edge - dx * s * 0.17), Vector3(7.32, 0.94, 0.3), coat)
		vbox(Vector3(9 * s, 5.97, edge), Vector3(5, 0.08, 0.075), &"lamp_white")
		vbox(Vector3(9 * s, 2.92, (4 + dx * 2.45) * s), Vector3(4.2, 0.08, 0.24), &"lamp_warm")
	box(Vector3(9 * s, 7.12, 0), Vector3(0.6, 0.28, 0.64), &"steel")
	_kit_cover(&"electrical_cabinet_wide", Vector3(11.5 * s, 3.4, 5.4 * s), Vector3(1.6, 1.68, 0.66))
	_kit_cover(&"pallet_drums", Vector3(14.9 * s, 0, -4.7 * s), Vector3(1.7, 1.28, 1.45))
	# Split the central duel into short peeks without blocking the straight run between screens.
	var relay := Vector3(2.65 * s, 0, 2.3 * s)
	box(relay, Vector3(1.55, 2.46, 2.9), &"panel_blue", true)
	for y in [0.0, 2.32]:
		vbox(relay + Vector3.UP * y, Vector3(1.59, 0.14, 2.94), &"trim")
	for i in 6:
		vbox(relay + Vector3(-0.79 * s, 1.34 + 0.13 * i, 0), Vector3(0.05, 0.065, 2.25), &"steel_light")
	for dx in [-0.48, 0.48]:
		vcyl(relay + Vector3(dx, 2.46, 0), 0.14, 0.19, &"steel_light", 12)
		vcyl(relay + Vector3(dx, 2.65, 0), 0.1, 0.065, &"lamp_dim", 12)
	for dz in [-1, 1]:
		vbox(relay + Vector3(0, 1.94, dz * 1.46), Vector3(1.34, 0.19, 0.055), &"hazard")
	vbox(relay + Vector3(-0.79 * s, 0.98, 0), Vector3(0.06, 0.09, 2.25), &"lamp_cool")
