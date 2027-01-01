class_name EnemyKit
extends RefCounted
## The expensive half of an enemy, built once and used again: model, hit zones, ragdoll and the animation tree of the gunmen.
## The Rifleman around it is new every time, so brain, wounds, targets and ids always start clean. What a life leaves on the
## body is undone in give(): nodes that were added are freed, every stored property and group goes back to its value from the
## day the body was built, the visible mesh is replaced by an untouched copy. tests/qa_enemy_kit.gd compares a used body with a new one.
## A keeper node in the running scene owns the spare bodies and builds new ones in small steps. Without it nothing is kept.

const SPARE := 3                  ## bodies kept ready of every model in use

## Lives in the running scene and dies with it.
class Keeper extends Node:
	var spare := {}               ## model path -> Array of kits
	var want := {}                ## model path -> how many to have ready or in use
	var used := {}                ## model path -> bodies out in the world
	var protos := {}              ## model path -> untouched mesh node
	var half: EnemyKit
	var worst_step := 0.0         ## ms, slowest build step (QA)
	var built := 0
	var reused := 0
	var entered := false          ## a keeper is added deferred, bodies may come back before that

	func attach_to(scene: WeakRef) -> void:
		var parent := scene.get_ref() as Node
		if parent == null or not parent.is_inside_tree() or parent.is_queued_for_deletion():
			queue_free()
			return
		parent.add_child(self)

	func _enter_tree() -> void:
		entered = true

	func _process(_dt: float) -> void:
		if half == null:
			for path: String in want:
				if (spare.get(path, []) as Array).size() + int(used.get(path, 0)) < int(want[path]):
					EnemyModelPool.warm(path)
					EnemyModelPool.top_up()
					var made := EnemyModelPool.take(path)
					if made != null:
						half = EnemyKit.new()
						half.path = path
						half.model = made
						built += 1
						return
			set_process(want.keys().any(func(p: String) -> bool:
				return (spare.get(p, []) as Array).size() + int(used.get(p, 0)) < int(want[p])))
			return
		var t0 := Time.get_ticks_usec()
		if half.build_step(self):
			_shelve(half)
			half = null
		worst_step = maxf(worst_step, (Time.get_ticks_usec() - t0) / 1000.0)

	func _shelve(kit: EnemyKit) -> void:
		if not spare.has(kit.path):
			spare[kit.path] = []
		(spare[kit.path] as Array).append(kit)

	func _notification(what: int) -> void:
		if what != NOTIFICATION_PREDELETE:
			return
		if EnemyKit._keeper == self:
			EnemyKit._keeper = null
		for path: String in spare:
			for kit: EnemyKit in spare[path]:
				kit.model.free()
		if half != null and is_instance_valid(half.model):
			half.model.free()
		for path: String in protos:
			protos[path].free()
		EnemyModelPool.shutdown()

static var _keeper: Keeper
static var _names := {}           ## rig component type or model + node path -> stored property names

var path := ""
var model: Node3D
var skeleton: Skeleton3D
var mesh: MeshInstance3D
var hitboxes: Array[Hitbox] = []
var sim: PhysicalBoneSimulator3D
var anim: EnemyAnim               ## for gunmen. The infected bring their own.
var _lib: AnimationLibrary
var _step := 0
var _nodes: Array[Node] = []      ## everything that belongs to the body
var _state: Array = []            ## per node: [property names, values, groups]

## Have `count` bodies of this model ready or in use. They are built step by step while the game runs.
static func prepare(near: Node, model_path: String, count: int) -> void:
	var k := _keep(near)
	k.want[model_path] = maxi(count, int(k.want.get(model_path, 0)))
	k.set_process(true)

## Everything a zombie match needs, called once while it loads.
static func prepare_infected(near: Node, count: int) -> void:
	var paths := {}
	for cfg: EnemyConfig in Rifleman.INFECTED.values():
		paths[cfg.model_path] = maxi(int(paths.get(cfg.model_path, 0)), count if cfg.role != &"infected_elite" else 2)
	for model_path: String in paths:
		prepare(near, model_path, paths[model_path])
	# The heads are fitted to a rig that hangs under an actor in the scene, as it will in the fight. Outside the scene
	# global transforms are not available: Godot reports an error and returns the identity.
	var kit := take(near, (Rifleman.INFECTED[&"infected"] as EnemyConfig).model_path)
	var actor := CharacterBody3D.new()
	actor.collision_layer = 0
	actor.collision_mask = 0
	near.add_child(actor)
	actor.add_child(kit.model)
	preload("res://game/enemies/infected_skin.gd").prepare(kit.skeleton, kit.path)
	kit.give()
	actor.free()            # nobody kept the body: it goes with it

static func take(near: Node, model_path: String) -> EnemyKit:
	var k := _keep(near)
	var list: Array = k.spare.get(model_path, [])
	var kit: EnemyKit = list.pop_back() if not list.is_empty() else null
	if kit == null and k.half != null and k.half.path == model_path:
		kit = k.half
		k.half = null
	if kit == null:
		kit = EnemyKit.new()
		kit.path = model_path
		k.built += 1
	else:
		k.reused += 1
	while not kit.build_step(k):
		pass
	k.used[model_path] = int(k.used.get(model_path, 0)) + 1
	k.want[model_path] = maxi(int(k.want.get(model_path, 0)), mini(SPARE + int(k.used[model_path]), 40))
	k.set_process(true)
	return kit

