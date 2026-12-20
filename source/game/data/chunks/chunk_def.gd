class_name ChunkDef
extends Resource
## Static description of a chunk, extracted from its scene (single source of truth = the chunk script), cached by ChunkLibrary.
## Local frame: origin near the primary entry, chunk extends toward -Z, y up. Bounds end exactly on connector planes.

@export var id: StringName
@export var scene_path := ""
@export var biome: StringName = &"warehouse"   ## warehouse | factory | street | rooftop | lab | stairwell | corridor
@export var bounds := AABB()
@export var weight := 1.0
@export var tags := PackedStringArray()         ## combat_room, transit, lane, fork, merge, start, safe
@export var entries: Array = []                 ## ConnectorDef
@export var exits: Array = []                   ## ConnectorDef
@export var spawn_slots: Array = []             ## {pos: Vector3, role: StringName}
@export var cover_points: PackedVector3Array = PackedVector3Array()
@export var anchors: PackedVector3Array = PackedVector3Array()
@export var hazard_slots: Array = []            ## {pos, kind}
@export var wallrun_surfaces := 0
@export var alt_routes := PackedStringArray()   ## e.g. mezzanine, catwalk, interior, rooftop
var nav_verts := PackedVector3Array()           ## collision triangles for the navmesh bake
var nav_mesh: NavigationMesh                    ## baked once per def, shared by every instance

func has_tag(t: String) -> bool:
	return tags.has(t)

func is_fork() -> bool:
	return has_tag("fork") and exits.size() == 2

func is_merge() -> bool:
	return has_tag("merge") and entries.size() == 2

## Y change between the primary entry and the primary exit.
func rise() -> float:
	return (exits[0] as ConnectorDef).pos.y - (entries[0] as ConnectorDef).pos.y if not exits.is_empty() and not entries.is_empty() else 0.0

## Structural variants share a floor plan even if they lead to another storey
## or reverse a turn. Per-room overrides are useful for future authored sets.
@export var layout_group: StringName = &""

func layout_key() -> StringName:
	if layout_group != &"":
		return layout_group
	match id:
		&"atrium_hall", &"atrium_rise", &"atrium_sink": return &"atrium_ring"
		&"garage_deck", &"garage_climb": return &"parking_ramp"
		&"rooftop_run_a", &"rooftop_run_b": return &"roof_bridge"
		&"lab_corridor", &"lab_relay": return &"lab_passage"
		&"corridor_elbow_l", &"corridor_elbow_r": return &"elbow"
		&"stairwell_up", &"stairwell_down": return &"stairwell"
		&"split_fork_up", &"split_fork_down": return &"split_fork"
		&"split_merge_up", &"split_merge_down": return &"split_merge"
	return id

## Optional glass must have a walkable bypass. Both ends are checked when
## linking, so a clipped or broken side cannot become the only way forward.
func has_walkable_exit() -> bool:
	for port: ConnectorDef in exits:
		if not port.is_entry and port.movement == &"walk" and port.usable():
			return true
	return false
