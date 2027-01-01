extends RefCounted
## One question for everything that hangs on a wall: is the wall behind it free? No window, post, pipe, beam or other wall thing under it.
## hall_fill.gd asks before it hangs something, tests/qa_walls.gd asks it of every finished room, things placed by hand included.
const OPENING: Array[StringName] = [&"pane_warm", &"pane_cool", &"pane_sun", &"glass_dark"]
const SOFT: Array[StringName] = [&"contact", &"grime", &"grime_heavy", &"stain", &"stain_heavy", &"wet_film", &"soil_soft", &"moss_soft", &"sand_soft"]
const PROUD := 0.13                 ## dado, cap rail and skirting stay below this, things may hang in front of them
const LONG := 2.5
const CELL := 2.0

var parts: Array = []               ## [AABB, material, what drew it]
var _cells := {}

## From the surfaces of a room that is still being drawn. Works on single triangles, that is fine enough for a pane or a post.
static func of_layout(room: ChunkBase) -> RefCounted:
	var free := new()
	for mat: StringName in room._meshes:
		if mat in SOFT:
			continue
		var v: PackedVector3Array = room._meshes[mat]["v"]
		var ix: PackedInt32Array = room._meshes[mat]["i"]
		for k in range(0, ix.size() - 2, 3):
			free.add(AABB(v[ix[k]], Vector3.ZERO).expand(v[ix[k + 1]]).expand(v[ix[k + 2]]), mat)
	for item: Dictionary in room._kits:
		free.add(ChunkBase.model_aabb(item.model, (item.model as Node3D).transform), &"")
	return free

func add(b: AABB, mat: StringName, by := "") -> void:
	var i := parts.size()
	parts.append([b, mat, by])
	for x in range(floori(b.position.x / CELL), floori(b.end.x / CELL) + 1):
		for z in range(floori(b.position.z / CELL), floori(b.end.z / CELL) + 1):
			_cells.get_or_add(Vector2i(x, z), []).append(i)

## Forgets everything after the first n parts: a group of pieces that did not fit is taken back.
func keep(n: int) -> void:
	parts.resize(n)

func near(b: AABB) -> Dictionary:
	var out := {}
	for x in range(floori(b.position.x / CELL), floori(b.end.x / CELL) + 1):
		for z in range(floori(b.position.z / CELL), floori(b.end.z / CELL) + 1):
			for i: int in _cells.get(Vector2i(x, z), []):
				if i < parts.size():
					out[i] = true
	return out

## What a part on a wall is. w, h: its size on the wall, d0, d1: from where to where it stands out of the wall, foot: its height over the floor.
static func kind(mat: StringName, w: float, h: float, d0: float, d1: float, foot: float) -> StringName:
	if d1 < 0.004 or d0 > 0.9:
		return &""
	if mat in OPENING and w * h > 0.05 and d1 < 0.35:
		return &"window"
	if d0 < 0.3 and d1 > 1.6 and w < 1.2 and h < 1.2:
		return &"beam"
	if h >= 2.4 and w <= 0.6 and d1 > 0.1:
		return &"post"
	if w >= LONG and h <= 0.75 and d1 > PROUD:
		return &"pipe"
	if d1 <= PROUD and (w >= LONG or h >= 5.0 or foot < 0.35 or (h < 0.2 and w > 0.8)):
		return &""                         # dado, rail, skirting, painted field: the skin of the wall
	return &"thing"

## The first thing in the way of a piece that is to hang on the wall face `face`, looking along `dir`: lo..hi along the wall, y0..y1 high, `deep` thick.
## `fine`: kinds that may be there.
func blocker(dir: Vector3, face: float, lo: float, hi: float, y0: float, y1: float, deep: float, floor_y: float, fine: Array = []) -> String:
	var axis := 0 if dir.x != 0.0 else 2
	var sgn := dir.x + dir.z
	var area := AABB()
	area.position[axis] = minf(face - sgn * 0.02, face + sgn * deep)
	area.size[axis] = deep + 0.02
	area.position[2 - axis] = lo
	area.size[2 - axis] = hi - lo
	area.position.y = y0
	area.size.y = y1 - y0
	for i: int in near(area.grow(0.2)):
		var b: AABB = parts[i][0]
		var mat: StringName = parts[i][1]
		var gap := 0.18 if mat in OPENING else 0.03             # a window has a frame and wants air around it
		if not b.grow(gap).intersects(area):
			continue
		var a := (b.position[axis] - face) * sgn
		var e := (b.end[axis] - face) * sgn
		var what := kind(mat, b.size[2 - axis], b.size.y, minf(a, e), maxf(a, e), b.position.y - floor_y)
		if what != &"" and not what in fine and b.size.x + b.size.y + b.size.z > 0.12:
			return what
	return ""