static func _keep(near: Node) -> Keeper:
	if _keeper != null and is_instance_valid(_keeper):
		return _keeper
	_keeper = Keeper.new()
	_keeper.name = "EnemyKits"
	var top := near
	while top.get_parent() != null and top.get_parent() != near.get_tree().root:
		top = top.get_parent()
	# A short-lived scene can disappear before the deferred call is dispatched.
	_keeper.attach_to.call_deferred(weakref(top))
	return _keeper

## One part of the build, the slow ones on their own. True = finished.
func build_step(k: Keeper) -> bool:
	match _step:
		0:
			if model == null:
				model = EnemyModelPool.take(path) as Node3D
			if model == null:
				model = (load(path) as PackedScene).instantiate() as Node3D
			model.name = "Model"
			skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D
			mesh = model.find_child("Mercenary", true, false) as MeshInstance3D
			var source := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
			_lib = EnemyAnim.library_for(path, source, NodePath(str(model.get_path_to(skeleton)) + ":" + EnemyRig.P + "Hips"))
			source.free()
			if not k.protos.has(path):
				k.protos[path] = mesh.duplicate(0)
		1:
			hitboxes = EnemyRig.build_hitboxes(skeleton, null)
		2:
			sim = EnemyRig.build_ragdoll(skeleton, null)
			for pb in EnemyRig.bones_of(sim):
				pb.collision_layer = 0
				pb.collision_mask = 0
		3:
			_remember()
		_:
			return true
	_step += 1
	return _step > 3

## The tree of the gunmen, kept with the body.
func gun_anim(getup_speed: float) -> EnemyAnim:
	if anim == null:
		anim = EnemyAnim.new()
		anim.build(model, skeleton, _lib, getup_speed)
		_nodes.append(anim.tree)
		_state.append(_snapshot(anim.tree))
	anim.tree.active = true
	anim.tree.set("parameters/GetupBackScale/scale", getup_speed)
	anim.tree.set("parameters/GetupFrontScale/scale", getup_speed)
	return anim

func library() -> AnimationLibrary:
	return _lib

func _remember() -> void:
	_nodes.assign([model] + model.find_children("*", "", true, false))
	_nodes.erase(mesh)
	for node in _nodes:
		_state.append(_snapshot(node))

func _snapshot(node: Node) -> Array:
	# EnemyRig builds the same unscripted parts for each limb. Reuse only
	# their field names. Every limb still needs its own values and groups.
	var key: String
	if node is Hitbox and node.get_script() == Hitbox:
		key = "Hitbox"
	elif node.get_script() == null and (node is CollisionShape3D or node is BoneAttachment3D or
			(node is PhysicalBone3D and node.joint_type == PhysicalBone3D.JOINT_TYPE_NONE)):
		key = node.get_class()
	else:
		key = "%s|%s" % [path, model.get_path_to(node)]
	if not _names.has(key):
		var follows := node is BoneAttachment3D or node is PhysicalBone3D      # placed by the skeleton
		var names: Array[StringName] = []
		for p in node.get_property_list():
			var kept := bool(int(p.usage) & PROPERTY_USAGE_STORAGE) or (node is AnimationTree and String(p.name).begins_with("parameters/"))
			if not kept or p.name in ["script", "owner", "bone_idx"] or String(p.name).begins_with("metadata/"):
				continue
			if follows and p.name in ["transform", "position", "rotation", "scale", "quaternion", "basis"]:
				continue
			names.append(p.name)
		_names[key] = names
	var fields: Array[StringName] = _names[key]
	var values := []
	values.resize(fields.size())
	for i in fields.size():
		values[i] = node.get(fields[i])
	return [fields, values, node.get_groups()]

## Take the body back from an enemy that is about to be freed. This is the one reset: it takes a body in any state,
## also in the middle of a ragdoll, with lost limbs or pinned to a wall, and leaves it like a new one.
## False = nobody keeps it, it dies with the enemy.
func give() -> bool:
	var k := _keeper
	if k == null or not is_instance_valid(k) or not is_instance_valid(model):
		return false
	k.used[path] = maxi(0, int(k.used.get(path, 0)) - 1)
	if k.is_queued_for_deletion() or (k.entered and not k.is_inside_tree()) or (k.spare.get(path, []) as Array).size() >= 40:
		return false
	sim.physical_bones_stop_simulation()
	for pb in EnemyRig.bones_of(sim):
		for other in pb.get_collision_exceptions():
			pb.remove_collision_exception_with(other)
	if model.get_parent() != null:
		model.get_parent().remove_child(model)
	_clean(k)
	k._shelve(self)
	return true

func _clean(k: Keeper) -> void:
	var own := {}
	for node in _nodes:
		own[node] = true
	var place := mesh.get_parent()
	var at := mesh.get_index()
	for node in model.find_children("*", "", true, false):
		if is_instance_valid(node) and not own.has(node):
			node.free()                        # includes the worn mesh with everything written on it
	mesh = (k.protos[path] as Node).duplicate(0) as MeshInstance3D
	place.add_child(mesh)
	place.move_child(mesh, mini(at, place.get_child_count() - 1))
	for i in _nodes.size():
		var node := _nodes[i]
		var kept: Array = _state[i]
		var names: Array = kept[0]
		var values: Array = kept[1]
		for n in names.size():
			if node.get(names[n]) != values[n]:
				node.set(names[n], values[n])
		for m in node.get_meta_list():
			node.remove_meta(m)
		for g in node.get_groups():
			if not (kept[2] as Array).has(g):
				node.remove_from_group(g)
		for g: StringName in kept[2]:
			if not node.is_in_group(g):
				node.add_to_group(g)
	for hb in hitboxes:
		hb.damageable = null
	if anim != null:
		anim.reset()
