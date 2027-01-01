extends Node
## Goes over every finished room and lists what hangs in front of something else on a wall: windows, posts, pipes, beams, other wall things.
## Things placed by hand and things of hall_fill.gd alike, each with the line of code that drew it. The rule is chunks/wall_free.gd.
##   gd.ps1 res://tests/qa_walls.tscn                    all rooms, exit 1 when there is more than what LIMIT allows
##   gd.ps1 res://tests/qa_walls.tscn '--' room_a room_b  only these
const Free := preload("res://game/world/chunks/wall_free.gd")
const LIB := ["hall_kit.gd", "hall_way.gd", "prop_kit.gd", "room_paint.gd", "zmap_ground.gd", "chunk_dress.gd", "chunk_lvl.gd", "chunk_base.gd"]
## Drawing helpers: they say nothing about what is drawn.
const DRAW := ["b", "bar", "drum", "cyl", "pipe", "taper", "draw", "mount", "hang", "put", "wall", "cover", "model", "add", "kit", "_mask_quad", "bevel_box", "_facet",
	"_layered", "_append", "_add_mesh", "_faces", "_frame", "append_cyl", "poly", "box", "boxc", "boxx", "at", "_surf"]
## Functions that build the house itself: what they draw by hand is wall, slab, edge and post. Fittings they call by name still count.
const BUILDERS := ["_layout", "_shell", "_levels", "_dress", "_stairs_and_wells", "_pilasters", "_rooms", "_perimeter", "_quays", "_housing", "_wall_finish", "_factory_dress", "_gallery",
	"_recess", "_stair_dress", "_relay_room", "_top", "_up", "_lab", "_roof_beams", "_slab", "_escalator_dress", "_ceiling", "_bay", "_wing", "_street_facades", "_door_frame", "_storefront",
	"_town_face", "_house", "_facade", "_stair_guides", "_shaft_lining", "_booth", "_extraction_plant", "_fz", "_feed", "_crane", "_yard", "_threshold", "_basement", "_dispatch_door",
	"_dispatch_wing", "_corner", "_bx", "_fx", "_grounds", "_awning", "_workshop", "_void_ring", "_bridge", "_roof", "_walls_up", "_gable", "_long_wall", "_return", "_floors"]
const LINES := ["wall_pipe", "wall_pipe_x", "pipe_collars", "pipe_run", "cable_tray", "hung_pipe", "conduit", "vpipe"]
## What holds the house up hangs over nothing. Other things still must not hang over it.
const STRUCTURE := ["truss_span", "ceiling_beam", "beam_z", "side_wall", "wall_band_x", "face_wall", "door_surround", "door", "open_roof", "timbering", "column", "stairs", "ramp", "railing", "guard", "floor_", "wall_x", "wall_z", "pillar", "_open_stairs"]
const LEAST := 0.07                ## m that two things have to overlap in both directions
## Belongs together although it overlaps: "room|part of the first line|part of the second line" -> reason. "*" = every room.
const ALLOWED := {}
const LIMIT := 304          ## state of 2026-12-31: what is left belongs together (lamp on its post, valve on its pipe, crane before the wall) or is outdoors. Never more.

func _ready() -> void:
	ChunkBase.tracing = true
	ChunkMats.warm()
	var ids: Array = Array(OS.get_cmdline_user_args())
	if ids.is_empty():
		ids = ChunkLibrary.IDS.duplicate()
	var all := 0
	for id: StringName in ids:
		var room := ChunkLibrary.build_node(load(ChunkLibrary.scene_path(id)))
		if room == null:
			print("WALLS %s DOES NOT BUILD" % id)
			all += 1
			continue
		var hits := check(room)
		print("WALLS %s overlaps=%d" % [id, hits.size()])
		for h: String in hits:
			print("  ", id, " | ", h)
		all += hits.size()
		room.free()
	print("WALLS rooms=%d overlaps=%d" % [ids.size(), all])
	AudioDirector.quit_game(0 if all <= LIMIT else 1)

