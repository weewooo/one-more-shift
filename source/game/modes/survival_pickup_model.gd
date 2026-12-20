extends RefCounted
## Cache each pickup as one painted metal surface plus one independently lit
## surface. The articulated cartridge belt is geometry, not a billboard.
const DARK := Color("172526")
const STEEL := Color("667776")
const BRASS := Color("d79843")
const TIP := Color("f5e1ab")
const LIGHT := Color.WHITE
static var _cache := {}
var _parts: Array[Dictionary] = []

static func model(kind: String) -> ArrayMesh:
	if not _cache.has(kind):
		var builder := new()
		_cache[kind] = builder._build(kind)
	return _cache[kind]

func _build(kind: String) -> ArrayMesh:
	for i in 2:
		_parts.append({"v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array(), "c": PackedColorArray()})
	if kind == "ammo":
		_case()
	else:
		_module(kind)
	var output := ArrayMesh.new()
	for i in 2:
		var g := _parts[i]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = g.v
		arrays[Mesh.ARRAY_NORMAL] = g.n
		arrays[Mesh.ARRAY_INDEX] = g.i
		arrays[Mesh.ARRAY_COLOR] = g.c
		output.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.metallic = 0.42 if i == 0 else 0.05
		mat.roughness = 0.36
		mat.emission_enabled = i == 1
		output.surface_set_material(i, mat)
	return output

func _paint(g: Dictionary, color: Color) -> void:
	var colors: PackedColorArray = g.c
	for i in range(colors.size(), g.v.size()):
		colors.append(color)
	g.c = colors

func _box(p: Vector3, size: Vector3, color: Color, basis := Basis.IDENTITY) -> void:
	var g := _parts[1 if color == LIGHT else 0]
	ChunkBase.append_box(g, Transform3D(basis, p), size)
	_paint(g, color)

func _tube(p: Vector3, radius: float, top: float, length: float, color: Color, basis := Basis.IDENTITY) -> void:
	var g := _parts[1 if color == LIGHT else 0]
	ChunkBase.append_cyl(g, Transform3D(basis, p), radius, top, length, 10)
	_paint(g, color)

func _case() -> void:
	_box(Vector3(0,0.18,0), Vector3(0.78,0.30,0.43), Color("435444"))
	for y in [0.038,0.34]:
		_box(Vector3(0,y,0), Vector3(0.81,0.054,0.45), DARK)
	_box(Vector3(0,0.303,0), Vector3(0.786,0.017,0.438), LIGHT)
	for side: float in [-1,1]:
		for x in [-0.32,0.32]:
			_box(Vector3(x,0.19,side*0.225),Vector3(0.066,0.34,0.026),STEEL)
			_box(Vector3(x,0.28,side*0.242),Vector3(0.085,0.083,0.024),DARK)
			_box(Vector3(x,0.28,side*0.259),Vector3(0.052,0.022,0.015),BRASS)
		_box(Vector3(side*0.14,0.417,0),Vector3(0.03,0.115,0.046),STEEL)
		_box(Vector3(side*0.4,0.17,0),Vector3(0.018,0.088,0.285),DARK)
		for j in 3:
			_box(Vector3(side*0.413,0.17,(j-1)*0.064),Vector3(0.012,0.061,0.03),LIGHT,Basis(Vector3.RIGHT,-0.27))
	_box(Vector3(0,0.48,0),Vector3(0.315,0.043,0.056),DARK)
	# Nine linked rounds hang in a catenary across the front of the box.
	for i in range(-4,5):
		var t := i / 4.0
		var b := Basis(Vector3.BACK, 0.56 * t)
		var p := Vector3(i*0.061,0.154 + t*t*0.097,0.265 - t*t*0.018)
		_tube(p,0.024,0.022,0.14,BRASS,b)
		_tube(p+b.y*0.082,0.022,0.014,0.024,BRASS,b)
		_tube(p+b.y*0.119,0.014,0.002,0.055,TIP,b)
		_tube(p-b.y*0.067,0.027,0.027,0.012,STEEL,b)
		_box(p-b.y*0.015,Vector3(0.077,0.034,0.053),DARK,b)
	# A double chevron on the rear keeps the cache readable as it rotates.
	for side: float in [-1,1]:
		for row in [0.138,0.221]:
			_box(Vector3(side*0.075,row,-0.222),Vector3(0.164,0.031,0.016),LIGHT,Basis(Vector3.BACK,-side*0.35))

func _module(kind: String) -> void:
	_tube(Vector3(0,0.06,0),0.211,0.18,0.12,DARK)
	_tube(Vector3(0,0.097,0),0.20,0.20,0.032,LIGHT)
	_tube(Vector3(0,0.29,0),0.145,0.145,0.36,STEEL)
	_tube(Vector3(0,0.47,0),0.175,0.12,0.09,DARK)
	_tube(Vector3(0,0.51,0),0.117,0.096,0.045,LIGHT)
	for side: float in [-1,1]:
		var z := side*0.151
		_box(Vector3(0,0.29,z),Vector3(0.285,0.29,0.035),DARK)
		z += side*0.024
		match kind:
			"survive":
				_box(Vector3(0,0.29,z),Vector3(0.20,0.06,0.02),LIGHT)
				_box(Vector3(0,0.29,z),Vector3(0.06,0.20,0.02),LIGHT)
			"movement", "lash":
				for h in [0.245,0.325]:
					for sign_: float in [-1,1]:
						_box(Vector3(sign_*0.051,h,z),Vector3(0.124,0.033,0.02),LIGHT,Basis(Vector3.BACK,-sign_*0.53))
			"kick":
				for j in 3:
					_box(Vector3((j-1)*0.067,0.29,z),Vector3(0.038,0.16,0.02),LIGHT,Basis(Vector3.BACK,-0.25))
			_:
				for j in 4:
					var b := Basis(Vector3.BACK, j*PI*0.5)
					_box(Vector3(0,0.29,z)+b.y*0.083,Vector3(0.034,0.07,0.02),LIGHT,b)
		_tube(Vector3(side*0.169,0.279,0),0.038,0.038,0.32,BRASS)
