extends RefCounted
## The maps of the 1 v 1 duel, built into the range shell. No network state: both peers generate the same collision from the map ID.
## The ring is duel_ring.gd, the four halls are duel_halls.gd.

const INDUSTRIAL := preload("res://game/world/industrial.gd")
const FREIGHT := 1
const TURBINE := 2
const SKYBRIDGE := 3
const RELAY := 4
const RING := 5             ## what the option "map": 0 means in a duel. The range itself stays for Training.
const IDS := {FREIGHT: &"freight_yard", TURBINE: &"turbine_bay", SKYBRIDGE: &"skybridge", RELAY: &"relay_court", RING: &"last_count"}
## Air of each hall: the themes of the Push halls (FxDirector.BIOMES).
const AIR := {FREIGHT: &"hall", TURBINE: &"hall", SKYBRIDGE: &"hall", RELAY: &"hall", RING: &"hall"}
## One calm floor per hall instead of the marked one of the range.
const FLOOR := {FREIGHT: &"slab_pale", TURBINE: &"floor_worn", SKYBRIDGE: &"slab_pale", RELAY: &"concrete_dark", RING: &"concrete_dark"}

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
		elif child is OmniLight3D and map_id != RING:
			child.queue_free()
	# The bake for the export and the surveys build a map into an empty holder, without the hall of the range.
	var hall_floor := room.get_node_or_null(^"Floor")
	var ground: Array[Node] = []
	if hall_floor != null:
		ground = hall_floor.find_children("*", "MeshInstance3D", true, false)
	if not ground.is_empty():
		(ground[0] as MeshInstance3D).material_override = ChunkMats.get_mat(FLOOR[map_id])
	var shell := INDUSTRIAL.new()
	shell._shell(40.0, 40.0, 8.0, map_id == RING)
	shell._flush(room)
	shell.free()
	var layout := (load("res://game/world/duel_ring.gd" if map_id == RING else "res://game/world/duel_halls.gd") as GDScript).new() as ChunkBase
	layout.name = "OnlineMap"
	# Built under a name of its own: the Push room "skybridge" brought its clock, windsocks and boards into the duel.
	layout.chunk_id = IDS[map_id] if map_id == RING else StringName("duel_" + IDS[map_id])
	layout.build_static()
	layout.chunk_id = IDS[map_id]
	room.add_child(layout)
	# Only the lamps: loose things and gadgets have no place in a match for two.
	layout._dyn_specs = layout._dyn_specs.filter(func(spec: Dictionary) -> bool: return spec["kind"] == &"light")
	layout.build_dynamic()
	for child in room.get_children():
		if child is DirectionalLight3D and map_id == FREIGHT:
			child.light_color = Color("ffb679")               # last sun
	# FxDirector reads the air from the root of the scene.
	(room.owner if room.owner != null else room).set_meta(&"fx_biome", AIR[map_id])
