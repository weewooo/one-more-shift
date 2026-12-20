extends RefCounted
## Original civilian husks, generated once per skeleton and role. Geometry is
## authored in millimetres in the actor's rest frame with the face toward -Z.
## Only the bones and motion clips come from the character rig.
static var _sets := {}
const DARK := Color("211922")
const WOUND := Color("59202c")
const RAW := Color("983e3c")
const BONE := Color("dac49e")
var _bloody := false
const SOLE := Color("302d31")
const PARTS := ["Torso", "LeftArm", "RightArm", "LeftUpLeg", "RightUpLeg", "Head"]
const FLESH := [Vector3(0,0,0), Vector3(0.18,0.82,0.3), Vector3(0.48,1,0.6), Vector3(0.84,0.76,0.83), Vector3(1,0,1)]
const TAPER := [Vector3(0,0,0),Vector3(0.22,1,0.18),Vector3(0.83,0.56,0.86),Vector3(1,0,1)]
const CLAW := [Vector3(0,0,0),Vector3(0.24,1,0.24),Vector3(1,0,1)]
const CLOTH := [Vector3(0,0,0),Vector3(0.13,0.92,0.38),Vector3(0.44,1,0.79),Vector3(0.79,0.78,0.48),Vector3(0.92,0.89,0.98),Vector3(1,0,0)]
var _sk: Skeleton3D
var _bind: Transform3D
var _st: SurfaceTool
var _mat: StandardMaterial3D
var _large: bool
var _fast: bool
var _skin: Color
var _bruise: Color
var _shirt: Color
var _denim: Color
var _bulk: float
var _look: int
var _arm_size: float
var _lean: float

# Body cut, arm mass and shoulder slope are separate from encounter stats.
# One cached kit per role, civilian and gore state, independent of wave count.
enum Worker { CLERK, MECHANIC, LOADER, COURIER, BUTCHER }
const HEADS := ["husk_a", "husk_b", "husk_c", "husk_d", "husk_e"]
const FRAME := [0.83, 0.90, 1.14, 1.01, 0.88]
const BICEP := [0.77, 0.89, 1.22, 1.0, 0.83]
const TILT := [-11.0, 6.0, 3.0, -6.0, 13.0]
const SHIRTS := [Color("b19c79"), Color("90433a"), Color("b16e3e"), Color("3c6b69"), Color("ac9b7a")]
const PANTS := [Color("423e35"), Color("3c5466"), Color("544835"), Color("333d46"), Color("534b44")]
const LINING := [Color("633832"), Color("22384e"), Color("413a35"), Color("263338"), Color("5e342e")]
const TAPE := Color("9b977f")

static func apply(e: Node) -> void:
	var role: StringName = e.config.role
	var bloody := FxQuality.gore() > 0.01
	var token := int(e.equipment_seed)
	if token == -1:
		token = hash(e.position)
	var look := posmod(int(e.get_meta(&"husk_look", token)), HEADS.size())
	var key := str(role, ":", e.config.model_path, ":", bloody, ":", look)
	if not _sets.has(key):
		var maker = load("res://game/enemies/infected_skin.gd").new()
		maker._bloody = bloody
		maker._look = look
		_sets[key] = maker._build(e, role)
	var kit: Dictionary = _sets[key]
	var body: MeshInstance3D = e._mesh
	body.material_override = null
	body.mesh = kit.mesh
	body.skin = kit.skin
	body.set_meta(&"infected_parts", kit.parts)

func _build(e: Node, role: StringName) -> Dictionary:
	_sk = e.skeleton
	_bind = _sk.global_transform.affine_inverse() * e.global_transform
	_large = role == &"infected_elite"
	_fast = role == &"infected_runner"
	var build_scale := 1.09 if _large else (0.93 if _fast else 1.0)
	_bulk = float(FRAME[_look]) * build_scale
	_arm_size = float(BICEP[_look]) * build_scale
	_lean = float(TILT[_look])
	_skin = Color("867363") if _large else (Color("82938d") if _fast else Color("8c9079"))
	_bruise = Color("663635") if _large else (Color("49435d") if _fast else Color("555748"))
	_shirt = SHIRTS[_look]
	if _large:
		_shirt = _shirt.lerp(Color("9e4936"), 0.3)
	elif _fast:
		_shirt = _shirt.lerp(Color("66958d"), 0.18)
	_denim = PANTS[_look]
	_mat = StandardMaterial3D.new()
	_mat.vertex_color_use_as_albedo = true
	_mat.vertex_color_is_srgb = true
	_mat.roughness = 0.98
	_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	_mat.rim_enabled = true
	_mat.rim = 0.13
	_mat.rim_tint = 0.75
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var parts: Array[ArrayMesh] = []
	var whole := SurfaceTool.new()
	whole.begin(Mesh.PRIMITIVE_TRIANGLES)
	whole.set_material(_mat)
	for part in PARTS:
		if part == "Head":
			var head := _head_mesh()
			parts.append(head)
			whole.append_from(head, 0, Transform3D.IDENTITY)
			continue
		_st = SurfaceTool.new()
		_st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_st.set_material(_mat)
		_st.set_smooth_group(-1)
		match part:
			"Torso": _torso()
			"LeftArm", "RightArm": _arm("Left" if part == "LeftArm" else "Right")
			"LeftUpLeg", "RightUpLeg": _leg("Left" if part == "LeftUpLeg" else "Right")
		_st.generate_normals()
		_st.index()
		var mesh := _st.commit()
		mesh.resource_name = "Husk_" + part
		parts.append(mesh)
		whole.append_from(mesh, 0, Transform3D.IDENTITY)
	var body := whole.commit()
	body.resource_name = "Husk_" + String(role)
	body.surface_set_material(0, _mat)
	assert(body.surface_get_format(0) & Mesh.ARRAY_FORMAT_BONES)
	assert(body.surface_get_format(0) & Mesh.ARRAY_FORMAT_WEIGHTS)
	return {"parts": parts, "mesh": body, "skin": _sk.create_skin_from_rest_transforms()}

