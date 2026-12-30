extends RefCounted
## The eastern maintenance trail. Its three five-metre cuts meet the crossing at x=10.
## The cabin and the high path both connect the north and middle cuts. The south saddle
## is flanked by two lower trails. Gallery drops at z=-24 and -40 clear the whole west bank.

const Forest := preload("res://game/world/chunks/forest_mesh.gd")
const Y := -3.0
const HUT := 20.75
const TUNNEL := Vector3(20.75, Y, -64)      ## the way out of the hall
const HallKit := preload("res://game/world/chunks/hall_kit.gd")
const CHIPPER := Vector3(12.55, Y, -21.2)
const EXHAUST := Vector3(0, 2.04, -0.74)

static func build(c: ChunkLvl) -> void:
	var land := Forest.new(c)
	c.floor_(10, 32, -64, 0, Y, &"earth_dark", 1.3)
	# Boundary backing lies wholly inside the rock face. The exposed faces have exact collision.
	c.colbox(Vector3(31.75, Y, -32), Vector3(0.5, 14.0, 64))
	c.colbox(Vector3(20.75, Y, -0.25), Vector3(21.5, 14.0, 0.5))
	land.cliff(Vector3(32, Y, 0), Vector3(32, Y, -64), Vector3.LEFT, 21)
	land.cliff(Vector3(10, Y, 0), Vector3(32, Y, 0), Vector3.FORWARD, 8)
	_tunnel(c, land)
	for z: float in [-10, -32, -54]:
		_cut(c, land, z)
	_ridge(c, land, 26.5, -14, -30, 1.6, 1.3)
	_ridge(c, land, HUT, -35, -49, 1.95, 1.65)
	_cabin(c, land)
	_woodpile(c, Vector3(22.84, Y, -24.4))
	# The rear of this pile backs onto the cabin jamb. Use its inside shoulder.
	c._covers[-1] = Vector3(21.54, Y, -24.8)
	_woodpile(c, Vector3(15.15, Y, -17.9))
	_woodpile(c, Vector3(25.2, Y, -47.7))
	_grove(c, land)
	_canopy(c, land)
	land.finish()
	c.alt("forest")
	c.alt("cabin")
	c.alt("high_trail")
	c.slot(Vector3(20.75, Y, -23.6), &"ground")
	c.slot(Vector3(26.45, -1.7, -21.2), &"flank")
	c.slot(Vector3(20.45, -1.35, -42), &"elevated")
	c.slot(Vector3(24.8, Y, -50.3), &"ground")
	c.slot(Vector3(14, Y, -27.6), &"flank")
	_chipper(c)

## Timbered tunnel mouth in the rock at the end of the trail.
static func _tunnel(c: ChunkLvl, land: Forest) -> void:
	var x := TUNNEL.x
	c.wall_z(-63.75, x - 2.9, x + 2.9, Y, Y + 4.6, [x], &"concrete_dark")
	HallKit.mine_gate(c, x, -63.5, 1.0, Y)
	c.colbox(Vector3(x, Y + 4.6, -63.75), Vector3(5.8, 9.4, 0.5))
	for span: Vector2 in [Vector2(10, x - 2.9), Vector2(x + 2.9, 31.5)]:
		c.colbox(Vector3((span.x + span.y) * 0.5, Y, -63.75), Vector3(span.y - span.x, 14.0, 0.5))
		land.cliff(Vector3(span.x, Y, -64), Vector3(span.y, Y, -64), Vector3.BACK, 3, 0.9, 1.0, 2 if span.x < x else 1)
	land.cliff(Vector3(x - 2.9, Y + 4.7, -64), Vector3(x + 2.9, Y + 4.7, -64), Vector3.BACK, 3, 0.5, 0.65)
	for dz: float in [0.9, 2.2]:
		for s: float in [-1.0, 1.0]:
			c.box(Vector3(x + s * 2.3, Y, -64 + dz), Vector3(0.36, 3.9, 0.36), &"wood_old")
		c.box(Vector3(x, Y + 3.9, -64 + dz), Vector3(5.4, 0.36, 0.38), &"wood_old")
	for i in 6:
		HallKit._beam(c, Vector3(x - 2.2 + i * 0.88, Y + 4.31, -62.45), Vector3(0.8, 0.09, 2.2), &"wood_old")
	c.colbox(Vector3(x, Y + 4.26, -62.45), Vector3(5.4, 0.1, 2.2))
	_lantern(c, Vector3(x, Y + 3.86, -61.75), 2.6)
	# Lanterns on posts from the causeway ramp to the mouth.
	for p: Vector3 in [Vector3(16.8, Y, -51.2), Vector3(18.4, Y, -56.6), Vector3(23.2, Y, -60.2)]:
		c.vbar(p, p + Vector3(0, 2.7, 0), 0.13, &"wood_old")
		c._col_only(Transform3D(Basis.IDENTITY, p + Vector3.UP * 1.35), Vector3(0.14, 2.7, 0.14))
		c.vbar(p + Vector3.UP * 2.62, p + Vector3(0.5, 2.62, 0), 0.07, &"trim")
		_lantern(c, p + Vector3(0.45, 2.62, 0), 1.5)

