extends RefCounted
## Camera-space sleeve endpoints keep elbows below the frame as the hands follow the weapon.
const Finishes = preload("res://game/weapons/weapon_finishes.gd")
const FABRIC := Color("404b46")
const LEATHER := Color("2d3139")
const RUBBER := Color("202630")
const GUARD := Color("29313c")
const THREAD := Color("616c68")
var right := Node3D.new()
var left := Node3D.new()
var _support_palm: MeshInstance3D
var sleeves: Array[Node3D] = []
var fingers: Array[Node3D] = []
const FINGER_MM := [Vector3(40, 26, 19), Vector3(42, 27, 20), Vector3(38, 25, 19), Vector3(31, 20, 16)]
var middle_joints: Array[Node3D] = []
var tips: Array[Node3D] = []
var thumbs: Array[Node3D] = []
var thumb_ends: Array[Node3D] = []
var _trigger: MeshInstance3D
var _trigger_face := Vector3.ZERO
var _index_clear := 0.0
var emitter := Node3D.new()
var leather := _glove_leather()
var shell := ViewMaterials.paint(surface_material(GUARD, 0.76), ViewMaterials.GRIP_STROKES, 0.3, 0.35)
var canvas := ViewMaterials.paint(surface_material(FABRIC, 0.94), ViewMaterials.CLOTH_STROKES, 0.45, 0.5)
var seam := surface_material(THREAD, 0.94)
var rubber := ViewMaterials.solid(RUBBER, 0, 0.90)
var light := ViewMaterials.solid(Color("358190"), 0, 0.5, true)
var _lash := 0.0
var _mat_sink: Array[ShaderMaterial] = []

## The material stays quiet up close. The planes, seams and cuff carry the detail.
static func surface_material(tone: Color, roughness: float) -> ShaderMaterial:
	return ViewMaterials.solid(tone, 0, roughness)

static func _vertex(surface: SurfaceTool, v: Vector3, normal: Vector3) -> void:
	surface.set_normal(normal)
	surface.set_uv(Vector2(v.x * 0.83 + v.y * 0.56, v.z + v.y * 0.25) / 36.0)
	surface.add_vertex(v * 0.001)

## Chamfered cross sections in millimetres: [z, half width, half height, optional x, y].
## Corners retain the supplied bounds. Each side has a single normal across both triangles.
static func loft(parent: Node3D, mat: Material, rings: Array, power := 0.68, folds := false) -> MeshInstance3D:
	const N := 8
	var c := clampf(1.0 - 0.586 * power, 0.414, 0.82)
	var profile := PackedVector2Array([Vector2(1,c), Vector2(c,1), Vector2(-c,1), Vector2(-1,c),
			Vector2(-1,-c), Vector2(-c,-1), Vector2(c,-1), Vector2(1,-c)])
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var first := PackedVector3Array()
	var previous := PackedVector3Array()
	var base := 0
	for row in rings.size():
		var ring: Array = rings[row]
		var offset := Vector3(ring[3], ring[4], 0) if ring.size() > 3 else Vector3.ZERO
		var section := PackedVector3Array()
		for corner: Vector2 in profile:
			var v := offset + Vector3(corner.x * ring[1], corner.y * ring[2], ring[0])
			if folds:
				var a := corner.angle()
				var weight := smoothstep(170.0, 250.0, v.z)
				v.z += weight * (18.0 * sin(a + v.z * 0.014) + 8.0 * cos(2.0 * a - v.z * 0.009))
				var pinch := 1.0 + weight * 0.038 * sin(3.0 * a + v.z * 0.013)
				v.x *= pinch
				v.y *= pinch
			section.append(v)
		if row == 0:
			first = section
		else:
			for i in N:
				var j := (i + 1) % N
				var across := previous[j] - previous[i] + section[j] - section[i]
				var along := section[i] - previous[i] + section[j] - previous[j]
				var normal := across.cross(along).normalized()
				_vertex(surface, previous[i], normal)
				_vertex(surface, previous[j], normal)
				_vertex(surface, section[i], normal)
				_vertex(surface, section[j], normal)
				for index in [0, 2, 1, 1, 2, 3]:
					surface.add_index(base + index)
				base += 4
		previous = section
	for p in first:
		_vertex(surface, p, Vector3.FORWARD)
	for p in previous:
		_vertex(surface, p, Vector3.BACK)
	for i in range(1, N - 1):
		for index in [0, i, i + 1, N, N + i + 1, N + i]:
			surface.add_index(base + index)
	var piece := MeshInstance3D.new()
	piece.mesh = surface.commit()
	piece.material_override = mat
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.extra_cull_margin = 4.0
	piece.layers = ViewMaterials.LAYER
	parent.add_child(piece)
	return piece

static func strip(parent: Node3D, mat: Material, a: Vector3, b: Vector3, width: float, height: float) -> void:
	var length := a.distance_to(b)
	var piece := loft(parent, mat, [[0,width,height],[length,width,height]], 0.45)
	piece.position = a * 0.001
	piece.basis = Basis.looking_at(a - b, Vector3.BACK if absf(a.z - b.z) < length * 0.9 else Vector3.UP)

func _init(view: Node3D, mats: Array[ShaderMaterial]) -> void:
	mats.append_array([leather, shell, canvas, seam, rubber, light])
	_mat_sink = mats
	_furnace = view.get(&"model_id") == &"kiln_scatter"
	_trigger = view.find_child("Trigger", true, false) as MeshInstance3D
	if _trigger:
		var bounds := _trigger.get_aabb()
		_trigger_face = bounds.get_center()
		_trigger_face.y -= bounds.size.y * 0.12
		_trigger_face.z = bounds.position.z
	_glove(view, right, 1)
	_glove(view, left, -1)
	if view.get(&"style") in [&"ar", &"pump", &"smg"]:
		# Return the pads towards the front strap instead of exposing separate tips.
		for i in range(1, 4):
			fingers[i].position.y += [0.0, 0.0, 0.0025, 0.005][i]
			middle_joints[i].rotation.y = [0.0, 1.24, 1.21, 1.03][i]
			tips[i].rotation.y = [0.0, 1.42, 1.31, 1.16][i]
	if view.get(&"style") == &"revolver":
		# Seat the web against the backstrap, with the first knuckle just
		# past the left edge of the walnut and the tip along the frame.
		thumbs[0].position = Vector3(-0.020, 0.026, 0.024)
		thumbs[0].rotation = Vector3(0.065, 1.17, -0.10)
		thumb_ends[0].rotation = Vector3(-0.22, -0.91, 0.045)
	left.add_child(emitter)
	_launcher()
	view.add_child(ViewmodelLight.new())   ## viewmodel-only key / fill / rim + material ambient

