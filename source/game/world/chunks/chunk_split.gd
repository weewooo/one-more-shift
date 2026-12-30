extends ChunkLvl
## Split-level fork / merge rooms, 30 x 40 m, 11 m high. The room is built in a "u frame" (u = distance from the single-door end), so
## a merge is simply the fork mirrored in z.
## variant: fork_up | merge_up (second lane at y = +6) | fork_down | merge_down (second lane at y = -5).
## fork_up: entry (0,0,0); exit0 (-9,0,-L) ground; exit1 (+9,+6,-L) gallery, reached by a grand two-flight stair or the cross catwalk.
## A rear stair in each variant lets the player switch branches before the exits. Merges mirror the same options.

const DressB := preload("res://game/world/chunks/dress_b.gd")
const W := 15.0
const L := 40.0
const H := 11.0
const TRUSS_BOTTOM := H - 1.0
const UP_Y := 6.0
const DN_Y := -5.0

var _m := false
var _dn := false

func meta() -> Dictionary:
	var tags := PackedStringArray(["combat_room", "vroute", "hub"])
	tags.append("merge" if variant.begins_with("merge") else "fork")
	return {"biome": &"warehouse", "weight": 0.35, "tags": tags}

# ---- u-frame helpers ----------------------------------------------------------------------------------------------
func _z(u: float) -> float:
	return -(L - u) if _m else -u

func _p(x: float, y: float, u: float) -> Vector3:
	return Vector3(x, y, _z(u))

func _yaw(a: float) -> float:
	return PI - a if _m else a

func _fz(x0: float, x1: float, u0: float, u1: float, y: float, mat: StringName, th := 0.4) -> void:
	floor_(x0, x1, minf(_z(u0), _z(u1)), maxf(_z(u0), _z(u1)), y, mat, th)

func _rl(xa: float, xb: float, ua: float, ub: float, y: float) -> void:
	railing(_p(xa, y, ua), _p(xb, y, ub))

func _st(xa: float, ya: float, ua: float, xb: float, yb: float, ub: float, w: float) -> void:
	stairs(_p(xa, ya, ua), _p(xb, yb, ub), w, &"steel_light")

## Slab with an I-beam underside and a steel rim (look only; collision is the floor_).
func _slab(x0: float, x1: float, u0: float, u1: float, y: float, mat: StringName, th := 0.4) -> void:
	_fz(x0, x1, u0, u1, y, mat, th)
	var za := minf(_z(u0), _z(u1))
	var zb := maxf(_z(u0), _z(u1))
	var zc := (za + zb) * 0.5
	var n := maxi(2, int((x1 - x0) / 3.0))
	for i in n + 1:
		var x := lerpf(x0 + 0.15, x1 - 0.15, float(i) / n)
		vbox(Vector3(x, y - th - 0.38, zc), Vector3(0.22, 0.38, zb - za - 0.1), &"steel")
	var m := maxi(1, int((zb - za) / 3.5))
	for j in m + 1:
		var z := lerpf(za + 0.2, zb - 0.2, float(j) / m)
		vbox(Vector3((x0 + x1) * 0.5, y - th - 0.3, z), Vector3(x1 - x0 - 0.1, 0.28, 0.16), &"steel_light")
	vbox(Vector3((x0 + x1) * 0.5, y - th, za + 0.04), Vector3(x1 - x0 + 0.06, th + 0.03, 0.08), &"steel")
	vbox(Vector3((x0 + x1) * 0.5, y - th, zb - 0.04), Vector3(x1 - x0 + 0.06, th + 0.03, 0.08), &"steel")
	var e0 := maxf(za - 0.03, -L)                   # the edge beams end with the room, not inside the next one
	var e1 := minf(zb + 0.03, 0.0)
	vbox(Vector3(x0 + 0.04, y - th, (e0 + e1) * 0.5), Vector3(0.08, th + 0.03, e1 - e0), &"steel")
	vbox(Vector3(x1 - 0.04, y - th, (e0 + e1) * 0.5), Vector3(0.08, th + 0.03, e1 - e0), &"steel")

## Deep returns on the two departures. The west side of the single door stays open to the stair.
func _recess(x: float, y: float, single: bool) -> void:
	var face := 0.5 if single else L - 0.5
	var inward := 1.0 if single else -1.0
	var depth := 1.75 if single else 2.36
	var tip := face + inward * depth
	var cap := _p(x, y + 3.84, (face + tip) * 0.5)
	colbox(cap + Vector3.DOWN * 0.27, Vector3(5.5, 0.54, depth))
	ChunkDress.bevel_box(self, cap, Vector3(5.5, 0.54, depth), &"panel_blue", 0.085)
	var nose := _p(x, y + 3.78, tip)
	ChunkDress.bevel_box(self, nose, Vector3(5.64, 0.46, 0.28), &"trim", 0.055)
	vboxc(nose + Vector3.DOWN * 0.24, Vector3(2.25, 0.04, 0.17), &"lamp_dim")
	for s in [-1.0, 1.0]:
		# Keep the bake perpendicular to the socket through the splayed jambs.
		# This narrows the AI approach only, leaving the full reveal open for the player.
		if not single:
			var pad := _p(x + s * (DOOR_W * 0.5 + 0.5), y + DOOR_H * 0.5, L - 1.25)
			_nav_box(Transform3D(Basis.IDENTITY, pad), Vector3(1.0, DOOR_H, 1.5))
		var return_u := face if single and s < 0 else tip
		var jamb := _p(x + s * 2.38, y, return_u)
		var inner := _p(x + s * 1.82, y, face)
		if single and s < 0:
			vbar(jamb + Vector3.UP * 2.4, nose + Vector3(s * 2.38, -0.22, 0), 0.14, &"steel_light", 0.16)
			continue
		ramp(inner + Vector3.UP * 3.58, jamb + Vector3.UP * 3.58, 0.28, &"panel_green", 3.58)
		vbar(inner + Vector3.UP * 0.19, jamb + Vector3.UP * 0.19, 0.34, &"trim", 0.38)
		ChunkDress.bevel_box(self, jamb + Vector3.UP * 1.79, Vector3(0.39, 3.58, 0.39), &"trim_light")
		ChunkDress.bevel_box(self, jamb + Vector3.UP * 0.36, Vector3(0.49, 0.72, 0.49), &"concrete_dark", 0.07)
		vboxc(jamb + Vector3.UP * 0.78, Vector3(0.415, 0.12, 0.415), &"paint_yellow")

## Service cabinet shares the entry jamb with the feeder. The raised handle and hinges face the aisle.
func _entry_panel() -> void:
	var p := _p(3.36, 0, 2.16)
	cover_col(p, Vector3(0.68, 2.14, 1.1))
	ChunkDress.bevel_box(self, p + Vector3.UP * 1.07, Vector3(0.68, 2.14, 1.1), &"trim", 0.065)
	var door := p + Vector3(-0.345, 1.15, 0)
	ChunkDress.bevel_box(self, door, Vector3(0.072, 1.79, 0.99), &"paint_green", 0.025)
	for y in [-0.62, 0.62]:
		vboxc(door + Vector3(-0.05, y, 0.45), Vector3(0.055, 0.16, 0.08), &"trim_light")
	vboxc(door + Vector3(-0.08, -0.03, -0.34), Vector3(0.08, 0.27, 0.055), &"steel_light")
	for y in [0.52, 0.62, 0.72]:
		vboxc(door + Vector3(-0.045, y, 0), Vector3(0.035, 0.038, 0.64), &"trim")
	ChunkDress.conduit(self, p + Vector3.UP * 2.14, p + Vector3.UP * 4.5, 0.055)
	ChunkDress.conduit(self, p + Vector3.UP * 4.5, _p(3.36, 4.5, 0.5), 0.055)