# Beside the cabin window, clear of the gallery landing at z=-24. The factory
# roller owns the launch sensor, cooldown and kill. Only its timber guides are static.
static func _chipper(c: ChunkLvl) -> void:
	var frame := Basis(Vector3.UP, PI * 0.5)
	c.hazard_scene(&"roller", CHIPPER, PI * 0.5)
	c._nav_box(Transform3D(frame, CHIPPER + Vector3.UP * 1.35), Vector3(3.2, 2.7, 1.6))
	c.slot(CHIPPER + Vector3.RIGHT * 3.64, &"ground")
	var slope := frame * Basis(Vector3.RIGHT, 0.31)
	c.boxx(Transform3D(slope, CHIPPER + frame * Vector3(0, 0.13, 1.19)), Vector3(2.42, 0.09, 1.04), &"steel_light")
	for side: float in [-1, 1]:
		var wing := frame * Basis(Vector3.UP, side * 0.39)
		var center := CHIPPER + frame * Vector3(side * 1.43, 1.16, 1.17)
		c.boxx(Transform3D(wing, center), Vector3(0.13, 1.94, 1.11), &"paint_green")
		ChunkDress.bevel_box(c, center + Vector3.UP * 0.97, Vector3(0.19, 0.11, 1.14), &"paint_yellow", 0.02, wing)
		ChunkDress.bevel_box(c, center + wing.z * 0.53, Vector3(0.17, 1.94, 0.12), &"hazard", 0.018, wing)
		for height: float in [-0.74, 0.44]:
			c.vboxc(center + wing.x * side * 0.095 + Vector3.UP * height, Vector3(0.07, 0.08, 1.07), &"trim", wing)
	# Flared rear spout angled along the retaining wall.
	var duct := frame * _outlet()
	var start := CHIPPER + frame * EXHAUST
	c.boxx(Transform3D(duct, start - duct.z * 0.54), Vector3(0.64, 0.49, 1.22), &"paint_green")
	ChunkDress.bevel_box(c, start - duct.z * 1.08, Vector3(0.76, 0.61, 0.22), &"paint_yellow", 0.03, duct)
	c.vboxc(start - duct.z * 1.20, Vector3(0.59, 0.43, 0.025), &"cable", duct)
	c.child_entered_tree.connect(_watch_dynamic)

static func _outlet() -> Basis:
	return Basis(Vector3.UP, -0.88) * Basis(Vector3.RIGHT, -0.22)

# Pooled chunks replace the Dynamic holder. Observe the actual machine each time.
static func _watch_dynamic(node: Node) -> void:
	if node.name == &"Dynamic" and not node.child_entered_tree.is_connected(_watch_roller):
		node.child_entered_tree.connect(_watch_roller)

static func _watch_roller(node: Node) -> void:
	var roller := node as EnvHazard
	if roller == null or not roller.position.is_equal_approx(CHIPPER):
		return
	var spray := _eject.bind(roller)
	if not roller.hazard_kill.is_connected(spray):
		roller.hazard_kill.connect(spray)

