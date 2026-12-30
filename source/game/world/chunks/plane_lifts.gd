extends RefCounted
## How far the faces of one room move out of a plane they would share (ChunkBase._free_place), in the order in which the room asks.
## That search is a quarter of the build of a room. An export does it once (tools/bake_rooms.gd), the game reads the result. Without
## the file, in the editor and in tests, every room searches for itself, so nothing here can be out of date.
const BOOK := "res://game/data/chunks/plane_lifts.res"
static var stored := {}                ## chunk id + variant -> [faces asked, moved, soft]
static var recording := false          ## only while an export is prepared

var reading := false
var asked := 0
var moved := PackedFloat32Array()      ## number of the face, metres, number of the next face that moves, metres, ...
var soft := PackedFloat32Array()       ## stains and panes: number of the mesh, material, first corner, axis, metres, ...
var _due := -1
var _at := 0
var _want := 0
var _soft_at := 0
var _mesh_no := 0

static func read() -> void:
	if stored.is_empty() and ResourceLoader.exists(BOOK):
		stored = (load(BOOK) as Resource).get("rooms")

## Null: the room searches and nobody writes it down.
static func of_room(key: String) -> RefCounted:
	if key == "":
		return null
	var it: RefCounted = null
	if recording:
		it = new()
	elif stored.has(key):
		it = new()
		it.open(stored[key])
	return it

func open(row: Array) -> void:
	reading = true
	_want = row[0]
	moved = row[1]
	soft = row[2]
	_due = int(moved[0]) if moved.size() > 0 else -1

func next() -> float:
	asked += 1
	if asked != _due:
		return 0.0
	var by := moved[_at + 1]
	_at += 2
	_due = int(moved[_at]) if _at < moved.size() else -1
	return by

func note(by: float) -> float:
	asked += 1
	if by == 0.0:
		return by
	moved.append(asked)
	moved.append(by)
	return moved[-1]                   # as short as in the file, so that both ways draw the same corner

func note_soft(mat: int, corner: int, axis: int, by: float) -> float:
	soft.append_array(PackedFloat32Array([_mesh_no, mat, corner, axis, by]))
	return soft[-1]

func mesh_done() -> void:
	_mesh_no += 1

## The stored moves of stains and panes in the mesh that is being finished.
func settle(meshes: Dictionary, mats: Array) -> void:
	while _soft_at < soft.size() and int(soft[_soft_at]) == _mesh_no:
		var mat := int(soft[_soft_at + 1])
		var e: Dictionary = meshes.get(mats[mat], {})
		if e.is_empty():
			return
		var v: PackedVector3Array = e["v"]
		while _soft_at < soft.size() and int(soft[_soft_at]) == _mesh_no and int(soft[_soft_at + 1]) == mat:
			var corner := int(soft[_soft_at + 2])
			for q in 4:
				var p := v[corner + q]
				p[int(soft[_soft_at + 3])] += soft[_soft_at + 4]
				v[corner + q] = p
			_soft_at += 5
		e["v"] = v

func finish(key: String) -> void:
	if recording and not reading:
		stored[key] = [asked, moved, soft]
	elif reading and (asked != _want or _at != moved.size() or _soft_at != soft.size()):
		push_error("Stored plane layers of %s do not belong to this room: %d faces instead of %d" % [key, asked, _want])
