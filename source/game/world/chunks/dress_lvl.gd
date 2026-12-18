class_name DressLvl
extends RefCounted
## LVL-2 dress helpers for the vertical-route chunks (garage, courtyard): modelled car and panel van compositions (visual only).

static func _lb(c: ChunkBase, p: Vector3, b: Basis, l: Vector3, size: Vector3, mat: StringName, ex := Basis.IDENTITY) -> void:
	c.vboxc(p + b * l, size, mat, b * ex)

static func _lbar(c: ChunkBase, p: Vector3, b: Basis, l0: Vector3, l1: Vector3, t: float, mat: StringName) -> void:
	c.vbar(p + b * l0, p + b * l1, t, mat)

## Wheel with its axis along the local X of basis b: tyre, rim, hub, brake disc. center = wheel centre (local).
static func _wheel(c: ChunkBase, p: Vector3, b: Basis, ctr: Vector3, r: float, w: float, side: float) -> void:
	var wb := b * Basis(Vector3.FORWARD, PI * 0.5)    # local Y -> +X of the car
	var ax := wb * Vector3.UP
	var cw := p + b * ctr
	c.vcyl(cw - ax * (w * 0.5), r, w, &"rubber", 14, wb)
	var out := cw + ax * (side * (w * 0.5 + 0.004))
	var rim_base := out if side > 0.0 else out - ax * 0.035
	c.vcyl(rim_base, r * 0.62, 0.035, &"steel_light", 12, wb)
	c.vcyl(rim_base + ax * (0.035 if side > 0.0 else 0.0), r * 0.2, 0.02, &"steel", 8, wb)
	# five spokes read as a rim, not a disc
	for k in 5:
		var a := TAU * k / 5.0
		var d := b * Vector3(0, cos(a), sin(a)) * (r * 0.5)
		c.vbar(out + d * 0.15, out + d + ax * (side * 0.03), 0.04, &"steel")

## Passenger car (hatch/sedan silhouette) facing local +Z, centred on p (floor level), yawed by `yaw`.
## Fits the street car collision (1.9 x 0.9 x 4.4 body + cabin) and stays within it.
static func car_at(c: ChunkBase, p: Vector3, yaw: float, mat: StringName) -> void:
	var b := Basis(Vector3.UP, yaw)
	_lb(c, p, b, Vector3(0, 0.17, 0), Vector3(1.7, 0.14, 4.0), &"cable")                      # underbody
	_lb(c, p, b, Vector3(0, 0.43, 0), Vector3(1.88, 0.5, 4.36), mat)                         # lower body
	_lb(c, p, b, Vector3(0, 0.74, -0.1), Vector3(1.84, 0.16, 3.7), mat)                      # shoulders
	_lb(c, p, b, Vector3(0, 0.84, 1.5), Vector3(1.8, 0.07, 1.4), mat, Basis(Vector3.RIGHT, 0.05))    # hood
	_lb(c, p, b, Vector3(0, 0.86, -1.6), Vector3(1.8, 0.07, 1.0), mat, Basis(Vector3.RIGHT, -0.04))  # boot lid
	_lb(c, p, b, Vector3(0, 0.62, 2.12), Vector3(1.82, 0.42, 0.1), mat, Basis(Vector3.RIGHT, 0.22))  # nose slopes back
	_lb(c, p, b, Vector3(0, 0.62, -2.13), Vector3(1.82, 0.42, 0.1), mat, Basis(Vector3.RIGHT, -0.18))
	# greenhouse: dark glass band, slanted windscreen / rear window, roof, pillars
	_lb(c, p, b, Vector3(0, 1.16, -0.1), Vector3(1.58, 0.5, 1.5), &"glass_dark")
	_lb(c, p, b, Vector3(0, 1.15, 0.68), Vector3(1.58, 0.03, 0.83), &"glass_dark", Basis(Vector3.RIGHT, 0.846))
	_lb(c, p, b, Vector3(0, 1.15, -0.76), Vector3(1.58, 0.03, 0.92), &"glass_dark", Basis(Vector3.RIGHT, -0.74))
	_lb(c, p, b, Vector3(0, 1.48, -0.02), Vector3(1.52, 0.06, 0.92), mat)
	for sx in [-0.79, 0.79]:
		_lbar(c, p, b, Vector3(sx, 0.84, 0.97), Vector3(sx, 1.47, 0.42), 0.07, mat)           # A pillar
		_lbar(c, p, b, Vector3(sx, 0.84, -1.12), Vector3(sx, 1.47, -0.44), 0.08, mat)         # C pillar
		_lb(c, p, b, Vector3(sx, 1.16, -0.18), Vector3(0.07, 0.52, 0.09), mat)                # B pillar
		_lb(c, p, b, Vector3(sx, 0.9, -0.1), Vector3(0.09, 0.05, 1.6), mat)                   # sill under the glass
		_lb(c, p, b, Vector3(sx * 1.27, 1.0, 0.62), Vector3(0.12, 0.09, 0.18), mat)           # mirror
	# arches, wheels, seams, handles, trim
	for sx in [-1.0, 1.0]:
		for zz in [-1.38, 1.38]:
			_lb(c, p, b, Vector3(sx * 0.945, 0.35, zz), Vector3(0.02, 0.86, 0.86), &"cable")
			_wheel(c, p, b, Vector3(sx * 0.82, 0.34, zz), 0.34, 0.26, sx)
		for zz in [0.62, -0.15, -0.9]:
			_lb(c, p, b, Vector3(sx * 0.945, 0.62, zz), Vector3(0.014, 0.4, 0.014), &"cable")
		for zz in [0.35, -0.4]:
			_lb(c, p, b, Vector3(sx * 0.95, 0.78, zz), Vector3(0.025, 0.03, 0.16), &"steel_light")
		_lb(c, p, b, Vector3(sx * 0.948, 0.5, 0.0), Vector3(0.012, 0.025, 4.0), &"steel_light")
	# front / rear: bumpers with rounded ends, lamps, grille, plate
	for zs in [-1.0, 1.0]:
		_lb(c, p, b, Vector3(0, 0.3, zs * 2.2), Vector3(1.7, 0.2, 0.13), &"cable")
		for sx in [-1.0, 1.0]:
			c.vcyl(p + b * Vector3(sx * 0.85, 0.2, zs * 2.2), 0.085, 0.2, &"cable", 8)
	for sx in [-0.64, 0.64]:
		_lb(c, p, b, Vector3(sx, 0.66, 2.19), Vector3(0.36, 0.12, 0.05), &"lamp_white")
		_lb(c, p, b, Vector3(sx, 0.66, 2.175), Vector3(0.42, 0.16, 0.03), &"steel")
		_lb(c, p, b, Vector3(sx, 0.7, -2.2), Vector3(0.4, 0.12, 0.04), &"lamp_red")
	_lb(c, p, b, Vector3(0, 0.5, 2.2), Vector3(0.9, 0.12, 0.03), &"cable")                    # grille
	_lb(c, p, b, Vector3(0, 0.52, -2.21), Vector3(0.5, 0.12, 0.02), &"paint_white")           # plate

