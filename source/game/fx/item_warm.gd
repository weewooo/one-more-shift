extends RefCounted
## Everything that appears for the first time in the middle of a match, put on the warm-up stage once: pick-ups, perks, guns in
## the hand and on the floor, grenade, fire, shock ring, the Tyrant. The first Zombie drop used to stop the picture for 1.4 s.
## A new effect belongs here: add its node or [mesh, material] in extras(). Proof: tests/qa_first_times.tscn with a cold cache.

const Pickup := preload("res://game/modes/survival_perk.gd")
const Rules := preload("res://game/modes/survival_rules.gd")
const Shock := preload("res://game/modes/survival_shock.gd")
const Burn := preload("res://game/world/hazards/burn_response.gd")
const ThrowCue := preload("res://game/player/throw_cue.gd")
const GunEdges := preload("res://game/enemies/gun_edges.gd")
const Mods := preload("res://game/weapons/attachment_catalog.gd")
const Conduction := preload("res://game/fx/electric_execution.gd")
const Bolt := preload("res://game/fx/spark_bolt.gd")
const Flames := preload("res://game/fx/body_flames.gd")
const InfectedSkin := preload("res://game/enemies/infected_skin.gd")
static var _held := {}                 ## path -> scene. Kept, or the next first time would read the file again

## Places for materials of other parts of the game: static functions that return an Array of [Mesh, Material] or Material.
## Blood is not here: CombatWarm._blood draws it as the MultiMeshes it needs.
static func extras() -> Array[Callable]:
	return []

## `slice` ends the frame when the warm-up has used up its share of it.
static func fill_zombie(stage: Node3D, slice: Callable) -> void:
	for option: Dictionary in [] + Rules.DROPS + [{"id": &"max_ammo", "name": "", "kind": "ammo"}] + Pickup.COLORS.keys().map(
			func(kind: String) -> Dictionary: return {"id": &"", "name": kind, "kind": kind}):
		var item := Pickup.new()
		item.option = option
		_still(stage, item)
		await slice.call()
		if not is_instance_valid(stage):
			return
	_shock(stage)
	_tyrant(stage)

## What every mode has.
static func fill(stage: Node3D, slice: Callable) -> void:
	_still(stage, HealthDrop.new()).remove_from_group(&"health_drop")
	_flames(stage)
	_mesh(stage, Conduction.sample(), null)
	stage.add_child(EnemySkin.shield())
	stage.add_child(ThrowCue.ring())
	var marker := HookMarker.new()
	stage.add_child(marker)
	marker.position = Vector3(0, 1, 0.5)
	marker.visible = true
	var words := ThrowCue.label()
	words.text = "KICK"
	stage.add_child(words)
	for hot: bool in [false, true]:
		var puff := CPUParticles3D.new()       # dust and sparks where a bullet lands
		puff.mesh = EnemyFx._billboard(hot)
		puff.amount = 4
		stage.add_child(puff)
	await slice.call()
	await _maimed(stage.get_tree())
	if not is_instance_valid(stage):
		return
	await _guns(stage, slice)
	if not is_instance_valid(stage):
		return
	await _fittings(stage, slice)
	if not is_instance_valid(stage):
		return
	for source in extras():
		for row: Variant in source.call():
			var pair: Array = row if row is Array else [null, row]
			_mesh(stage, pair[0] if pair[0] != null else BoxMesh.new(), pair[1])

## On the stage, but not alive: no timer, no sound, nothing to collect.
static func _still(stage: Node3D, n: Node3D) -> Node3D:
	n.process_mode = Node.PROCESS_MODE_DISABLED
	stage.add_child(n)
	n.position = Vector3(0, 0.4, 0)
	return n

static func _mesh(home: Node, mesh: Mesh, material: Material, overlay: Material = null) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = material
	n.material_overlay = overlay
	home.add_child(n)
	return n

