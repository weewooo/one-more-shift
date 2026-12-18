extends RefCounted
## Low open reflex. Geometry is authored in millimetres. Eye and sight marker are in model metres.
const Finishes = preload("res://game/weapons/weapon_finishes.gd")
const OPTIC := preload("res://game/weapons/reflex.gdshader")
const CENTER := Vector3(0.0, 0.1395, -0.073)
const DISTANCE := 0.405
const WIDTH := 11.8
const HEIGHT := 9.6

static func _metal(root: Node3D, label: String, finish_name: String, mesh: Mesh) -> MeshInstance3D:
	var finish := Finishes.for_surface(finish_name)
	var mat := StandardMaterial3D.new()
	mat.resource_name = finish_name
	mat.albedo_color = finish[0]
	mat.metallic = finish[1]
	mat.roughness = finish[2]
	if mesh is PrimitiveMesh:
		(mesh as PrimitiveMesh).material = mat
	else:
		mesh.surface_set_material(0, mat)
	var piece := MeshInstance3D.new()
	piece.name = label
	piece.mesh = mesh
	root.add_child(piece)
	return piece

static func _triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3) -> void:
	st.set_normal(normal)
	st.add_vertex(a * 0.001)
	if (b - a).cross(c - a).dot(normal) > 0.0:
		st.add_vertex(c * 0.001)
		st.add_vertex(b * 0.001)
	else:
		st.add_vertex(b * 0.001)
		st.add_vertex(c * 0.001)

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	_triangle(st, a, b, c, n)
	_triangle(st, a, c, d, n)

static func _xyz(p: Vector2, z: float) -> Vector3:
	return Vector3(p.x, p.y, z)

