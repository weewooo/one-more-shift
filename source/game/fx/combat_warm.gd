extends RefCounted
## First-use costs of a fight, paid while a scene loads (docs/PERFORMANCE.md C7): cuttable body parts, the inside of a body,
## flesh pieces, the ammo case, enemy voices, and one hidden draw of every material they use.
## Measured before: 316 ms for the first hit, 71 ms for the first ammo case, one frame of 2.2 s for the first open wound.

const Parts := preload("res://game/fx/gore_parts.gd")
const Chunks := preload("res://game/fx/gore/gore_chunks.gd")
const RIGS := ["res://assets/characters/mercenary.glb", "res://assets/characters/mercenary_b.glb"]
const ROLES := {"mercenary.glb": &"rifleman", "mercenary_b.glb": &"heavy"}
const INFECTED := "res://assets/materials/enemy_infected.gdshader"
const SOUNDS := ["res://assets/audio/", "res://assets/audio/ambience/"]      ## 6 MB together, music streams on its own
static var _sounds := {}      ## path -> stream. Held, so that a later load() finds it at once

## Fills `stage` (inside the warm-up viewport) and returns when everything on it is ready to be drawn. Never blocks on a worker.
static func fill(stage: Node3D) -> void:
	var tree := stage.get_tree()
	sounds(tree)                      # read by the workers while the stage is being filled, waited for in heard()
	_case(stage)
	_blood(stage)
	await tree.process_frame
	var gore := FxQuality.gore() > 0.01
	for k in RIGS.size():
		if not is_instance_valid(stage):
			return
		# The same frame of reference as an actor: the model sits at the origin of its host.
		var host := Node3D.new()
		host.position = Vector3(-0.5 + k, 0, 0)
		stage.add_child(host)
		var model := (load(RIGS[k]) as PackedScene).instantiate() as Node3D
		host.add_child(model)
		var rig := model.find_child("Skeleton3D", true, false) as Skeleton3D
		var body := model.find_child("Mercenary", true, false) as MeshInstance3D
		if rig == null or body == null:
			continue
		var file: String = RIGS[k].get_file()
		EnemySkin.apply(body, RIGS[k], ROLES[file], false)
		await tree.process_frame
		# Clothes and gear of every role are sewn onto the body once, 6 to 8 ms each.
		for style: int in EnemySkin.Garments.Cut.values():
			if not is_instance_valid(stage):
				return
			EnemySkin.Garments.dress(EnemySkin.MESH[file], body, rig, style)
			await tree.process_frame
		if not gore or not is_instance_valid(stage):
			continue
		var frame := WoundSkin.rest_frame(host, rig)
		var twin := WoundSkin.material_for(body.material_override)
		WoundAnatomy.request(rig, frame, 1.0)
		await tree.process_frame
		for mesh: Mesh in [body.mesh] + Parts.KITS[k]:
			if not is_instance_valid(stage):
				return
			WoundSkin.request(mesh, body.skin, rig, frame)
			while not WoundSkin.finished(mesh):
				await tree.process_frame
			WoundSkin.mesh_for(mesh, body.skin, rig, frame)
			await tree.process_frame
		while not WoundAnatomy.ready_for(rig, 1.0):
			await tree.process_frame
		if not is_instance_valid(stage):
			return
		var kit := WoundAnatomy.for_rig(rig, frame, 1.0)
		# An opened body, its loose arm, both also fading out as a corpse does.
		for fade: float in [0.0, 0.4]:
			_skinned(rig, WoundSkin.mesh_for(body.mesh, body.skin, rig, frame), body.skin, twin, fade)
			_skinned(rig, kit.mesh, kit.skin, null, fade)
			_plain(stage, WoundSkin.mesh_for(Parts.KITS[k][1], body.skin, rig, frame), twin, fade)
			_plain(stage, body.mesh, body.material_override, fade)
		if k == 0:
			var infected := ShaderMaterial.new()
			infected.shader = EnemySkin.painted(INFECTED)
			EnemySkin.paint(infected)
			for fade: float in [0.0, 0.4]:
				_skinned(rig, WoundSkin.mesh_for(body.mesh, body.skin, rig, frame), body.skin, infected, fade)
				_skinned(rig, WoundSkin.mesh_for(body.mesh, body.skin, rig, frame), body.skin, WoundSkin.material_for(infected), fade)
			_plain(stage, WoundView.stump_mesh(), null, 0.0)
			_plain(stage, WoundView.stump_mesh(), null, 0.4)
			await tree.process_frame
			for shape in 6:
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = Chunks.shape_mesh(shape)
				mm.instance_count = 1
				mm.set_instance_transform(0, Transform3D(Basis.IDENTITY, Vector3(-0.6 + shape * 0.2, 1.6, 0.4)))
				var draw := MultiMeshInstance3D.new()
				draw.multimesh = mm
				stage.add_child(draw)
		await tree.process_frame
	if is_instance_valid(stage):
		_enemy_fire(stage)