static func _eject(_target: Node, _info: Dictionary, roller: EnvHazard) -> void:
	var director := roller.get_tree().root.get_node_or_null(^"FxDirector")
	if director == null or not director.get("visuals"):
		return
	var effects := director.get("impacts") as ImpactFx
	var intensity := FxQuality.gore()
	if effects == null or intensity < 0.75:
		return
	var direction := -_outlet().z
	var source := roller.to_global(EXHAUST + direction * 1.25)
	var axis := roller.global_basis * direction
	effects.spray(source, axis, intensity, source + axis * 3.2, true)

# One static mesh for the upper faces of the boughs. Leave the underside open
# for running under the trees and keep isolated branches out of the nav bake.
static func _canopy(c: ChunkLvl, land: Forest) -> void:
	var faces := PackedVector3Array()
	for key in [&"pine", &"pine_dark"]:
		var needles: Forest.Surface = land.surfaces[key]
		for i in range(0, needles.vertices.size(), 3):
			if needles.normals[i].y > 0.0:
				faces.append(needles.vertices[i])
				faces.append(needles.vertices[i + 1])
				faces.append(needles.vertices[i + 2])
	var mesh := ConcavePolygonShape3D.new()
	mesh.set_faces(faces)
	var branches := CollisionShape3D.new()
	branches.name = "Boughs"
	branches.shape = mesh
	c._solid.add_child(branches)

static func _cut(c: ChunkLvl, land: Forest, z: float) -> void:
	var head := Vector3(10, 0, z)
	var foot := Vector3(17, Y, z)
	var frame := Basis(Vector3.BACK, -atan(3.0 / 7.0))
	c.ramp(foot, head, 5.0, &"wood", 0.29)
	for i in range(1, 21):
		var p := head.lerp(foot, i / 21.0)
		c.vboxc(p + frame.y * 0.004, Vector3(0.022, 0.01, 4.94), &"earth_dark", frame)
	for sign_: float in [-1, 1]:
		var edge := Vector3.BACK * sign_
		var a := head + edge * 2.48
		var b := foot + edge * 2.48
		var d := Vector3(10, Y, z) + edge * 3.19
		land.facet(a, b, d, edge, &"moss_dark")
		land.facet(a, d, Vector3(10, Y, z) + edge * 2.4, Vector3.LEFT, &"earth_dark")
		c.vbar(a + frame.y * 0.02, b + frame.y * 0.02, 0.11, &"trim", 0.07)
		c.vbar(a + frame.y * 0.06, a.lerp(b, 0.26) + frame.y * 0.06, 0.067, &"paint_yellow", 0.012)

## Both ends are flush with the valley floor. The side banks use triangulated collision
## between the tread and the irregular toe of the hill rather than a square retaining wall.
static func _ridge(c: ChunkLvl, land: Forest, x: float, z0: float, z1: float, half: float, rise: float) -> void:
	var a := Vector3(x, Y, z0)
	var b := Vector3(x, Y + rise, z0 - 5)
	var d := Vector3(x, Y + rise, z1 + 5)
	var e := Vector3(x, Y, z1)
	c.ramp(a, b, 2 * half, &"earth", 0.24)
	c.floor_(x - half, x + half, d.z, b.z, b.y, &"earth", rise)
	c.ramp(e, d, 2 * half, &"earth", 0.24)
	for sign_: float in [-1, 1]:
		var dir := Vector3.RIGHT * sign_
		var offset := dir * half
		var toe0 := Vector3(x, Y, b.z + 0.6) + dir * (half + 1.04)
		var toe1 := Vector3(x, Y, d.z - 0.8) + dir * (half + 1.16)
		land.facet(a + offset, b + offset, toe0, dir, &"moss_dark")
		land.facet(toe0, b + offset, d + offset, dir, &"moss")
		land.facet(toe0, d + offset, toe1, dir, &"moss_dark")
		land.facet(toe1, d + offset, e + offset, dir, &"rock_dark")
		var rim := offset * 0.97 + Vector3.UP * 0.01
		for i in 5:
			var p := b.lerp(d, (i + 0.45) * 0.2) + rim
			land.ferns(p, land.rng.randf_range(0.26, 0.48))
			if i % 2 == 0:
				land.boulder(p, Vector3(0.3, 0.31, 0.48))

