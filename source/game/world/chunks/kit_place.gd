extends "res://game/world/chunks/kit_fit.gd"
## Places that are understood at one glance (ROOMSB, 2026-12-31): few large things with a reason, in groups beside a free way. Vehicles, goods in
## one stack, one board that says where the ways go. Everything here is drawn with the pieces the game already has.
const Vehicle := preload("res://game/world/chunks/sw_vehicle.gd")
const Trucks := preload("res://game/world/chunks/dress_b.gd")
const Town := preload("res://game/world/chunks/kit_town.gd")

func _init(room: ChunkBase) -> void:
	super(room)

## Parked work van, 1.9 x 4.4 m, nose towards +Z at quarter turn 0. Cover behind both sides and both ends.
## variant: 0 plain, 1 tool bay open, 2 cooling box, 3 crew windows.
func van(x: float, z: float, quarter: int, paint: StringName, variant := 0, y := 0.0) -> void:
	var p := Vector3(x, y, z)
	var along_x := quarter % 2 != 0
	var size := Vector3(4.4, 0.9, 1.9) if along_x else Vector3(1.9, 0.9, 4.4)
	c._prop_cols[c._cols.size()] = true
	c.colbox(p, size)
	_around(p, size)
	Vehicle.place(c, p, quarter * PI * 0.5, paint, variant)

func _around(p: Vector3, size: Vector3) -> void:
	for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
		c._covers.append(p + d * ((size.x if d.x != 0.0 else size.z) * 0.5 + 0.8))

## Trailer truck along z, box 2.6 x 3.5 x `l` m, cab at the end towards +Z. A large calm wall with one colour.
func truck(x: float, z: float, l: float, paint: StringName, box_mat: StringName, y := 0.0) -> void:
	var p := Vector3(x, y, z)
	var size := Vector3(2.6, 3.5, l)
	c._prop_cols[c._cols.size()] = true
	c.colbox(p, size, true)
	Trucks.trailer(c, p, size, box_mat)
	var front := Vector3(x, y, z + l * 0.5 + 1.35)
	var nose := Vector3(2.4, 2.9, 2.1)
	c._prop_cols[c._cols.size()] = true
	c.colbox(front, nose)
	Trucks.cab(c, front, nose, paint)
	c._covers.append(p + Vector3(1.3 + 0.8, 0, -l * 0.3))
	c._covers.append(p + Vector3(-1.3 - 0.8, 0, -l * 0.3))
	c._covers.append(p + Vector3(0, 0, -l * 0.5 - 0.9))

## Board that names the ways: a dark plate in a frame, one plain arrow per way. ways: [[-1 left / 1 right / 0 ahead / 2 down, colour], ...]
## `p` is the lower middle, the board faces +Z turned by yaw.
func way_board(p: Vector3, yaw: float, w: float, h: float, ways: Array) -> void:
	k.at(p, yaw)
	k.b(0, 0, 0, w, h, 0.12, &"trim", 0.0, true)
	k.b(0, 0.1, 0.03, w - 0.2, h - 0.2, 0.12, &"cable", 0.0, true)
	for i in ways.size():
		var cell := w / ways.size()
		var mid := Vector3((i + 0.5) * cell - w * 0.5, h * 0.5, 0.115)
		if i > 0:
			k.b(i * cell - w * 0.5, 0.16, 0.06, 0.08, h - 0.32, 0.09, &"trim", 0.0, true)
		var side: float = ways[i][0]
		_arrow(mid + Vector3(side * cell * 0.3, 0, 0) if absf(side) == 1.0 else mid, side, h * 0.3, ways[i][1])

func _arrow(o: Vector3, side: float, s: float, mat: StringName) -> void:
	var ahead := Vector3.UP if side == 0.0 else (Vector3.DOWN if side == 2.0 else Vector3.RIGHT * side)
	var across := Vector3.RIGHT if ahead.x == 0.0 else Vector3.UP
	var tip := o + ahead * s
	k.bar(o - ahead * s, tip - ahead * 0.06, 0.05, mat, s * 0.36)
	for q: float in [-1.0, 1.0]:
		k.bar(tip, tip - ahead * s * 0.8 + across * q * s * 0.8, 0.06, mat, s * 0.36)

## A stack of goods on the ground as one block of cover: pallet, crates, a tarpaulin in one colour.
func _c_goods(w: float, h: float, d: float, a: StringName, b: StringName, e: StringName) -> void:
	_c_crate(w, h * 0.62, d, a, b, e)
	k.b(-w * 0.14, h * 0.62, 0, w * 0.62, h * 0.38 - 0.04, d * 0.86, &"wood", 0.0, true)
	k.taper(-w * 0.14, h * 0.8, 0, w * 0.66, d * 0.94, w * 0.62, d * 0.88, h * 0.2, b, 0.0, true)

## Concrete traffic barrier in one piece, its foot wider than its head.
func _c_barrier(w: float, h: float, d: float, a: StringName, b: StringName, _e: StringName) -> void:
	k.taper(0, 0, 0, w, d, w, d * 0.86, h * 0.2, a)
	k.taper(0, h * 0.2, 0, w, d * 0.86, w - 0.04, d * 0.5, h * 0.35, a)
	k.taper(0, h * 0.55, 0, w - 0.04, d * 0.5, w - 0.08, d * 0.42, h * 0.45, a)
	k.b(0, h * 0.66, 0, w * 0.6, h * 0.16, d * 0.5, b, 0.0, true)
	for x: float in [-0.3, 0.3]:
		k.b(x * w, 0, 0, 0.3, 0.09, d + 0.02, &"trim")