## Compact hook launcher, held in the left fist while the hook / lash is in use. Origin = the point the rope leaves from
## (RopeVisual reads emitter + (0, 0.008, -0.05)); the grip hangs below, the glove closes round it.
func _launcher() -> void:
	var edge := Finishes.for_surface("Machined edges")
	var steel := ViewMaterials.solid(edge[0], edge[1], edge[2])
	var cable := ViewMaterials.solid(Color("c59338"), 0.0, 0.8)
	_mat_sink.append_array([steel, cable])
	emitter.position = Vector3(0.027, 0.047, LAUNCHER_Z)
	loft(emitter, shell, [[-30,12,14,0,3],[-24,16,18,0,3],[22,16,18,0,3],[52,13,15,0,1]], 0.45)             # receiver
	loft(emitter, rubber, [[-31,10,12,0,3],[-30,13,15,0,3],[-26,13,15,0,3]], 0.45)                         # front cap
	loft(emitter, steel, [[-54,8.5,8.5,0,8],[-50,9.5,9.5,0,8],[-40,8,8,0,8],[-24,8,8,0,8]], 1)             # barrel
	loft(emitter, steel, [[-52,11.5,11.5,0,8],[-46,11.5,11.5,0,8]], 1)                                      # muzzle ring
	loft(emitter, rubber, [[-55,6.8,6.8,0,8],[-53,6.8,6.8,0,8]], 1)                                         # bore
	strip(emitter, rubber, Vector3(0,21,-18), Vector3(0,21,44), 3, 1.5)                                     # top rail
	strip(emitter, steel, Vector3(0,23,-10), Vector3(0,23,-4), 1.2, 3)                                      # front sight
	var grip := Node3D.new()
	emitter.add_child(grip)
	grip.position = Vector3(0, -8, 40) * 0.001
	grip.rotation.x = PI * 0.5 + 0.2
	loft(grip, rubber, [[0,12.5,16],[22,12,17],[62,11.5,16],[86,12.5,17.5]], 0.5)
	loft(grip, shell, [[86,13,18],[90,13,18]], 0.5)
	for z in [20, 32, 44, 56]:
		strip(grip, shell, Vector3(-12.6, 0, z), Vector3(12.6, 0, z), 1.2, 17)
	strip(emitter, steel, Vector3(0,-11,8), Vector3(0,-27,8), 1.4, 1.4)                                      # trigger guard
	strip(emitter, steel, Vector3(0,-27,8), Vector3(0,-27,28), 1.4, 1.4)
	strip(emitter, steel, Vector3(0,-11,28), Vector3(0,-27,28), 1.4, 1.4)
	strip(emitter, rubber, Vector3(0,-8,16), Vector3(0,-19,14), 1.8, 1.6)                                    # trigger
	var spool := Node3D.new()
	emitter.add_child(spool)
	spool.position = Vector3(-17, 4, 14) * 0.001
	spool.rotation.y = PI * 0.5
	loft(spool, steel, [[-3,14,14],[3,14,14]], 1)
	loft(spool, cable, [[2.9,11.5,11.5],[3.5,11.5,11.5]], 1)
	loft(spool, rubber, [[3.4,4,4],[5,4,4]], 1)
	strip(emitter, light, Vector3(-5,22,36), Vector3(5,22,36), 1.4, 0.8)

const LAUNCHER_Z := -0.058
const RECOIL_RISE := 0.018   ## s from the shot to full kick
const RECOIL_DECAY := 11.0   ## 1/s settle after the kick

## Launcher kick 0..1 at `t` s after the hook input: 0 until the shot (LashMotion.WIND_UP), a sharp rise, then an
## exponential settle with a small undershoot so the fist visibly recovers. Pure (tested).
static func launcher_recoil(t: float) -> float:
	var s := t - LashMotion.WIND_UP
	if s <= 0.0:
		return 0.0
	if s < RECOIL_RISE:
		return s / RECOIL_RISE
	var u := s - RECOIL_RISE
	return exp(-u * RECOIL_DECAY) * cos(u * 9.0)

## Soft glove sections only. Leave loft's machined chamfers unchanged for the launcher, barrel and legs.
## [z, dorsal radius, radial radius, optional dorsal and radial offsets] in mm, distal to proximal.
enum Cut { PALM, FINGER, THUMB, WRIST, CUFF, PAD }
static var _patterns := {}   # geometry is identical across the five weapons, materials are per view

## Plain work glove: one dark tone and broad strokes. The facets carry the shape.
static func _glove_leather() -> ShaderMaterial:
	return ViewMaterials.paint(surface_material(LEATHER, 0.86), ViewMaterials.GRIP_STROKES, 0.24, 0.55)

## Each metacarpal fades into the heel. The thenar eminence is part of the same palm surface,
## so the thumb leaves a curved web instead of a separate lump intersecting the grip.
static func _palm_point(p: Vector3, radial: Vector2) -> Vector3:
	var z := p.z
	var y := p.y
	var heel := smoothstep(0.0, 35.0, z)
	var crown := 1.0 - smoothstep(-15.0, 17.0, z)
	p.z += crown * (0.003 * y * y - 0.095 * y)
	if radial.x > 0.0:
		# Low, staggered dorsal pads follow the four metacarpals. They are
		# shaped into the leather so no floating pieces appear on a curl.
		var ray := (y + 9.0 * heel) / (19.8 - heel * 4.8)
		var pad := 0.5 - 0.5 * cos(TAU * ray)
		var bridge := smoothstep(-30.0, -14.0, z) * (1.0 - smoothstep(-7.0, 19.0, z + y * 0.16))
		p.x += radial.x * (pad * (0.5 + 2.4 * bridge) - 1.45)
		p.y -= radial.x * crown * maxf(0.0, y - 20.0) * 0.095
	else:
		var mound := Vector2((z - 22.0) / 17.5, (y - 15.0) / 16.0)
		p.x -= 11.8 * exp(-mound.length_squared()) * radial.x * radial.x
		var web := Vector2((z + 4.0) / 22.0, (y - 28.0) / 12.0)
		p.x -= 6.2 * exp(-web.length_squared()) * minf(-1.7 * radial.x, 1.0)
	# A pair of diagonal compression folds where the glove gathers above the wrist.
	var crease := (z - 21.0 + 0.23 * y + 1.8 * radial.x) / 3.3
	p.x += radial.x * 1.35 * sin(crease * 2.0) * exp(-0.15 * crease * crease)
	p.z += 2.2 * heel * radial.y
	return p

## Sides per section and the outline error in mm that may be cut away: every glove part is a handful of flat planes.
const FACETS := {Cut.PALM: [12, 1.5], Cut.FINGER: [7, 0.9], Cut.THUMB: [7, 1.1], Cut.WRIST: [9, 1.3], Cut.CUFF: [9, 0.8], Cut.PAD: [8, 0.6]}