## Every sound was read from disk when it played for the first time: up to 119 ms for one distant creak in the arena.
static var _reading := false

## 500 files: asked for in portions, all at once would hold the picture for 0.15 s.
static func sounds(tree: SceneTree) -> void:
	if not _sounds.is_empty():
		return
	_reading = true
	var began := Time.get_ticks_usec()
	for dir: String in SOUNDS:
		for file in ResourceLoader.list_directory(dir):
			if file.ends_with(".ogg") and ResourceLoader.load_threaded_request(dir + file) == OK:
				_sounds[dir + file] = null
			if Time.get_ticks_usec() - began > 3000:
				await tree.process_frame
				began = Time.get_ticks_usec()
	for path: String in _sounds:
		while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await tree.process_frame
		_sounds[path] = ResourceLoader.load_threaded_get(path)
	_reading = false

static func heard(tree: SceneTree) -> void:
	while _reading:
		await tree.process_frame

static func _skinned(rig: Skeleton3D, mesh: Mesh, skin: Skin, material: Material, fade: float) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.skin = skin
	node.material_override = material
	node.transparency = fade
	rig.add_child(node)
	node.skeleton = NodePath("..")

## One stain, one puddle, one string and one mist, so the first hit finds its pipelines and shapes ready.
static func _blood(stage: Node3D) -> void:
	var liquid := preload("res://game/fx/gore/blood_liquid.gd").new()
	stage.add_child(liquid)
	liquid.configure(12)
	liquid.splash(Vector3(0, 0, 1), Vector3.UP, 0.8)
	liquid.pool(Vector3(0.5, 0, 1), Vector3.UP, 0.3)
	liquid.mist(Vector3(-0.5, 1.2, 1), Vector3.UP, 1.0)
	liquid._drop(Vector3(0, 1.6, 1), Vector3.UP, {"at": Vector3.ZERO, "normal": Vector3.UP}, 0.05, 0.4, 0.5)
	_plain(stage, BoxMesh.new(), null, 0.0)

static func _plain(stage: Node3D, mesh: Mesh, material: Material, fade: float) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.transparency = fade
	stage.add_child(node)

## The case builds its shared mesh and material in _ready. Switched off, so it can neither be collected nor counted.
static func _case(stage: Node3D) -> void:
	var drop := AmmoDrop.new()
	drop.process_mode = Node.PROCESS_MODE_DISABLED
	stage.add_child(drop)
	drop.remove_from_group(&"ammo_drop")
	drop.position = Vector3(0, 0, 0.6)
	_plain(stage, AmmoDrop._case_mesh, AmmoDrop._finish, 0.4)

## Tracer, muzzle flash, sparks, dust, aiming light and laser of the enemies, electric arc and grenade, all without sound.
static func _enemy_fire(stage: Node3D) -> void:
	EnemyFx.tracer(stage, Vector3(-1.5, 1.2, 0.5), Vector3(1.5, 1.2, 0.5))
	EnemyFx.muzzle_flash(stage, Vector3(0, 1.4, 0.5))
	for hot in [true, false]:
		EnemyFx.burst(stage, Vector3(0, 1, 0.5), Vector3.UP, Color.WHITE, 4, 0.2, 1.0, 0.5, hot)
	for sign_: MeshInstance3D in [EnemyFx.make_glint(stage), EnemyFx.make_laser(stage)]:
		sign_.visible = true
		sign_.position = Vector3(0, 1.0, 0.5)
	ArcBolt.strike(stage, Vector3(-0.5, 1.3, 0.5), Vector3(0.5, 1.3, 0.5))
	# Meshes only: attaching the real grenade would play its throwing sound.
	var shell := preload("res://game/fx/grenade_visual.gd")
	shell._build_meshes()
	for mesh: Mesh in [shell._case_mesh, shell._lamp_mesh, shell._wake_mesh]:
		_plain(stage, mesh, null, 0.0)