## Open-ended logging shelter. Two open work windows face the gallery and the bypass.
static func _cabin(c: ChunkLvl, land: Forest) -> void:
	# Sawn planks sit at grade, with dark recessed seams. No raised sill across the sprint line.
	for i in 18:
		var x := HUT - 3.0 + (i + 0.5) / 3.0
		c.vbox(Vector3(x, Y - 0.05, -22), Vector3(0.325, 0.06, 8.6), &"wood")
	for sign_: float in [-1, 1]:
		_gable(c, land, sign_)
		var x := HUT + sign_ * 3.0
		for z: float in [-24.6, -19.4]:
			_siding(c, Vector3(x, Y, z), 2.8, 12, Vector3.RIGHT * sign_)
		_siding(c, Vector3(x, Y, -22), 2.4, 5, Vector3.RIGHT * sign_)
		_siding(c, Vector3(x, Y + 2.7, -22), 2.4, 2, Vector3.RIGHT * sign_)
		for z: float in [-26, -23.2, -20.8, -18]:
			c.vbox(Vector3(x, Y, z), Vector3(0.32, 3.3, 0.21), &"earth_dark")
		c.vbox(Vector3(x, Y + 1.31, -22), Vector3(0.42, 0.09, 2.73), &"wood")
		c.vbox(Vector3(x, Y + 2.64, -22), Vector3(0.35, 0.12, 2.73), &"earth_dark")
		c.vbar(Vector3(x, 0.24, -26.65), Vector3(x, 0.24, -17.35), 0.23, &"wood", 0.25)
		var roof := Basis(Vector3.BACK, -sign_ * atan(1.86 / 3.6))
		var centre := Vector3(HUT + sign_ * 1.8, 0.96, -22)
		c.boxx(Transform3D(roof, centre), Vector3(4.06, 0.21, 9.54), &"panel_green")
		for i in 13:
			var rib := centre + roof.y * 0.114 + Vector3.BACK * (i - 6) * 0.77
			c.vboxc(rib, Vector3(4.06, 0.046, 0.041), &"trim", roof)
		for z: float in [-26.72, -24, -22, -20, -17.28]:
			var rafter := centre - roof.y * 0.19
			rafter.z = z
			c.vboxc(rafter, Vector3(4.08, 0.19, 0.14), &"wood", roof)
		c.vbar(Vector3(HUT + sign_ * 3.59, 0.0, -26.8), Vector3(HUT + sign_ * 3.59, 0.0, -17.2), 0.16, &"earth_dark")
	c.vbox(Vector3(HUT, 1.85, -22), Vector3(0.22, 0.18, 9.8), &"trim")
	c.anchor(Vector3(HUT, 1.96, -17.22))
	# Roof flashing and a capped stove flue connect to the stove below.
	var stove := Vector3(18.52, Y, -24.68)
	c.box(stove, Vector3(0.79, 0.85, 0.78), &"trim")
	c.vbox(stove + Vector3(0, 0.19, 0.4), Vector3(0.56, 0.49, 0.06), &"cable")
	c.vbox(stove + Vector3(0, 0.3, 0.44), Vector3(0.36, 0.25, 0.02), &"lamp_dim")
	c.vcyl(stove + Vector3.UP * 0.85, 0.117, 5.0, &"trim", 8)
	c.vcyl(stove + Vector3.UP * 3.65, 0.183, 0.42, &"steel", 8)
	c.vcyl(stove + Vector3.UP * 5.85, 0.24, 0.13, &"steel", 8, Basis.IDENTITY, 0.115)
	for z: float in [-24, -20]:
		c.vbar(Vector3(HUT - 3, 0.19, z), Vector3(HUT + 3, 0.19, z), 0.17, &"wood")
	c.vbar(Vector3(HUT, 1.7, -22), Vector3(HUT, 0.17, -22), 0.038, &"trim")
	_lantern(c, Vector3(HUT, 0.1, -22), 1.2)
	# Tool bench. Bolted cleats hold the top, with a lower shelf between the legs.
	var bench := Vector3(18.45, Y, -19.74)
	c.colbox(bench, Vector3(0.66, 0.92, 1.77))
	for z: float in [-0.71, 0.71]:
		for x: float in [-0.22, 0.22]:
			c.vbox(bench + Vector3(x, 0, z), Vector3(0.1, 0.89, 0.1), &"earth_dark")
	for h: float in [0.21, 0.84]:
		c.vbox(bench + Vector3.UP * h, Vector3(0.66, 0.08, 1.77), &"wood")
	c.vbox(bench + Vector3.UP * 0.92, Vector3(0.38, 0.21, 0.54), &"paint_green")
	c.vbar(bench + Vector3(0, 1.13, -0.16), bench + Vector3(0, 1.13, 0.16), 0.055, &"trim")

