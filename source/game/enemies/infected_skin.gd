extends RefCounted
## Skin of the infected: townspeople, depot workers and a few turned soldiers in three stages (walker, runner, tyrant).
## Bodies: blender/oms_enemies/infected.py -> assets/characters/oms_infected. Heads: assets/models/oms_husks, see docs/HEAD_ATTACH.md.
## Only the bones and motion clips come from the rig. Individuals differ in body, cloth dye, complexion and head.
const BODY := "res://assets/characters/oms_infected/"
const HEAD := "res://assets/models/oms_husks/"
const PARTS := ["Core", "LeftArm", "RightArm", "LeftUpLeg", "RightUpLeg", "Head"]
const LOOKS := 5                    ## people the wave director can ask for. Every sixth one is a turned soldier (look 5).
const SOLDIER := 5
const SPECIAL := [["elite_bloat", 1], ["elite_lean", 4]]      ## body and look of bloater and screamer (survival_special.gd)
const TYRANTS := ["bruiser"]        ## candidates: lean, bruiser, bloat
const HEADS := ["husk_a", "husk_b", "husk_c", "husk_d", "husk_e", "husk_f"]      ## missing files fall back to HEAD_SPARE
const HEAD_TYRANT := "husk_tyrant"
const HEAD_SPARE := "husk_c"
const SHADER := "res://assets/materials/enemy_infected.gdshader"
const FIT := {"walker": 0.92, "runner": 0.78, "elite": 1.15}     ## room for the wound interior (docs/GORE.md)
## Neck ring in actor space, the head sits on it. Same values as for the first husk heads.
const HEAD_OFFSET := Vector3(0, -0.035, -0.014)       ## from the Head joint to the head model's origin
const HEAD_SCALE := Vector3(0.942, 0.93, 0.945)
const HEAD_SCALE_TYRANT := Vector3(1.045, 1.0, 1.0)
const DYES := [Color(1, 1, 1), Color(0.95, 0.90, 0.82), Color(0.84, 0.91, 0.94), Color(0.88, 0.86, 0.85)]
const COMPLEXIONS := [Color(1, 1, 1), Color(0.93, 0.98, 0.94), Color(0.97, 0.90, 0.85), Color(0.88, 0.82, 0.76)]
## Torn places, rest position and size in metres. One or two per person, the form comes from TEARS.
const WOUNDS := [
	[Vector4(0.085, 1.10, -0.115, 0.050), Vector4(0.14, 0.70, -0.09, 0.030)],
	[Vector4(-0.13, 0.74, -0.085, 0.046), Vector4(0.50, 1.40, -0.01, 0.028)],
	[Vector4(0.30, 1.42, -0.03, 0.042)],
	[Vector4(0.11, 1.22, -0.12, 0.034), Vector4(-0.12, 0.66, -0.085, 0.052)],
	[Vector4(-0.30, 1.40, -0.03, 0.040)],
	[Vector4(0.12, 0.71, -0.09, 0.045), Vector4(-0.29, 1.43, -0.02, 0.030)],
]
## Two forms per person: angle to the blood run, stretch, seed of the ragged edge, length of the run in metres.
const TEARS := [
	Vector4(0.75, 1.55, 0.13, 0.17), Vector4(1.35, 1.25, 0.58, 0.07), Vector4(1.15, 1.70, 0.37, 0.20), Vector4(0.30, 1.15, 0.81, 0.05),
	Vector4(-0.55, 1.45, 0.24, 0.13), Vector4(0.10, 1.30, 0.69, 0.09), Vector4(-0.95, 1.60, 0.92, 0.10), Vector4(0.45, 1.20, 0.05, 0.22),
	Vector4(1.40, 1.50, 0.46, 0.10), Vector4(-0.20, 1.35, 0.74, 0.12), Vector4(-0.70, 1.40, 0.31, 0.15), Vector4(0.95, 1.65, 0.62, 0.08),
]
const TYRANT_WOUNDS := {
	"lean": [Vector4(-0.05, 1.19, -0.12, 0.050), Vector4(0.34, 1.43, -0.04, 0.036), Vector4(-0.12, 0.40, -0.08, 0.034)],
	"bruiser": [Vector4(0.13, 1.19, -0.17, 0.056), Vector4(-0.10, 0.76, -0.13, 0.044)],
	"bloat": [Vector4(-0.10, 1.27, -0.21, 0.050), Vector4(0.30, 1.43, -0.06, 0.044), Vector4(0.11, 0.74, -0.14, 0.046)],
}
## Blood on right arm, left arm, front and feet. Each person has a story, two takes each.
const SOAKED := [
	[Vector4(0.35, 0.0, 0.55, 0.0), Vector4(0.0, 0.6, 0.25, 0.0)], [Vector4(0.6, 0.6, 0.0, 0.0), Vector4(0.0, 0.3, 0.45, 0.0)],
	[Vector4(0.0, 0.7, 0.35, 0.0), Vector4(0.45, 0.0, 0.0, 0.0)], [Vector4(0.7, 0.25, 0.8, 0.35), Vector4(0.2, 0.8, 0.4, 0.55)],
	[Vector4(1.0, 0.9, 0.9, 0.0), Vector4(0.8, 1.0, 0.6, 0.15)], [Vector4(0.5, 0.0, 0.7, 0.0), Vector4(0.0, 0.55, 0.3, 0.0)],
]
static var _kits := {}
static var _heads := {}
static var _files := {}
static var _materials := {}
static var _skins := {}
static var _queued := {}

