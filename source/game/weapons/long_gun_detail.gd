extends RefCounted
## Model-space millimetres. Static parts are merged by finish and share one mesh per style.
const Finishes := preload("res://game/weapons/weapon_finishes.gd")
static var _cache := {}

static func _pad(c: ChunkBase, p: Vector3, size: Vector3, surface: StringName, r := 1.0, b := Basis.IDENTITY) -> void:
	ChunkDress.bevel_box(c, p * 0.001, size * 0.001, surface, r * 0.001, b)

static func _pin(c: ChunkBase, p: Vector3, axis: Vector3, radius: float, surface: StringName, steps := 12) -> void:
	c.vpipe(p * 0.001, (p + axis) * 0.001, radius * 0.001, surface, steps)

static func _mount(parent: Node3D, code: String, c: ChunkBase) -> void:
	var mesh := ArrayMesh.new()
	for key in c._meshes:
		var s: Dictionary = c._meshes[key]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = s.v
		arrays[Mesh.ARRAY_NORMAL] = s.n
		arrays[Mesh.ARRAY_INDEX] = s.i
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var m := StandardMaterial3D.new()
		m.resource_name = String(key)
		var finish := Finishes.for_surface(m.resource_name)
		m.albedo_color = finish[0]
		m.metallic = finish[1]
		m.roughness = finish[2]
		mesh.surface_set_material(mesh.get_surface_count() - 1, m)
	c.free()
	_cache[code] = mesh
	_attach(parent, code)

static func _attach(parent: Node3D, code: String) -> void:
	var part := MeshInstance3D.new()
	part.name = code
	part.mesh = _cache[code]
	parent.add_child(part)

const BLUE := &"Blue steel"
const EDGE := &"Machined edges"
const DARK := &"Phosphate"
const GRIP := &"Rubber"
const PAINT := &"Witness paint"
const SHELL := &"Polymer"

## A machined ferrule around a clear bore. The cap faces are annular, never a disc across a sight.
static func _ring(c: ChunkBase, y: float, z: float, r: float, bore: float, length: float, finish: StringName) -> void:
	var surface := c._surf(finish)
	var profile := PackedVector2Array([Vector2(bore, 0), Vector2(r - 0.6, 0), Vector2(r, 0.6),
			Vector2(r, length - 0.6), Vector2(r - 0.6, length), Vector2(bore, length)])
	for i in 28:
		var a := i * TAU / 28.0
		var b := (i + 1) * TAU / 28.0
		var left := Vector3(cos(a), sin(a), 0)
		var right := Vector3(cos(b), sin(b), 0)
		for j in profile.size():
			var p := profile[j]
			var q := profile[(j + 1) % profile.size()]
			var n := ((left + right) * 0.5 * (q.y - p.y) - Vector3.BACK * (q.x - p.x)).normalized()
			var index: int = surface.v.size()
			for v: Vector3 in [left * p.x + Vector3.BACK * p.y, right * p.x + Vector3.BACK * p.y,
					right * q.x + Vector3.BACK * q.y, left * q.x + Vector3.BACK * q.y]:
				surface.v.append((v + Vector3(0, y, z)) * 0.001)
				surface.n.append(n)
			surface.i.append_array(PackedInt32Array([index, index + 2, index + 1, index, index + 3, index + 2]))

static func _stock(c: ChunkBase, heel: float, top: float, compact: bool) -> void:
	# Two-piece comb with a sloping nose and an inset release slide above the sling eye.
	var length := 102.0 if compact else 136.0
	var center := heel - 14.0 - length * 0.5
	_pad(c, Vector3(0, top - 20, center), Vector3(49, 18, length), SHELL, 5)
	_pad(c, Vector3(0, top - 13, center + 2), Vector3(36, 7, length - 11), GRIP, 2.8)
	for s: float in [-1, 1]:
		var x := 24.7 * s
		_pad(c, Vector3(x, top - 21, center), Vector3(2.4, 5.2, length - 14), DARK, 0.85)
		_pad(c, Vector3(x, top - 21, center - 16), Vector3(3.0, 1.4, length - 54), EDGE, 0.5)
		_pad(c, Vector3(23 * s, top - 48, heel - 82), Vector3(6, 26, 85), DARK, 2.2)
		_pad(c, Vector3(26.4 * s, top - 48, heel - 84), Vector3(2, 15, 70), GRIP, 0.9)
		for j in 5:
			_pad(c, Vector3(27 * s, top - 48, heel - 59 - 11*j), Vector3(2.8, 12, 4), SHELL, 0.95, Basis(Vector3.RIGHT, -0.29))
		_pin(c, Vector3(21 * s, top - 51, heel - 27), Vector3(6 * s, 0, 0), 9, EDGE)
		_pin(c, Vector3(27 * s, top - 51, heel - 27), Vector3(1 * s, 0, 0), 6.5, GRIP)
		_pad(c, Vector3(22.7 * s, top - 73, heel + 1), Vector3(4, 115, 10), DARK, 1.5)
	for j in 6:
		_pad(c, Vector3(0, top - 8.95, heel - 33 - 9*j), Vector3(30, 2.2, 2.7), SHELL, 0.8)