## Sweep a continuous elbow between two orthogonal runs. The rings share the room mesh.
func _elbow(a: Vector3, bend: Vector3, b: Vector3, r: float, mat: StringName) -> void:
	var incoming := a.direction_to(bend)
	var outgoing := bend.direction_to(b)
	var axis := incoming.cross(outgoing)
	var curve := 2.15 * r
	var first := bend - incoming * curve
	var last := bend + outgoing * curve
	var center := first + outgoing * curve
	vpipe(a, first, r, mat, 12)
	vpipe(last, b, r, mat, 12)
	var surface := _surf(mat)
	var base: int = surface.v.size()
	for j in 7:
		var turn := PI * float(j) / 12.0
		var out := incoming * sin(turn) - outgoing * cos(turn)
		var point := center + out * curve
		for k in 12:
			var theta := TAU * float(k) / 12.0
			var normal := out * cos(theta) + axis * sin(theta)
			surface.v.append(point + normal * r)
			surface.n.append(normal)
			if j < 6:
				var i := base + j * 12 + k
				var next := base + j * 12 + (k + 1) % 12
				surface.i.append_array(PackedInt32Array([i, next, i + 12, next, next + 12, i + 12]))
	vpipe(first - incoming * 0.06, first + incoming * 0.025, r * 1.14, &"trim_light", 12)
	vpipe(last - outgoing * 0.025, last + outgoing * 0.06, r * 1.14, &"trim_light", 12)

## A loaded lifting frame turns the west lane into a wallrun beside the quicker centre aisle.
func _loading_crane() -> void:
	var x := -4.7 if not _m else -2.65
	var u := 12.35
	var cargo := _p(x, 0, u)
	var size := Vector3(2.6, 2.6, 6)
	colbox(cargo, size, true)
	ChunkDress.kit(self, &"container_20ft_rust" if not _m else &"container_20ft_green", cargo, size, true)
	alt("container wallrun")
	for side: float in [-1, 1]:
		var beam_x := side * 9.5
		box(_p(beam_x, 9.32, 12), Vector3(0.39, 0.66, 15), &"steel")
		var rail := u + side * 1.05
		box(_p(0, 8.52, rail), Vector3(19.8, 0.8, 0.42), &"paint_yellow")
		for y in [8.52, 9.26]:
			box(_p(0, y, rail), Vector3(19.95, 0.075, 0.58), &"trim")
		for i in 12:
			vbox(_p(-9.24 + i * 1.68, 8.59, rail), Vector3(0.09, 0.67, 0.5), &"paint_yellow")
		var z := u + side * 2.81
		box(_p(x, 2.6, z), Vector3(2.7, 0.33, 0.27), &"hazard")
		for dx: float in [-1.08, 1.08]:
			vbar(_p(x + dx, 2.93, z), _p(x + dx, 7.93, rail), 0.05, &"trim")
		vbox(_p(x + side * 1.08, 2.6, u), Vector3(0.17, 0.18, 5.37), &"paint_yellow")
		var lamp := _p(2.1, 8.44, rail)
		vboxc(lamp, Vector3(2.82, 0.15, 0.37), &"trim")
		vboxc(lamp + Vector3.DOWN * 0.086, Vector3(2.66, 0.024, 0.25), &"lamp_warm")
		vbox(_p(x + side * 1.62, 0.005, u), Vector3(0.16, 0.007, 6.72), &"hazard")
	box(_p(x, 7.92, u), Vector3(3.2, 0.6, 2.64), &"paint_yellow")
	for side: float in [-1, 1]:
		vbox(_p(x, 8.04, u + side * 1.33), Vector3(2.75, 0.36, 0.04), &"hazard")
	anchor(_p(2.1, 8.23, u - 1.05))
	light(_p(2.1, 7.96, u), 10, 2.6, Color("ffd093"))

## The tall pressure receiver splits the service aisle into a safe flank and an exposed pit edge.
func _separator() -> void:
	var x := -3.38 if not _m else -2.4
	var u := 21.2 if not _m else 23.4
	var p := _p(x, 0, u)
	var h := 6.45
	box(p, Vector3(3.4, 0.34, 3.4), &"concrete_dark")
	for k in 4:
		_col_xf(Transform3D(Basis(Vector3.UP, k * PI / 4.0), p + Vector3.UP * 3.06), Vector3(2.66, 5.44, 1.05), true)
	colbox(p + Vector3.UP * 5.78, Vector3(1.42, 0.67, 1.42))
	vcyl(p + Vector3.UP * 0.34, 1.5, 0.4, &"trim", 24, Basis.IDENTITY, 1.37)
	vcyl(p + Vector3.UP * 0.74, 1.37, 5.03, &"corrugated_rust", 24)
	vcyl(p + Vector3.UP * 5.77, 1.37, 0.68, &"steel_light", 24, Basis.IDENTITY, 0.51)
	for y in [0.74, 2.05, 4.7, 5.71]:
		vcyl(p + Vector3.UP * y, 1.43, 0.12, &"steel", 24)
	vcyl(p + Vector3.UP * 4.15, 1.38, 0.55, &"paint_yellow", 24)
	vcyl(p + Vector3.UP * h, 0.48, 0.25, &"trim", 16)
	_elbow(_p(x, 6.7, u), _p(x, 8.65, u), _p(x, 8.65, 39.5), 0.32, &"steel_light")
	for d in [26.0, 33.0]:
		vbar(_p(x, 8.28, d), _p(x, TRUSS_BOTTOM, d), 0.12, &"trim")
		vpipe(_p(x, 8.65, d - 0.11), _p(x, 8.65, d + 0.11), 0.39, &"trim", 16)
	for side: float in [-1, 1]:
		var face := _p(x, 0, u + side * 1.39)
		vbox(face + Vector3.UP * 2.16, Vector3(0.44, 1.68, 0.17), &"trim")
		for j in 6:
			vbox(face + Vector3(0, 2.47 + j * 0.21, 0), Vector3(0.29, 0.15, 0.19), &"lamp_green" if j < 4 else &"steel")
	anchor(_p(x, 8.15, 26))
	light(_p(x + 2.2, 4.5, u - 2.7), 8, 2.6, Color("ffc084"))