## Keeps the sections that shape the outline (Douglas-Peucker over radii and offsets).
static func _key_rings(rings: Array, error: float) -> Array:
	if rings.size() < 3:
		return rings
	var a: Array = rings[0]
	var b: Array = rings[-1]
	var worst := 0.0
	var at := -1
	for i in range(1, rings.size() - 1):
		var r: Array = rings[i]
		var t: float = (float(r[0]) - float(a[0])) / (float(b[0]) - float(a[0]))
		var off := 0.0
		for k in range(1, 5):
			var have := float(r[k]) if r.size() > k else 0.0
			var from: float = a[k] if a.size() > k else 0.0
			var to: float = b[k] if b.size() > k else 0.0
			off = maxf(off, absf(have - lerpf(from, to, t)))
		if off > worst:
			worst = off
			at = i
	if worst <= error:
		return [a, b]
	var out := _key_rings(rings.slice(0, at + 1), error)
	out.pop_back()
	out.append_array(_key_rings(rings.slice(at), error))
	return out

static func _panel_mesh(side: int, cut: Cut, rings: Array, width: float) -> ArrayMesh:
	var count: int = FACETS[cut][0]
	rings = _key_rings(rings, FACETS[cut][1])
	var points := PackedVector3Array()
	var coords := PackedVector2Array()
	for ring: Array in rings:
		var centre := Vector3(ring[3], ring[4], ring[0]) if ring.size() > 3 else Vector3(0, 0, ring[0])
		for i in count:
			# Mirror the lateral coordinate and the sampling order together to keep face winding.
			var angle := TAU * (float(i) + 0.5) * side / count
			var unit := Vector2.from_angle(angle)
			var radius := Vector2(unit.x * (1.0 + 0.13 * unit.y * unit.y),
					unit.y * (1.0 + 0.07 * unit.x * unit.x))
			var p := centre + Vector3(radius.x * ring[1], radius.y * ring[2], 0)
			var u := 0.5 + float(i) / count
			var v := p.z / 15.0
			match cut:
				Cut.PALM:
					p = _palm_point(p, unit)
					u -= side * (0.042 * sin(p.z * 0.052) + 0.052)
					v = p.z / 18.0
				Cut.FINGER:
					# Flatter contact surface, fuller dorsal side, shallow diagonal flex folds.
					p.x += 0.82 * minf(unit.x, 0.0) * (1.0 - unit.x * unit.x)
					p.z += 0.70 * unit.y * sin(centre.z * 0.13 + 0.25)
					u += side * 0.018 * sin(centre.z * 0.19)
				Cut.THUMB:
					# Offset the dorsal pad from the flattened contact side.
					var pad := smoothstep(-30.0, -23.0, centre.z) * (1.0 - smoothstep(-9.0, -3.0, centre.z))
					p.y += pad * (0.90 * maxf(unit.y, 0.0) + 0.45 * minf(unit.y, 0.0))
					p.z += unit.x * 1.05 * sin(centre.z * 0.14)
					u -= side * (0.25 + 0.026 * sin(centre.z * 0.15) - 0.12 * smoothstep(0, 24, p.z))
					if side < 0 and p.z > 0.0:
						p.z *= 0.55   # the support thumb seats longitudinally, not across the web
				Cut.WRIST:
					p.z += 4.2 * sin(angle + p.z * 0.04) + 1.9 * cos(angle * 3.0)
					u -= side * 0.25
					v *= 0.42
				Cut.CUFF:
					# The cuff is sewn around the arm, so rotate the fabric coordinates a quarter turn.
					u = 0.5 + (p.z - 90.0) / 111.0
					v = float(i) * 9.0 / count
					p.z += 2.6 * unit.x - 1.6 * unit.y
				Cut.PAD:
					p.y -= 0.019 * p.x * p.x
			p.x *= side * width
			p.y *= width
			points.append(p)
			coords.append(Vector2(u, v))

	# One normal per facet.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var last := rings.size() - 1
	var base := 0
	for row in last:
		for col in count:
			var next := (col + 1) % count
			var quad := [row * count + col, row * count + next, (row + 1) * count + col, (row + 1) * count + next]
			var normal := (points[quad[3]] - points[quad[0]]).cross(points[quad[2]] - points[quad[1]]).normalized()
			for k: int in quad:
				surface.set_normal(normal)
				surface.set_uv(coords[k])
				surface.add_vertex(points[k] * 0.001)
			for k in [0, 2, 1, 1, 2, 3]:
				surface.add_index(base + k)
			base += 4
	for end in [0, last]:
		for col in count:
			surface.set_normal(Vector3.FORWARD if end == 0 else Vector3.BACK)
			surface.set_uv(coords[end * count + col])
			surface.add_vertex(points[end * count + col] * 0.001)
		for col in range(1, count - 1):
			for k in ([0, col, col + 1] if end == 0 else [0, col + 1, col]):
				surface.add_index(base + k)
		base += count
	return surface.commit()

static func _panel(parent: Node3D, mat: Material, side: int, cut: Cut, rings: Array, width := 1.0) -> MeshInstance3D:
	var key := [side, cut, rings, width]
	if not _patterns.has(key):
		_patterns[key] = _panel_mesh(side, cut, rings, width)
	var piece := MeshInstance3D.new()
	piece.mesh = _patterns[key]
	piece.material_override = mat
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.extra_cull_margin = 4.0
	piece.layers = ViewMaterials.LAYER
	parent.add_child(piece)
	return piece