static func _automatic(c: ChunkBase, compact: bool) -> void:
	var top := 141.0 if compact else 132.0
	var muzzle := -330.0 if compact else -540.0
	var back := 30.0 if compact else 72.0
	var post := 177.0 if compact else 166.0
	_stock(c, 195 if compact else 307, top, compact)
	# Strengthened rear trunnion and scalloped front-sight ears. Keep the iron centre clear.
	_pad(c, Vector3(0, top - 34, back + 6), Vector3(51, 42, 17), DARK, 5.4)
	for s: float in [-1, 1]:
		_pin(c, Vector3(23 * s, top - 33, back + 6), Vector3(5 * s, 0, 0), 6.8, EDGE)
		_pin(c, Vector3(28 * s, top - 33, back + 6), Vector3(1 * s, 0, 0), 3.8, GRIP, 6)
		_pad(c, Vector3(s * 12.5, post - 13, muzzle), Vector3(4, 24, 13), DARK, 1.7, Basis(Vector3.FORWARD, 0.15 * s))
		_pad(c, Vector3(s * 13.9, post - 4, muzzle + 6), Vector3(3.4, 3.6, 2), EDGE, 0.65)
		var x := s * 24.4
		_pad(c, Vector3(x, top - 5, back - 99), Vector3(3.8, 5, 151), DARK, 1.0)
		_pad(c, Vector3(x, top - 34, back - 111), Vector3(3.3, 5.2, 102), EDGE, 0.85)
		if compact:
			# Compact receiver end cap doubles as the folding-stock hinge.
			_pin(c, Vector3(26*s, top - 55, 37), Vector3(0, 46, 0), 6, BLUE)
			for y: float in [top - 51, top - 23]:
				_pin(c, Vector3(26*s, y, 37), Vector3(0, 9, 0), 7.1, EDGE)
		else:
			# Rear aperture windage drum is attached only at the two outer ears.
			_pin(c, Vector3(15*s, 155, -120), Vector3(6*s, 0, 0), 7.9, DARK, 16)
			_pin(c, Vector3(21*s, 155, -120), Vector3(1.6*s, 0, 0), 4.7, EDGE)
			_pad(c, Vector3(22.7*s, 155, -120), Vector3(1.1, 1.1, 6), GRIP, 0.4)
	if compact:
		_ring(c, 114, -358, 17, 10.4, 13, DARK)
	else:
		_ring(c, 105, -575, 14.8, 10.5, 22, DARK)
		_ring(c, 105, -572, 15.1, 14.2, 3, EDGE)

static func _shotgun(c: ChunkBase) -> void:
	_stock(c, 333, 69, false)
	# Rib with relief cuts between the stations. The central bead line stays above the rib.
	_pad(c, Vector3(0, 75.4, -389), Vector3(7.5, 2.4, 444), DARK, 0.65)
	for j in 9:
		_pad(c, Vector3(0, 74, -177 - 53*j), Vector3(6, 6, 12), BLUE, 1)
	_ring(c, 63, -218, 14.8, 10.1, 21, DARK)
	_ring(c, 31, -528, 16, 12, 12, EDGE)
	_ring(c, 63, -518, 14.3, 10.4, 18, BLUE)
	for s: float in [-1, 1]:
		# The receiver tapers onto two shoulders ahead of the wrist.
		_pad(c, Vector3(19.2*s, 63, -45), Vector3(10, 13, 171), DARK, 3.2)
		_pad(c, Vector3(19.2*s, 69.5, -45), Vector3(3.2, 1.6, 162), EDGE, 0.75)
		_pad(c, Vector3(24*s, 33, -50), Vector3(4.3, 7, 126), DARK, 1.4)
		_pad(c, Vector3(25.9*s, 33, -47), Vector3(1.6, 2, 98), EDGE, 0.6)
		_pad(c, Vector3(24*s, 48, 41), Vector3(5, 25, 30), DARK, 2)
		for j in 5:
			_pad(c, Vector3(26.8*s, 48, 29 + j*5), Vector3(1.3, 16, 2.2), BLUE, 0.6, Basis(Vector3.RIGHT, 0.21))
	_pad(c, Vector3(0, 64.5, 66), Vector3(18, 12, 24), GRIP, 3.2)
	for j in 5:
		_pad(c, Vector3(0, 70.7, 59 + 3.5*j), Vector3(13.5, 1.7, 1.75), EDGE, 0.45)
	_pad(c, Vector3(0, 68.3, 48.5), Vector3(5.5, 2.2, 4), PAINT, 0.7)