static func apply(e: Node) -> void:
	var token := int(e.equipment_seed)
	if token == -1:
		token = hash(e.position)
	var look := posmod(int(e.get_meta(&"husk_look", token)), LOOKS)
	if posmod(hash(token * 31 + 7), 6) == 0:
		look = SOLDIER
	look = int(e.get_meta(&"infected_look", look))
	var stage: String = {&"infected_runner": "runner", &"infected_elite": "elite"}.get(e.config.role, "walker")
	var id := "%s_%s" % [stage, TYRANTS[look % TYRANTS.size()] if stage == "elite" else str(look)]
	id = String(e.get_meta(&"infected_body", id))
	var bloody := FxQuality.gore() > 0.01
	var kit := _kit(id, look, bloody, stage == "elite", e.skeleton)
	var body: MeshInstance3D = e._mesh
	body.mesh = kit.mesh
	body.skin = _skin(e.config.model_path, e.skeleton)
	var big := id.begins_with("elite_")      # the special zombies of the round mode wear a big body with an ordinary head
	body.material_override = material(look, posmod(hash(token * 7 + look), DYES.size() * COMPLEXIONS.size()), bloody, id.get_slice("_", 1) if big else "")
	body.set_meta(&"infected_parts", kit.parts)
	body.set_meta(&"wound_fit", FIT["elite" if big else stage])
	warm()

## Joins body and head of every person ahead of the match. Each one costs up to 20 ms when it first appears in a fight.
static func prepare(rig: Skeleton3D, model_path: String) -> void:
	var bloody := FxQuality.gore() > 0.01
	for look in LOOKS + 1:
		for stage: String in ["walker", "runner"]:
			if ResourceLoader.exists(BODY + "%s_%d_Body.res" % [stage, look]):
				_kit("%s_%d" % [stage, look], look, bloody, false, rig)
	_kit("elite_" + TYRANTS[0], 0, bloody, true, rig)
	for guest: Array in SPECIAL:
		_kit(guest[0], guest[1], bloody, false, rig)
	_skin(model_path, rig)

## Load the remaining bodies on worker threads, so that later spawns only pick up finished resources.
static func warm() -> void:
	if not _queued.is_empty():
		return
	for file in ResourceLoader.list_directory(BODY):
		if file.ends_with(".res") and not ResourceLoader.has_cached(BODY + file):
			ResourceLoader.load_threaded_request(BODY + file)
			_queued[BODY + file] = true

static func _fetch(path: String) -> Resource:
	if _queued.get(path, false):
		_queued[path] = false
		return ResourceLoader.load_threaded_get(path)
	return load(path)

static func _kit(id: String, look: int, bloody: bool, tyrant: bool, rig: Skeleton3D) -> Dictionary:
	var file := _head_file(look, bloody, tyrant)
	var key := id + "|" + file
	if not _kits.has(key):
		var parts: Array[ArrayMesh] = []
		for part: String in PARTS:
			parts.append(_fetch(BODY + id + "_" + part + ".res") as ArrayMesh)
		var face := file + ("|tyrant" if tyrant else "")
		if not _heads.has(face):
			_heads[face] = _head(file, tyrant, rig)
		var head: Array = _heads[face]
		parts[5] = _join(parts[5], head)
		_kits[key] = {"mesh": _join(_fetch(BODY + id + "_Body.res") as ArrayMesh, head), "parts": parts}
	return _kits[key]

## One surface and one draw call for body and head.
static func _join(base: ArrayMesh, head: Array) -> ArrayMesh:
	var a := base.surface_get_arrays(0)
	var n: int = a[Mesh.ARRAY_VERTEX].size()
	var slots := [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]
	var flags := 0
	if a[Mesh.ARRAY_CUSTOM0] != null:      # older bakes lack the wound data, WoundSkin then adds it at run time
		slots.append(Mesh.ARRAY_CUSTOM0)
		flags = Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	for slot: int in slots:
		a[slot] = a[slot] + head[slot]
	var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for i: int in head[Mesh.ARRAY_INDEX]:
		index.append(i + n)
	a[Mesh.ARRAY_INDEX] = index
	a[Mesh.ARRAY_TANGENT] = null      # Godot derives placeholders for the body only
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, flags)
	mesh.resource_name = base.resource_name
	return mesh