func _finger(hand: Node3D, side: int, i: int) -> void:
	var digit := Node3D.new()
	hand.add_child(digit)
	fingers.append(digit)
	var length: Vector3 = FINGER_MM[i]
	var width: float = [0.94, 0.98, 0.90, 0.78][i]
	# Keep the index contact face and its two-bone solver at their authored size.
	if side == 1 and i == 0:
		width = 1.0
	var knuckle_y: float = [32.0, 11.5, -8.0, -26.5][i]
	var knuckle_z: float = [-24.0, -23.1, -20.6, -16.3][i]
	digit.position = Vector3(side * 5.0, knuckle_y, knuckle_z) * 0.001
	if side == 1 and i == 0:
		digit.position.z -= 0.003
	elif side == 1:
		# The little finger starts further around the grip, compensating for its shorter reach.
		var arc: float = [0.0, 0.80, 0.78, 0.98][i]
		digit.rotation = Vector3(-0.09 + i * 0.045, arc, 0.0)

	var a := length.x
	var b := length.y
	var c := length.z
	# Variable sections across each phalanx. Compression at the inner joint, soft knuckle
	# above it and a rounded nail bed, with the pad slightly proud on the contact face.
	_panel(digit, leather, side, Cut.FINGER, [
		[-a-7, 2.4, 2.8], [-a-5.7, 5.7, 6.1], [-a-3.1, 7.7, 8.0],
		[-a, 8.6, 8.8, 0.5, 0], [-a+3.1, 8.5, 8.6, 0.4, 0], [-a+5.4, 7.7, 8.1],
		[-a+7, 8.1, 8.4], [-a+9, 7.9, 8.3], [-a*0.49, 8.3, 8.8, -0.5, 0],
		[-9, 9.8, 9.0, 0.3, 0], [-3, 10.7, 9.8, 1.3, 0], [3, 10.4, 10.1, 1.6, 0],
		[8, 8.8, 8.6, 1, 0], [13, 5.5, 5.9]], width)
	var middle := _panel(digit, leather, side, Cut.FINGER, [
		[-b-6.3, 2.2, 2.8], [-b-4.9, 5.0, 5.6], [-b-2.7, 6.8, 7.4],
		[-b, 7.6, 7.9, 0.3, 0], [-b+2.6, 7.7, 7.7], [-b+4.4, 6.9, 7.4],
		[-b+6.0, 7.3, 7.7], [-b*0.45, 7.6, 8.1, -0.5, 0],
		[-5.7, 7.4, 7.8], [-3.6, 8.0, 8.3], [-0.5, 8.4, 8.7, 0.5, 0],
		[3.0, 7.6, 8.1], [5.9, 5.1, 5.7], [7, 2.1, 2.4]], width)
	middle.position.z = -a * 0.001
	var fold: float = [1.03, 1.06, 1.04, 0.68][i]
	middle.rotation.y = side * fold
	middle_joints.append(middle)
	var tip := _panel(middle, leather, side, Cut.FINGER, [
		[-c, 1.6, 2.2, -0.7, 0], [-c+0.9, 4.0, 4.6, -0.6, 0],
		[-c+2.4, 5.9, 6.3, -0.4, 0], [-c+5.1, 7.2, 7.5, -0.5, 0],
		[-c+7.0, 7.7, 7.8, -0.4, 0], [-5.7, 7.2, 7.6], [-3.7, 6.9, 7.3],
		[-2.2, 7.5, 7.8, 0.3, 0], [0.7, 7.6, 7.8, 0.5, 0], [3.7, 6.4, 6.7],
		[5.6, 4.0, 4.6], [6.4, 1.6, 1.9]], width)
	tip.position.z = -b * 0.001
	var pad_angle: float = [0.90, 1.24, 0.93, 0.80][i]
	tip.rotation.y = side * pad_angle
	tips.append(tip)

func _thumb(hand: Node3D, side: int) -> void:
	var thumb := _panel(hand, leather, side, Cut.THUMB, [
		[-38, 3.4, 3.5], [-36.5, 6.2, 6.6], [-33.7, 9.3, 9.2], [-30.7, 10.4, 10.3],
		[-27.8, 10.1, 9.6], [-25.6, 9.4, 8.8, -0.5, -0.2], [-23.8, 9.7, 9.1, -0.9, 0],
		[-21.5, 9.3, 8.7, -1.4, -0.2], [-16, 9.7, 9.1, -1.9, -0.6],
		[-11, 10.5, 9.5, -1.7, -1.0], [-8, 11.2, 10.0, -1.1, -1.2], [-1, 13.0, 11.8, 0, -2.0],
		[6, 14.6, 13.5, 0, -3.6], [12, 15.0, 14.8, 1.3, -6.2],
		[18, 14.2, 14.5, 3.1, -10.0], [23, 11.6, 12.0, 5.2, -13.6],
		[27, 8.0, 8.4, 6.8, -16.3], [30, 3.0, 3.0, 7.9, -18.0]], 0.88)
	thumb.position = Vector3(-0.024, 0.022, 0.026) if side > 0 else Vector3(0.021, 0.022, 0.023)
	thumb.rotation = Vector3(0.20, 1.085, 0.0) if side > 0 else Vector3(0.24, -0.38, 0.0)
	thumbs.append(thumb)
	var tip := _panel(thumb, leather, side, Cut.THUMB, [
		[-26.5, 2.2, 1.8, 0, -0.6], [-25.7, 4.9, 4.2, 0, -0.8],
		[-24, 7.2, 6.6, 0, -0.9], [-21, 9.0, 8.3, 0, -1.0], [-16.5, 10.2, 9.2, 0, -0.7],
		[-11.8, 10.1, 9.4], [-8.0, 9.6, 9.0], [-5.7, 9.1, 8.8],
		[-4, 9.8, 9.3, 0, 0.35], [-1.0, 10.1, 9.9, 0, 0.55], [2.4, 9.4, 9.0],
		[5.4, 7.4, 7.0], [7.6, 4.3, 4.0], [8.4, 2.2, 1.8]], 0.86)
	tip.position.z = -0.031
	tip.rotation = Vector3(-0.27, -0.85, 0.0) if side > 0 else Vector3(-0.12, 0.52, 0.0)
	thumb_ends.append(tip)