static func _pump_slide(c: ChunkBase) -> void:
	# Travels as a child of Pump. The thin metal retaining ferrules follow the hand slide.
	for z: float in [-400, -230]:
		_ring(c, 24, z, 32.5, 28.5, 7, DARK)
		_ring(c, 24, z + 1, 32.9, 32, 2.3, EDGE)

static func _rifle(c: ChunkBase) -> void:
	# Raised comb, twin cheek-piece adjustment posts and countersunk locks.
	_pad(c, Vector3(0, 151, 185), Vector3(37, 17, 151), SHELL, 5)
	_pad(c, Vector3(0, 158, 187), Vector3(32, 8, 137), GRIP, 3.4)
	for z: float in [132, 234]:
		_pin(c, Vector3(0, 110, z), Vector3.UP * 37, 8, EDGE)
		for s: float in [-1.0, 1.0]:
			_pin(c, Vector3(s*14, 111, z), Vector3(s*5, 0, 0), 9, DARK)
			_pin(c, Vector3(s*19, 111, z), Vector3(s*2, 0, 0), 5, EDGE, 6)
	_ring(c, 147, -184, 20.8, 14.7, 22, DARK)
	_ring(c, 147, -179, 21.3, 19.8, 3, EDGE)
	_pad(c, Vector3(-19.4, 145, -46), Vector3(4, 10, 103), BLUE, 1.2)
	_pad(c, Vector3(-21.3, 145, -46), Vector3(1.7, 2.7, 87), EDGE, 0.6)

static func _glass(c: ChunkBase) -> void:
	# Mount on the removable Scope itself. Never place a solid cap across the clear ocular opening.
	_ring(c, 0, 211.5, 24.9, 15.6, 14.5, GRIP)
	_ring(c, 0, 222.5, 25.3, 22.8, 2.1, EDGE)
	_ring(c, 0, 185, 23.6, 17.8, 23, DARK)
	_ring(c, 0, 183.5, 23.8, 18, 3.8, EDGE)
	for i in 28:
		var b := Basis(Vector3.BACK, TAU * i / 28.0)
		_pad(c, b * Vector3(0, 23.85, 197), Vector3(2.4, 1.8, 17.5), GRIP, 0.78, b)
	_ring(c, 0, -245, 31.4, 27.1, 11, DARK)
	_ring(c, 0, -235, 31.6, 28.2, 2.8, EDGE)
	_pin(c, Vector3(0, 21, 0), Vector3.UP * 4, 12.2, EDGE, 20)
	_pin(c, Vector3(0, 25, 0), Vector3.UP * 11, 12.6, DARK, 20)
	for i in 18:
		var b := Basis(Vector3.UP, TAU * i / 18.0)
		_pad(c, b * Vector3(0, 30.5, 12.4), Vector3(1.7, 8.5, 1.2), GRIP, 0.45, b)
	_pad(c, Vector3(0, 30.5, 13.4), Vector3(1.5, 6, 0.9), PAINT, 0.3)
	_pin(c, Vector3(-35, 0, -45), Vector3.LEFT * 3, 11.6, EDGE, 18)
	_pin(c, Vector3(-38, 0, -45), Vector3.LEFT * 1.1, 9.6, GRIP, 18)

static func _piece(parent: Node3D, code: String) -> void:
	if parent == null or parent.has_node(code):
		return
	if _cache.has(code):
		_attach(parent, code)
		return
	var c := ChunkBase.new()
	match code:
		"Carbine": _automatic(c, false)
		"Compact": _automatic(c, true)
		"ReceiverTrim": _shotgun(c)
		"ForendBands": _pump_slide(c)
		"RifleComb": _rifle(c)
		"FocusRing": _glass(c)
	_mount(parent, code, c)

static func fit(inst: Node3D, id: StringName) -> void:
	match id:
		&"ar": _piece(inst, "Carbine")
		&"smg": _piece(inst, "Compact")
		&"pump":
			_piece(inst, "ReceiverTrim")
			_piece(inst.find_child("Pump", true, false) as Node3D, "ForendBands")
		&"sniper":
			_piece(inst, "RifleComb")
			_piece(inst.find_child("Scope", true, false) as Node3D, "FocusRing")