func _joint(name: String) -> Vector3:
	var index := _sk.find_bone("mixamorig_" + name)
	assert(index >= 0)
	return (_bind.affine_inverse() * _sk.get_bone_global_rest(index).origin) * 1000.0

func _weight(name: String) -> void:
	var index := _sk.find_bone("mixamorig_" + name)
	_st.set_bones(PackedInt32Array([index,0,0,0]))
	_st.set_weights(PackedFloat32Array([1,0,0,0]))

func _pin(name: String) -> Vector3:
	_weight(name)
	return _joint(name)

func _vertex(pos: Vector3, color: Color) -> void:
	var patch := sin(pos.x * 0.043 + pos.y * 0.016) * sin(pos.z * 0.031 - pos.y * 0.024)
	var stain := 0.17 * maxf(0.0, sin(pos.x*0.066 + pos.z*0.07) * cos(pos.y*0.09 + pos.x*0.03))
	# Save the strongest weathering for the shins, keep the folded fabric
	# and the hand silhouettes legible against kiln walls at low settings.
	var fade := clampf(0.06 + stain + patch * 0.19 + maxf(0, 0.21 - pos.y * 0.0004), 0.0, 0.45)
	_st.set_color(color.lerp(Color("302a27"), fade))
	_st.add_vertex(_bind * (pos * 0.001))

# Each cross section carries its own size and shade. Torn fabric extends
# individual rim vertices along the limb rather than using alpha cutouts.
func _form(base: Vector3, end: Vector3, width: float, depth: float, a: Color, b: Color, rings: Array = FLESH, sides := 7, tears := 0.0) -> void:
	var axis := base.direction_to(end)
	var u := axis.cross(Vector3.BACK if absf(axis.z) < 0.95 else Vector3.UP).normalized()
	var v := axis.cross(u)
	var prev := PackedVector3Array()
	var last := a
	for r: Vector3 in rings:
		var col := a.lerp(b, r.z)
		var loop := PackedVector3Array()
		for i in sides:
			var angle := TAU * i / sides
			var offset := u * width * cos(angle) + v * depth * sin(angle)
			var fray := tears * (0.5 + 0.5 * sin(i * 9.11)) if r.x > 0.87 and r.y > 0.0 else 0.0
			loop.append(base.lerp(end, r.x) + offset * r.y + axis * fray)
		if not prev.is_empty():
			for i in sides:
				var k := (i + 1) % sides
				if prev[i] != prev[k]:
					_vertex(prev[i], last)
					_vertex(loop[i], col)
					_vertex(prev[k], last)
				if loop[i] != loop[k]:
					_vertex(prev[k], last)
					_vertex(loop[i], col)
					_vertex(loop[k], col)
		prev = loop
		last = col

const CUT := [Vector3(0,0,0), Vector3(0.08,0.84,0.22), Vector3(0.35,1,0.6), Vector3(0.74,0.85,0.13), Vector3(0.94,0.78,0.85), Vector3(1,0,1)]
const WRAP := [Vector3(0,0,0), Vector3(0.02,1,0.1), Vector3(0.87,1,0.7), Vector3(1,0,1)]

