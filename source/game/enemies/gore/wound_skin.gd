class_name WoundSkin
extends RefCounted
## Makes any skinned body cuttable: adds rest position and body zone as CUSTOM0 and inserts the hole code into the shader the
## body already uses. Both are cached per source, so a crowd shares them.

const INCLUDE := "#include \"res://game/fx/gore/wound.gdshaderinc\"\n"
const PLAIN := preload("res://game/fx/gore/plain.gdshader")
const CACHE := 160
static var _meshes := {}      ## source mesh -> cuttable mesh
static var _jobs := {}        ## source mesh -> {task, surfaces}
static var _materials := {}   ## source material -> cuttable material
static var _shaders := {}     ## source shader -> cuttable shader

## Rest frame: metres, feet at the origin, face towards -Z. Maps skeleton space to it.
## Bodies of every height share one baked mesh, so the scale of the model below `host` (InfectedAnim.size) stays out.
static func rest_frame(host: Node3D, sk: Skeleton3D) -> Transform3D:
	var frame := host.global_transform.affine_inverse() * sk.global_transform
	var model: Node = sk
	while model != null and model.get_parent() != host:
		model = model.get_parent()
	if model == sk or not model is Node3D:
		return frame
	var root := (model as Node3D).transform
	return Transform3D(root.basis.orthonormalized(), root.origin) * root.affine_inverse() * frame

## True once `mesh_for` returns without waiting.
static func finished(mesh: Mesh) -> bool:
	return _meshes.has(mesh) or (_jobs.has(mesh) and WorkerThreadPool.is_task_completed(_jobs[mesh].task))

## For bake scripts: stores rest position and zone in the mesh, so the game has nothing left to do for it.
static func bake(source: Mesh, skin: Skin, sk: Skeleton3D, frame: Transform3D) -> ArrayMesh:
	return mesh_for(source, skin, sk, frame)

## Starts the work for `source` on a worker thread. Only plain arrays travel, no rendering call happens there.
static func request(source: Mesh, skin: Skin, sk: Skeleton3D, frame: Transform3D) -> void:
	if source == null or skin == null or _meshes.has(source) or _jobs.has(source):
		return
	if _ready_made(source):
		_meshes[source] = source
		return
	if _meshes.size() >= CACHE:
		_meshes.clear()
	var zones := PackedInt32Array()
	var space := frame
	for i in skin.get_bind_count():
		var bone := String(skin.get_bind_name(i))
		var index := skin.get_bind_bone(i) if bone.is_empty() else sk.find_bone(bone)
		bone = (String(sk.get_bone_name(index)) if index >= 0 else bone).trim_prefix(EnemyRig.P)
		zones.append(1 + WoundModel.ZONES.find(WoundModel.zone_of(bone)))
		if bone == "Hips":
			space = frame * sk.get_bone_global_rest(index) * skin.get_bind_pose(i)
	var surfaces := []
	for s in source.get_surface_count():
		surfaces.append(source.surface_get_arrays(s))
	var job := {"surfaces": surfaces}
	job["task"] = WorkerThreadPool.add_task(func() -> void:
		for arrays: Array in surfaces:
			arrays[Mesh.ARRAY_CUSTOM0] = _custom(arrays, space, zones), false, "wound mesh")
	_jobs[source] = job

## A mesh baked with rest position and zone (docs/GORE.md) needs no work at all.
static func _ready_made(source: Mesh) -> bool:
	for s in source.get_surface_count():
		if not source.surface_get_format(s) & Mesh.ARRAY_FORMAT_CUSTOM0:
			return false
	return source.get_surface_count() > 0

static func _custom(arrays: Array, space: Transform3D, zones: PackedInt32Array) -> PackedFloat32Array:
	var points: PackedVector3Array = space * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var width := bones.size() / maxi(1, points.size())
	var out := PackedFloat32Array()
	out.resize(points.size() * 4)
	for i in points.size():
		var p := points[i]
		var best := 0.0
		var zone := 2
		for k in range(i * width, i * width + width):
			if weights[k] > best:
				best = weights[k]
				zone = zones[bones[k]]
		out[i * 4] = p.x
		out[i * 4 + 1] = p.y
		out[i * 4 + 2] = p.z
		out[i * 4 + 3] = zone
	return out