func _glove(view: Node3D, hand: Node3D, side: int) -> void:
	view.add_child(hand)
	hand.name = "RightGlove" if side == 1 else "LeftGlove"
	var palm := _panel(hand, leather, side, Cut.PALM, [
		[-32, 3.6, 28, 4, 1], [-30, 8.8, 34, 4, 1], [-26, 12.5, 38.6, 3.5, 0.8],
		[-20, 15.1, 40.1, 2.7, 0.7], [-12, 16.3, 41.0, 1.7, 0],
		[-7, 16.9, 40.8, 1.1, -0.3], [0, 17.3, 40.4, 0.4, -0.7],
		[7, 17.7, 39.4, 0, -1.9], [12, 18.0, 38.6, -0.3, -2.5],
		[15, 18.3, 37.5, -0.6, -3.5], [17.5, 18.4, 36.8, -0.7, -4.1],
		[20, 18.8, 35.9, -0.8, -4.6], [22.5, 19.0, 34.9, -0.9, -5.3],
		[25, 19.1, 34.3, -1.0, -5.9], [28, 19.2, 33.2, -1.2, -6.6],
		[31, 19.1, 31.7, -1.4, -7.6], [35, 18.6, 29.4, -1.5, -9.1],
		[39, 17.4, 26.0, -1.2, -10.7], [43, 14.5, 21.1, -0.8, -12],
		[46.5, 10.3, 15.1, 0, -12.7], [48.2, 4.1, 6.2, 0, -13]])
	if side < 0:
		_support_palm = palm
	for i in 4:
		_finger(hand, side, i)
	_thumb(hand, side)
	var arm := Node3D.new()
	view.add_child(arm)
	sleeves.append(arm)
	# Wrist and cuff follow the elbow IK. The arm's longitudinal scale is about 0.4.
	_panel(arm, leather, side, Cut.WRIST, [
		[-15, 14, 17], [0, 18, 21], [17, 20.7, 23.8], [26, 21.5, 24.9],
		[32, 21.2, 24.6], [40, 22.2, 25.4], [47, 21.5, 24.7], [55, 22.3, 25.2],
		[64, 22.1, 24.8], [78, 22.7, 25.3], [103, 25.0, 26.3], [118, 26.3, 27.1],
		[124, 26.9, 27.8], [132, 26.4, 27.3], [141, 28.7, 28.8], [158, 30.8, 30.6],
		[186, 36.5, 33.5], [202, 38, 34]])
	_panel(arm, leather, side, Cut.CUFF, [
		[58, 21.0, 23.8], [60, 23.0, 25.7], [63, 24.4, 27.2],
		[66, 24.8, 27.6], [69, 24.6, 27.4], [72, 25.3, 28.0], [89, 26.2, 28.3],
		[108, 27.9, 29.5], [111, 27.4, 29.0], [114, 28.2, 29.6], [117, 28, 29.3],
		[120, 26.3, 27.0]])
	var tab := _panel(arm, shell, side, Cut.PAD, [
		[70, 5.0, 1.2], [73, 9.1, 2.1], [79, 11.5, 2.7], [96, 12.1, 2.9, 0, 0.45],
		[103, 10.6, 2.7, 0, 0.7], [107, 6.8, 1.6, 0, 0.9]])
	tab.position = Vector3(side * 4.0, 27.7, 0) * 0.001
	tab.rotation.z = -side * 0.15
	_panel(arm, rubber, side, Cut.WRIST, [[160, 30, 29], [165, 33, 32],
		[174, 36, 34], [187, 39, 36], [201, 40, 37]])
	loft(arm, canvas, [[190,43,40],[201,49,46],[212,51,48],[223,49,46],[244,55,50],
		[262,54,49],[275,49,46],[291,54,50],[321,58,56],[337,56,52],[354,53,49],[369,60,55],
		[409,61,57],[431,58,55],[457,64,59],[530,68,64],[579,66,61],[614,72,65],[720,73,71],
		[1150,80,74]], 0.94, true)

## Solve the firing finger in palm space so different weapon scales and moving triggers stay in contact.
func _pose_trigger(reload_t: float, anim: ViewAnim, dt: float) -> void:
	if _trigger == null:
		return
	var root := fingers[0]
	var knuckle := middle_joints[0]
	var tip := tips[0]
	var bolt := (anim as SniperAnim).hand_amount() if anim is SniperAnim else 0.0
	if anim is LeverAnim:
		bolt = smoothstep(0.0, 0.25, (anim as LeverAnim).lever_amount())
	_index_clear = move_toward(_index_clear, 1.0 if reload_t >= 0.0 else 0.0, dt * 12.0)
	var axis := Vector3(-0.96, 0.0, 0.28)
	var pad := right.to_local(_trigger.to_global(_trigger_face)) + Vector3.FORWARD * 0.008
	var joint := pad - axis * 0.012
	var elbow := TwoBoneIK.elbow(root.position, joint, -knuckle.position.z, -tip.position.z, root.position + Vector3.RIGHT)
	var proximal := Basis.looking_at(elbow - root.position, Vector3.UP)
	var middle := Basis.looking_at(joint - elbow, Vector3.UP)
	var distal := Basis.looking_at(axis, Vector3.UP)
	var release := maxf(_index_clear, bolt)
	root.basis = proximal.slerp(Basis.IDENTITY, release)
	knuckle.basis = (proximal.transposed() * middle).slerp(Basis(Vector3.UP, 0.12 + bolt * 1.04), release)
	tip.basis = (middle.transposed() * distal).slerp(Basis(Vector3.UP, 0.15 + bolt * 0.65), release)

static func view_scale(view: Node3D) -> float:
	var mdl := view.get_node_or_null("Model") as Node3D
	return mdl.scale.x if mdl != null else 1.0

## Camera-space shoulders, bone lengths and elbow poles of the two-bone sleeve IK.
const SHOULDER := [Vector3(0.25, -0.52, 0.08), Vector3(-0.25, -0.52, 0.08)]
const POLE := [Vector3(0.7, -1.3, -0.2), Vector3(-0.7, -1.3, -0.2)]
const UPPER := 0.34
const FORE := 0.35

var _plan: Array[float] = []
var _support_pose := Transform3D.IDENTITY
var _return_time := 0.0
var _was_loading := false
var _pump_style := false
var _furnace := false
var holds := {}               ## view-space anchors for smg / ar / sniper (see RevolverView._hold_points); empty = revolver / pump rules
var _events: Array[StringName] = []
var _throw_t := 99.0
var _was_casting := false
var _lash_cast := false
var _pull := 0.0
var _mantle := 0.0
var _elbows: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]

## "spread" = how much wider the shoulders stand (m, mirrored), so both arms reach in at an angle.
## "turn_r", "turn_l" = hand angles on the grip, "wrap", "wrap_l" = how much further the fingers of each hand close (rad).
func set_holds(h: Dictionary) -> void:
	for i in range(1, 4):
		fingers[i].rotation.y += float(h.get("wrap", 0.0)) - float(holds.get("wrap", 0.0))
	holds = h

func begin_reload(times: Array[float], style: StringName, events: Array[StringName] = []) -> void:
	_plan = times.duplicate()
	_pump_style = style == &"pump"
	_events = events.duplicate()

## Hides / shows the gloves and sleeves (scope overlay covers the screen).
func set_shown(on: bool) -> void:
	right.visible = on
	left.visible = on
	for sl in sleeves:
		sl.visible = on

## 0..1 how far the left hand is committed to the hook / lash (the view adds a small body pose for it).
func cast_amount() -> float:
	return _lash