## Two filter vessels feed the receiver in the service pit.
func _manifold() -> void:
	var front := Vector3.FORWARD if _m else Vector3.BACK
	var base := _p(-4.9, 0, 12.0)
	cover_col(base, Vector3(3.55, 0.23, 2.4))
	ChunkDress.bevel_box(self, base + Vector3.UP * 0.115, Vector3(3.55, 0.23, 2.4), &"concrete_dark", 0.065)
	var rail_y := 5.1
	for i in 2:
		var x := -5.72 + i * 1.65
		var u := 11.6 + i * 0.85
		var pipe_mat := &"steel_light" if i == 0 else &"paint_blue"
		var p := _p(x, 0.23, u)
		cover_col(p, Vector3(1.02, 2.46, 1.02))
		vcyl(p, 0.61, 0.12, &"steel", 16)
		vcyl(p + Vector3.UP * 0.12, 0.44, 0.34, &"trim", 16, Basis.IDENTITY, 0.56)
		vcyl(p + Vector3.UP * 0.46, 0.56, 1.55, &"paint_green", 16)
		vcyl(p + Vector3.UP * 2.01, 0.56, 0.26, &"paint_green", 16, Basis.IDENTITY, 0.29)
		vcyl(p + Vector3.UP * 2.27, 0.29, 0.19, &"steel_light", 12)
		for h in [0.46, 1.97]:
			vcyl(p + Vector3.UP * h, 0.6, 0.09, &"trim_light", 16)
		for k in 6:
			var angle := k * TAU / 6.0
			vcyl(p + Vector3(0.54 * cos(angle), 0.12, 0.54 * sin(angle)), 0.038, 0.045, &"trim_light", 6)
		ChunkDress.valve(self, p + front * 0.52 + Vector3.UP * 0.92, front, 0.225)
		var dial := p + front * 0.565 + Vector3.UP * 1.54
		vpipe(dial - front * 0.1, dial + front * 0.045, 0.166, &"trim", 16)
		vpipe(dial + front * 0.04, dial + front * 0.056, 0.14, &"paint_white", 16)
		var needle := dial + front * 0.06
		vbar(needle, needle + Vector3(-0.06 + i * 0.13, 0.082, 0), 0.014, &"paint_red")
		var end_x := 8.31
		_elbow(_p(x, 2.69, u), _p(x, rail_y, u), _p(0, rail_y, u), 0.205, pipe_mat)
		_elbow(_p(0, rail_y, u), _p(end_x, rail_y, u), _p(end_x, DN_Y, u), 0.205, pipe_mat)
		vcyl(_p(end_x, DN_Y, u), 0.36, 0.22, &"steel", 12)
		colbox(_p(end_x, DN_Y, u), Vector3(0.42, rail_y - DN_Y, 0.42))
		colbox(_p(x, 2.69, u), Vector3(0.41, rail_y - 2.69, 0.41))
		colbox(_p((x + end_x) * 0.5, rail_y - 0.2, u), Vector3(end_x - x - 0.5, 0.4, 0.4))
		vpipe(_p(-0.06, rail_y, u), _p(0.06, rail_y, u), 0.25, &"trim", 12)
	# The bolted trapeze hangs from truss 12. The work light sits below the west saddle.
	for x in [-3.1, 3.4]:
		for u in [11.24, 12.8]:
			vbar(_p(x, rail_y - 0.3, u), _p(x, TRUSS_BOTTOM, u), 0.052, &"trim")
		vbar(_p(x, TRUSS_BOTTOM, 11.12), _p(x, TRUSS_BOTTOM, 12.92), 0.105, &"steel_light")
		vbar(_p(x, rail_y - 0.26, 11.1), _p(x, rail_y - 0.26, 12.94), 0.11, &"steel_light")
	var lamp := _p(-3.1, rail_y - 0.37, 12)
	ChunkDress.bevel_box(self, lamp, Vector3(0.35, 0.14, 1.52), &"trim")
	vboxc(lamp + Vector3.DOWN * 0.084, Vector3(0.24, 0.03, 1.36), &"lamp_warm")
	light(lamp + Vector3.DOWN * 0.45, rail_y + 2.8, 2.4)
	ChunkDress.stain(self, -5.15, _z(10.75), 2.3, 0.85, 0.0)

func fx_biome() -> StringName:
	return &"hall"

# ---- layout -------------------------------------------------------------------------------------------------------
func _layout() -> void:
	_m = variant.begins_with("merge")
	_dn = variant.ends_with("down")
	var yu := DN_Y if _dn else UP_Y
	set_bounds(-W, W, (-5.5 if _dn else -0.5), H + 0.5, -L, 0)
	if _m:
		entry(Vector3(-9, 0, 0))
		entry(Vector3(9, yu, 0))
		exit_(Vector3(0, 0, -L))
	else:
		entry(Vector3(0, 0, 0))
		exit_(Vector3(-9, 0, -L))
		exit_(Vector3(9, yu, -L))
	_shell(yu)
	if _dn:
		_basement()
	else:
		_gallery()
	_recess(0, 0, true)
	_recess(-9, 0, false)
	_recess(9, yu, false)
	_entry_panel()
	_dress()
	if _m:
		_rejoin()
	_lights()
	var floor_y := DN_Y if _dn else 0.0
	reverb(Vector3(0, (H + floor_y) * 0.5, -L * 0.5), Vector3(2 * W, H - floor_y, L), &"hall")

func _shell(yu: float) -> void:
	var sz := -L + 0.25 if _m else -0.25      # single-door wall
	var pz := -0.25 if _m else -L + 0.25      # split wall
	floor_(-W, W, -L, 0, H + 0.5, &"panel_blue")
	wall_z(sz, -W, W, 0, H, [0.0], &"corrugated")
	# split wall: west half ground door at x = -9, east half raised/lowered door at x = +9
	wall_z(pz, -W, 0, 0, H, [-9.0], &"corrugated")
	if _dn:
		wall_z(pz, 0, W, DN_Y, H, [9.0], &"corrugated")
	else:
		box(Vector3(7.5, 0, pz), Vector3(15.0, UP_Y, 0.5), &"concrete_dark")
		wall_z(pz, 0, W, UP_Y, H, [9.0], &"corrugated")
	var y0 := DN_Y - 0.5 if _dn else 0.0
	wall_x(-W + 0.25, -L, 0, 0, H, [], &"corrugated")
	wall_x(W - 0.25, -L, 0, y0, H, [], &"corrugated")
	# wall dressing: skirting, floor-band, pilasters, clerestory windows
	for s in [-1.0, 1.0]:
		var xi: float = s * (W - 0.57)
		vbox(Vector3(xi, 0, -L * 0.5), Vector3(0.14, 1.0, L - 0.6), &"concrete_dark")
		vbox(Vector3(xi, H - 1.0, -L * 0.5), Vector3(0.16, 0.25, L - 0.6), &"steel")
		for k in 7:
			var u := 3.0 + k * 5.5
			vbox(Vector3(s * (W - 0.7), 0, _z(u)), Vector3(0.4, H - 0.2, 0.5), &"steel_light")
			if k < 6:
				ChunkDress.bay_window_cool(self, Vector3(s * (W - 0.5), 8.4, _z(u + 2.75)), 3.8, 2.0, Vector3(-s, 0, 0), k + int(s) + 2)
	# floor
	if _dn:
		_fz(-W, 3.0, 0, 29, 0, &"concrete")
		_fz(-W, -5.9, 29, 32, 0, &"concrete")
		_fz(-W, 3.0, 32, L, 0, &"concrete")
		_fz(3.0, W, 0, 6.0, 0, &"concrete")
		_drain_bay(3, 6, DN_Y, 26.42, &"concrete_dark")
	else:
		_drain_bay(-W, 0, 0, 27.93, &"concrete")
	# roof trusses with grapple anchors
	for u in [5.0, 12.0, 19.0, 26.0, 33.0]:
		var z := _z(u)
		vbox(Vector3(0, TRUSS_BOTTOM, z), Vector3(2 * W - 1.0, 0.45, 0.35), &"steel")
		vbox(Vector3(0, H - 0.1, z), Vector3(2 * W - 1.0, 0.2, 0.45), &"steel")
		for k in 8:
			var x0 := -W + 1.0 + k * 3.7
			vbar(Vector3(x0, H - 0.95, z), Vector3(x0 + 1.85, H - 0.15, z), 0.1, &"steel", 0.08)
			vbar(Vector3(x0 + 1.85, H - 0.15, z), Vector3(x0 + 3.7, H - 0.95, z), 0.1, &"steel", 0.08)
	for u in [7.0, 15.0, 23.0, 33.0]:
		anchor(_p(-7, H - 1.3, u))
		anchor(_p(7, H - 1.3, u))
	ChunkDress.pipe_run(self, _p(-W + 1.0, H - 2.4, 1.0), _p(-W + 1.0, H - 2.4, L - 1.0), 0.16, &"steel_light", 3.0, Vector3.LEFT * 0.5)
	ChunkDress.cable_tray(self, _p(W - 1.2, H - 2.2, 1.0), _p(W - 1.2, H - 2.2, L - 1.0), 0.6, Vector3.RIGHT * 0.7)

