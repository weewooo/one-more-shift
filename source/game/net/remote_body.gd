extends Node3D
## Presentation only. Never register an allied player as an enemy or aim target.

const MODEL := "res://assets/characters/mercenary.glb"
const SIDEARM := "res://assets/models/weapons/revolver.glb"

var accent: Color
var velocity := Vector3.ZERO
var pitch := 0.0
var crouched := false
var stepping := false
var _stride := 0.0
var _previous := Vector3.ZERO
var _anim := EnemyAnim.new()
var _look := EnemyLook.new()
var _sk: Skeleton3D
var _knuckle: int
var _gun: Node3D
var _state := &"combat"

func _ready() -> void:
	var model := (load(MODEL) as PackedScene).instantiate() as Node3D
	add_child(model)
	_sk = model.find_child("Skeleton3D", true, false) as Skeleton3D
	var mesh := model.find_child("Mercenary", true, false) as MeshInstance3D
	EnemySkin.apply(mesh, MODEL, &"flanker", false)
	# EnemySkin caches role materials. Never recolour the live enemies.
	var kit := mesh.material_override.duplicate() as ShaderMaterial
	kit.set_shader_parameter("c_accent", accent)
	kit.set_shader_parameter("c_top", Color("8ba3ab").lerp(accent, 0.35))
	kit.set_shader_parameter("band", Vector2(0.26, 0.48))
	mesh.material_override = kit
	var source := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var hips := NodePath(str(model.get_path_to(_sk)) + ":" + EnemyRig.P + "Hips")
	var library := EnemyAnim.library_for(MODEL, source, hips)
	source.free()
	_anim.build(model, _sk, library, 1.0)
	if library.has_animation(&"crouch_walk"):
		var blend := _anim.tree.tree_root as AnimationNodeBlendTree
		(blend.get_node(&"CoverAnim") as AnimationNodeAnimation).animation = &"crouch_walk"
	_look.setup(_sk, self)
	_knuckle = _sk.find_bone(EnemyRig.P + "RightHandMiddle1")
	_gun = (load(SIDEARM) as PackedScene).instantiate() as Node3D
	add_child(_gun)
	_process(0.0)

func _physics_process(_dt: float) -> void:
	var tag := get_node_or_null("NameTag") as Label3D
	if tag == null or not is_visible_in_tree():
		return
	tag.position.y = 1.48 if crouched else 2.12
	if not get_meta(&"duel_tag", false):
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		tag.visible = false
		return
	var head := global_position + Vector3.UP * (1.05 if crouched else 1.6)
	var sight := PhysicsRayQueryParameters3D.create(camera.global_position, head, 1)
	tag.visible = get_world_3d().direct_space_state.intersect_ray(sight).is_empty()

func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	# Travel, not elapsed time, drives footfalls when packets stall.
	var travel := Vector2(global_position.x - _previous.x, global_position.z - _previous.z).length()
	_previous = global_position
	if stepping and travel < 1.0 and velocity.length_squared() > 0.5:
		_stride += travel
		if _stride >= clampf(velocity.length() * 0.29, 1.35, 2.45):
			_stride = 0.0
			Sfx.play_at(self, global_position + Vector3.UP * 0.15, &"enemy_step", &"", 0.05, -11.0 if crouched else -5.0)
	else:
		_stride = 0.0
	var motion := global_basis.inverse() * velocity
	motion.y = 0.0
	var moving := motion.length_squared() > 0.12
	var target := &"combat"
	if crouched:
		target = &"cover" if moving else &"kneel"
	if target != _state:
		_anim.to_state(target)
		_state = target
	var aim := _anim.set_locomotion(motion, motion.length_squared() < 36.0, dt)
	_anim.advance(dt)
	_look.track(dt, 0.0, pitch, true)
	_look.step(dt)
	_look.apply()
	var elevation := clampf(pitch, -1.05, 1.05) - (1.0 - aim) * 0.45
	var frame := global_basis * Basis(Vector3.RIGHT, elevation)
	_look.fit_grip(frame, 0.46, 0.048, aim, false)
	var right := _sk.to_global(_sk.get_bone_global_pose(_knuckle).origin)
	_gun.global_transform = Transform3D(frame.scaled(Vector3.ONE * 0.9), right - frame.x * 0.021)