static func _siding(c: ChunkLvl, p: Vector3, width: float, courses: int, normal: Vector3) -> void:
	var axis := Vector3(absf(normal.z), 0, absf(normal.x))
	c.box(p, axis * width + normal.abs() * 0.18 + Vector3.UP * (courses * 0.27), &"earth_dark")
	for j in courses:
		var plank := p + normal * 0.098 + Vector3.UP * (j * 0.27 + 0.004)
		var mat: StringName = &"earth" if j % 4 == 1 else &"wood"
		c.vbox(plank, axis * width + normal.abs() * 0.065 + Vector3.UP * 0.256, mat)

static func _gable(c: ChunkLvl, land: Forest, sign_: float) -> void:
	var out := Vector3.BACK * sign_
	var p := Vector3(HUT, Y, -22 + sign_ * 4)
	for side: float in [-1, 1]:
		_siding(c, p + Vector3.RIGHT * side * 2.2, 1.6, 12, out)
		c.vbox(p + Vector3.RIGHT * side * 1.44, Vector3(0.18, 2.86, 0.31), &"wood")
		var knee := p + Vector3.RIGHT * side * 1.52 + out * 0.14
		c.vbar(knee + Vector3.UP * 1.96, knee + Vector3.UP * 2.85 + out * 0.59, 0.121, &"earth_dark")
	c.box(p + Vector3.UP * 2.76, Vector3(2.84, 0.5, 0.25), &"wood")
	var ridge := p + Vector3.UP * 4.8
	var a := p + Vector3(-3.01, 3.23, 0)
	var b := p + Vector3(3.01, 3.23, 0)
	land.facet(a, b, ridge, out, &"wood")
	land.facet(a, b, ridge, -out, &"wood", false)
	for i in range(-8, 9):
		var x := i * 0.335
		var h := 1.53 * (1.0 - absf(x) / 3.0)
		c.vbox(p + Vector3(x, 3.24, 0) + out * 0.018, Vector3(0.065, h, 0.065), &"earth_dark")
	c.vbar(a + out * 0.13, b + out * 0.13, 0.16, &"earth_dark")
	c.vbar(p + Vector3.UP * 3.07 - out * 0.1, p + Vector3.UP * 3.05 + out * 0.48, 0.076, &"trim")
	_lantern(c, p + out * 0.43 + Vector3.UP * 3.03, 1.64)

static func _lantern(c: ChunkLvl, p: Vector3, energy: float) -> void:
	c.vcyl(p - Vector3.UP * 0.11, 0.27, 0.11, &"trim", 8, Basis.IDENTITY, 0.092)
	c.vcyl(p - Vector3.UP * 0.34, 0.116, 0.24, &"lamp_warm", 8)
	c.vcyl(p - Vector3.UP * 0.38, 0.16, 0.045, &"trim", 8)
	for side: float in [-1, 1]:
		c.vbar(p + Vector3(0.13 * side, -0.11, 0), p + Vector3(0.13 * side, -0.36, 0), 0.017, &"trim")
	c.light(p - Vector3.UP * 0.43, 4.55, energy, Color("ffba71"))

static func _woodpile(c: ChunkLvl, p: Vector3) -> void:
	c.cover_col(p, Vector3(1.11, 1.0, 1.55))
	for side: float in [-1, 1]:
		for z: float in [-0.5, 0.5]:
			c.vbox(p + Vector3(0.54 * side, 0, z), Vector3(0.073, 1.05, 0.08), &"wood")
	var axis := Basis(Vector3.RIGHT, PI / 2.0)
	for row in 4:
		for col in 4 - row % 2:
			var x := (col - 1.5 + 0.5 * (row % 2)) * 0.255
			var log_end := p + Vector3(x, 0.132 + row * 0.224, -0.73 + 0.023 * ((col + row) % 3))
			c.vcyl(log_end, 0.129, 1.46, &"earth_dark", 7, axis)
			c.vcyl(log_end - Vector3.BACK * 0.009, 0.103, 1.48, &"wood", 7, axis)