## The cuttable twin of `source`. Waits for the worker when a hit comes before it is done.
static func mesh_for(source: Mesh, skin: Skin, sk: Skeleton3D, frame: Transform3D) -> ArrayMesh:
	if source == null or skin == null:
		return null
	request(source, skin, sk, frame)
	if _jobs.has(source):
		var job: Dictionary = _jobs[source]
		WorkerThreadPool.wait_for_task_completion(job.task)
		_jobs.erase(source)
		var out := ArrayMesh.new()
		for s in source.get_surface_count():
			var arrays: Array = job.surfaces[s]
			var flags := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
			if (arrays[Mesh.ARRAY_BONES] as PackedInt32Array).size() == (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() * 8:
				flags |= Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
			out.surface_set_material(s, source.surface_get_material(s))
		out.resource_name = "Wound_" + source.resource_name
		_meshes[source] = out
		_meshes[out] = out
	return _meshes[source]

static func material_for(source: Material) -> ShaderMaterial:
	if _materials.has(source):
		return _materials[source]
	if _materials.size() >= CACHE:
		_materials.clear()
	var m := ShaderMaterial.new()
	var shaded := source as ShaderMaterial
	if shaded != null and shaded.shader != null:
		m.shader = shader_for(shaded.shader)
		if m.shader == null:
			return null
		for u in shaded.shader.get_shader_uniform_list():
			m.set_shader_parameter(u.name, shaded.get_shader_parameter(u.name))
	else:
		m.shader = shader_for(PLAIN)
		var flat := source as StandardMaterial3D
		if flat != null:
			m.set_shader_parameter(&"tint", flat.albedo_color)
			m.set_shader_parameter(&"srgb_vertex", flat.vertex_color_is_srgb)
			m.set_shader_parameter(&"body_rough", flat.roughness)
	m.render_priority = source.render_priority if source != null else 0
	_materials[source] = m
	_materials[m] = m
	return m

static func shader_for(source: Shader) -> Shader:
	if _shaders.has(source):
		return _shaders[source]
	var code := patched(source.code)
	var out: Shader = null
	if not code.is_empty():
		out = Shader.new()
		out.code = code
	else:
		push_warning("Wounds: shader without a plain vertex() and fragment(): " + source.resource_path)
	_shaders[source] = out
	return out

## Returns "" when the shader has an unexpected shape. The body then stays whole and only the effects play.
static func patched(code: String) -> String:
	var vertex := code.find("void vertex() {")
	var fragment := code.find("void fragment() {")
	var head := code.find(";", code.find("shader_type"))
	if vertex < 0 or fragment < 0 or head < 0:
		return ""
	var end := _closing(code, fragment)
	if end < 0:
		return ""
	# What faces the sky gets the whole sun: there the same red is three times as bright as on the chest and glows on everybody who lies.
	# The liquid on floors has a limit in its light() for that, here the paint itself gets darker towards the sky.
	# Its shine is painted: a broad one over the whole mark reads as pink.
	code = code.insert(end, """
	if (wound_paint.a > 0.001) {
		float wound_wet = (1.0 - smoothstep(0.42, 0.56, wound_rough)) * step(0.5, wound_paint.a);
		if (wound_wet > 0.01) {
			wound_paint.rgb = mix(wound_paint.rgb, vec3(0.50, 0.42, 0.42), 0.45 * wound_wet * wound_spark(NORMAL, VIEW, normalize((VIEW_MATRIX * vec4(0.42, 0.80, -0.42, 0.0)).xyz)));
			wound_rough = 0.80;
		}
		float wound_sky = smoothstep(0.1, 0.9, (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
		ALBEDO = mix(ALBEDO, wound_paint.rgb * mix(0.92, 0.58, wound_sky), wound_paint.a);
		ROUGHNESS = mix(ROUGHNESS, wound_rough, wound_paint.a);
		SPECULAR = mix(SPECULAR, 0.30, wound_paint.a);
		METALLIC *= 1.0 - wound_paint.a;
		EMISSION *= 1.0 - wound_paint.a;
	}
""")
	var at := fragment + "void fragment() {".length()
	code = code.insert(at, "\n\tfloat wound_rough;\n\tfloat wound_lift;\n\tvec4 wound_paint = wound_skin(FRONT_FACING, wound_rough, wound_lift);\n")
	if vertex > fragment:
		return ""
	code = code.insert(vertex + "void vertex() {".length(), "\n\twound_rest = CUSTOM0.xyz;\n\twound_zone = CUSTOM0.w;\n")
	var mode := code.find("render_mode")
	if mode < 0:
		code = code.insert(head + 1, "\nrender_mode cull_disabled;\n" + INCLUDE)
	else:
		var stop := code.find(";", mode)
		var modes := code.substr(mode, stop - mode)
		var open := modes.replace("cull_back", "cull_disabled")
		if not open.contains("cull_disabled"):
			open += ", cull_disabled"
		code = code.substr(0, mode) + open + ";\n" + INCLUDE + code.substr(stop + 1)
	return code

static func _closing(code: String, from: int) -> int:
	var depth := 0
	var comment := false
	for i in range(code.find("{", from), code.length()):
		var c := code[i]
		if comment:
			comment = c != "\n"
		elif c == "/" and code.substr(i, 2) == "//":
			comment = true
		elif c == "{":
			depth += 1
		elif c == "}":
			depth -= 1
			if depth == 0:
				return i
	return -1