static func car(c: ChunkBase, x: float, z: float, mat: StringName, flip := false) -> void:
	car_at(c, Vector3(x, 0, z), PI if flip else 0.0, mat)

## Panel van (2.1 x 2.5 x 5.4) facing local +Z; the caller adds the collision (cover_col).
static func van(c: ChunkBase, p: Vector3, yaw: float, mat: StringName) -> void:
	var b := Basis(Vector3.UP, yaw)
	_lb(c, p, b, Vector3(0, 0.2, 0), Vector3(1.8, 0.14, 5.0), &"cable")
	_lb(c, p, b, Vector3(0, 0.62, -0.3), Vector3(2.08, 0.9, 4.7), mat)                         # cargo body lower
	_lb(c, p, b, Vector3(0, 1.62, -0.55), Vector3(2.04, 1.15, 4.2), mat)                       # cargo box upper
	_lb(c, p, b, Vector3(0, 0.7, 2.15), Vector3(2.04, 0.7, 0.8), mat)                          # nose
	_lb(c, p, b, Vector3(0, 1.05, 1.5), Vector3(2.0, 0.08, 1.2), mat, Basis(Vector3.RIGHT, 0.05))   # bonnet
	_lb(c, p, b, Vector3(0, 1.62, 1.35), Vector3(1.96, 0.9, 0.9), mat)                         # cab
	_lb(c, p, b, Vector3(0, 1.78, 1.82), Vector3(1.9, 0.03, 0.95), &"glass_dark", Basis(Vector3.RIGHT, 0.6))
	_lb(c, p, b, Vector3(0, 2.3, 0.0), Vector3(2.0, 0.07, 3.7), mat)
	_lb(c, p, b, Vector3(0, 2.34, 0.0), Vector3(1.6, 0.04, 3.2), &"steel_light")             # roof rails
	for sx in [-1.0, 1.0]:
		_lb(c, p, b, Vector3(sx * 1.02, 1.7, 1.55), Vector3(0.03, 0.55, 0.85), &"glass_dark")
		_lb(c, p, b, Vector3(sx * 1.03, 1.2, -0.4), Vector3(0.015, 1.1, 0.02), &"cable")         # sliding door seams
		_lb(c, p, b, Vector3(sx * 1.03, 1.2, -2.3), Vector3(0.015, 1.1, 0.02), &"cable")
		_lb(c, p, b, Vector3(sx * 1.035, 1.15, -0.55), Vector3(0.02, 0.04, 0.3), &"steel_light")
		_lb(c, p, b, Vector3(sx * 1.2, 1.55, 1.9), Vector3(0.14, 0.26, 0.1), &"cable")           # mirror
		for zz in [-1.55, 1.55]:
			_lb(c, p, b, Vector3(sx * 1.045, 0.45, zz), Vector3(0.02, 0.9, 0.9), &"cable")
			_wheel(c, p, b, Vector3(sx * 0.9, 0.38, zz), 0.38, 0.24, sx)
		_lb(c, p, b, Vector3(sx * 0.7, 0.9, 2.56), Vector3(0.4, 0.14, 0.05), &"lamp_white")
		_lb(c, p, b, Vector3(sx * 0.98, 0.95, -2.66), Vector3(0.12, 0.5, 0.05), &"lamp_red")
	_lb(c, p, b, Vector3(0, 0.4, 2.55), Vector3(2.0, 0.28, 0.12), &"cable")
	_lb(c, p, b, Vector3(0, 0.4, -2.68), Vector3(2.0, 0.28, 0.12), &"cable")
	_lb(c, p, b, Vector3(0, 1.4, -2.66), Vector3(0.025, 1.3, 0.02), &"cable")                    # rear door split
	_lb(c, p, b, Vector3(0, 0.7, 2.6), Vector3(0.9, 0.16, 0.03), &"cable")