## A transverse drain and the cambered lip of the service bay. All five joins are flush.
func _drain_bay(x0: float, start: float, y: float, u: float, mat: StringName) -> void:
	var x := (x0 + W) * 0.5
	var w := W - x0
	var lane_x := 9.0 if _dn else -9.0
	_fz(x0, W, start, u, y, mat, 0.5)
	_fz(x0, W, u, u + 2.50, y - 0.26, &"concrete_dark")
	_fz(x0, W, u + 2.5, L, y, mat, 0.5)
	var profile := [Vector2(0, 0), Vector2(0.75, -0.15), Vector2(1.13, -0.15),
		Vector2(2.0, 0.1), Vector2(2.5, 0)]
	for i in profile.size() - 1:
		var p: Vector2 = profile[i]
		var q: Vector2 = profile[i + 1]
		var a := _p(x, y + p.y, u + p.x)
		var b := _p(x, y + q.y, u + q.x)
		ramp(a, b, w, &"trim" if i == 1 else mat, 0.3)
		var mark := Vector3(lane_x - x, 0.006, 0)
		vbar(a + mark, b + mark, 0.15, &"paint_yellow", 0.005)
	for d in [0.8, 0.94, 1.08]:
		vbox(_p(x, y - 0.149, u + d), Vector3(w - 0.8, 0.005, 0.04), &"steel_light")
	for side in [-1.0, 1.0]:
		var crack := _p(lane_x + side * 2.8, y + 0.106, u + 2)
		vbar(crack, crack + Vector3(side * 1.25, 0, 0), 0.052, &"trim", 0.008)
		vbar(crack, crack + Vector3(side * -0.48, -0.074, 0.26 if not _m else -0.26), 0.038, &"trim", 0.008)
	if _dn:
		for edge in [2.91, W - 0.8]:
			box(_p(edge, y - 0.3, u + 1.25), Vector3(0.18, 0.3, 2.5), &"concrete_dark")

func _lights() -> void:
	for u in [6.0, 14.0, 22.0]:
		for x in [-8.0, 8.0]:
			light(_p(x, H - 2.5, u), 17.0, 3.8, Color(1.0, 0.70, 0.43) if u == 14.0 else Color(0.58, 0.81, 1.0))
			prop("res://assets/models/env/lights/lamp_hanging_industrial.glb", _p(x, H + 0.005, u))

# ---- up variants ----------------------------------------------------------------------------------------------------
func _gallery() -> void:
	_loading_crane()
	# Turn the first flight into the hall so the ascent is visible from the entrance.
	_st(5, 0, 8.5, 11, 3, 8.5, 3.0)
	_slab(11, W, 7, 10, 3.0, &"steel_light")
	_rl(11, W, 7, 7, 3.0)
	_st(12.5, 3, 10, 12.5, 6, 15, 3.0)
	_slab(4, W, 15, 28.75, UP_Y, &"steel_light", 0.4)
	_slab(4, 11.62, 28.75, L, UP_Y, &"steel_light", 0.4)
	# A return flight beyond the workshop reconnects the lower aisle and the gallery.
	_st(12.96, 0, 37.35, 12.96, UP_Y, 28.75, 2.68)
	_rl(11.62, 11.62, 28.75, L - 0.5, UP_Y)
	vbox(_p(12.96, UP_Y, 28.56), Vector3(2.62, 0.012, 0.23), &"hazard")
	vbox(_p(12.96, 0, 37.53), Vector3(2.62, 0.012, 0.23), &"hazard")
	DressB.wall_lamp(self, _p(14.5, 3.4, 37.3), Vector3.LEFT)
	light(_p(13.5, 3.25, 37.3), 7.8, 2.0)
	alt("return stair")
	_rl(14, W, 15, 15, UP_Y)
	# The lookout is a real extension of the east gallery. The landing beside the stair stays clear.
	var a := _p(4.5, UP_Y + 0.006, 14.18)
	var b := _p(9.6, UP_Y + 0.006, 16.3)
	ramp(a, b, 2.75, &"steel", 0.34)
	_rl(4, 5.03, 15, 12.91, UP_Y + 0.006)
	_rl(5.03, 10.13, 12.91, 15.03, UP_Y)
	_rl(10.13, 11, 15.03, 15, UP_Y)
	vbar(_p(5.03, 5.7, 12.91), _p(10.13, 5.7, 15.03), 0.16, &"paint_blue", 0.52)
	vbar(_p(5.03, 5.63, 12.91), _p(4.3, 3.25, 17), 0.18, &"steel", 0.22)
	vbar(_p(5.03, 5.84, 12.91), _p(5.03, H - 0.9, 12.0), 0.09, &"steel")
	_rl(4, 4, 22.5, 31, UP_Y)
	_rl(4, 4, 35, L - 0.5, UP_Y)
	hazard_scene(&"void", _p(4.0, UP_Y, 17.3), _yaw(-PI * 0.5))
	for u in [17.0, 26.5]:
		pillar(_p(4.3, 0, u), UP_Y - 0.4, 0.5, &"steel_light")
		vbox(_p(4.3, UP_Y - 0.7, u), Vector3(0.8, 0.3, 0.8), &"steel")
	# cross catwalk gallery -> west perch
	_slab(-11, 4, 19.5, 22.5, UP_Y, &"steel_light", 0.3)
	_rl(-11, 4, 19.5, 19.5, UP_Y)
	_rl(-11, 4, 22.5, 22.5, UP_Y)
	pillar(_p(-3.5, 0, 21.0), UP_Y - 0.3, 0.6, &"steel_light")
	for k in 4:
		var x := -10.0 + k * 3.6
		# Tension bracing right under the catwalk slab.
		vbar(_p(x, UP_Y - 0.33, 19.7), _p(x + 1.8, UP_Y - 2.4, 21.0), 0.1, &"steel", 0.1)
		vbar(_p(x + 1.8, UP_Y - 2.4, 21.0), _p(x + 3.6, UP_Y - 0.33, 22.3), 0.1, &"steel", 0.1)
	# west perch + west stair back down
	_slab(-W, -11, 15, L, UP_Y, &"steel_light", 0.4)
	_rl(-11, -11, 15, 19.5, UP_Y)
	_rl(-11, -11, 22.5, 31, UP_Y)
	_rl(-11, -11, 35, L - 0.5, UP_Y)
	_rl(-W, -14, 15, 15, UP_Y)
	# Keep 2 m of clear floor against the end wall. The slab meets the slope exactly.
	_st(-12.5, 0, 2.5, -12.5, 3, 7.5, 3.0)
	_slab(-W, -11, 7.5, 10, 3.0, &"steel_light")
	_rl(-11, -11, 7.5, 10, 3.0)
	_st(-12.5, 3, 10, -12.5, 6, 15, 3.0)
	# A chamfer supports the west perch and a walk-in loading bay occupies the opposite corner.
	ramp(_p(-14.5, 5.6, 23.8), _p(-11.75, 5.6, 27.5), 0.36, &"brick", 5.6)
	_workshop(_p(6, 0, 27.5), _p(14.5, 0, 20.3), 5.6)
	prop_cover(_p(13.15, 0, 25.5), &"pallet_boxes", Vector3(1.45, 1.2, 1.0))
	wall_z(_z(27.5), 6, W, 0, 5.6, [10.0], &"brick", 0.32, false)
	pillar(_p(-11.75, 0, 27.5), 5.6, 0.54, &"steel")
	_dispatch_bridge()
	# ground: cover, shelving, hazard
	if not bare:
		prop_cover(_p(-4.6, 0, 16.3), &"storage_cart", Vector3(1.6, 1.38, 1.1))
	prop_cover(_p(7, 0, 21.5), &"ibc_tote", Vector3(1.4, 1.35, 1.4))
	prop_cover(_p(6.6, UP_Y, 17.5), &"pallet_boxes", Vector3(1.5, 1.2, 1.0))
	if not bare:
		prop_cover(_p(-13.5, UP_Y, 22), &"storage_cart", Vector3(1.0, 1.25, 1.5), 0.0, true)
	prop_cover(_p(-13.42, 0, 18.5), &"rack_bay_loaded", Vector3(1.292, 4.5, 2.86), 0, true)
	if not bare:
		prop_cover(_p(-12.72, 0, 20.84), &"hand_truck", Vector3(0.59, 1.4, 0.69), _yaw(0.0))
	hazard_scene(&"electric", _p(-W + 0.75, 0, 12.0), _yaw(PI * 0.5))
	if not bare:
		barrel(_p(2.0, 0, 14.0))
	alt("gallery")
	alt("catwalk")
	for p in [_p(-6, 0, 7), _p(3, 0, 16), _p(-3, 0, 24), _p(9, 0, 5)]:
		slot(p, &"ground")
	slot(_p(0, 0, 3.5), &"entrance")
	slot(_p(13, 3, 8.5), &"elevated")
	slot(_p(9, UP_Y, 25), &"elevated")
	slot(_p(8, UP_Y, 17.5), &"elevated")
	slot(_p(-13, UP_Y, 25), &"flank")
	slot(_p(-6, UP_Y, 21), &"flank")
	slot(_p(-13, 3, 8.75), &"flank")