## Who asked for a part: [name for the list, key of the thing it belongs to, function]. A function that draws one thing counts as one thing per
## call; in a function that draws a whole wall or room every line is a thing of its own.
static func _who(by: String) -> String:
	var frames := by.split(" < ")
	var piece := ""
	var own := []
	for i in frames.size():
		var f := frames[i]
		var file := f.get_slice(":", 0)
		var fn := f.get_slice(" ", 1)
		if file == "hall_fill.gd" or file == "kit_fit.gd" and fn == "furnish":
			piece = piece if piece != "" else "model"
			return "fill:%s|fill:%s" % [piece, piece]
		if fn in STRUCTURE or file == "town_wall.gd":       # a house front with its own windows is one piece of the outside
			return "%s|-" % fn
		if fn in DRAW or file in LIB or file.begins_with("dress_") or file.begins_with("sw_") or (file.begins_with("kit_") and not fn == "build"):
			if not fn in DRAW:
				piece = fn
			continue
		own.append(f)
	if own.is_empty():
		return by + "|"
	var fn0: String = (own[0] as String).get_slice(" ", 1)
	if piece == "" and fn0 in BUILDERS:
		return "%s|-" % own[0]
	if piece in LINES:
		return "%s %s|~" % [own[0], piece]
	var whole: bool = own.size() == 1 or (own[1] as String).get_slice(" ", 1) in ["_layout", "build"] or fn0 in ["_layout", "build"]
	if whole:
		return "%s %s|%s" % [own[0], piece, (own[0] as String).get_slice(":", 0) + fn0 + ("" if piece == "" else piece)]
	return "%s < %s %s|%s" % [fn0, own[1], piece, fn0 + own[1]]

static func check(room: ChunkBase) -> Array:
	var free := Free.new()
	var mi := room.get_node("Mesh") as MeshInstance3D
	var from: Array = mi.get_meta(&"from")
	for s in mi.mesh.get_surface_count():
		var v: PackedVector3Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		var mat: StringName = from[s][0]
		if mat in Free.SOFT:
			continue
		var marks: Array = from[s][1]
		for k in marks.size():
			var a: int = marks[k][0]
			var e: int = marks[k + 1][0] if k + 1 < marks.size() else v.size()
			if e <= a:
				continue
			var b := AABB(v[a], Vector3.ZERO)
			for i in range(a + 1, e):
				b = b.expand(v[i])
			free.add(b, mat, _who(marks[k][1]))
	for item: Dictionary in room._kits:
		if is_instance_valid(item.model):
			free.add(ChunkBase.model_aabb(item.model, (item.model as Node3D).transform), &"", "model " + String(item.get("id", item.model.name)))
	var out := {}
	for wall: Array in _faces(room):
		_on_face(room, free, wall, out)
	return out.keys()

## Faces of the walls: [direction it looks, where it is, from, to along it, foot, top], those in one plane joined.
static func _faces(room: ChunkBase) -> Array:
	var planes := {}
	for i in room._cols.size():
		var b := (room._cols[i][0] as Transform3D).basis
		if room._prop_cols.has(i) or absf(b.x.x * b.x.z) > 0.001 or absf(b.y.y) < 0.999:
			continue
		var box := room._col_aabb(i)
		if box.size.y < 1.0:
			continue
		for dir: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
			var axis := 0 if dir.x != 0.0 else 2
			if box.size[2 - axis] < 0.9 or box.size[axis] > 1.6:
				continue
			var at: float = box.end[axis] if dir.x + dir.z > 0.0 else box.position[axis]
			planes.get_or_add([dir, snappedf(at, 0.02)], []).append(Rect2(box.position[2 - axis], box.position.y, box.size[2 - axis], box.size.y))
	var out: Array = []
	for key: Array in planes:
		out.append([key[0], key[1], planes[key]])
	return out

