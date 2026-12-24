extends Resource
## Every room's ChunkDef as a file, written by tools/bake_rooms.tscn right before an export. An exported game reads it instead of
## building all rooms once at the first start of a mode. It never lies in the repository: in the editor rooms change every hour.
@export var defs: Array[ChunkDef] = []
@export var nav_verts: Array[PackedVector3Array] = []
@export var nav_meshes: Array[NavigationMesh] = []

func put(def: ChunkDef) -> void:
	defs.append(def)
	nav_verts.append(def.nav_verts)
	nav_meshes.append(def.nav_mesh)

## id -> ChunkDef in the order of `ids`, or empty when the file does not hold exactly these rooms.
func rooms(ids: Array) -> Dictionary:
	var out := {}
	if defs.size() != ids.size() or nav_verts.size() != ids.size() or nav_meshes.size() != ids.size():
		return out
	for i in ids.size():
		if defs[i] == null or defs[i].id != ids[i] or nav_meshes[i] == null:
			return {}
		defs[i].nav_verts = nav_verts[i]
		defs[i].nav_mesh = nav_meshes[i]
		out[ids[i]] = defs[i]
	return out