## A staffed dispatch bridge over the roller conveyor connects the east route to the west stair.
func _dispatch_bridge() -> void:
	_slab(-11, 4, 31, 35, UP_Y, &"steel_light")
	for u in [31.0, 35.0]:
		box(_p(-3.5, UP_Y, u), Vector3(15, 0.94, 0.16), &"panel_blue")
		vbox(_p(-3.5, UP_Y + 0.94, u), Vector3(15, 0.09, 0.22), &"steel_light")
		vbox(_p(-3.5, 5.36, u), Vector3(15, 0.28, 0.26), &"paint_yellow")
		for x in [-6.4, 2.2]:
			pillar(_p(x, 0, u), 5.6, 0.38, &"steel")
			vbox(_p(x, 0.48, u), Vector3(0.42, 0.56, 0.42), &"hazard")
			vbar(_p(x, 4.1, u), _p(x - 1.4, 5.5, u), 0.15, &"steel_light", 0.18)
		for x in [-10.9, -6.4, -2.0, 2.2, 3.9]:
			vbox(_p(x, UP_Y, u), Vector3(0.17, 1.06, 0.23), &"steel")
	prop_cover(_p(-4.5, 0, 33), &"conveyor_3m", Vector3(3, 0.933, 1.11))
	prop_cover(_p(-1.5, 0, 33), &"conveyor_3m_loaded", Vector3(3, 1.265, 1.11))
	prop_cover(_p(0.92, 0, 33), &"pallet_boxes", Vector3(1.22, 1.05, 0.82))
	prop_cover(_p(12.4, UP_Y, 23.8), &"pallet_boxes", Vector3(1.22, 1.05, 0.82))
	prop_cover(_p(-2.2, UP_Y, 31.52), &"electrical_cabinet_wide", Vector3(0.92, 1.12, 0.43), _yaw(PI))
	for x in [-5.0, 0.0]:
		vbox(_p(x, 5.12, 33), Vector3(3.2, 0.12, 0.22), &"lamp_cool_dim")
		vbox(_p(x, H - 1.12, 33), Vector3(3.2, 0.12, 0.22), &"lamp_warm")
		for y: float in [5.24, H - 1.0]:
			for dx: float in [-1.3, 1.3]:
				drop(_p(x + dx, y - 0.01, 33), 3.0, 0.03, &"steel")
	light(_p(-2.5, 4.7, 33), 10, 2.1, Color(0.74, 0.85, 1.0))
	light(_p(0, 9.4, 33), 13, 2.3)
	slot(_p(-4, UP_Y, 33), &"flank")
	slot(_p(3.5, 0, 33), &"ground")