## Clockwise profiles with a narrow turned bevel at each end.
static func _plate(root: Node3D, label: String, finish: String, profile: PackedVector2Array,
		front: float, rear: float, bevel: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := Vector2.ZERO
	for p: Vector2 in profile:
		center += p
	center /= profile.size()
	for i in profile.size():
		var a := profile[i]
		var b := profile[(i + 1) % profile.size()]
		var e := b - a
		var n := Vector3(-e.y, e.x, 0).normalized()
		var ac := a.move_toward(center, bevel)
		var bc := b.move_toward(center, bevel)
		_quad(st, _xyz(a, front+bevel), _xyz(b, front+bevel), _xyz(b, rear-bevel), _xyz(a, rear-bevel), n)
		_quad(st, _xyz(a, front+bevel), _xyz(b, front+bevel), _xyz(bc, front), _xyz(ac, front), (n + Vector3.FORWARD).normalized())
		_quad(st, _xyz(a, rear-bevel), _xyz(b, rear-bevel), _xyz(bc, rear), _xyz(ac, rear), (n + Vector3.BACK).normalized())
		_triangle(st, _xyz(center, front), _xyz(ac, front), _xyz(bc, front), Vector3.FORWARD)
		_triangle(st, _xyz(center, rear), _xyz(ac, rear), _xyz(bc, rear), Vector3.BACK)
	return _metal(root, label, finish, st.commit())

static func _ellipse(y: float, rx: float, ry: float) -> PackedVector2Array:
	var ring := PackedVector2Array()
	for i in 32:
		var a := TAU * i / 32.0
		ring.append(Vector2(rx * sin(a), y + ry * cos(a)))
	return ring

## Axial sections are (depth, radius, flute). Adjacent rings form the real chamfers,
## radial cuts and recessed mouths of the turned parts rather than a texture mask.
static func _ring_point(y: float, section: Vector3, a: float) -> Vector3:
	var cut := smoothstep(-0.2, 1.0, -cos(a * 6.0))
	var radius := section.y - section.z * cut
	return Vector3(sin(a) * radius, y + cos(a) * radius, section.x)

static func _turned(root: Node3D, label: String, finish: String, y: float,
		profile: Array[Vector3], segments := 32) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in profile.size() - 1:
		for i in segments:
			var a := TAU * float(i) / float(segments)
			var b := TAU * float(i + 1) / float(segments)
			var p := _ring_point(y, profile[k], a)
			var q := _ring_point(y, profile[k], b)
			var r := _ring_point(y, profile[k+1], b)
			var t := _ring_point(y, profile[k+1], a)
			var n := (t - p).cross(q - p).normalized()
			_quad(st, p, q, r, t, n)
	return _metal(root, label, finish, st.commit())

static func _swap_mesh(existing: MeshInstance3D, part: MeshInstance3D) -> void:
	existing.mesh = part.mesh
	part.free()

## The profile is drawn looking at the left side. Horizontal coordinates run along the barrel.
static func _side(root: Node3D, label: String, finish: String, outline: PackedVector2Array,
		x: float, half_width: float, bevel: float) -> MeshInstance3D:
	var part := _plate(root, label, finish, outline, -half_width, half_width, bevel)
	part.rotation.y = -PI * 0.5
	part.position.x = x * 0.001
	return part

static func _drum(model: Node3D) -> void:
	var drum := model.find_child("Cylinder", true, false) as MeshInstance3D
	# Deep cuts are between the chambers. The rear land hides the brass sides while
	# retaining the six independent cartridge nodes and the original extractor stroke.
	_swap_mesh(drum, _turned(drum, "DrumShell", "Blue steel", 0.0, [
		Vector3(-21.7,0.02,0), Vector3(-21.7,21.5,0), Vector3(-20.2,23.2,0),
		Vector3(-18.4,23.2,0), Vector3(-18.0,23.2,2.7), Vector3(-16.5,23.2,4.2),
		Vector3(6.0,23.2,4.2), Vector3(9.0,23.2,3.8), Vector3(11.5,23.2,2.5),
		Vector3(13.5,23.2,0.6), Vector3(14.2,23.2,0), Vector3(17.5,23.2,0),
		Vector3(18.0,23.0,0), Vector3(19.2,23.0,0), Vector3(20.3,22.0,0),
		Vector3(20.3,0.02,0)], 72))
	_turned(drum, "IndexBand", "Phosphate", 0.0, [
		Vector3(15.7,23.19,0), Vector3(15.95,23.32,0), Vector3(17.4,23.32,0),
		Vector3(17.65,23.16,0)], 48)
	# Rounded standing breech behind the cylinder, fixed to the frame while it swings.
	_turned(model, "RecoilShield", "Blue steel", 90.0, [
		Vector3(-53.5,0.02,0), Vector3(-53.5,22.3,0), Vector3(-52.3,23.9,0),
		Vector3(-48.9,23.9,0), Vector3(-45.2,22.8,0), Vector3(-42.0,20.2,0),
		Vector3(-38.0,15.0,0), Vector3(-38.0,0.02,0)], 40)
	_side(model, "Crane", "Phosphate", PackedVector2Array([
		Vector2(-119,102), Vector2(-110,114), Vector2(-98,113), Vector2(-97,68),
		Vector2(-105,62), Vector2(-111,64), Vector2(-119,81)]), 0.0, 12.0, 1.2)
	_side(model, "CraneInset", "Blue steel", PackedVector2Array([
		Vector2(-113,95), Vector2(-106,103), Vector2(-101,101),
		Vector2(-101,72), Vector2(-105,69), Vector2(-111,77)]), -12.0, 0.55, 0.38)

static func _hammer(model: Node3D) -> void:
	var hammer := model.find_child("Hammer", true, false) as MeshInstance3D
	# Keep the GLB pivot for the original cocking arc. The visible thumb spur has
	# milled teeth and flared shoulders separate from the darker hammer body.
	var head := _side(hammer, "Spur", "Machined edges", PackedVector2Array([
		Vector2(-2,24), Vector2(5,29), Vector2(22,31), Vector2(24,28),
		Vector2(22,25), Vector2(2,20)]), 0.0, 6.2, 0.8)
	for i in 6:
		_plate(head, "Serration" + str(i), "Phosphate", PackedVector2Array([
			Vector2(6.0+2.7*i,29.8+0.32*i), Vector2(7.5+2.7*i,29.95+0.32*i),
			Vector2(7.5+2.7*i,28.7+0.32*i), Vector2(6.0+2.7*i,28.5+0.32*i)]), -5.8, 5.8, 0.25)
	# The body stays on the animated hammer node in local Z, with a narrow neck below its spur.
	_swap_mesh(hammer, _plate(hammer, "HammerCore", "Blue steel", PackedVector2Array([
		Vector2(-4,24), Vector2(-3,26), Vector2(3,26), Vector2(4,24),
		Vector2(5,1), Vector2(3,-4), Vector2(-3,-4), Vector2(-5,1)]), -3.0, 8.0, 0.85))

static func barrel_details(model: Node3D) -> void:
	var barrel := model.find_child("Barrel", true, false) as MeshInstance3D
	_swap_mesh(barrel, _turned(barrel, "Contour", "Blue steel", 106.0, [
		Vector3(-276.0,5.75,0), Vector3(-286.0,5.75,0), Vector3(-288.0,7.0,0),
		Vector3(-288.0,9.3,0), Vector3(-286.4,10.8,0), Vector3(-277.0,10.8,0),
		Vector3(-275.0,9.7,0), Vector3(-246.0,9.7,0), Vector3(-142.0,11.0,0),
		Vector3(-137.0,12.5,0), Vector3(-124.0,12.5,0), Vector3(-119.0,13.8,0),
		Vector3(-109.0,13.8,0), Vector3(-108.0,0.02,0)]))
	_turned(barrel, "FrontBand", "Machined edges", 106.0, [
		Vector3(-282.0,10.7,0), Vector3(-281.5,11.1,0), Vector3(-279.8,11.1,0), Vector3(-279.3,10.7,0)])
	_turned(barrel, "BreechCollar", "Phosphate", 106.0, [
		Vector3(-139,11,0), Vector3(-135,13.3,0), Vector3(-124.5,13.3,0), Vector3(-122.5,12,0)])
	# Half-lug and the separate ejector rod run under the stepped barrel.
	_side(barrel, "Underlug", "Phosphate", PackedVector2Array([
		Vector2(-239,96.7), Vector2(-125,101), Vector2(-110,98), Vector2(-110,78),
		Vector2(-135,76), Vector2(-204,82), Vector2(-227,88)]), 0.0, 7.3, 1.6)
	_turned(barrel, "ExtractorRod", "Machined edges", 88.7, [
		Vector3(-213,0.02,0), Vector3(-213,3.4,0), Vector3(-211,4,0), Vector3(-116,4,0)]).position.x = -0.0065
	_side(barrel, "RodGuard", "Blue steel", PackedVector2Array([
		Vector2(-192,86.5), Vector2(-116,86.5), Vector2(-114,77), Vector2(-137,77),
		Vector2(-188,81)]), -7.2, 2.8, 0.8)
	_drum(model)
	_hammer(model)

	# The release moves with the GLB latch while the shield stays closed behind it.
	var latch := model.find_child("Latch", true, false) as Node3D
	_side(latch, "ThumbCatch", "Phosphate", PackedVector2Array([
		Vector2(-9,3.0), Vector2(6,5.8), Vector2(10,4.0),
		Vector2(10,-3.6), Vector2(-8,-4.8)]), -5.5, 2.4, 0.75)
	for i in 4:
		var at := -6.0 + i * 3.5
		_side(latch, "LatchLine"+str(i), "Machined edges", PackedVector2Array([
			Vector2(at,2.4), Vector2(at+1.15,2.65),
			Vector2(at+2.25,-2.8), Vector2(at+1.1,-3.0)]), -7.9, 0.3, 0.22)

## The straight lower cheeks flow into one continuous arched strip, with a folded edge on each side.
static func _aperture() -> PackedVector2Array:
	var path := PackedVector2Array([Vector2(-11.0, -8.7), Vector2(-11.6, -6.5)])
	for i in 29:
		var angle := PI * (1.0 - i / 28.0)
		path.append(Vector2(WIDTH * cos(angle), -1.25 + HEIGHT * sin(angle)))
	path.append(Vector2(11.6, -6.5))
	path.append(Vector2(11.0, -8.7))
	return path

static func _hood(root: Node3D, path: PackedVector2Array, compact := false) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var previous := PackedVector3Array()
	var last_normal := Vector2.ZERO
	for i in path.size():
		var p := path[i]
		var tangent := (path[mini(i+1, path.size()-1)] - path[maxi(i-1, 0)]).normalized()
		var normal := Vector2(-tangent.y, tangent.x)
		var foot := 1.0 - smoothstep(-8.0, 2.0, p.y)
		var thickness := 2.05 + foot * 0.94 if compact else 1.42 + foot * 0.54
		var depth := 4.0 + foot * 2.3 if compact else 2.5 + foot * 1.6
		var cross_section := PackedVector2Array([
			Vector2(0, -depth+0.28), Vector2(0.28, -depth), Vector2(thickness-0.32, -depth),
			Vector2(thickness, -depth+0.32), Vector2(thickness, depth-0.32),
			Vector2(thickness-0.32, depth), Vector2(0.28, depth), Vector2(0, depth-0.28)])
		var ring := PackedVector3Array()
		for q: Vector2 in cross_section:
			ring.append(_xyz(p + normal * q.x, q.y - 0.10 * p.y))
		if i > 0:
			var side := (normal + last_normal).normalized()
			for j in ring.size():
				var k := (j + 1) % ring.size()
				var edge := cross_section[k] - cross_section[j]
				var n := Vector3(side.x * edge.y, side.y * edge.y, -edge.x).normalized()
				_quad(st, previous[j], previous[k], ring[k], ring[j], n)
		previous = ring
		last_normal = normal
	_metal(root, "Hood", "Phosphate", st.commit()).position = CENTER

static func _window(root: Node3D, path: PackedVector2Array, dot: bool) -> void:
	var part := MeshInstance3D.new()
	part.name = "RedDotReticle" if dot else "RedDotLens"
	if dot:
		var plane := QuadMesh.new()
		plane.size = Vector2(0.005, 0.005)
		part.mesh = plane
	else:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in path.size():
			for p: Vector2 in [Vector2.ZERO, path[i], path[(i+1) % path.size()]]:
				st.set_uv(Vector2(0.5 + p.x / (WIDTH * 2.0), 0.5 - p.y / 17.4))
				st.add_vertex(_xyz(p, -p.y * 0.1) * 0.001)
		part.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = OPTIC
	mat.render_priority = 6 if dot else 5
	mat.set_shader_parameter(&"reticle", dot)
	mat.set_shader_parameter(&"coated", root.name == &"RedDotSight")
	if part.mesh is PrimitiveMesh:
		(part.mesh as PrimitiveMesh).material = mat
	else:
		part.mesh.surface_set_material(0, mat)
	part.position = CENTER + Vector3.BACK * (0.001 if dot else 0.0)
	part.set_meta(&"reflex_surface", true)
	root.add_child(part)

static func _screw(root: Node3D, side: int, rear: bool) -> void:
	var z := -60.0 if rear else -85.0
	var radial := 1.55 if root.name == &"RedDotSight" else 0.0
	for inset in [false, true]:
		var cylinder := CylinderMesh.new()
		cylinder.radial_segments = 6 if inset else 16
		cylinder.rings = 1
		cylinder.height = 0.00024 if inset else 0.00082
		cylinder.top_radius = 0.00076 if inset else 0.00155
		cylinder.bottom_radius = 0.00076 if inset else 0.00185
		var label := ("Hex" if inset else "Bolt") + str(side) + ("Rear" if rear else "Front")
		var pin := _metal(root, label, "Rubber" if inset else "Machined edges", cylinder)
		pin.position = Vector3(side * (radial + (12.52 if inset else 12.06)), 127.65, z) * 0.001
		pin.rotation.z = -side * PI / 2.0

static func mount(model: Node3D) -> void:
	var old := model.find_child("RedDotSight", true, false)
	if old:
		old.free()
	var marker := model.find_child("SightPoint_RedDot", true, false) as Node3D
	marker.position = CENTER
	var root := Node3D.new()
	root.name = "RedDotSight"
	model.add_child(root)

	# Narrow vent bridge, rear shoulder and individual supports leave daylight
	# between the crown and frame. The iron-sight blade remains independently selectable.
	_side(root, "FlatRib", "Phosphate", PackedVector2Array([
		Vector2(-282,121.1), Vector2(-110,122.4), Vector2(-110,118.6),
		Vector2(-274,118.6), Vector2(-282,119.4)]), 0.0, 4.1, 0.5)
	for z in [-282, -226, -177, -137]:
		_side(root, "RibWeb" + str(z), "Blue steel", PackedVector2Array([
			Vector2(z,120), Vector2(z+13,120), Vector2(z+10,112),
			Vector2(z+3,112)]), 0.0, 3.8, 0.65)
	# A flush saddle follows the original top strap. Its narrow, inclined cheeks
	# wrap the glass instead of stacking a separate universal mount above the frame.
	_side(root, "Saddle", "Blue steel", PackedVector2Array([
		Vector2(-115,122), Vector2(-88,126.5), Vector2(-58,126.5),
		Vector2(-41,122), Vector2(-43,119.2), Vector2(-112,119.2)]), 0.0, 10.1, 0.75)
	_plate(root, "Carrier", "Phosphate", PackedVector2Array([
		Vector2(-11.6,129.2), Vector2(-9.8,131.0), Vector2(9.8,131.0),
		Vector2(11.6,129.2), Vector2(10.2,125.0), Vector2(-10.2,125.0)]), -90.0, -55.0, 0.72)
	for side in [-1, 1]:
		_side(root, "Wing" + str(side), "Blue steel", PackedVector2Array([
			Vector2(-88.5,129), Vector2(-78.4,140.5), Vector2(-71.0,142.0),
			Vector2(-65.0,134.5), Vector2(-55.0,128.8), Vector2(-57.0,125),
			Vector2(-87.5,125)]), 11.55 * side, 1.85, 0.52)
		for rear in [false, true]:
			_screw(root, side, rear)
	_plate(root, "Emitter", "Rubber", PackedVector2Array([
		Vector2(-5.4,130), Vector2(-4,132.5), Vector2(4,132.5), Vector2(5.4,130),
		Vector2(5.4,128), Vector2(-5.4,128)]), -60, -52.8, 0.55)
	var path := PackedVector2Array([Vector2(-10, -8.7), Vector2(-10.6, -6.0),
		Vector2(-10.6, 1.1), Vector2(-10.1, 3.1), Vector2(-8.1, 5.2)])
	for i in 17:
		var x := i - 8.0
		path.append(Vector2(x, 6.5 - 1.2 * x * x / 64.0))
	path.append_array(PackedVector2Array([Vector2(8.1,5.2), Vector2(10.1,3.1),
		Vector2(10.6,1.1), Vector2(10.6,-6.0), Vector2(10,-8.7)]))
	_hood(root, path, true)
	_window(root, path, false)
	_window(root, path, true)

## The same clear window fits the long guns. The low base sits directly on the rifle's
## accessory rail. Open risers clear the fixed posts moulded into the AR and SMG bodies.
static func mount_long(model: Node3D, rail: Vector3, rise_mm: float) -> void:
	var old := model.find_child("RedDot", true, false)
	if old:
		old.free()
	var root := Node3D.new()
	root.name = "RedDot"
	var foot := 121.6 - rise_mm
	root.position = rail - Vector3(0.0, foot * 0.001, CENTER.z)
	model.add_child(root)
	var marker := Node3D.new()
	marker.name = "SightPoint_RedDot"
	marker.position = CENTER
	root.add_child(marker)
	_plate(root, "Riser", "Phosphate", PackedVector2Array([
		Vector2(-10,foot+3), Vector2(10,foot+3), Vector2(12,foot+1),
		Vector2(12,foot-0.6), Vector2(-12,foot-0.6), Vector2(-12,foot+1)]), -99.0, -48.0, 0.35)
	if rise_mm > 4.0:
		for side in [-1, 1]:
			var x := float(side) * 6.5
			var bridge := PackedVector2Array([
				Vector2(x-2,122.2), Vector2(x+2,122.2),
				Vector2(x+2.7,foot+2.2), Vector2(x-2.7,foot+2.2)])
			_plate(root, "FrontClamp" + str(side), "Blue steel", bridge, -96.0, -84.0, 0.35)
			_plate(root, "RearClamp" + str(side), "Blue steel", bridge, -64.0, -52.0, 0.35)
	_housing(root)

static func _housing(root: Node3D) -> void:
	_plate(root, "Dovetail", "Blue steel", PackedVector2Array([
		Vector2(-8.0,125.3), Vector2(8.0,125.3), Vector2(6.7,123.0),
		Vector2(8.5,121.6), Vector2(-8.5,121.6), Vector2(-6.7,123.0)]), -101.0, -47.0, 0.34)
	_plate(root, "Carrier", "Rubber", PackedVector2Array([
		Vector2(-12.2,129.2), Vector2(-10.6,130.9), Vector2(10.6,130.9), Vector2(12.2,129.2),
		Vector2(12.2,126.0), Vector2(10.3,124.5), Vector2(-10.3,124.5), Vector2(-12.2,126.0)]), -92.0, -53.0, 0.65)
	_plate(root, "HoodFoot", "Phosphate", PackedVector2Array([
		Vector2(-13.1,131.55), Vector2(13.1,131.55), Vector2(12.1,129.2),
		Vector2(-12.1,129.2)]), -77.2, -68.0, 0.3)
	var path := _aperture()
	_hood(root, path)
	for side in [-1, 1]:
		_screw(root, side, false)
		_screw(root, side, true)
	_window(root, path, false)
	_window(root, path, true)

## An off-axis eye can only see the projected point inside the glass.
static func project(dot: MeshInstance3D, eye: Vector3) -> void:
	var offset := eye - CENTER
	dot.position = CENTER + Vector3(offset.x, offset.y, 0.001)
	var edge := Vector2(offset.x / 0.0105, maxf(0.0, offset.y + 0.00125) / 0.0084)
	dot.visible = offset.z > 0.0 and offset.y > -0.0075 and edge.length_squared() < 1.0
