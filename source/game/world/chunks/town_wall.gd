extends RefCounted
## The edges of the open places in town are buildings and no slabs: one material from corner to corner, a foot, piers, windows or gates in a
## row, a finished top and a roof behind it. Every yard and street uses the same two fronts, at any angle, so that a corner cut off at the way
## out is still the same house.
## `a` and `b` lie on the ground at the visible face, `into` points into the place. The collision is one box behind the face.
const THICK := 0.5
const DEEP := 6.0            ## how far roof and side walls run back, only drawn

## Where the pieces stand: x along the front, y up, z out of the wall.
static func _pose(a: Vector3, b: Vector3, into: Vector3) -> Transform3D:
	var along := a.direction_to(b)
	if along.cross(Vector3.UP).dot(into) < 0.0:
		along = -along
		a = b
	return Transform3D(Basis(along, Vector3.UP, along.cross(Vector3.UP)), a)

static func _part(c: ChunkBase, pose: Transform3D, at: Vector3, size: Vector3, mat: StringName) -> void:
	c.vboxc(pose * at, size, mat, pose.basis)

static func _body(c: ChunkBase, pose: Transform3D, long: float, h: float, mat: StringName, deep: float) -> void:
	c.boxx(pose.translated_local(Vector3(long * 0.5, h * 0.5, -THICK * 0.5)), Vector3(long, h, THICK), mat, true)
	if deep > 0.0:
		_part(c, pose, Vector3(long * 0.5, (h - 0.5) * 0.5, -THICK - deep * 0.5), Vector3(long, h - 0.5, deep), mat)

## Brick house. opts: mat, floors [middle of each row of windows], bay (metres between two piers), window Vector2, gates [bay index, ..] (big
## doors on the ground, shut), blind [bay index, ..] (no window on the ground), deep (0 where the next place begins behind the wall).
static func house(c: ChunkBase, a: Vector3, b: Vector3, into: Vector3, h: float, opts := {}) -> void:
	var pose := _pose(a, b, into)
	var long := a.distance_to(b)
	var mat: StringName = opts.get("mat", &"brick")
	var deep: float = opts.get("deep", DEEP)
	_body(c, pose, long, h, mat, deep)
	if deep > 0.0:
		_part(c, pose, Vector3(long * 0.5, h - 1.15, -THICK - deep * 0.5), Vector3(long - 0.1, 1.6, deep - 0.05), &"roof_gravel")      # thick: a flat plate counts as a floor to stand on
	var bays := maxi(1, roundi(long / float(opts.get("bay", 4.4))))
	var bay := long / bays
	var gates: Array = opts.get("gates", [])
	# Foot, bands between the storeys, cornice, coping over the whole wall.
	for i in bays:
		if not i in gates:
			_part(c, pose, Vector3((i + 0.5) * bay, 0.4, 0.05), Vector3(bay, 0.8, 0.1), &"concrete_dark")
			_part(c, pose, Vector3((i + 0.5) * bay, 0.83, 0.07), Vector3(bay, 0.07, 0.14), &"concrete")
	var floors: Array = opts.get("floors", [2.4, 6.0, 9.2])
	for i in range(1, floors.size()):
		_part(c, pose, Vector3(long * 0.5, (float(floors[i - 1]) + floors[i]) * 0.5, 0.05), Vector3(long, 0.2, 0.1), &"concrete")
	_part(c, pose, Vector3(long * 0.5, h - 0.45, 0.12), Vector3(long, 0.16, 0.24), &"concrete")
	_part(c, pose, Vector3(long * 0.5, h - 0.57, 0.08), Vector3(long, 0.1, 0.16), &"concrete_dark")
	_part(c, pose, Vector3(long * 0.5, h + 0.07, -THICK * 0.5 + 0.03), Vector3(long, 0.14, THICK + 0.24), &"concrete")
	for i in bays + 1:
		var x := clampf(i * bay, 0.2, long - 0.2)
		_part(c, pose, Vector3(x, (h - 0.6 + 0.86) * 0.5, 0.07), Vector3(0.4, h - 0.6 - 0.86, 0.14), &"concrete")
		_part(c, pose, Vector3(x, 0.45, 0.09), Vector3(0.5, 0.9, 0.18), &"concrete_dark")
	if long > 9.0:
		var x := bay + 0.42
		c.vpipe(pose * Vector3(x, 0.25, 0.17), pose * Vector3(x, h - 0.6, 0.17), 0.055, &"steel_light", 8)
		for y in range(1, int(h - 0.8), 2):
			_part(c, pose, Vector3(x, y, 0.1), Vector3(0.16, 0.05, 0.2), &"steel")
	var glass: Vector2 = opts.get("window", Vector2(1.5, 1.6))
	for i in bays:
		var x := (i + 0.5) * bay
		if i in gates:
			_gate(c, pose, x, minf(bay - 0.9, 3.6), 3.9)
		for r in floors.size():
			var y: float = floors[r]
			if r == 0 and (i in gates or i in opts.get("blind", [])):
				continue
			_window(c, pose, Vector3(x, y, 0), glass, (i * 7 + r * 3 + int(a.x + a.z)) % 5)