# ---- down variants ------------------------------------------------------------------------------------------------
func _basement() -> void:
	_manifold()
	_separator()
	# retaining walls under the ground slab edge
	var zc := (_z(6.0) + _z(L)) * 0.5
	box(_p(2.75, DN_Y, 17.5), Vector3(0.5, -DN_Y, 23), &"concrete")
	box(_p(2.75, DN_Y, 36), Vector3(0.5, -DN_Y, 8), &"concrete")
	# At the far end of the west lane a transverse stair passes under the pump service balcony.
	_fz(-6.3, 3, 29, 32, DN_Y, &"concrete_dark", 0.5)
	box(_p(-6.1, DN_Y, 30.5), Vector3(0.4, 4.6, 3), &"concrete_dark")
	for u in [28.85, 32.15]:
		box(_p(-1.9, DN_Y, u), Vector3(8.8, 4.6, 0.3), &"concrete_dark")
	_st(3, DN_Y, 30.5, -5.9, 0, 30.5, 3.0)
	_rl(-5.9, 2.85, 28.94, 28.94, 0)
	_rl(-5.9, 2.85, 32.06, 32.06, 0)
	_rl(2.85, 2.85, 28.94, 32.06, 0)
	vbox(_p(-6.04, 0, 30.5), Vector3(0.23, 0.012, 2.95), &"hazard")
	vbox(_p(3.12, DN_Y, 30.5), Vector3(0.23, 0.012, 2.95), &"hazard")
	var wall_normal := Vector3.FORWARD if _m else Vector3.BACK
	DressB.wall_lamp(self, _p(-0.2, -1.02, 32), wall_normal)
	light(_p(-0.2, -1.16, 31.52), 7.4, 2.1)
	alt("pump stair")
	box(_p((3.0 + W) * 0.5, DN_Y, 5.75), Vector3(W - 3.0, -DN_Y, 0.5), &"concrete")
	for u in [8.0, 13.0, 18.0, 23.0, 28.0, 33.0, 38.0]:
		vbox(_p(3.15, DN_Y, u), Vector3(0.3, -DN_Y, 0.5), &"concrete_dark")
	# Two pieces: the beam sticks out 7.5 cm, across the head of the stairs from the mid deck that was a lip nobody got over.
	vbox(_p(2.9, -0.35, 10.4), Vector3(0.35, 0.35, 8.8), &"steel")
	vbox(_p(2.9, -0.35, 22.7), Vector3(0.35, 0.35, 12.6), &"steel")
	vbox(_p(2.9, -0.35, 36), Vector3(0.35, 0.35, 8), &"steel")
	vbox(_p(2.9, -0.35, 30.5), Vector3(0.35, 0.35, 3.0), &"paint_yellow")
	vbox(_p((3.0 + W) * 0.5, -0.35, 5.8), Vector3(W - 3.0, 0.35, 0.3), &"steel")
	box(Vector3(W - 0.75, DN_Y, zc), Vector3(0.4, 2.4, L - 6.0), &"concrete_dark")
	# The broad approach exposes the descending branch before the player reaches the rail.
	_st(10.9, DN_Y, 15.5, 10.9, 0, 6, 3.0)
	_rl(3, 9.4, 6, 6, 0)
	_rl(12.4, W, 6, 6, 0)
	# An angled, cantilevered platform overlooks the service pit without occupying the marked route.
	_rl(2.85, 2.85, 6, 7.83, 0)
	_rl(2.85, 2.85, 11.17, 14.8, 0)
	var a := _p(2.85, 0.006, 9.5)
	var b := _p(7, 0.006, 12.5)
	ramp(a - a.direction_to(b) * 0.98, b, 2.7, &"steel", 0.32)
	_rl(2.85, 7.79, 7.83, 11.41, 0)
	_rl(7.79, 6.21, 11.41, 13.59, 0)
	_rl(6.21, 2.85, 13.59, 11.17, 0)
	for tip in [_p(7.79, -0.3, 11.41), _p(6.21, -0.3, 13.59)]:
		vbar(_p(3, -3.1, 10.3), tip, 0.18, &"steel_light", 0.2)
	vbar(_p(7.79, -0.26, 11.41), _p(6.21, -0.26, 13.59), 0.14, &"hazard", 0.32)
	_rl(2.85, 2.85, 21.4, 29, 0)
	_rl(2.85, 2.85, 36, L - 0.5, 0)
	_pump_station()
	# Its broken railing takes 4.85 m of the edge (u 16.5 to 21.3). At 17.5 the left half stood across the head of the stairs from the mid deck.
	hazard_scene(&"void", _p(3.0, 0, 18.9), _yaw(PI * 0.5))
	# mid deck below the drop hole, stair down to the basement floor
	_slab(3, 9, 14.5, 20.5, -2.5, &"steel_light", 0.3)
	for u in [15.0, 20.0]:
		vbox(_p(8.7, DN_Y, u), Vector3(0.4, 2.4, 0.4), &"steel_light")
		vbar(_p(8.7, DN_Y + 0.2, u), _p(5.0, -2.8, u), 0.09, &"steel", 0.09)
	_st(5.5, DN_Y, 25.0, 5.5, -2.5, 20.5, 2.6)
	_rl(8.9, 8.9, 14.5, 20.5, -2.5)
	# On from the mid deck to the upper floor: the deck links both levels, it is not only a place to land on.
	_st(7.0, -2.5, 15.6, 3.0, 0, 15.6, 1.5)
	# basement dressing: columns with caps, pipes, cover, barrels
	for u in [8.0, 16.0, 24.0]:
		vbox(_p(13.7, DN_Y, u), Vector3(0.7, 4.6, 0.7), &"concrete_dark")
		vbox(_p(13.7, DN_Y + 4.5, u), Vector3(1.0, 0.25, 1.0), &"steel")
	ChunkDress.pipe_run(self, _p(14.0, -0.9, 6.5), _p(14.0, -0.9, L - 0.5), 0.14, &"steel_light", 3.0, Vector3.RIGHT * 0.5)
	for u in [10.0, 22.0]:
		ChunkDress.puddle(self, 9.0, _z(u), 2.4, 1.6, DN_Y, 0.3)
	prop_cover(_p(11.7, DN_Y, 20), &"ibc_tote", Vector3(1.4, 1.35, 1.4))
	prop_cover(_p(6.5, DN_Y, 9), &"crate_wood_large", Vector3(1.0, 1.0, 2.1))
	if not bare:
		prop_cover(_p(11.7, DN_Y, 25), &"storage_cart", Vector3(1.6, 1.38, 1.1))
	if not bare:
		prop_cover(_p(-4.9, 0, 16.38), &"tool_cart", Vector3(1.27, 0.97, 0.75), _yaw(0.0))
	if not bare:
		prop_cover(_p(-6.3, 0, 22.8), &"pallet_drums", Vector3(1.212, 1.036, 0.996))
	if not bare:
		prop_cover(_p(-5.95, 0, 24.28), &"hand_truck", Vector3(0.59, 1.4, 0.69), _yaw(0.0))
	# A second opening at the back lets the player flank along the west wall.
	_workshop(_p(-14.5, 0, 15.7), _p(-10.95, 0, 23), H)
	wall_x(-10.95, minf(_z(23), _z(27.5)), maxf(_z(23), _z(27.5)), 0, H, [_z(25.25)], &"brick", 0.3, false, 2.4)
	ramp(_p(-10.95, H, 27.5), _p(-14.5, H, 30.5), 0.3, &"brick", H)
	prop_cover(_p(-13.42, 0, 11.6), &"rack_bay_loaded", Vector3(1.292, 4.5, 2.86), 0, true)
	if not bare:
		prop_cover(_p(-12.72, 0, 13.94), &"storage_cart", Vector3(1.6, 1.38, 1.1), _yaw(0.0))
	hazard_scene(&"electric", _p(-W + 0.75, 0, 18.5), _yaw(PI * 0.5))
	if not bare:
		barrel(_p(5.5, DN_Y, 12.5))
	alt("basement")
	alt("stairs")
	for p in [_p(-8, 0, 8), _p(-3, 0, 15), _p(-9, 0, 22), _p(0, 0, 6)]:
		slot(p, &"ground")
	slot(_p(0, 0, 3.5), &"entrance")
	slot(_p(6.0, -2.5, 17.5), &"elevated")
	slot(_p(8, DN_Y, 7), &"ground")
	slot(_p(12.5, DN_Y, 17.5), &"ground")
	slot(_p(9, DN_Y, 24), &"ground")
	slot(_p(5, DN_Y, 15), &"flank")

