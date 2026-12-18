extends RefCounted
## Roof equipment built into ChunkBase's existing material batches. The body and its
## guards fill the authored cover box. Service pipes turn into the roof behind it.

const SIDES := 24

static func _quad(e: Dictionary, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var i: int = e["v"].size()
	var normal := (b - a).cross(c - a).normalized()
	e["v"].append_array(PackedVector3Array([a, b, c, d]))
	e["n"].append_array(PackedVector3Array([normal, normal, normal, normal]))
	e["i"].append_array(PackedInt32Array([i, i + 2, i + 1, i, i + 3, i + 2]))

## Folded sheet with clipped corners and a narrow, light-catching front bevel.
## Local +Z points out of the panel. On a roof cap it points up.
static func _pan(c: ChunkBase, pos: Vector3, b: Basis, size: Vector3, cut: float, coat: StringName) -> void:
	var e := c._surf(coat)
	var h := size * 0.5
	var lip := minf(0.018, h.z * 0.62)
	var back := PackedVector3Array()
	var shoulder := PackedVector3Array()
	var face := PackedVector3Array()
	for k in 8:
		var x := 1.0 if k >= 1 and k <= 4 else -1.0
		var y := 1.0 if k >= 3 and k <= 6 else -1.0
		var on_x := k in [0, 1, 4, 5]
		var point := pos + b.x * x * (h.x - (cut if on_x else 0.0)) + b.y * y * (h.y - (0.0 if on_x else cut))
		back.append(point - b.z * h.z)
		shoulder.append(point + b.z * (h.z - lip))
		face.append(point + b.z * h.z - (b.x * x + b.y * y) * lip)
	for i in 8:
		var j := (i + 1) % 8
		_quad(e, back[i], back[j], shoulder[j], shoulder[i])
		_quad(e, shoulder[i], shoulder[j], face[j], face[i])
	for outer: bool in [false, true]:
		var start: int = e["v"].size()
		e["v"].append_array(face if outer else back)
		for j in 8:
			e["n"].append(b.z if outer else -b.z)
		for j in range(1, 7):
			var t := start + j
			e["i"].append_array(PackedInt32Array([start, t + 1, t] if outer else [start, t, t + 1]))

## Annular guard and flared intake lip. The open centre reveals the pitched rotor.
static func _ring(c: ChunkBase, pos: Vector3, b: Basis, inner: float, outer: float, rise: float, mat: StringName) -> void:
	var e := c._surf(mat)
	var start: int = e["v"].size()
	for k in SIDES:
		var angle := TAU * k / SIDES
		var ray := b.x * cos(angle) + b.z * sin(angle)
		var normal := (b.y * (outer - inner) - ray * rise).normalized()
		e["v"].append(pos + ray * inner)
		e["v"].append(pos + ray * outer + b.y * rise)
		e["n"].append(normal)
		e["n"].append(normal)
		var i := start + 2 * k
		var j := start + 2 * ((k + 1) % SIDES)
		e["i"].append_array(PackedInt32Array([i, i + 1, j + 1, i, j + 1, j]))

static func _fan(c: ChunkBase, p: Vector3, b: Basis, radius: float) -> void:
	c.vcyl(p - b.y * 0.003, radius, 0.018, &"cable", SIDES, b)
	_ring(c, p + b.y * 0.015, b, radius * 0.90, radius, 0.052, &"trim")
	_ring(c, p + b.y * 0.067, b, radius, radius + 0.015, -0.058, &"steel")
	var blade := c._surf(&"trim_light")
	for k in 6:
		var angle := TAU * k / 6.0 + 0.21
		var u := b.x * cos(angle) + b.z * sin(angle)
		var v := u.cross(b.y) * radius
		u *= radius
		var root := p + u * 0.145 + b.y * 0.036
		var mid := p + u * 0.49 + b.y * 0.036
		var tip := p + u * 0.79 + b.y * 0.03
		var lead := mid + v * 0.18 + b.y * 0.009
		var trail := mid - v * 0.14 - b.y * 0.009
		_quad(blade, root - v * 0.067, root + v * 0.067, lead, trail)
		_quad(blade, trail, lead, tip + v * 0.34 + b.y * 0.013, tip + v * 0.025)
	var hub := p + b.y * 0.065
	for k in 3:
		var angle := PI * k / 3.0
		var spoke := (b.x * cos(angle) + b.z * sin(angle)) * radius * 0.985
		c.vbar(hub - spoke, hub + spoke, 0.018, &"trim")
	for fraction: float in [0.38, 0.61, 0.85]:
		var r: float = radius * fraction
		_ring(c, hub + b.y * 0.008, b, r - 0.008, r + 0.008, 0.003, &"steel")
	c.vcyl(p + b.y * 0.011, radius * 0.22, 0.067, &"trim", 12, b, radius * 0.19)
	c.vcyl(hub + b.y * 0.013, radius * 0.14, 0.01, &"steel", 12, b)

static func _coil(c: ChunkBase, p: Vector3, b: Basis, w: float, h: float) -> void:
	_pan(c, p + b.z * 0.005, b, Vector3(w, h, 0.018), 0.046, &"cable")
	var rows := maxi(5, roundi(h / 0.095))
	var pitch := (h - 0.05) / rows
	var tilt := b * Basis(Vector3.RIGHT, 0.65)
	for i in rows:
		var centre := p + b.y * (pitch * (i + 0.5 - rows * 0.5)) + b.z * 0.032
		c.vboxc(centre, Vector3(w - 0.086, 0.026, 0.054), &"steel", tilt)
	if w > 1.25:
		c.vboxc(p + b.z * 0.042, Vector3(0.036, h, 0.046), &"trim", b)

static func _isolator(c: ChunkBase, p: Vector3, b: Basis, w: float, h: float, coat: StringName) -> void:
	_pan(c, p + b.z * 0.015, b, Vector3(w, h, 0.036), 0.047, &"trim")
	_pan(c, p + b.z * 0.034, b, Vector3(w - 0.053, h - 0.053, 0.025), 0.034, coat)
	for side: int in [-1, 1]:
		var grip := p + b * Vector3(w * 0.32, side * 0.071, 0.062)
		c.vboxc(grip, Vector3(0.027, 0.027, 0.042), &"trim", b)
		c.vboxc(p + b * Vector3(0.022 - w * 0.5, side * h * 0.29, 0.04), Vector3(0.043, 0.074, 0.032), &"steel", b)
	c.vboxc(p + b * Vector3(w * 0.32, 0, 0.079), Vector3(0.027, 0.17, 0.024), &"trim", b)
	var indicator := p + b * Vector3(-0.035, h * 0.27, 0.052)
	c.vboxc(indicator, Vector3(0.18, 0.07, 0.023), &"trim", b)
	c.vboxc(indicator + b.z * 0.015, Vector3(0.12, 0.029, 0.011), &"lamp_dim", b)
	c.vboxc(p + b * Vector3(-0.033, h * -0.22, 0.049), Vector3(0.15, 0.068, 0.009), &"paint_yellow", b)
	var gland := p + b * Vector3(0, -h * 0.5, 0.025)
	c.vpipe(gland, gland - b.y * 0.11, 0.019, &"cable", 6)

## Tangent quarter bend with continuous tube normals. The outlet is vertical.
static func _drop(c: ChunkBase, base: Vector3, dir: Vector3, h: float, reach: float, r: float, coat: StringName) -> void:
	var turn := r * 1.8
	var end := base + dir * reach
	var start := base + Vector3.UP * h
	var tangent := start + dir * (reach - turn)
	var axis := Vector3.UP.cross(dir)
	var centre := tangent - Vector3.UP * turn
	var e := c._surf(coat)
	var first: int = e["v"].size()
	var sides := 12 if r > 0.1 else 8
	for row in 7:
		var angle := PI * row / 12.0
		var radial := Vector3.UP * cos(angle) + dir * sin(angle)
		for k in sides:
			var a := TAU * k / sides
			var normal := radial * cos(a) + axis * sin(a)
			e["v"].append(centre + radial * turn + normal * r)
			e["n"].append(normal)
			if row == 6:
				continue
			var i := first + row * sides + k
			var j := first + row * sides + (k + 1) % sides
			e["i"].append_array(PackedInt32Array([i, j, i + sides, j, j + sides, i + sides]))
	c.vpipe(start, tangent, r, coat, sides)
	c.vpipe(end + Vector3.UP * 0.034, end + Vector3.UP * (h - turn), r, coat, sides)
	c.vpipe(start, start + dir * 0.049, r * 1.27, &"trim", sides)
	c.vpipe(tangent - dir * 0.022, tangent + dir * 0.008, r * 1.09, &"steel", sides)
	c.vcyl(end + Vector3.UP * (h - turn - 0.027), r * 1.09, 0.034, &"steel", sides)
	c.vcyl(end + Vector3.UP * 0.018, r * 1.53, 0.044, &"trim", sides, Basis.IDENTITY, r * 1.16)

## Shared service chase. Suction and return lines terminate in a flashed roof curb.
## The smaller drain empties over a removable grate beside it.
static func _chase(c: ChunkBase, p: Vector3, b: Basis) -> void:
	var curb := p + b * Vector3(-0.115, 0.062, 0.566)
	_pan(c, curb, b * Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.9, 0.53, 0.088), 0.045, &"steel")
	_drop(c, p + b * Vector3(-0.29, 0.088, 0), b.z, 0.65, 0.57, 0.154, &"steel")
	_drop(c, p + b * Vector3(0.14, 0.088, 0), b.z, 0.415, 0.57, 0.084, &"rubber")
	_drop(c, p + b.x * 0.435, b.z, 0.31, 0.335, 0.032, &"pipe_brass")
	var grate := p + b * Vector3(0.435, 0.029, 0.335)
	c.vboxc(grate, Vector3(0.272, 0.022, 0.41), &"cable", b)
	for k in 6:
		c.vboxc(grate + b * Vector3((k - 2.5) * 0.043, 0.012, 0), Vector3(0.022, 0.016, 0.38), &"steel", b)