static func _flames(stage: Node3D) -> void:
	FlamePuff.burst(stage, Vector3(0, 1, 0.5), Vector3.UP)
	_mesh(stage, BoxMesh.new(), null, Burn.soot())
	_mesh(stage, BoxMesh.new(), null, LashFeel.edge())       # whoever hangs on the hook
	# The bolt itself lives a quarter of a second, too short for the stage: its material on something that stays.
	ArcBolt.strike(stage, Vector3(-0.5, 1.3, 0.5), Vector3(0.5, 1.3, 0.5))
	_mesh(stage, BoxMesh.new(), ArcBolt._mat)
	_mesh(stage, Conduction.sample(), Bolt.paint())          # Rivet Arc
	var fire := MultiMeshInstance3D.new()                    # Furnace 8
	fire.multimesh = Flames.sheet(1)
	fire.multimesh.set_instance_transform(0, Transform3D(Basis.IDENTITY, Vector3(0, 0.6, 0.5)))
	fire.multimesh.set_instance_custom_data(0, Color(0, 1, 0, 0))
	stage.add_child(fire)

static func _shock(stage: Node3D) -> void:
	var ring := Shock.new()
	ring.process_mode = Node.PROCESS_MODE_DISABLED
	stage.add_child(ring)
	ring.setup(null, null)
	ring.visible = true

static func _gun_paths() -> Dictionary:
	var out := {}
	for id: StringName in RevolverView.MODELS:
		out[id] = RevolverView.MODELS[id]["path"]
	for id: StringName in RevolverView.KilnView.PATH:
		out[id] = RevolverView.KilnView.PATH[id]
	return out

## Every gun as it is held and as it lies on the floor. The files are read by worker threads.
static func _guns(stage: Node3D, slice: Callable) -> void:
	var tree := stage.get_tree()
	var paths := _gun_paths()
	for id: StringName in paths:
		if not _held.has(paths[id]):
			ResourceLoader.load_threaded_request(paths[id])
	for id: StringName in paths:
		var path: String = paths[id]
		if not _held.has(path):
			while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				await tree.process_frame
			_held[path] = ResourceLoader.load_threaded_get(path)
		if not is_instance_valid(stage):
			return
		var mats: Array[ShaderMaterial] = []
		var held := RevolverView.weapon_model(id)
		stage.add_child(held)
		held.position = Vector3(0, 1.0, 0.5)
		ViewMaterials.convert_tree(held, mats, {}, id == &"revolver", false)
		await slice.call()
		if not is_instance_valid(stage):
			return
		var lying := EnemySkin.gun(id)
		stage.add_child(lying)
		lying.position = Vector3(0, 0.6, 0.5)
		GunEdges.of(lying)
		await slice.call()
		if not is_instance_valid(stage):
			return

## The moves of a man who lost an arm or a leg. Reading them took 95 ms at the first one who aimed with one hand.
static func _maimed(tree: SceneTree) -> void:
	if not ResourceLoader.exists(InfectedMoves.PATH) or ResourceLoader.load_threaded_request(InfectedMoves.PATH) != OK:
		return
	while ResourceLoader.load_threaded_get_status(InfectedMoves.PATH) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await tree.process_frame
	var read := ResourceLoader.load_threaded_get(InfectedMoves.PATH)
	InfectedMoves.shared()             # finds what was just read and keeps it
	read = null

## What enemies may have fitted to their guns, every part once on every gun that takes it.
static func _fittings(stage: Node3D, slice: Callable) -> void:
	for id: StringName in Mods.WEAPONS:
		for part: String in Mods.IDS:
			var gun := EnemySkin.gun(id, [part])
			stage.add_child(gun)
			gun.position = Vector3(0, 0.6, 0.5)
			GunEdges.of(gun)
			await slice.call()
			if not is_instance_valid(stage):
				return

static func _tyrant(stage: Node3D) -> void:
	var model := (load("res://assets/characters/mercenary.glb") as PackedScene).instantiate() as Node3D
	stage.add_child(model)
	var rig := model.find_child("Skeleton3D", true, false) as Skeleton3D
	var body := model.find_child("Mercenary", true, false) as MeshInstance3D
	if rig == null or body == null:
		return
	var kind: String = InfectedSkin.TYRANTS[0]
	var bloody := FxQuality.gore() > 0.01
	for fade: float in [0.0, 0.4]:
		var n := _mesh(rig, InfectedSkin._kit("elite_" + kind, 0, bloody, true, rig).mesh, InfectedSkin.material(0, 0, bloody, kind), Burn.soot())
		n.skin = body.skin
		n.transparency = fade
		n.skeleton = NodePath("..")
	body.hide()