static func _grove(c: ChunkLvl, land: Forest) -> void:
	# Two distinct clearings, staggered trunks at the bottom of the rock face and isolated
	# saplings at each cut. The tallest branches frame the cabin rather than occluding its doors.
	for tree: Vector4 in [
		Vector4(13.45, -4.7, 12.9, 2.4), Vector4(16.4, -5.9, 8.6, 1.94),
		Vector4(20.3, -3.73, 16.9, 2.92), Vector4(23.86, -6.21, 12.6, 2.54),
		Vector4(27.4, -4.45, 17.45, 2.87), Vector4(28.89, -8.13, 9.7, 1.88),
		Vector4(28.62, -13.1, 15.28, 2.28), Vector4(24.28, -14.75, 12.83, 2.03),
		Vector4(12.58, -18.84, 11.6, 1.93), Vector4(16.71, -19.3, 8.18, 1.26),
		Vector4(29.23, -18.82, 16.75, 1.87), Vector4(29.02, -24.24, 13.1, 2.17),
		Vector4(28.37, -28.15, 17.19, 2.42), Vector4(23.65, -28.72, 10.83, 2.03),
		Vector4(13.42, -28.29, 13.7, 2.39), Vector4(13.2, -35.91, 9.34, 1.86),
		Vector4(23.28, -35.62, 12.48, 2.44), Vector4(28.19, -36.23, 16.5, 2.56),
		Vector4(28.8, -39.12, 9.2, 1.88), Vector4(27.36, -44.67, 14.45, 2.52),
		Vector4(14.03, -46.71, 16.31, 2.68), Vector4(17.67, -48.82, 10.2, 1.69),
		Vector4(28.55, -49.87, 11.6, 2.28), Vector4(28.04, -56.52, 16.22, 2.82),
		Vector4(24.67, -59.61, 13.91, 2.54), Vector4(25.9, -52.9, 9.4, 2.12),
		Vector4(17.92, -60.19, 16.8, 2.74), Vector4(13.53, -58.92, 12.7, 2.41)]:
		var p := Vector3(tree.x, Y, tree.y)
		var knot := land.pine(p, tree.z, tree.w, 2.5 + tree.w * 0.26)
		if tree.z > 15.0:
			c.anchor(knot)
		land.patch(p + Vector3.UP * 0.009, tree.w * 0.94, tree.w * 0.78, &"moss_dark")
		for i in 4:
			var a := i * 1.57 + tree.z
			var off := Vector3(cos(a), 0, sin(a)) * land.rng.randf_range(0.33, 1.28)
			land.ferns(p + off, land.rng.randf_range(0.25, 0.65))
	for rock: Vector4 in [
		Vector4(11.9, -3.04, 1.52, 4.9), Vector4(18.9, -2.54, 2.19, 3.45),
		Vector4(30.08, -8.97, 1.54, 4.85), Vector4(30.35, -20.1, 1.34, 3.2),
		Vector4(29.84, -30.4, 1.21, 4.37), Vector4(29.14, -38.48, 1.48, 2.81),
		Vector4(29.6, -55.72, 1.98, 3.79), Vector4(14.6, -61.9, 2.32, 4.28),
		Vector4(11.74, -60.4, 1.52, 3.78),
		Vector4(14.3, -5.3, 1.42, 1.13), Vector4(25.46, -5.45, 1.67, 1.28),
		Vector4(23.8, -12.98, 1.05, 0.92), Vector4(13.06, -15.76, 1.31, 1.34),
		Vector4(28.94, -15.48, 0.91, 1.72), Vector4(29.21, -22.02, 0.77, 1.02),
		Vector4(28.56, -27.13, 0.82, 1.09), Vector4(24.26, -27.89, 0.89, 0.98),
		Vector4(15.85, -28.25, 0.82, 0.87), Vector4(11.62, -35.99, 1.0, 0.89),
		Vector4(26.56, -36.07, 1.64, 1.56), Vector4(28.72, -42.54, 1.44, 1.14),
		Vector4(16.27, -46.08, 1.41, 1.21), Vector4(17.56, -48.17, 0.78, 0.84),
		Vector4(28.71, -51.24, 1.19, 1.33), Vector4(24.6, -57.25, 1.7, 1.45),
		Vector4(16.92, -59.83, 2.04, 1.41)]:
		var p := Vector3(rock.x, Y, rock.y)
		land.patch(p + Vector3.UP * 0.012, rock.z * 1.22, rock.z * 1.25, &"moss_dark")
		land.boulder(p, Vector3(rock.z, rock.w, rock.z * 0.79))
		for i in 3:
			var a := rock.y + i * 2.4
			var off := Vector3(cos(a), 0, sin(a)) * rock.z
			land.ferns(p + off, land.rng.randf_range(0.4, 0.79))
			land.boulder(p + off * 0.87, Vector3(0.38, 0.22, 0.32))
	for p: Vector3 in [Vector3(23.8, Y, -11.31), Vector3(24.06, Y, -29.48),
			Vector3(26.3, Y, -38.01), Vector3(14.88, Y, -44.72), Vector3(24.61, Y, -55.01)]:
		c._covers.append(p)
	# Ground cover still marks the landing clearings without projecting into either jump.
	for edge: Vector2 in [Vector2(12.1, -22.7), Vector2(16.1, -25.7), Vector2(12.7, -39.4),
			Vector2(16.13, -43), Vector2(17.4, -52.4), Vector2(18.2, -8.67)]:
		var p := Vector3(edge.x, Y, edge.y)
		land.patch(p + Vector3.UP * 0.006, 1.8, 2.45, &"moss_dark")
		for j in 6:
			var offset := Vector3(cos(j * 2.4), 0, sin(j * 2.4)) * (0.25 + 0.12 * j)
			land.ferns(p + offset, land.rng.randf_range(0.13, 0.32))
	# Dry worn strips on the valley floor lead to the two traversals and rejoin at the cuts.
	for z: float in [-10, -32, -54]:
		_trail(land, Vector3(16.91, Y, z), Vector3(28.49, Y, z), 1.31)
	for seg: Vector2 in [Vector2(-7.3, -17.9), Vector2(-26.1, -35.15), Vector2(-48.9, -61.6)]:
		_trail(land, Vector3(HUT, Y + 0.006, seg.x), Vector3(HUT, Y + 0.006, seg.y), 1.12)
	_trail(land, Vector3(26.5, Y + 0.006, -9.83), Vector3(26.5, Y + 0.006, -14.15), 1.14)
	_trail(land, Vector3(26.5, Y + 0.006, -29.86), Vector3(26.5, Y + 0.006, -32.4), 1.1)
	_trail(land, Vector3(24.84, Y + 0.006, -31.8), Vector3(24.39, Y + 0.006, -46.3), 0.81)

static func _trail(land: Forest, a: Vector3, b: Vector3, width: float) -> void:
	var side := (b - a).cross(Vector3.UP).normalized()
	var count := maxi(2, ceili(a.distance_to(b) / 1.67))
	var left := Vector3.ZERO
	var right := Vector3.ZERO
	for i in count + 1:
		var p := a.lerp(b, float(i) / count) + Vector3.UP * 0.016
		var l := p + side * land.rng.randf_range(0.66, 1.21) * width
		var r := p - side * land.rng.randf_range(0.74, 1.32) * width
		if i > 0:
			land.facet(left, l, r, Vector3.UP, &"earth", false)
			land.facet(left, right, r, Vector3.UP, &"earth", false)
		left = l
		right = r
		var edge := l if i % 2 == 0 else r
		if i % 3 == 0:
			land.ferns(edge - Vector3.UP * 0.02, land.rng.randf_range(0.16, 0.3))
		for j in 2:
			var radius := land.rng.randf_range(0.05, 0.16)
			var centre := edge + Vector3(land.rng.randf_range(-0.3, 0.3), -0.008, land.rng.randf_range(-0.28, 0.28))
			land.boulder(centre, Vector3(radius, radius * 0.49, radius * 0.64), false)