## Pressurised service loop. A maintenance deck overlooks the tank and leaves the lower lane open.
func _pump_station() -> void:
	_slab(3, 7, 29, 36, 0, &"steel_light", 0.32)
	_rl(2.85, 7, 29, 29, 0)
	_rl(2.85, 7, 36, 36, 0)
	_rl(7, 7, 29, 36, 0)
	for u in [29.3, 35.7]:
		pillar(_p(6.6, DN_Y, u), 4.68, 0.36, &"steel")
		vbar(_p(6.6, -2.0, u), _p(5, -0.5, u), 0.18, &"steel_light", 0.18)
		vbox(_p(6.6, DN_Y, u), Vector3(0.43, 0.74, 0.43), &"hazard")
	# Both cover positions need standing room between the cabinet and the handrails.
	prop_cover(_p(5.5, 0, 34.18), &"electrical_cabinet_wide", Vector3(0.92, 1.12, 0.43), _yaw(0.0))
	prop_cover(_p(12.25, DN_Y, 33.5), &"tank_horizontal", Vector3(2.532, 3.15, 6.64), 0.0, true)
	# Two risers carry the lower return and the high feed up to the wall header.
	for u in [31.8, 35.2]:
		ChunkDress.pipe_collars(self, _p(12.25, -2.7, u), _p(12.25, -0.9, u), 0.14, &"pipe_brass")
		ChunkDress.pipe_collars(self, _p(12.25, -0.9, u), _p(14, -0.9, u), 0.14, &"pipe_brass")
		vpipe(_p(12.25, -1.45, u), _p(12.25, -1.32, u), 0.22, &"paint_red")
		vbox(_p(5, -0.81, u), Vector3(2.8, 0.12, 0.24), &"lamp_cool_dim")
	ChunkDress.puddle(self, 9.8, _z(30.8), 2.4, 1.5, DN_Y, 0.18)
	DressB.wall_lamp(self, _p(14.5, 0.8, 33.5), Vector3.LEFT)
	light(_p(11.6, 0.7, 33.5), 11, 2.5)
	light(_p(5, -1.2, 33), 7, 1.8, Color(0.7, 0.83, 1.0))
	prop("res://assets/models/env/lights/lamp_hanging_industrial.glb", _p(-6, TRUSS_BOTTOM, 33))
	light(_p(-6, TRUSS_BOTTOM - 1.5, 33), 14, 3.2)
	slot(_p(4.8, 0, 32), &"flank")
	slot(_p(5, DN_Y, 33), &"ground")

## A brick front at an oblique angle with a 3.2 m wide loading door. The room floor continues inside.
func _workshop(a: Vector3, b: Vector3, height: float) -> void:
	var along := a.direction_to(b)
	var out := along.cross(Vector3.UP)
	if out.dot(_p(0, 0, 10) - a) < 0:
		out = -out
	var center := (a + b) * 0.5
	var left := center - along * 1.6
	var right := center + along * 1.6
	var lintel := Vector3.UP * DOOR_H
	var top := Vector3.UP * height
	ramp(a + lintel, left + lintel, 0.32, &"brick", DOOR_H)
	ramp(right + lintel, b + lintel, 0.32, &"brick", DOOR_H)
	ramp(a + top, b + top, 0.32, &"brick", height - DOOR_H)
	for jamb in [left, right]:
		vbox(jamb, Vector3(0.18, DOOR_H, 0.18), &"trim")
	var header := lintel + out * 0.23 + Vector3.UP * 0.14
	vbar(a + header, b + header, 0.18, &"steel", 0.32)
	header += out * 0.11
	vbar(left + header, right + header, 0.05, &"lamp_dim", 0.11)
	light(center + Vector3.UP * 3.1 - out * 0.45, 5.5, 1.7)
	if height > 6:
		var mullion := Vector3.UP * 6.4 + out * 0.175
		vbar(a + mullion, b + mullion, 0.045, &"glass_dark", 2.6)
		for i in 7:
			var p := a.lerp(b, float(i) / 6) + mullion
			vbox(p - Vector3.UP * 1.35, Vector3(0.1, 2.7, 0.1), &"steel")

func _lane(points: Array[Vector3]) -> void:
	if bare:
		return
	for i in points.size() - 1:
		var join := points[i].direction_to(points[i + 1]) * 0.031
		vbar(points[i] - join, points[i + 1] + join, 0.15, &"paint_yellow", 0.005)

## Both inbound lanes count down in u. Stop the chevrons at each landing,
## with no paint over the moving drain plates or beyond a deck edge.
func _flow(x: float, y: float, u: float, direction := Vector3.FORWARD) -> void:
	if bare:
		return
	var axis := direction.normalized()
	var across := axis.cross(Vector3.UP)
	for step in 2:
		var tip := _p(x, y + 0.013, u) + axis * step * 0.68
		for side: float in [-1, 1]:
			vbar(tip, tip - axis * 0.47 + across * side * 0.61, 0.135, &"paint_white", 0.008)

func _rejoin() -> void:
	for u: float in [34.5, 24.7, 14.2]:
		_flow(-9, 0, u)
	_flow(-7, 0, 6.5, Vector3(1, 0, -1))
	_flow(-3.2, 0, 4.5, Vector3.RIGHT)
	_flow(0, 0, 3.42)
	# Two paths converge into the single outbound lintel, readable by shape.
	for s: float in [-1, 1]:
		var edge := _p(s * 2.43, 4.04, 2.27)
		vbar(edge, edge + Vector3.UP * 1.16, 0.12, &"trim")
		vbar(_p(s * 1.86, 4.97, 2.38), _p(s * 0.28, 4.45, 2.38), 0.09, &"lamp_green", 0.14)
	vbox(_p(0, 4.12, 2.24), Vector3(5.08, 1.15, 0.19), &"trim")
	vbox(_p(0, 4.29, 2.38), Vector3(0.61, 0.18, 0.09), &"lamp_green")
	light(_p(0, 3.27, 3.1), 7.3, 1.75, Color("a6ffdc"))
	if _dn:
		_return_pressure()
	else:
		_return_hoist()

func _return_hoist() -> void:
	_flow(9, UP_Y, 34.2)
	_flow(9, UP_Y, 24.8)
	_flow(11.25, UP_Y, 19.25, Vector3(1, 0, -1))
	_flow(12.5, UP_Y, 16.4)
	_flow(12.5, 3, 8.5, Vector3.LEFT)
	_flow(3.25, 0, 7.75, Vector3(-1, 0, -1))
	# Mark the existing direct crossing to the second descent on the west.
	_flow(0, UP_Y, 21, Vector3.LEFT)
	_flow(-8, UP_Y, 21, Vector3.LEFT)
	_flow(-12.5, UP_Y, 16.8)
	# A braced orange fan over the outbound wall and matching suspended
	# spreader markings distinguish this unloading station from the fork.
	for s: float in [-1, 1]:
		for i in 3:
			var foot := _p(s * (0.48 + i * 1.02), 6.04, 1.02)
			var crown := _p(s * (4.15 + i * 1.04), 9.69, 1.02)
			vbar(foot, crown, 0.38, &"paint_yellow", 0.46)
			vbar(foot + Vector3.BACK * 0.21, crown + Vector3.BACK * 0.21, 0.065, &"lamp_warm", 0.084)
		vbox(_p(s * 4.7, 9.68, 0.88), Vector3(4.0, 0.29, 0.76), &"trim")
		vbar(_p(s * 6.25, 9.81, 1.21), _p(s * 6.25, 10.1, 5), 0.21, &"steel_light")
	vbox(_p(0, 5.86, 0.88), Vector3(6.6, 0.3, 0.76), &"trim")
	for x: float in [-3.76, -1.54]:
		vbox(_p(x, 2.67, 15.31), Vector3(0.36, 0.19, 0.056), &"lamp_warm")
		vbox(_p(x, 8.63, 13.65), Vector3(0.32, 0.54, 0.12), &"lamp_warm")
	# Mark the underside of the existing solid hoist for a crosswalk swing.
	vbox(_p(-2.65, 7.87, 13.36), Vector3(1.34, 0.06, 0.32), &"lamp_warm")
	anchor(_p(-2.65, 7.77, 13.36))