static func _window(c: ChunkBase, pose: Transform3D, at: Vector3, s: Vector2, kind: int) -> void:
	_part(c, pose, at + Vector3(0, 0, 0.02), Vector3(s.x, s.y, 0.05), &"lamp_dim" if kind == 0 else &"glass_dark")
	_part(c, pose, at + Vector3(0, s.y * 0.5 + 0.08, 0.07), Vector3(s.x + 0.34, 0.16, 0.14), &"concrete")
	_part(c, pose, at + Vector3(0, -s.y * 0.5 - 0.06, 0.1), Vector3(s.x + 0.34, 0.12, 0.2), &"concrete")
	for x: float in [-s.x * 0.5, 0.0, s.x * 0.5]:
		_part(c, pose, at + Vector3(x, 0, 0.06), Vector3(0.07, s.y, 0.05), &"trim")
	_part(c, pose, at + Vector3(0, s.y * 0.16, 0.055), Vector3(s.x, 0.06, 0.04), &"trim")
	if kind == 3:                                                      # blind half down behind the glass bars
		_part(c, pose, at + Vector3(0, s.y * 0.28, 0.05), Vector3(s.x - 0.08, s.y * 0.44, 0.02), &"slab_pale")

## Shut double gate of boards in a concrete frame, with its lamp.
static func _gate(c: ChunkBase, pose: Transform3D, x: float, w: float, h: float) -> void:
	for s: float in [-1.0, 1.0]:
		_part(c, pose, Vector3(x + s * (w * 0.5 + 0.14), h * 0.5, 0.09), Vector3(0.28, h, 0.18), &"concrete")
		_part(c, pose, Vector3(x + s * w * 0.25, h * 0.5 - 0.02, 0.03), Vector3(w * 0.5 - 0.05, h - 0.04, 0.06), &"paint_green")
		for y: float in [0.35, h * 0.5, h - 0.35]:
			_part(c, pose, Vector3(x + s * w * 0.25, y, 0.075), Vector3(w * 0.5 - 0.2, 0.16, 0.03), &"trim")
		_part(c, pose, Vector3(x + s * 0.2, 1.1, 0.09), Vector3(0.05, 0.4, 0.06), &"steel_light")
		_part(c, pose, Vector3(x + s * (w * 0.5 - 0.14), 0.45, 0.12), Vector3(0.24, 0.9, 0.24), &"concrete_dark")
	_part(c, pose, Vector3(x, h + 0.14, 0.11), Vector3(w + 0.56, 0.28, 0.22), &"concrete")
	_part(c, pose, Vector3(x, h + 0.5, 0.16), Vector3(0.5, 0.14, 0.26), &"trim")
	_part(c, pose, Vector3(x, h + 0.42, 0.18), Vector3(0.4, 0.04, 0.18), &"lamp_warm")

