extends Node3D
## Presentation only. Never register an allied player as an enemy or aim target.

const MODEL := "res://assets/characters/mercenary.glb"
const SPECIAL := {
	&"pistol": preload("res://assets/models/oms_pistol/pistol.glb"),
	&"kiln_arc": preload("res://assets/models/oms_kiln/kiln_arc.glb"),
	&"kiln_scatter": preload("res://assets/models/oms_kiln/kiln_scatter.glb"),
}
const SIDEARM := "res://assets/models/weapons/revolver.glb"
const Cards := preload("res://game/net/player_card_data.gd")
var _card := {}
var _health := -1
var _details: Label3D
var _uniform: ShaderMaterial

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
var _weapon_id := &"revolver"
var _weapon_frame := Basis.IDENTITY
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
	_uniform = kit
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
	if not _card.is_empty():
		_refresh_card()
	_process(0.0)

func apply_card(data: Dictionary) -> void:
	_card = Cards.sanitize(data)
	_refresh_card()

func set_partner_health(hp: int) -> void:
	var value := clampi(hp, 0, 100)
	if _health == value or get_meta(&"duel_tag", false):
		return
	_health = value
	_refresh_card()

func _refresh_card() -> void:
	var tag := get_node_or_null("NameTag") as Label3D
	if tag == null:
		return
	if _details == null:
		_details = Label3D.new()
		_details.name = "CardDetail"
		_details.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_details.font = UiStyle.hud_font()
		_details.font_size = 34
		_details.pixel_size = 0.005
		_details.outline_size = 9
		_details.visibility_range_end = tag.visibility_range_end
		_details.visibility_range_end_margin = tag.visibility_range_end_margin
		tag.add_child(_details)
		_details.position.y = 0.30
		tag.pixel_size = 0.0065
	var lines := PackedStringArray()
	if not _card.is_empty():
		tag.text = _card.name
		accent = Color(_card.accent)
		lines.append(_card.badge)
		lines.append(_card.callsign)
		if _uniform != null:
			_uniform.set_shader_parameter("c_accent", accent)
			_uniform.set_shader_parameter("c_top", Color("8ba3ab").lerp(accent, 0.35))
	if _health >= 0 and not get_meta(&"duel_tag", false):
		lines.append("%d HP" % _health if _health > 0 else "DOWN")
	_details.text = "   ·   ".join(lines)
	_details.modulate = Color("ff9966") if _health == 0 else accent

## Host and guest both use the same presentation body. Only confirmed
## equipment changes swap the mesh, never predicted pickup input.
func equip_coop(id: StringName) -> void:
	if id == _weapon_id or (not SPECIAL.has(id) and not EnemySkin.GUNS.has(id)):
		return
	_weapon_id = id
	_gun.hide()
	_gun.queue_free()
	if SPECIAL.has(id):
		_gun = (SPECIAL[id] as PackedScene).instantiate() as Node3D
	else:
		_gun = EnemySkin.gun(id) if id != &"revolver" else (load(SIDEARM) as PackedScene).instantiate() as Node3D
	add_child(_gun)
	_pose_weapon()
	_gun.reset_physics_interpolation()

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
	if _weapon_id in [&"revolver", &"pistol"]:
		_look.fit_grip(frame, 0.46, 0.048, aim, false)
	else:
		var rig := &"ar" if _weapon_id == &"kiln_arc" else (&"pump" if _weapon_id == &"kiln_scatter" else _weapon_id)
		_look.fit_grip(frame, EnemySkin.STOCK_REACH[rig], EnemySkin.SUPPORT_REACH[rig], aim, false)
	_weapon_frame = frame
	_pose_weapon()

func _pose_weapon() -> void:
	var frame := _weapon_frame
	var right := _sk.to_global(_sk.get_bone_global_pose(_knuckle).origin)
	if _weapon_id in [&"revolver", &"pistol"]:
		_gun.global_transform = Transform3D(frame.scaled(Vector3.ONE * 0.9), right - frame.x * 0.021)
	else:
		_gun.global_transform = Transform3D(frame, right - frame.y * 0.04)