func _return_pressure() -> void:
	_flow(9, DN_Y, 34.8)
	_flow(5.1, DN_Y, 30.5, Vector3.LEFT)
	_flow(9, DN_Y, 23.2)
	_flow(10.24, DN_Y, 16.36, Vector3(1, 0, -1))
	for x: float in [9.6, 4.8]:
		_flow(x, 0, 4.5, Vector3.LEFT)
	# Repeat the gauge down at eye level so the route is legible from the pit.
	_return_dial(_p(0, 7.95, 0.51), 1.9)
	_return_dial(_p(6.62, -2.37, 6.01), 1.26)
	for s: float in [-1, 1]:
		var x := s * 2.63
		_elbow(_p(x, 9.68, 19), _p(x, 9.68, 1.75), _p(x, 6.62, 1.75), 0.22, &"paint_blue")
		vpipe(_p(x, 6.62, 1.75), _p(x, 6.62, 0.52), 0.23, &"steel_light", 12)
		for u: float in [5, 12, 19]:
			vbox(_p(x, 9.65, u), Vector3(0.39, 0.42, 0.14), &"trim")
			vpipe(_p(x, 9.68, u - 0.08), _p(x, 9.68, u + 0.08), 0.30, &"trim_light", 12)
	# Mark the horizontal manifold's solid underside from the lower aisle.
	vbox(_p(6.92, 4.84, 12.45), Vector3(1.15, 0.08, 0.16), &"lamp_cool")
	anchor(_p(6.92, 4.78, 12.45))
	light(_p(6.62, -1.39, 7.17), 6.7, 2.0, Color("90d5ff"))

func _return_dial(p: Vector3, r: float) -> void:
	var face := p + Vector3.BACK * 0.35
	vpipe(p, face, r, &"trim", 32)
	vpipe(face, face + Vector3.BACK * 0.055, r * 0.90, &"lamp_cool_dim", 32)
	var centre := face + Vector3.BACK * 0.095
	for i in 13:
		var a := deg_to_rad(-120.0 + 20 * i)
		var ray := Vector3(sin(a), cos(a), 0) * r
		vbar(centre + ray * 0.66, centre + ray * 0.84, 0.06, &"paint_red" if i >= 10 else &"trim", 0.085)
	var pivot := centre + Vector3.BACK * 0.06
	vbar(pivot, pivot + Vector3(-0.49, 0.48, 0) * r, 0.09, &"paint_red", 0.115)
	vpipe(face, pivot + Vector3.BACK * 0.08, 0.12 * r, &"steel", 12)

func _dress() -> void:
	var y := 0.004
	var yu := DN_Y if _dn else UP_Y
	# Both paths meet at the same junction when the room is mirrored for a merge.
	_lane([_p(0, y, 1.3), _p(0, y, 4.5), _p(-5, y, 4.5), _p(-9, y, 8.5), _p(-9, y, L - 1.4 if _dn else 27.93)])
	if not _dn:
		_lane([_p(-9, y, 30.43), _p(-9, y, L - 1.4)])
	if _dn:
		_lane([_p(-9, y, 30.5), _p(-6.21, y, 30.5)])
		_lane([_p(3.3, DN_Y + y, 30.5), _p(9, DN_Y + y, 30.5)])
		_lane([_p(0, y, 4.5), _p(10.2, y, 4.5), _p(10.9, y, 5.2), _p(10.9, y, 5.75)])
		_lane([_p(10.9, DN_Y + y, 15.6), _p(9, DN_Y + y, 17.5), _p(9, DN_Y + y, 26.42)])
		_lane([_p(9, DN_Y + y, 28.92), _p(9, DN_Y + y, L - 1.4)])
		vbox(_p(10.9, y, 5.88), Vector3(2.9, 0.01, 0.22), &"hazard")
		DressB.wall_lamp(self, _p(14.5, 1.9, 6.5), Vector3.LEFT)
		light(_p(13.7, 1.8, 6.5), 8.0, 2.4)
		if not _m:
			# A descending arrow on the guardrail identifies the stair before its treads come into view.
			vbox(_p(5.55, 0.22, 5.94), Vector3(1.45, 0.76, 0.06), &"paint_blue")
			vbar(_p(5.2, 0.82, 5.90), _p(5.91, 0.40, 5.90), 0.025, &"lamp_dim", 0.085)
			vbox(_p(5.9, 0.36, 5.90), Vector3(0.085, 0.44, 0.025), &"lamp_dim")
			vbox(_p(5.72, 0.36, 5.90), Vector3(0.44, 0.085, 0.025), &"lamp_dim")
	else:
		_lane([_p(-9, y, 36.44), _p(7, y, 36.44), _p(8.5, y, 37.94), _p(12.96, y, 37.94)])
		_lane([_p(9, UP_Y + y, 27.12), _p(12.96, UP_Y + y, 27.12), _p(12.96, UP_Y + y, 28.4)])
		_lane([_p(0, y, 4.5), _p(4, y, 8.5), _p(4.8, y, 8.5)])
		_lane([_p(12.5, UP_Y + y, 15.2), _p(12.5, UP_Y + y, 18), _p(9, UP_Y + y, 21.5), _p(9, UP_Y + y, L - 1.4)])
		vbox(_p(4.89, y, 8.5), Vector3(0.2, 0.01, 2.9), &"hazard")
	var into := -1.0 if _m else 1.0
	# Continue the side-wall bays across both end walls without covering a doorway.
	DressB.wall(self, true, _z(0.5), -into, -14.5, 14.5, 0, H, &"concrete_dark", 1.0, 5.5, [Vector2(0, 4)])
	DressB.wall(self, true, _z(L - 0.5), into, -14.5, 0, 0, H, &"concrete_dark", 1.0, 4.5, [Vector2(-9, 4)])
	DressB.wall(self, true, _z(L - 0.5), into, 0, 14.5, yu, H, &"concrete_dark", 1.0, 4.5, [Vector2(9, 4)])
	DressB.wall_pipe_x(self, _z(0.5), -into, 5.5, -14.5, 14.5, 0.14, &"steel_light", 0.22)
	DressB.wall_pipe_x(self, _z(L - 0.5), into, 4.6, -14.5, 14.5, 0.14, &"steel_light", 0.22)
	ChunkDress.door_surround(self, 0, _z(0.5), -into, 0, DOOR_W, DOOR_H, _m)
	for x in [-9.0, 9.0]:
		var level := 0.0 if x < 0 else yu
		ChunkDress.door_surround(self, x, _z(L - 0.5), into, level, DOOR_W, DOOR_H, not _m)
		vbox(_p(x, level + y, L - 1.0), Vector3(3.6, 0.01, 0.6), &"hazard")
		var lamp_x := float(x) - signf(x) * 3.17
		DressB.wall_lamp(self, _p(lamp_x, level + 2.6, L - 0.5), Vector3(0, 0, into))
		light(_p(x, level + 3.1, L - 3.15), 6.5, 2.3)