static func _on_face(room: ChunkBase, free: Free, wall: Array, out: Dictionary) -> void:
	var dir: Vector3 = wall[0]
	var axis := 0 if dir.x != 0.0 else 2
	var sgn := dir.x + dir.z
	var things: Array = []                 # [rect, d0, d1, who, kind]
	var rest: Array = []
	for part: Array in free.parts:
		var b: AABB = part[0]
		var a: float = (b.position[axis] - float(wall[1])) * sgn
		var e: float = (b.end[axis] - float(wall[1])) * sgn
		var d0 := minf(a, e)
		var d1 := maxf(a, e)
		if d1 < 0.004 or d0 > 0.32 or d0 < -0.6:
			continue
		var r := Rect2(b.position[2 - axis], b.position.y, b.size[2 - axis], b.size.y)
		var held := 0.0
		for w: Rect2 in wall[2]:
			var q := w.intersection(r.grow(0.001))
			held += q.size.x * q.size.y
		if held < 0.6 * r.grow(0.001).get_area():
			continue
		var foot := r.position.y - _floor_under(room, r.position.y)
		var what := Free.kind(part[1], r.size.x, r.size.y, d0, d1, foot)
		if what == &"thing":
			things.append([r, d0, d1, part[2], what])
		elif what != &"":
			rest.append([r, d0, d1, part[2], what])
	# Parts of one call that touch are one thing.
	var groups: Array = []
	var by_who := {}
	for t: Array in things:
		if (t[3] as String).ends_with("|-") or (t[3] as String).ends_with("|~"):
			rest.append(t)
			continue
		by_who.get_or_add(t[3], []).append(t)
	for who: String in by_who:
		var open: Array = by_who[who]
		while not open.is_empty():
			var g: Array = open.pop_back().duplicate()
			var grew := true
			while grew:
				grew = false
				for i in range(open.size() - 1, -1, -1):
					if (g[0] as Rect2).grow(0.08).intersects(open[i][0]):
						g[0] = (g[0] as Rect2).merge(open[i][0])
						g[1] = minf(g[1], open[i][1])
						g[2] = maxf(g[2], open[i][2])
						open.remove_at(i)
						grew = true
			var r: Rect2 = g[0]
			if r.get_area() > 0.06 and r.size.x < 8.0:
				groups.append(g)
	for i in groups.size():
		var g: Array = groups[i]
		for o: Array in rest:
			if _key(o[3]) == _key(g[3]):
				continue
			if o[4] != &"window" and (o[1] > g[2] - 0.05 or o[2] < g[1] + 0.05):
				continue                       # one runs behind or in front of the other without touching: only windows may not be covered at all
			if o[4] == &"thing" and (o[3] as String).ends_with("|-") and (g[3] as String).contains("window"):
				continue                       # sill, lintel and post beside a window of the same wall
			_note(room, g, o, wall, out)
		for j in i:
			if _key(groups[j][3]) != _key(g[3]):
				_note(room, g, groups[j], wall, out)
	for o: Array in rest:                      # a pipe across a window
		if (o[3] as String).ends_with("|~"):
			for w: Array in rest:
				if w[4] == &"window" and _key(w[3]) != _key(o[3]):
					_note(room, o, w, wall, out)

static func _key(who: String) -> String:
	return who.get_slice("|", 1)

static func _floor_under(room: ChunkBase, y: float) -> float:
	var best := -INF
	for port: ConnectorDef in room._ent + room._ext:
		if port.pos.y <= y + 0.1:
			best = maxf(best, port.pos.y)
	return best if best > -INF else 0.0

static func _note(room: ChunkBase, a: Array, b: Array, wall: Array, out: Dictionary) -> void:
	var q := (a[0] as Rect2).intersection(b[0] as Rect2)
	if q.size.x < LEAST or q.size.y < LEAST:
		return
	var m := (a[0] as Rect2).get_center()
	var pair := "%s OVER %s %s" % [(a[3] as String).get_slice("|", 0), b[4], (b[3] as String).get_slice("|", 0)]
	for rule: String in ALLOWED:
		var r := rule.split("|")
		if (r[0] == "*" or r[0] == String(room.chunk_id)) and pair.contains(r[1]) and pair.contains(r[2]):
			return
	var at := "%s=%.2f looks %s, along %.1f, y %.1f, %.1f x %.1f, covered %.1f x %.1f" % ["x" if (wall[0] as Vector3).x != 0.0 else "z", wall[1], wall[0], m.x, m.y, a[0].size.x, a[0].size.y, q.size.x, q.size.y]
	for known: String in out:                 # one line per pair and 1 m
		if known.begins_with(pair) and (out[known] as Vector2).distance_to(m) < 1.0:
			return
	out[pair + "  @ " + at] = m