func pose(view: Node3D, anim: ViewAnim, dt: float, reload_t: float, player: Player) -> void:
	var pump := anim as PumpAnim
	# Grip / forend / cylinder contact points live in the glb's model space, so the hands follow any model scale.
	var model := view.get(&"model") as Node3D
	var mt := model.transform if model != null else Transform3D.IDENTITY
	right.position = mt * (Vector3(0.03125, -0.02, 0.075) if pump else Vector3(0.033, 0.0115, 0.014))
	right.rotation.x = -0.28 if pump else -0.12
	var inv := view.transform.affine_inverse()
	var home := mt * Vector3(-0.040, -0.006, 0.011)
	var at_weapon := mt * Vector3(-0.0583, 0.05, -0.0333)   # revolver: thumb on the cylinder / ejector rod
	var pouch := Vector3(-0.13, -0.16, 0.06)          # below the frame: fetching the next round
	var mag_hand := {}
	var custom := not holds.is_empty()
	if custom:
		right.position = holds["r"]
		home = holds["l"]
		at_weapon = holds["port"]
		pouch = holds["pouch"]
		right.rotation = holds.get("turn_r", Vector3(-0.12, 0.0, 0.0))
		if anim is LeverAnim:
			# The fingers stay in the loop, so the hand travels round the pivot of the lever.
			var loop := (anim as LeverAnim).lever
			var pivot := mt * loop.position
			var turn := Basis(Vector3.RIGHT, loop.rotation.x * 0.8)
			right.position = pivot + turn * (right.position - pivot)
			right.rotation.x += loop.rotation.x * 0.8
		var sn := anim as SniperAnim
		if sn != null:
			# the firing hand leaves the grip for the bolt handle and rides it back
			var hw := sn.hand_amount()
			var handle := mt * sn.handle_position(mt.affine_inverse() * holds["bolt"])
			# Follow the lifted handle with the forearm instead of twisting the
			# whole firing wrist in place around the bore.
			right.rotation = Vector3(lerpf(-0.12, 0.46, hw), hw * 0.18, hw * sn.bolt.rotation.z * 0.32)
			right.position = right.position.lerp(handle + right.basis * Vector3(0.012, -0.03, 0.03), hw)
	if pump:
		# The pump extends down to y = -7 mm. Seat the palm under that moving face.
		home = mt * Vector3(-0.0325, -0.020, -0.31 + pump.pump.position.z)
		at_weapon = mt * Vector3(-0.025, -0.0625, -0.0625)   # loading port under the receiver
		pouch = Vector3(-0.15, -0.11, 0.22)
	var rh := ViewChoreo.reload_hand(reload_t, _plan)
	if _furnace and _plan.size() >= 4 and reload_t >= _plan[1] and reload_t <= _plan[-2]:
		# The extended tube feeds from a palmful of shells. Shorten the
		# thumb stroke with the insert spacing, retaining full travel at each seat.
		var step := maxf(_plan[2] - _plan[1], 0.001)
		var beat := (reload_t - _plan[1]) / step
		var distance := absf(beat - roundf(beat))
		rh.y = 1.0 - smoothstep(0.0, 0.49, distance)
		rh.z = (1.0 - rh.y) * clampf(step / 0.37, 0.28, 1.0)
	var reach := rh.x
	var insert := rh.y
	var fetch := rh.z
	var casting := false
	var attached := false
	var taut := false
	if player != null and player.lash != null:
		casting = player.lash.get_child_count() > 0 or player.grapple.phase != Grapple.Phase.IDLE
		attached = player.grapple.phase == Grapple.Phase.ATTACHED
		taut = attached and player.grapple.taut
		_mantle = move_toward(_mantle, 1.0 if player.locomotion.state == Locomotion.State.MANTLE else 0.0, dt * 9.0)
	if casting and not _was_casting:
		_throw_t = 0.0
		_lash_cast = player.lash.get_child_count() > 0   # lash = launcher shot; the grapple keeps its throw pose
	_was_casting = casting
	_throw_t += dt
	_lash = move_toward(_lash, 1.0 if casting else 0.0, dt * (14.0 if casting else 5.0))
	# wrist launcher only shows while the hook / lash is in use; otherwise the left glove stays clean
	var gadget := ViewChoreo.smooth(0.0, 0.35, _lash)
	emitter.visible = gadget > 0.01
	emitter.scale = Vector3.ONE * maxf(gadget, 0.01)
	_pull = move_toward(_pull, 1.0 if attached else 0.0, dt * 6.0)
	# --- left hand target (view space)
	var load_at := at_weapon.lerp(pouch, fetch)
	load_at += Vector3(0.012, 0.018, -0.02) * insert     # push the round / shell home
	var left_pos := home.lerp(load_at, reach)
	var mag_open := 0.0
	var jolt := Vector3.ZERO
	if anim is MagAnim and custom:
		jolt = mt.basis * (anim as MagAnim).body_offset()
		right.position += jolt
		left_pos += jolt
	if anim is MagAnim and custom and reload_t >= 0.0 and _plan.size() >= 2:
		# one continuous path: handguard -> magazine (grab) -> pouch (drop, fresh mag) -> under the well -> seat -> slap
		# -> (charging handle, rack) -> handguard. The magazine node rides in this hand between grab and seat.
		var ma := anim as MagAnim
		var mag_grip: Vector3 = holds["well"]
		if ma.mag != null:
			mag_grip = view.to_local(ma.mag.get_parent().global_transform * ma.grip_point())
		var charging_grip: Vector3 = view.to_local(ma.handle.global_position) if ma.handle else holds["handle"] + jolt
		mag_hand = _mag_path(reload_t, mag_grip, home + jolt, pouch, charging_grip)
		left_pos = mag_hand["pos"]
		reach = mag_hand["reach"]
		insert = mag_hand["insert"]
		fetch = mag_hand["fetch"]
		mag_open = mag_hand["open"]
	var left_rot := Vector3(-0.21, -0.25, 0.58 if pump else 0.22)
	if anim is RevolverAnim:
		left_rot = Vector3(-0.13, -0.23, 0.12)
	left_rot = holds.get("turn_l", left_rot)
	left_rot += Vector3(-0.5 * fetch, -0.2 + insert * 0.35, -0.5 + insert * 0.25) * reach
	if not mag_hand.is_empty():
		# glove origin sits behind the magazine so the palm lands on it (the gloved fist is built round x = +0.03)
		left_pos -= Basis.from_euler(left_rot, EULER_ORDER_YXZ) * Vector3(0.03, 0.0, -0.02) * minf(reach * 1.2, 1.0)
		# Keep the magazine in the reload pose even when the real hand reaches for a ledge or fires the hook.
		var reload_grip := Transform3D(Basis.from_euler(left_rot, EULER_ORDER_YXZ), left_pos)
		(anim as MagAnim).carry(view.global_transform * reload_grip, maxf(_lash, _mantle) > 0.05)
	# hook / lash: the fist snaps the launcher up onto the aim line, fires (sharp kick back + muzzle climb), settles,
	# then holds and hauls on the rope. Shot moment = LashMotion.WIND_UP, the same instant the hook leaves the muzzle.
	var recoil := 0.0
	var cast_cam := Vector3(-0.173, -0.115, -0.555)
	if _lash_cast:
		recoil = launcher_recoil(_throw_t)
		var aim := ViewChoreo.smooth(0.0, LashMotion.WIND_UP, _throw_t)
		cast_cam += Vector3(0.025, 0.02, -0.02) * aim + Vector3(0.0, 0.03, 0.085) * recoil
	else:
		# grapple (unchanged): wind back then throw past full reach
		var wind := ViewChoreo.smooth(0.0, 0.05, _throw_t) * (1.0 - ViewChoreo.smooth(0.05, 0.12, _throw_t))
		var thrust := sin(PI * clampf((_throw_t - 0.05) / 0.16, 0.0, 1.0)) * 0.6
		cast_cam += Vector3(0.05, 0.03, 0.22) * wind + Vector3(-0.02, 0.02, -0.09) * thrust
	var tremble := Vector3(sin(_throw_t * 61.0), cos(_throw_t * 53.0), 0.0) * 0.0025 if taut else Vector3.ZERO
	cast_cam = cast_cam.lerp(Vector3(-0.15, -0.16, -0.4), _pull * 0.7) + tremble
	left_pos = left_pos.lerp(inv * cast_cam, _lash)
	left_rot = left_rot.lerp(Vector3(0.1 + 0.3 * _pull + 0.55 * recoil, -0.34, -0.55), _lash)
	emitter.position.z = LAUNCHER_Z + 0.012 * recoil   # the receiver slides back in the fist on the shot
	# mantle: the free hand slaps onto the ledge ahead and pushes the body over it
	var ledge_cam := Vector3(-0.2, -0.2 - 0.1 * _mantle, -0.5)
	left_pos = left_pos.lerp(inv * ledge_cam, _mantle * (1.0 - _lash))
	left_rot = left_rot.lerp(Vector3(-1.2, -0.1, 0.2), _mantle * (1.0 - _lash))
	left.position = left_pos
	var pistol: bool = anim is RevolverAnim or view.get(&"style") == &"pistol"
	var phase := player.grenade.throw_phase if player != null and player.grenade != null else -1.0
	var throwing := smoothstep(0.0, 0.20, phase) * (1.0 - smoothstep(0.61, 1.0, phase))
	var release := smoothstep(0.39, 0.55, phase) * throwing
	var support := (1.0 - throwing) * (1.0 - smoothstep(0.0, 0.70, maxf(reach, maxf(_lash, _mantle))))
	# Roll the heel up the near wall, letting the knuckles carry the lower edge.
	# Keep the animated socket fixed when the pump cycles or the hand releases.
	var cradle := 0.0 if pistol else support
	var fore := pump != null or anim is MagAnim or anim is BreakAnim or anim is LeverAnim   # palm lies under a fore-end
	var bank := cradle if fore or anim is SniperAnim else 0.0
	var rest := Basis.from_euler(Vector3(0.0, -1.34, PI * 0.5))
	if fore:
		rest = Basis(Vector3.BACK, -0.66) * Basis.from_euler(Vector3(0, -1.28, PI * 0.5))
	elif anim is SniperAnim:
		# Seat the heel underneath the fore-end. Keep the knuckle line at
		# the socket while angling the glove back towards the support elbow.
		rest = Basis(Vector3.BACK, -0.44) * Basis.from_euler(Vector3(0.16, -1.04, PI * 0.5))
		left.position += Vector3(0.004, -0.011, -0.007) * cradle
	left.basis = Basis.from_euler(left_rot).slerp(rest, cradle)
	# The weapon state can cancel on any insert frame. Recover from the actual
	# wrist pose, leaving active traversal and grenade poses in control.
	if reload_t >= 0.0:
		_support_pose = left.transform
		_return_time = 0.0
	elif _was_loading:
		_return_time = 0.16
	_was_loading = reload_t >= 0.0
	if _return_time > 0.0:
		_return_time = maxf(0.0, _return_time - dt)
		var weight := smoothstep(0.0, 0.16, _return_time) * (1.0 - maxf(_lash, _mantle))
		left.transform = left.transform.interpolate_with(_support_pose, weight)
	if throwing > 0.0:
		# Wind back, then cross the projectile sweep endpoint while the wrist is still moving.
		var windup := smoothstep(0.0, 0.20, phase)
		var sweep := smoothstep(0.20, 0.58, phase) / smoothstep(0.20, 0.58, player.grenade.RELEASE)
		var drawn := Vector3(-0.20, -0.21, -0.40).lerp(Vector3(-0.27, -0.08, -0.25), windup)
		var arc := drawn.lerp(Vector3(-0.15, -0.14, -0.58), sweep)
		arc.y += 0.042 * sin(PI * sweep)
		var follow := smoothstep(player.grenade.RELEASE, 0.72, phase)
		arc += Vector3(0.02, -0.035, 0.0) * follow
		var aim := Basis.from_euler(Vector3(0.38 * windup - sweep * 0.50, -0.40, -0.57 + sweep * 0.35 + follow * 0.20))
		left.position = left.position.lerp(inv * (arc - aim * Vector3(0.035, 0.023, -0.030)), throwing)
		left.basis = left.basis.slerp(inv.basis.orthonormalized() * aim, throwing)
	_support_palm.position.x = 0.013 * bank
	_support_palm.scale.z = 1.0 - 0.17 * bank
	var grip := maxf(_lash, maxf(insert, fetch * 0.6))
	_pose_trigger(reload_t, anim, dt)
	# Open from the fingertips, wrap the middle joints, then oppose the thumb.
	var opening := maxf(release, maxf(_mantle, mag_open * 0.84))
	var close := clampf(1.0 - opening + 0.07 * grip, 0.0, 1.0)
	# Release the support thumb from the fore-end before reaching for a mag or launcher.
	# In a two-hand revolver grip it nests below the firing thumb on the near side.
	var thumb_rest := Vector3(0.013, 0.023, 0.021) if pistol else Vector3(0.019, 0.008, 0.017)
	var thumb_angle := Vector3(0.015, 0.105, 0.11) if pistol else Vector3(0.35, -0.60, 0.0)
	# On a rifle the support thumb lies lengthwise beside the handguard.
	# Bring its base in over the palm and fold the tip along the side rail.
	if pump:
		thumb_rest = Vector3(0.025, 0.004, 0.025)
		thumb_angle = Vector3(1.03, -1.49, 0.0)
	elif fore and not pistol:
		thumb_rest = Vector3(0.025, 0.005, 0.012)
		thumb_angle = Vector3(1.12, -1.31, 0.0)
	elif anim is SniperAnim:
		thumb_rest = Vector3(0.016, 0.012, -0.011)
		thumb_angle = Vector3(0.90, -1.06, 0.0)
	var free_thumb := Vector3(0.24, -0.38 - opening * 0.32 + grip * 0.12, 0.0)
	thumbs[1].position = Vector3(0.021, 0.022, 0.023).lerp(thumb_rest, support)
	thumbs[1].rotation = free_thumb.lerp(thumb_angle, support)
	thumb_ends[1].rotation.x = lerpf(-0.12, 0.22 if pump else 0.12, cradle)
	thumb_ends[1].rotation.y = lerpf(lerpf(0.12, 0.59, close), 0.18 if pistol else 0.16, support)
	# The SMG and shotgun have a wider fore-end. Give the proximal joints more reach.
	var wide: bool = pump != null or (anim is MagAnim and view.get(&"style") == &"smg")
	var distal := 0.56 if wide else 0.67
	var proximal := 0.76 if wide else 0.86
	var turn := 0.93 if wide else 1.13
	if anim is SniperAnim:
		proximal = 0.03
		turn = 1.39
		distal = 0.47
	for i in 4:
		var k := i + 4
		fingers[k].position.x = -0.005 + 0.013 * bank
		var wrap := clampf(close - opening * (0.15 - i * 0.05), 0.0, 1.0)
		var curl := lerpf(0.54 + i * 0.043, 0.29 + i * 0.058 + float(holds.get("wrap_l", 0.0)) if pistol else proximal + i * 0.012, support)
		var fan := (-0.175 + i * 0.045) if pistol else (i - 1.5) * -0.012
		var bend := lerpf(1.14 + i * 0.065, turn + (0.09 if i == 1 else 0.0), cradle)
		var tuck := lerpf(0.78 + i * 0.05, distal + i * 0.012, cradle)
		middle_joints[k].rotation.y = lerpf(-0.08, -bend, wrap)
		tips[k].rotation.y = lerpf(-0.06, -tuck, wrap * wrap)
		fingers[k].rotation.y = -curl * wrap + _lash * (0.15 - i * 0.045) + reach * (0.14 - insert * 0.12) - _pull * 0.14
		fingers[k].rotation.x = fan * support + _lash * (0.18 - i * 0.1) + grip * 0.08 - _mantle * 0.25
	# --- sleeves: two-bone IK from a fixed camera-space shoulder to each wrist (elbow bends down and outward)
	for i in 2:
		var hand := right if i == 0 else left
		var wrist := hand.position + hand.basis * Vector3(0, -0.013, 0.024)
		if i == 1:
			wrist = wrist.lerp(left.position + left.basis * Vector3(0.004, -0.023, 0.014), bank)
		var spread: Vector3 = holds.get("spread", Vector3.ZERO) * (1.0 - smoothstep(0.0, 0.6, maxf(reach, maxf(_lash, _mantle))) if i == 1 else 1.0)
		var shoulder: Vector3 = inv * (SHOULDER[i] + Vector3(spread.x if i == 0 else -spread.x, spread.y, spread.z))
		var elbow := TwoBoneIK.elbow(shoulder, wrist, UPPER, FORE, inv * POLE[i])
		_elbows[i] = elbow
		var axis := elbow - wrist
		assert(axis.is_finite() and axis.length_squared() > 0.0001)
		# Use the camera vertical even as the rifle rolls during a reload.
		# Near vertical, blend in an outward pole before the cross product
		# collapses. This keeps both cuffs from flipping at the bolt stop.
		var up := Vector3.UP
		if anim is SniperAnim:
			up = inv.basis.y.normalized()
			var align := absf(axis.normalized().dot(up))
			up += inv.basis.z * smoothstep(0.86, 0.98, align)
		sleeves[i].transform = Transform3D(Basis.looking_at(-axis, up).scaled_local(Vector3(1, 1, axis.length() * 1.15)), wrist)