## Square split condensers discharge toward the approach. Long packaged chillers
## discharge upwards, leaving the full length of the cabinet available for coils.
static func unit(c: ChunkBase, base: Vector3, size: Vector3, coat: StringName, yaw: float, updraft := false) -> void:
	var b := Basis(Vector3.UP, yaw)
	var horizontal := b * Basis(Vector3.RIGHT, -PI * 0.5)
	var w := absf(b.x.dot(size))
	var d := absf(b.z.dot(size))
	var lid := size.y - (0.09 if updraft else 0.0)
	var body_h := lid - 0.28
	var centre := base + Vector3.UP * (0.19 + body_h * 0.5)
	var front := centre + b.z * (d * 0.5 - 0.093)
	var rear := base - b.z * (d * 0.5 - 0.093)
	for side: int in [-1, 1]:
		var foot := base + b.x * side * (w * 0.5 - 0.20)
		for end: int in [-1, 1]:
			c.vbox(foot + b.z * end * (d * 0.5 - 0.23) + Vector3.UP * 0.018, Vector3(0.24, 0.068, 0.26), &"rubber", yaw)
		c.vbox(foot + Vector3.UP * 0.081, Vector3(0.176, 0.071, d - 0.19), &"steel", yaw)
	_pan(c, base + Vector3.UP * 0.17, horizontal, Vector3(w - 0.015, d - 0.015, 0.086), 0.072, &"trim")
	_pan(c, centre, horizontal, Vector3(w - 0.134, d - 0.186, body_h + 0.014), 0.078, coat)
	_pan(c, base + Vector3.UP * (lid - 0.076), horizontal, Vector3(w - 0.05, d - 0.05, 0.04), 0.08, &"trim")
	_pan(c, base + Vector3.UP * (lid - 0.031), horizontal, Vector3(w, d, 0.062), 0.084, &"paint_white")
	for side: int in [-1, 1]:
		var intake := centre + b.x * side * (w * 0.5 - 0.067)
		_coil(c, intake, b * Basis(Vector3.UP, side * PI * 0.5), d - 0.47, body_h - 0.185)
	var panel_w := 0.50 if updraft else 0.37
	_isolator(c, front + b.x * (w * 0.5 - 0.216 - panel_w * 0.5), b, panel_w, body_h - 0.13, &"paint_white")
	if updraft:
		_coil(c, front - b.x * 0.292, b, w - 1.0, body_h - 0.185)
		for side: int in [-1, 1]:
			_fan(c, base + b.x * side * w * 0.24 + b.y * lid, b, w * 0.204)
		var back := b * Basis(Vector3.UP, PI)
		# Offset the pipe curb to keep the middle of the rear cover point open.
		_chase(c, rear + back.x * (w * 0.5 - 0.615), back)
		_coil(c, centre - b.z * (d * 0.5 - 0.093) - back.x * 0.62, back, w - 1.75, body_h - 0.185)
	else:
		_fan(c, front - b.x * 0.223, b * Basis(Vector3.RIGHT, PI * 0.5), minf(body_h * 0.436, w * 0.226))
		_drop(c, rear + b.x * 0.32, -b.z, 0.445, 0.195, 0.053, &"rubber")
		_coil(c, centre - b.z * (d * 0.5 - 0.093) - b.x * 0.265, b * Basis(Vector3.UP, PI), w - 0.91, body_h - 0.185)