## Goods shed: concrete foot, ribbed sheet between columns, a band of windows under an eave, the roof rising behind it.
## opts: mat, bay, gates [bay index, ..], deep, windows (false: none)
static func shed(c: ChunkBase, a: Vector3, b: Vector3, into: Vector3, h: float, opts := {}) -> void:
	var pose := _pose(a, b, into)
	var long := a.distance_to(b)
	var mat: StringName = opts.get("mat", &"corrugated")
	var deep: float = opts.get("deep", DEEP)
	_body(c, pose, long, h, mat, deep)
	var bays := maxi(1, roundi(long / float(opts.get("bay", 5.4))))
	var bay := long / bays
	var gates: Array = opts.get("gates", [])
	for i in bays:
		if not i in gates:
			_part(c, pose, Vector3((i + 0.5) * bay, 0.6, 0.05), Vector3(bay, 1.2, 0.1), &"concrete_dark")
			_part(c, pose, Vector3((i + 0.5) * bay, 1.24, 0.07), Vector3(bay, 0.08, 0.14), &"concrete")
	for y: float in [h * 0.5, h - 0.42] if h > 6.5 else [h - 0.42]:
		_part(c, pose, Vector3(long * 0.5, y, 0.05), Vector3(long, 0.16, 0.1), &"trim")
	for i in bays + 1:
		var x := clampf(i * bay, 0.14, long - 0.14)
		_part(c, pose, Vector3(x, h * 0.5 - 0.1, 0.09), Vector3(0.28, h - 0.2, 0.18), &"trim")
		_part(c, pose, Vector3(x, 0.3, 0.12), Vector3(0.46, 0.6, 0.24), &"concrete")
	# Eave with a gutter, the sheet roof behind it.
	_part(c, pose, Vector3(long * 0.5, h + 0.02, 0.1), Vector3(long, 0.3, 0.5), &"trim")
	_part(c, pose, Vector3(long * 0.5, h + 0.1, 0.4), Vector3(long, 0.16, 0.16), &"steel_light")
	if deep > 0.0:
		_part(c, pose, Vector3(long * 0.5, h - 1.13, -THICK - deep * 0.5), Vector3(long - 0.06, 1.6, deep - 0.05), &"corrugated")
	if opts.get("windows", true) and h > 6.5:
		for i in bays:
			var w := bay - 1.1
			var at := pose * Vector3((i + 0.5) * bay, h - 1.75, 0.0)
			ChunkDress.bay_window_cool(c, at, w, 1.9, pose.basis.z, i)
	for i: int in gates:
		if i < bays:
			_gate(c, pose, (i + 0.5) * bay, minf(bay - 1.0, 3.6), 3.7)

## Wall of a yard: concrete panels between piers, a foot, a coping that throws the rain off.
static func yard(c: ChunkBase, a: Vector3, b: Vector3, into: Vector3, h: float) -> void:
	var pose := _pose(a, b, into)
	var long := a.distance_to(b)
	_body(c, pose, long, h, &"concrete", 0.0)
	var bays := maxi(1, roundi(long / 3.6))
	for y: float in [0.3, h * 0.36, h * 0.68]:
		var foot := y == 0.3
		_part(c, pose, Vector3(long * 0.5, y, 0.03 if foot else 0.004), Vector3(long, 0.6 if foot else 0.05, 0.06 if foot else 0.02), &"concrete_dark")
	for i in bays + 1:
		var x := clampf(i * long / bays, 0.2, long - 0.2)
		_part(c, pose, Vector3(x, h * 0.5 + 0.03, 0.07), Vector3(0.4, h + 0.06, 0.14), &"concrete_dark")
	_part(c, pose, Vector3(long * 0.5, h + 0.07, -THICK * 0.5), Vector3(long, 0.14, THICK + 0.26), &"concrete_dark")