## Support-hand path of a magazine reload, keyed on MagAnim.key_times (grab / drop / raise / seat / charge).
## Returns {pos (view space), reach, fetch, insert (0..1 weights the pose code blends with), open (hand open before the grab)}.
func _mag_path(t: float, grip: Vector3, home: Vector3, pouch: Vector3, handle: Vector3) -> Dictionary:
	var k := MagAnim.key_times(_plan)
	var a := k[0]
	var drop := k[1]
	var raise := k[2]
	var b := k[3]
	var c := k[4]
	# [time, position, reach, fetch, insert]
	var keys: Array = [
		[a - 0.34, home, 0.0, 0.0, 0.0],
		[a - 0.04, grip + Vector3(0.0, -0.02, 0.0), 0.7, 0.0, 0.0],
		[a, grip, 1.0, 0.0, 0.0],
		[drop, pouch + Vector3(0.0, 0.03, 0.0), 1.0, 0.7, 0.0],
		[raise, pouch, 1.0, 1.0, 0.0],
		[b - 0.1, grip + Vector3(0.0, -0.08, 0.01), 1.0, 0.4, 0.0],
		[b, grip, 1.0, 0.0, 1.0],
		[b + 0.12, grip + Vector3(0.0, 0.012, 0.0), 1.0, 0.0, 0.5],
		[b + 0.3, grip + Vector3(0.0, -0.01, 0.0), 1.0, 0.0, 0.0],
	]
	if c > 0.0:
		var ready := maxf(b + 0.52, c - 0.3)
		keys.append_array([
			[ready, handle, 1.0, 0.0, 0.0],
			[c + 0.08, handle, 1.0, 0.0, 0.0],
			[c + 0.24, home, 0.0, 0.0, 0.0]])
	else:
		keys.append([b + 0.66, home, 0.0, 0.0, 0.0])
	for i in range(1, keys.size()):
		keys[i][0] = maxf(float(keys[i][0]), float(keys[i - 1][0]) + 0.001)
	var out := {"pos": home, "reach": 0.0, "fetch": 0.0, "insert": 0.0, "open": 0.0}
	if t <= float(keys[0][0]) or t >= float(keys[keys.size() - 1][0]):
		return out
	for i in range(1, keys.size()):
		var p: Array = keys[i - 1]
		var q: Array = keys[i]
		if t <= float(q[0]):
			var w := ViewChoreo.smooth(float(p[0]), float(q[0]), t)
			out["pos"] = (p[1] as Vector3).lerp(q[1], w)
			out["reach"] = lerpf(float(p[2]), float(q[2]), w)
			out["fetch"] = lerpf(float(p[3]), float(q[3]), w)
			out["insert"] = lerpf(float(p[4]), float(q[4]), w)
			break
	var approach := smoothstep(a - 0.34, a - 0.12, t) * (1.0 - smoothstep(a - 0.05, a + 0.03, t))
	var release := smoothstep(drop - 0.04, drop + 0.07, t) * (1.0 - smoothstep(raise - 0.09, raise + 0.04, t))
	var let_go := smoothstep(b + 0.07, b + 0.23, t) * (1.0 - smoothstep(b + 0.27, b + 0.50, t))
	out["open"] = maxf(approach, maxf(release, let_go))
	return out