static func _head_file(look: int, bloody: bool, tyrant: bool) -> String:
	var key := "%d|%s|%s" % [look, bloody, tyrant]
	if not _files.has(key):
		var tail := ("" if bloody else "_clean") + ".glb"
		for name: String in [HEAD_TYRANT if tyrant else HEADS[look], HEADS[look], HEAD_SPARE]:
			_files[key] = HEAD + name + tail
			if ResourceLoader.exists(_files[key]):
				break
	return _files[key]

## The head model is rigid on the head joint. Alpha below 0.25 in its vertex colour marks a bright eye.
static func _head(path: String, tyrant: bool, rig: Skeleton3D) -> Array:
	var scene := (load(path) as PackedScene).instantiate() as Node3D
	var face := scene as MeshInstance3D
	if face == null:
		face = scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var src := face.mesh.surface_get_arrays(0)
	var actor: Node3D = rig
	while not actor is CharacterBody3D and actor.get_parent() is Node3D:
		actor = actor.get_parent()
	var bind := WoundSkin.rest_frame(actor, rig).affine_inverse()      # every size shares this head
	var bone := rig.find_bone("mixamorig_Head")
	var pivot := bind.affine_inverse() * rig.get_bone_global_rest(bone).origin + HEAD_OFFSET
	var place := Transform3D(Basis.from_scale(HEAD_SCALE_TYRANT if tyrant else HEAD_SCALE), pivot) * face.transform
	var to_rig := bind * place
	var turn := to_rig.basis.inverse().transposed()
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	var p: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = src[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = src[Mesh.ARRAY_COLOR] if src[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	var u := PackedVector2Array()
	var u2 := PackedVector2Array()
	var cut := PackedFloat32Array()      # rest position and zone 1 (head) for the wound system
	var b := PackedInt32Array()
	var w := PackedFloat32Array()
	if c.is_empty():
		c.resize(p.size())
		c.fill(Color(0.47, 0.47, 0.35))
	for i in p.size():
		var at := place * p[i]
		p[i] = to_rig * p[i]
		n[i] = (turn * n[i]).normalized()
		c[i] = Color(c[i].linear_to_srgb(), 13.0 / 15.0 if c[i].a < 0.25 else 14.0 / 15.0)
		u.append(Vector2(at.x, at.y))
		u2.append(Vector2(at.z, 0))
		cut.append_array([at.x, at.y, at.z, 1.0])
	b.resize(p.size() * 4)
	w.resize(p.size() * 4)
	for i in p.size():
		b[4 * i] = bone
		w[4 * i] = 1.0
	out[Mesh.ARRAY_VERTEX] = p; out[Mesh.ARRAY_NORMAL] = n; out[Mesh.ARRAY_COLOR] = c; out[Mesh.ARRAY_TEX_UV] = u; out[Mesh.ARRAY_TEX_UV2] = u2; out[Mesh.ARRAY_CUSTOM0] = cut
	out[Mesh.ARRAY_BONES] = b; out[Mesh.ARRAY_WEIGHTS] = w; out[Mesh.ARRAY_INDEX] = src[Mesh.ARRAY_INDEX]
	scene.free()
	return out

static func _skin(model: String, rig: Skeleton3D) -> Skin:
	if not _skins.has(model):
		_skins[model] = rig.create_skin_from_rest_transforms()
	return _skins[model]

static func material(look: int, shade: int, bloody: bool, tyrant := "") -> ShaderMaterial:
	var key := "%d|%d|%s|%s" % [look if tyrant.is_empty() else 0, shade, bloody, tyrant]
	if not _materials.has(key):
		var m := ShaderMaterial.new()
		m.shader = EnemySkin.painted(SHADER)
		EnemySkin.paint(m)
		m.set_shader_parameter(&"dye", DYES[shade % DYES.size()])
		m.set_shader_parameter(&"complexion", COMPLEXIONS[shade / DYES.size()])
		m.set_shader_parameter(&"gore", 1.0 if bloody else 0.0)
		m.set_shader_parameter(&"pattern", {SOLDIER: 1, 3: 2}.get(look, 0) if tyrant.is_empty() else 0)
		var holes := PackedVector4Array(WOUNDS[look] if tyrant.is_empty() else TYRANT_WOUNDS.get(tyrant, []))
		holes.resize(6)
		m.set_shader_parameter(&"wounds", holes)
		var forms := PackedVector4Array()
		for i in 6:
			forms.append(TEARS[(look * 2 + i) % TEARS.size()])
		m.set_shader_parameter(&"tears", forms)
		m.set_shader_parameter(&"soaked", SOAKED[look][shade % 2])
		_materials[key] = m
	return _materials[key]