func _panel(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_vertex(a, color)
	_vertex(c, color.darkened(0.27))
	_vertex(b, color)
	_vertex(b, color)
	_vertex(c, color.darkened(0.27))
	_vertex(d, color.darkened(0.38))

func _thread(a: Vector3, b: Vector3, width: float, color: Color) -> void:
	_form(a, b, width, width, color, color.darkened(0.23), WRAP, 4)

## One continuous garment. Rings share edges across spine joints, so the
## waist bends with the animation instead of stacking separate rounded lobes.
func _torso() -> void:
	var hip := _pin("Hips")
	var waist := _joint("Spine")
	var chest := _joint("Spine2")
	var neck := _joint("Neck")
	var upper := _joint("Spine1")
	_form(hip + Vector3.DOWN*107, waist + Vector3.UP*18, 156*_bulk, 106*_bulk, _denim.darkened(0.52), _denim, CUT, 10)
	var belt := hip.lerp(waist, 0.48)
	var rows := [
		[neck + Vector3.UP*7, 75, 76, "Neck"],
		[neck.lerp(chest, 0.24), 168, 102, "Spine2"],
		[neck.lerp(chest, 0.62), 204, 117, "Spine2"],
		[chest, 188, 133, "Spine2"],
		[chest.lerp(upper, 0.66), 166, 120, "Spine1"],
		[upper.lerp(waist, 0.46), 148, 105, "Spine1"],
		[waist + Vector3.UP*9, 156, 106, "Spine"],
		[belt + Vector3.UP*9, 152, 108, "Hips"],
		[hip + Vector3.DOWN*19, 161, 112, "Hips"]]
	var rings := []
	var shades := []
	const N := 20
	for k in rows.size():
		var ring := PackedVector3Array()
		var tint := PackedColorArray()
		var base: Vector3 = rows[k][0]
		for i in N:
			var a := TAU * i / N
			var crease := sin(i * 5.32 + k * 0.94)
			var fabric := _shirt.darkened(0.08 + 0.10 * (1.0 + crease))
			var x := sin(a)
			var z := -cos(a)
			var pos := base + Vector3(signf(x)*pow(absf(x), 0.98)*float(rows[k][1]), 0,
					signf(z)*pow(absf(z), 0.97)*float(rows[k][2])) * _bulk
			# Slight stoop and dropped shoulder, confined to the painted mesh.
			var slouch := clampf(1.0 - k / 5.0, 0.0, 1.0)
			var fold := sin(3*a + 1.65*k + _look) * (4.0 if k < 3 else 8.0)
			pos += Vector3(x*fold,fold*0.6,z*fold)
			pos.y += crease * 5.0 - x * _lean * slouch
			pos.x += _lean * slouch
			if _look == Worker.LOADER and k in [2,3,4]:
				pos.x += x * 4.0
				pos.z += z * 4.0
			elif _look in [Worker.CLERK, Worker.BUTCHER] and k in [4,5,6]:
				pos.x -= x * 16.0
				pos.z -= z * 8.0
			elif _look == Worker.COURIER and k >= 5:
				pos.x += x * 12.0
			if k == 8:
				var hem := 16.0 + 26.0 * (1.0 + sin(7.7*i + _look))
				if _look == Worker.COURIER:
					hem += 118.0 + x * 27.0
				elif _look == Worker.BUTCHER and absf(x) < 0.82 and z < 0.0:
					hem += 194.0
					pos.z -= 37.0
				elif _look == Worker.MECHANIC:
					hem *= 0.34
				pos.y -= hem
			if i in [0,1,N-1] and k <= 3:
				fabric = _skin.darkened(0.32) if k <= 1 else _shirt.darkened(0.66)
			if _look == Worker.MECHANIC and k >= 4:
				fabric = _denim.darkened(0.12 + crease * 0.09)
			if _look == Worker.BUTCHER and k >= 3 and z < 0 and absf(x) < 0.82:
				fabric = LINING[_look]
			if _look == Worker.LOADER and (i == 0 or (absf(z) < 0.53 and k <= 3) or k >= 7):
				fabric = LINING[_look]
			if k == 0:
				fabric = _shirt.darkened(0.52)
			elif k == 1 and i in [1,2,N-1,N-2]:
				fabric = _shirt.lightened(0.18)
			if k == 7:
				fabric = SOLE
			ring.append(pos)
			tint.append(fabric)
		rings.append(ring)
		shades.append(tint)
	# Limit smoothing to the upper yoke. The angular hem and torn edges stay flat.
	_st.set_smooth_group(1)
	for k in rows.size() - 1:
		if k == 7:
			_st.set_smooth_group(-1)
		for i in N:
			var j := (i+1) % N
			for corner in [Vector2i(k,i),Vector2i(k+1,i),Vector2i(k,j),Vector2i(k,j),Vector2i(k+1,i),Vector2i(k+1,j)]:
				_weight(rows[corner.x][3])
				_vertex(rings[corner.x][corner.y], shades[corner.x][corner.y])
	_pin("Spine2")
	# Place shallow lapels on the actual chest facets rather than a single
	# plane that cuts in and out of the convex shirt as the actor hunches.
	for edge: int in [1, N-1]:
		var shoulder: Vector3 = rings[1][edge] + Vector3.FORWARD * 7
		var mid: Vector3 = rings[2][edge] + Vector3.FORWARD * 7
		var notch: Vector3 = rings[2][0] + Vector3.FORWARD * 7
		var throat: Vector3 = rings[3][0] + Vector3.FORWARD * 7
		var inner := mid.lerp(notch, 0.60)
		var flap := throat.lerp(rings[3][edge], 0.37) + Vector3.FORWARD * 3
		_panel(shoulder, shoulder.lerp(rings[1][0], 0.44), mid, inner, _shirt.lightened(0.12))
		_panel(mid, inner, flap, throat, _shirt)
		_thread(shoulder, mid, 3.8, SOLE)
		_thread(mid, flap, 3.8, SOLE)
	var pocket: Vector3 = rings[3][N-2] + Vector3.FORWARD * 6
	var top: Vector3 = rings[3][N-1] + Vector3.FORWARD * 6
	_thread(pocket, top, 5, _shirt.lightened(0.08))
	_dress(rows, rings)
	# Torn threads and a frayed placket on the front and back follow their panels.
	for k in range(3, 7):
		_pin(rows[k][3])
		var p: Vector3 = rings[k][0] + Vector3.FORWARD * 4
		var q: Vector3 = rings[k+1][0] + Vector3.FORWARD * 4
		if _look not in [Worker.MECHANIC, Worker.BUTCHER]:
			_thread(p, q, 6 if _fast else 9, _shirt.darkened(0.48))
			_thread(p + Vector3(0,0,-5), p + Vector3(0,0,-15), 5, BONE)
		var cut: Vector3 = rings[k][1] + Vector3.FORWARD * 8
		var edge := cut + Vector3(62, -17, 15)
		_thread(cut, edge, 7, WOUND if _bloody else SOLE)
		_thread(cut + Vector3.DOWN*9, edge + Vector3.DOWN*9, 3, _shirt.lightened(0.18))
		_form(edge, edge + Vector3(-17,-44,-13), 9, 6, _shirt, SOLE, TAPER, 5)
		var back: Vector3 = rings[k][10] + Vector3.BACK*6
		_thread(back, rings[k+1][10] + Vector3.BACK*6, 4, _shirt.darkened(0.35))
	_pin("Hips")
	_form(belt + Vector3.DOWN*16, belt + Vector3.UP*21, 161*_bulk, 116*_bulk, SOLE, Color("594431"), WRAP, 14)
	var buckle := belt + Vector3(-9,0,-118*_bulk)
	_panel(buckle + Vector3(-33,19,0), buckle + Vector3(33,19,0), buckle + Vector3(-33,-18,0), buckle + Vector3(33,-18,0), Color("998664"))
	_workwear(belt, chest, neck)
	# The shoulder bones rotate with the clavicles. A short cloth socket
	# nested into each arm pivot closes the armpit even at full extension.
	_st.set_smooth_group(2)
	for side: String in ["Left", "Right"]:
		var clavicle := _pin(side + "Shoulder")
		var pivot := _joint(side + "Arm")
		var outward := clavicle.direction_to(pivot)
		var start := clavicle - outward * 38 + Vector3.DOWN * 44
		var stop := pivot + outward * 35 + Vector3.DOWN * 9
		var hem := _shirt.darkened(0.36) if _sleeve(side) > 0 else _bruise
		_form(start, stop, 60 * _bulk, 68 * _bulk, Color("514c45") if _look == Worker.LOADER else _shirt, hem, YOKE, 12)
	_pin("Neck")
	_form(neck+Vector3(0,-77,4), _joint("Head")+Vector3(0,51,-19), 91*lerpf(1.0,_bulk,0.65), 86*lerpf(1.0,_bulk,0.65), _bruise, _skin, NECK, 12)
	_form(neck+Vector3.DOWN*38, neck+Vector3.UP*35, 101*lerpf(1.0,_bulk,0.65), 97*lerpf(1.0,_bulk,0.65), _shirt, _shirt.darkened(0.45), COLLAR, 14)
	if _look == Worker.COURIER:
		# Folded hood gathered on the upper back, with an open throat.
		_pin("Spine2")
		var fold := neck + Vector3(0, -68, 84 * _bulk)
		_form(fold + Vector3.DOWN * 100, neck + Vector3(0,37,51), 129*_bulk, 92*_bulk, LINING[_look], _shirt, YOKE, 12)
		for s: float in [-1, 1]:
			var tie := neck + Vector3(s*44,-33,-101*_bulk)
			_thread(tie, tie + Vector3(9,-96 + s*15,-40), 4, TAPE)
	_st.set_smooth_group(-1)

## Broad folded shapes like the human rigs, but work clothes and civilian
## carrying gear only. Bake these into the same cached, severable surface.
func _workwear(belt: Vector3, chest: Vector3, neck: Vector3) -> void:
	var cloth: Color = LINING[_look]
	if _look in [Worker.LOADER, Worker.MECHANIC, Worker.BUTCHER]:
		_pin("Hips")
		var left := -1.0 if _look == Worker.BUTCHER else 1.0
		var hip := belt + Vector3(left * 144 * _bulk, -32, -40 * _bulk)
		_form(hip + Vector3.DOWN*72, hip + Vector3.UP*62, 54, 74, SOLE, cloth, CUT, 8)
		_form(hip + Vector3.UP*12, hip + Vector3.UP*61, 58, 76, cloth.darkened(0.52), cloth.lightened(0.18), WRAP, 8)
		var strap := hip + Vector3(left*48,0,-12)
		_thread(strap + Vector3.UP*47, strap + Vector3.DOWN*31, 14, SOLE)
		_thread(strap + Vector3.DOWN*3, strap + Vector3.DOWN*16, 16, TAPE)
	if _look in [Worker.COURIER, Worker.LOADER]:
		_pin("Spine2")
		var back := chest + Vector3.BACK*(126*_bulk)
		# A courier's insulated satchel and the loader's short canvas roll.
		if _look == Worker.COURIER:
			_form(back + Vector3.DOWN*177, back + Vector3.UP*85, 151, 92, SOLE, cloth, WRAP, 8)
			_form(back + Vector3.DOWN*14, back + Vector3.UP*92, 155, 99, SOLE, _shirt, WRAP, 8)
			for sign_x: float in [-1,1]:
				var seam := back + Vector3(sign_x*82,0,77)
				_thread(seam + Vector3.DOWN*129, seam + Vector3.UP*45, 12, SOLE)
				_thread(seam + Vector3.DOWN*49, seam + Vector3.DOWN*24, 15, TAPE)
				var yoke := neck + Vector3(sign_x*105,-23,10)
				_thread(back + Vector3(sign_x*98,63,0), yoke, 22, cloth)
				_thread(yoke, chest + Vector3(sign_x*91,-18,-114), 21, cloth)
		else:
			_form(back + Vector3.LEFT*174, back + Vector3.RIGHT*174, 62, 60, cloth, SOLE, CUT, 10)
			for sign_x: float in [-1,1]:
				var wrap := back + Vector3.RIGHT*(sign_x*87)
				_form(wrap, wrap + Vector3.RIGHT*28, 64, 65, SOLE, TAPE, WRAP, 10)
	if _look == Worker.BUTCHER or _large:
		_pin("Spine2")
		var base := neck + Vector3.DOWN*22
		_form(base + Vector3.DOWN*39, base + Vector3.UP*70, 127*_bulk, 118*_bulk, cloth, cloth.darkened(0.57), COLLAR, 14)

# Follow the exact shirt topology and spine weighting. The reflective strips
# and denim bib move with the fabric instead of floating above a bent waist.
func _overlay(rows: Array, rings: Array, row: int, first: int, last: int, start: float, stop: float, shade: Color, lift := 1.055) -> void:
	var count: int = rings[row].size()
	var a := _sk.find_bone("mixamorig_" + String(rows[row][3]))
	var b := _sk.find_bone("mixamorig_" + String(rows[row+1][3]))
	_st.set_bones(PackedInt32Array([a,b,0,0]))
	for i in range(first, last):
		for corner: int in [0,2,1,1,2,3]:
			var j := posmod(i + (corner % 2), count)
			var blend := start if corner < 2 else stop
			var from: Vector3 = rings[row][j]
			var to: Vector3 = rings[row+1][j]
			var point := from.lerp(to, blend)
			point.x *= lift
			point.z *= lift
			_st.set_weights(PackedFloat32Array([1.0-blend,blend,0,0]))
			_vertex(point, shade.darkened(0.13 if corner >= 2 else 0.0))

func _dress(rows: Array, rings: Array) -> void:
	var lining: Color = LINING[_look]
	match _look:
		Worker.CLERK:
			# Torn, uneven work shirt with burgundy checks and one rolled sleeve.
			for k in range(2,7):
				_overlay(rows, rings, k, -5, 5, 0.53, 0.65, lining)
				_overlay(rows, rings, k, 7, 13, 0.53, 0.65, lining)
			_overlay(rows, rings, 3, -3, -1, 0.06, 0.81, _shirt.darkened(0.31), 1.085)
		Worker.MECHANIC, Worker.BUTCHER:
			# Wide denim braces or a narrow leather apron loop.
			var leather := _look == Worker.BUTCHER
			var cloth := lining if leather else _denim
			for k in range(1,4):
				var gap := 1 if leather else 2
				_overlay(rows, rings, k, gap-1, gap, 0, 1, cloth)
				_overlay(rows, rings, k, -gap, 1-gap, 0, 1, cloth)
				if not leather:
					_overlay(rows, rings, k, 8, 9, 0, 1, cloth)
					_overlay(rows, rings, k, 11, 12, 0, 1, cloth)
			for k in range(3,7):
				var span := 2 if k <= 4 else 3
				_overlay(rows, rings, k, -span, span, 0, 1, cloth)
			_overlay(rows, rings, 3, -2, 2, 0.03, 0.16, TAPE if leather else lining, 1.085)
			_overlay(rows, rings, 4, -1, 1, 0.09, 0.83, cloth.darkened(0.34), 1.085)
			_overlay(rows, rings, 4, -1, 1, 0.1, 0.16, cloth.lightened(0.28), 1.102)
		Worker.LOADER:
			# Two inset silver stripes on an open, high-visibility vest.
			for k in range(1,5):
				for strip: int in [-2,1,8,11]:
					_overlay(rows, rings, k, strip, strip+1, 0, 1, TAPE)
			_overlay(rows, rings, 5, 1, 19, 0.24, 0.69, TAPE, 1.04)
			_overlay(rows, rings, 4, -3, -1, 0.19, 0.95, _shirt.darkened(0.35), 1.075)
			_overlay(rows, rings, 4, -3, -1, 0.15, 0.39, _shirt, 1.09)
		Worker.COURIER:
			for k in range(2,7):
				_overlay(rows, rings, k, -1, 0, 0, 1, lining)
			for i in [-4,2]:
				_overlay(rows, rings, 5, i, i+2, 0.21, 0.96, lining)
				_overlay(rows, rings, 5, i, i+2, 0.16, 0.34, _shirt.lightened(0.17), 1.082)
			_overlay(rows, rings, 2, 7, 13, 0.52, 0.8, TAPE)

func _sleeve(side: String) -> float:
	var left := side == "Left"
	match _look:
		Worker.CLERK: return 0.0 if left else 0.76
		Worker.MECHANIC: return 0.54 if left else 0.98
		Worker.LOADER: return 0.73 if left else 0.49
		Worker.COURIER: return 1.0
		_: return 0.98 if left else 0.26

const YOKE := [Vector3(0,0,0), Vector3(0.18,0.84,0.14), Vector3(0.56,1,0.28), Vector3(0.83,0.87,0.62), Vector3(1,0,1)]
const NECK := [Vector3(0,0,0), Vector3(0.27,1,0.26), Vector3(0.48,0.93,0.46), Vector3(0.74,0.76,0.74), Vector3(0.94,0.81,1), Vector3(1,0,1)]
const COLLAR := [Vector3(0,0,0), Vector3(0.24,1,0.62), Vector3(0.8,0.92,0.08), Vector3(1,0.76,1)]

func _arm(side: String) -> void:
	var shoulder := _pin(side+"Arm")
	var elbow := _joint(side+"ForeArm")
	var wrist := _joint(side+"Hand")
	var swollen := side == "Left" and _large
	# One skinned surface from the clavicle through the wrist. At a bent elbow
	# neighbouring rings share the two joint transforms, including the sleeve.
	var bulk := lerpf(1.0, _arm_size, 0.76)
	var axis := shoulder.direction_to(elbow)
	var lower := elbow.direction_to(wrist)
	var middle := _joint(side+"HandMiddle1")
	var along := wrist.direction_to(middle)
	var length := _sleeve(side)
	var cuff_at := length
	if length >= 0.95:
		cuff_at = 1.56 if side == "Right" else 1.85
	var fabric := Color("514c45") if _look == Worker.LOADER else _shirt
	var bones := PackedInt32Array()
	for joint: String in ["Shoulder","Arm","ForeArm","Hand"]:
		bones.append(_sk.find_bone("mixamorig_" + side + joint))
	const SEG := 12
	var times := [-0.29,-0.17,-0.05,0.10,0.23,0.38,0.54,0.72,0.86,0.94,1.0,1.08,1.19,1.33,1.53,1.74,1.91,2.0,2.10,2.17]
	var radii := [0,47,57,59,56,51,54,49,44,43,46,46,50,48,42,35,31,31,32,0]
	var rows := []
	for index in times.size():
		var t: float = times[index]
		if cuff_at > 0 and absf(t-cuff_at) < 0.09:
			continue
		rows.append(Vector3(t,radii[index],0))
	if cuff_at > 0:
		var width := 60.0 if cuff_at < 0.55 else (53.0 if cuff_at < 1.3 else (47.0 if cuff_at < 1.7 else 40.0))
		rows.append(Vector3(cuff_at-0.085,width,-1))
		rows.append(Vector3(cuff_at-0.063,width+6,1))
		rows.append(Vector3(cuff_at-0.012,width+5,2))
		rows.append(Vector3(cuff_at,width-4,3))
		rows.sort_custom(func(a: Vector3,b: Vector3) -> bool: return a.x < b.x)
	var strip := []
	_st.set_smooth_group(3)
	_st.set_bones(bones)
	for row: Vector3 in rows:
		var t := row.x
		var point := shoulder.lerp(elbow,t) if t <= 1 else elbow.lerp(wrist,t-1)
		var tangent := axis.lerp(lower,smoothstep(0.82,1.17,t)).normalized()
		tangent = tangent.lerp(along,smoothstep(1.85,2.15,t)).normalized()
		if t > 2.0:
			point = wrist + along * (t - 2.0) * 245
		var up := tangent.cross(Vector3.BACK).normalized()
		var front := tangent.cross(up)
		var clav := 1.0 - smoothstep(-0.25,0.14,t)
		var bend := smoothstep(0.81,1.19,t)
		var grip := smoothstep(1.84,2.13,t)
		var weights := PackedFloat32Array([clav,1.0-clav-bend,bend-grip,grip])
		var sleeve := cuff_at > 0 and t <= cuff_at + 0.001
		var ring := []
		for j in SEG:
			var a := TAU*j/SEG
			var crease := sin(a*3.0+t*17.0) * cos(a*2.0-t*7.0)
			var radius := row.y * bulk
			var color := _skin.lerp(_bruise, 0.13+0.32*exp(-pow((t-1.0)*7.0,2)))
			if sleeve:
				color = fabric.darkened(0.13+crease*0.12)
				if row.z == 0 and radius > 0:
					radius += 6.0 + crease*3.2
				elif row.z != 0:
					color = fabric.lightened(0.07) if row.z == 1 else fabric.darkened(0.32)
			elif _bloody and t > 1.1 and t < 1.74 and j in [2,3]:
				color = WOUND if j == 2 else RAW
			var pos := point + (up*cos(a) + front*sin(a)*0.93)*radius
			if sleeve and radius > 0:
				pos += tangent * (sin(a+_look)*7 + crease*3)
			ring.append([pos,color,weights])
		if not strip.is_empty():
			for j in SEG:
				var k := (j+1)%SEG
				var corners := []
				if strip[j][0] != strip[k][0]:
					corners.append_array([strip[j],ring[j],strip[k]])
				if ring[j][0] != ring[k][0]:
					corners.append_array([strip[k],ring[j],ring[k]])
				for corner in corners:
					_st.set_weights(corner[2])
					_vertex(corner[0],corner[1])
		strip = ring
	_pin(side+"Hand")
	_st.set_smooth_group(-1)
	var across := along.cross(Vector3.UP).normalized()
	var reach := 1.27 if _fast or swollen else 1.13
	var glove := _look == Worker.LOADER or (_look == Worker.MECHANIC and side == "Right")
	if glove:
		_pin(side+"ForeArm")
		_form(wrist-lower*99,wrist+lower*16,45*bulk,46*bulk,SOLE,Color("53463b"),CUT,10)
		_form(wrist-lower*91,wrist-lower*67,46*bulk,47*bulk,TAPE,SOLE,WRAP,10)
		_pin(side+"Hand")
	_form(wrist-along*36,middle+along*22,37*bulk,51*bulk,SOLE if glove else _skin,Color("544835") if glove else _bruise,FLESH,9)
	for j in 4:
		var end := (j-1.5)*22
		var root := middle - along*19 + across*end*bulk
		var knuckle := root + along*(55-absf(end)*0.46)*reach + across*end*0.56
		var tip := knuckle + along*(44-j*3)*reach + Vector3.DOWN*42
		_form(root-along*16,knuckle+along*6,14*bulk,13*bulk,SOLE if glove else _skin,_bruise,TAPER,5)
		_form(knuckle-along*9,tip,11*bulk,12*bulk,_bruise,_skin,TAPER,5)
		_form(tip-along*12+Vector3.UP*14,tip+Vector3.DOWN*(31*reach),9,8,_bruise,SOLE,CLAW,5)
	var thumb := wrist+along*25+Vector3.FORWARD*30
	_form(thumb,thumb+along*59+Vector3(0,-52,-45),18,17,_bruise,_skin,TAPER,6)

func _leg(side: String) -> void:
	var hip := _pin(side+"UpLeg")
	var knee := _joint(side+"Leg")
	var ankle := _joint(side+"Foot")
	var axis := hip.direction_to(knee)
	var width := 84*_bulk
	var torn := (_look == Worker.CLERK and side == "Left") or (_look == Worker.BUTCHER and side == "Right") or (_fast and _look == Worker.LOADER)
	_form(hip-axis*60,knee+axis*50,width,93*_bulk,_denim.darkened(0.36),_denim,CLOTH,11,27)
	_pin(side+"Leg")
	var shin := knee.direction_to(ankle)
	_form(knee-shin*53,ankle+shin*48,62*_bulk,65*_bulk,_bruise,_skin,TAPER,9)
	if torn and _bloody:
		_form(knee+Vector3.FORWARD*67,ankle+Vector3.FORWARD*27,28,21,WOUND,RAW,TAPER)
		_form(knee+shin*70+Vector3.FORWARD*78,ankle-shin*55+Vector3.FORWARD*42,13,11,RAW,BONE,FLESH,6)
	var cuff := knee.lerp(ankle,0.21 if torn else 0.92)
	_form(knee-shin*68,cuff,width*0.9,82*_bulk,_denim,_denim.darkened(0.44),CLOTH,11,72 if torn else 36)
	if not torn and _look in [Worker.LOADER,Worker.MECHANIC]:
		var pad := knee + Vector3.FORWARD*(62*_bulk)
		_form(pad-shin*88, pad+shin*89, 73*_bulk, 44*_bulk, SOLE, _denim.darkened(0.42), CUT, 9)
		_form(knee+shin*22,knee+shin*54,84*_bulk,86*_bulk,SOLE,_denim,WRAP,10)
	if _look in [Worker.LOADER,Worker.MECHANIC,Worker.BUTCHER]:
		var boot := ankle.lerp(knee,0.46 if _look == Worker.BUTCHER else 0.28)
		_form(ankle-shin*20,boot,78*_bulk,76*_bulk,SOLE,_denim.darkened(0.43),WRAP,10)
		_form(boot+shin*23,boot,80*_bulk,78*_bulk,SOLE,Color("655440"),WRAP,10)
	_pin(side+"Foot")
	var toe := _joint(side+"ToeBase")
	var sole := Vector3(ankle.x,26,ankle.z)
	var front := Vector3(toe.x,25,toe.z-47)
	if _bloody and _large and torn:
		_form(ankle+Vector3(0,47,37),front,53,43,_bruise,_skin,FLESH,9)
		for j in 5:
			var p := front+Vector3((j-2)*19,0,40)
			_form(p+Vector3.BACK*14,p+Vector3.FORWARD*(48-j*4),12,16,_skin,_bruise,FLESH,5)
	else:
		var heel := sole + Vector3.BACK * 61
		_form(heel,front+Vector3.FORWARD*27,60,21,SOLE,SOLE,WRAP,8)
		_form(heel+Vector3.UP*16,front+Vector3.UP*13,61,17,SOLE,_shirt,WRAP,8)
		_form(ankle+Vector3(0,43,51),front+Vector3.UP*19,61,50,SOLE,_denim,CUT,9)
		for j in 3:
			var lace := ankle.lerp(front,0.32+j*0.14) + Vector3.UP*49
			_thread(lace + Vector3.LEFT*36, lace + Vector3.RIGHT*36, 5, _shirt)

## Blender exports a single vertex-painted surface with its origin at the base
## of the neck. Keep its split normals and index buffer, but bind every vertex
## to the head joint of this particular rest skeleton. No accessory nodes.
func _head_mesh() -> ArrayMesh:
	var file: String = HEADS[_look]
	if not _bloody:
		file += "_clean"
	var path := "res://assets/models/oms_husks/%s.glb" % file
	if not ResourceLoader.exists(path):
		# A partial export must not make a clean actor use the bloody variant.
		push_warning("Missing civilian head " + path)
		path = "res://assets/models/oms_husks/husk_a.glb" if _bloody else "res://assets/models/oms_husks/husk_a_clean.glb"
	var scene := load(path) as PackedScene
	var source := scene.instantiate() as Node3D
	var face := source as MeshInstance3D
	if face == null:
		face = source.find_child("Husk", true, false) as MeshInstance3D
	if face == null:
		face = source.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var src := face.mesh.surface_get_arrays(0)
	var positions: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = src[Mesh.ARRAY_NORMAL]
	var colors := PackedColorArray()
	if src[Mesh.ARRAY_COLOR] != null:
		colors = src[Mesh.ARRAY_COLOR]
	if colors.is_empty():
		colors.resize(positions.size())
		colors.fill(_skin.srgb_to_linear())
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	bones.resize(positions.size() * 4)
	weights.resize(positions.size() * 4)
	var bone := _sk.find_bone("mixamorig_Head")
	var pivot := _joint("Head") * 0.001 + Vector3(0, -0.035, -0.014)
	var scale_ := Vector3(1.045, 1.0, 1.0) if _large else Vector3(0.942, 0.93, 0.945)
	var cant := Basis(Vector3.BACK, -_lean * 0.005)
	var local := Transform3D(cant * Basis.from_scale(scale_), pivot) * face.transform
	var transform := _bind * local
	var normal_basis := transform.basis.inverse().transposed()
	for i in positions.size():
		positions[i] = transform * positions[i]
		normals[i] = (normal_basis * normals[i]).normalized()
		colors[i] = colors[i].linear_to_srgb()
		bones[4*i] = bone
		weights[4*i] = 1.0
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = positions
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_COLOR] = colors
	out[Mesh.ARRAY_BONES] = bones
	out[Mesh.ARRAY_WEIGHTS] = weights
	out[Mesh.ARRAY_INDEX] = src[Mesh.ARRAY_INDEX]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	mesh.surface_set_material(0, _mat)
	mesh.resource_name = "Husk_Head"
	source.free()
	return mesh
