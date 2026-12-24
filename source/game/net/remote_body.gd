extends Node3D
## Presentation only. Never register an allied player as an enemy or aim target.

const PartnerLook := preload("res://game/net/partner_look.gd")
const SPECIAL := {
	&"pistol": preload("res://assets/models/oms_pistol/pistol.glb"),
	&"kiln_arc": preload("res://assets/models/oms_kiln/kiln_arc.glb"),
	&"kiln_scatter": preload("res://assets/models/oms_kiln/kiln_scatter.glb"),
}
const SHORT := [&"revolver", &"pistol"]   ## held with both hands on the grip
const SIDEARM := "res://assets/models/weapons/revolver.glb"
const Cards := preload("res://game/net/player_card_data.gd")
const PartnerTag := preload("res://game/ui/partner_tag.gd")
const RISE_SECONDS := 1.2      ## the revived player can already run, so his body must not lie around
var _card := {}
var _health := -1
var _health_max := 100
var _uniform: ShaderMaterial

var accent: Color
var number := 1                 ## network id, picks the outfit
var fallen := false            ## lies on the floor until he is back up
var velocity := Vector3.ZERO
var pitch := 0.0
var crouched := false
var stepping := false
var tumble := false            ## thrown through the air: flail, no aiming, weapon hidden
var clock := 1.0               ## this body's own time factor
var _stride := 0.0
var _load := -1.0              ## s into the reload the host reported, < 0 = none
var _load_len := 1.0
var _load_box := true          ## magazine, otherwise single rounds
var _load_w := 0.0             ## 0..1 gun lowered and tipped for loading
var _piece := MeshInstance3D.new()   ## magazine or shell in the free hand
var _previous := Vector3.ZERO
var _anim := EnemyAnim.new()
var _look := EnemyLook.new()
var _sk: Skeleton3D
var _knuckle: int
var _head: int
var _gun: Node3D
var _weapon_id := &"revolver"
var _weapon_frame := Basis.IDENTITY
var _state := &"combat"
var _model: Node3D
var _stand := Transform3D.IDENTITY
var _hips: int
var _floor := 0.0              ## 0 standing, 1 lying
var _rise := 0.0               ## s left of getting up
var _lying_yaw := 0.0
var _drop := Transform3D.IDENTITY

func _ready() -> void:
	var look: Dictionary = PartnerLook.of(number)
	var path: String = look.model
	var model := (load(path) as PackedScene).instantiate() as Node3D
	add_child(model)
	_model = model
	_stand = model.transform
	_sk = model.find_child("Skeleton3D", true, false) as Skeleton3D
	var mesh := model.find_child("Mercenary", true, false) as MeshInstance3D
	_uniform = PartnerLook.dress(mesh, look, accent)
	var source := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var hips := NodePath(str(model.get_path_to(_sk)) + ":" + EnemyRig.P + "Hips")
	var library := EnemyAnim.library_for(path, source, hips)
	source.free()
	_anim.build(model, _sk, library, 1.0)
	if library.has_animation(&"crouch_walk"):
		var blend := _anim.tree.tree_root as AnimationNodeBlendTree
		(blend.get_node(&"CoverAnim") as AnimationNodeAnimation).animation = &"crouch_walk"
	_look.setup(_sk, self)
	_knuckle = _sk.find_bone(EnemyRig.P + "RightHandMiddle1")
	_head = _sk.find_bone(EnemyRig.P + "Head")
	_hips = _sk.find_bone(EnemyRig.P + "Hips")
	_gun = (load(SIDEARM) as PackedScene).instantiate() as Node3D
	add_child(_gun)
	var box := BoxMesh.new()
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color("23292f")
	dark.roughness = 0.85
	box.material = dark
	_piece.mesh = box
	_piece.visible = false
	add_child(_piece)
	if not _card.is_empty():
		_refresh_card()
	_process(0.0)

## Called every frame by the online modes: `left` s until the gun is loaded (0 = not loading).
func show_reload(left: float, seconds: float, box: bool) -> void:
	_load = clampf(seconds - left, 0.0, seconds) if left > 0.0 else -1.0
	_load_len = maxf(seconds, 0.1)
	_load_box = box

## Free hand of a reload in the space of this body: gun -> belt -> gun with the new magazine -> receiver -> fore-end, or one trip per round.
func _loading_hand(gun_frame: Transform3D) -> Vector3:
	var short := _weapon_id in SHORT
	var well := global_transform.affine_inverse() * (gun_frame * (Vector3(0.0, -0.075, 0.01) if short else Vector3(-0.015, -0.07, -0.14)))
	var top := global_transform.affine_inverse() * (gun_frame * (Vector3(0.0, 0.07, 0.03) if short else Vector3(-0.04, 0.09, -0.12)))
	var rest := global_transform.affine_inverse() * (gun_frame * (Vector3(-0.03, -0.03, 0.0) if short else Vector3(0.0, 0.03, -0.30)))
	var belt := Vector3(-0.20, 0.62 if crouched else 0.96, -0.14)
	var u := _load / _load_len
	if not _load_box:
		if u > 0.82:
			return well.lerp(rest, smoothstep(0.82, 0.98, u))
		var trips := maxf(1.0, roundf(_load_len * 0.82 / 0.45))
		var swing := fposmod(u / 0.82 * trips, 1.0)
		_piece.visible = swing > 0.5
		return well.lerp(belt, sin(PI * swing) * 0.85)
	_piece.visible = (u > 0.15 and u < 0.33) or (u > 0.42 and u < 0.59)
	var keys := [[0.0, rest], [0.13, well], [0.34, belt], [0.42, belt], [0.57, well], [0.63, well], [0.78, top], [0.86, top + global_basis.inverse() * gun_frame.basis.z * 0.05], [1.0, rest]]
	for i in range(1, keys.size()):
		if u <= keys[i][0]:
			return (keys[i - 1][1] as Vector3).lerp(keys[i][1], smoothstep(keys[i - 1][0], keys[i][0], u))
	return rest

func apply_card(data: Dictionary) -> void:
	_card = Cards.sanitize(data)
	_refresh_card()

## Where shots leave, in the hand that is shown.
func muzzle_point() -> Vector3:
	if _gun == null or _sk == null:
		return global_position + Vector3.UP * 1.4
	return _gun.global_position - _weapon_frame.orthonormalized().z * 0.55

func set_partner_health(hp: int) -> void:
	var value := clampi(hp, 0, 200)
	var tag := PartnerTag.of(self)
	if _health == value or tag == null:
		return
	_health = value
	_health_max = maxi(_health_max, value)
	tag.set_health(value, _health_max)

func _refresh_card() -> void:
	accent = Color(_card.accent)
	if _uniform != null:
		PartnerLook.tint(_uniform, accent)
	var tag := PartnerTag.of(self)
	if tag != null:
		tag.setup(_card.name, accent, _card.badge)

## Head joint between physics ticks, also while he crouches or kneels.
func head_position() -> Vector3:
	var at := get_global_transform_interpolated()
	if _sk == null:
		return at * Vector3(0, 1.6, 0)
	return at * to_local(_sk.to_global(_sk.get_bone_global_pose(_head).origin))

## Shows the gun his PC reported.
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
	if fallen or _floor > 0.0 or _rise > 0.0:
		_piece.visible = false
		_look.brace = Vector3.ZERO
		_lie(dt)
		return
	var motion := global_basis.inverse() * velocity
	motion.y = 0.0
	var moving := motion.length_squared() > 0.12
	dt *= clock
	if _gun.visible == tumble:
		_gun.visible = not tumble
	if tumble:
		_piece.visible = false
		_look.brace = Vector3.ZERO
		if _state != &"fall":
			_anim.to_state(&"fall")
			_state = &"fall"
		_anim.advance(dt)
		return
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
	var loading := _load >= 0.0
	_load_w = move_toward(_load_w, 1.0 if loading and _load < _load_len - 0.12 else 0.0, dt * 6.0)
	var dip := smoothstep(0.0, 1.0, _load_w)
	elevation = lerpf(elevation, 0.10, dip)
	var frame := global_basis * Basis(Vector3.RIGHT, elevation) * Basis(Vector3.BACK, -0.45 * dip)
	_piece.visible = false
	_look.brace = _loading_hand(Transform3D(_weapon_frame, _gun.global_position)) if loading else Vector3.ZERO
	if _piece.visible:
		(_piece.mesh as BoxMesh).size = Vector3(0.028, 0.13, 0.055) if _load_box else Vector3(0.02, 0.02, 0.06)
		_piece.global_transform = Transform3D(_weapon_frame.orthonormalized(), to_global(_look.brace) + _weapon_frame.y * (0.02 if _load_box else 0.0))
	if _weapon_id in SHORT:
		_look.fit_grip(frame, 0.46, 0.048, aim, false)
	else:
		var rig := &"ar" if _weapon_id == &"kiln_arc" else (&"pump" if _weapon_id == &"kiln_scatter" else _weapon_id)
		_look.fit_grip(frame, EnemySkin.STOCK_REACH[rig], EnemySkin.SUPPORT_REACH[rig], aim, false)
	_weapon_frame = frame
	_pose_weapon()

## Falls with the real clip, stays down, gets up again. The hips are held over the network position, so the revive
## marker, the reach and the body agree, and the view of the lying player does not spin his body.
func _lie(dt: float) -> void:
	if fallen and _state != &"down":
		_state = &"down"
		_rise = 0.0
		_lying_yaw = global_rotation.y
		_drop = _gun.global_transform
		_anim.play_death(&"death_back")
	elif not fallen and _state == &"down":
		_state = &"rise"
		_rise = RISE_SECONDS
		_anim.tree.set("parameters/GetupBackScale/scale", maxf(1.0, _anim.length_of(&"getup_back") / RISE_SECONDS))
		_anim.to_state(&"getup_back")
	_floor = move_toward(_floor, 1.0 if fallen else 0.0, dt * (1.6 if fallen else 2.4))
	if not fallen:
		_rise -= dt
		if _rise <= 0.0 and _floor <= 0.0:
			_model.transform = _stand
			_state = &""   # the next step picks the stance
			return
	_anim.advance(dt)
	var k := smoothstep(0.0, 1.0, _floor)
	_model.rotation.y = _stand.basis.get_euler().y + wrapf(_lying_yaw - global_rotation.y, -PI, PI) * k
	_model.position = _stand.origin
	var hips := to_local(_sk.to_global(_sk.get_bone_global_pose(_hips).origin))
	_model.position -= Vector3(hips.x, 0.0, hips.z) * k
	# The gun slips out of the hand and stays flat beside it.
	var hand := _sk.to_global(_sk.get_bone_global_pose(_knuckle).origin)
	var flat := Basis(Vector3.UP, _lying_yaw + 0.7) * Basis(Vector3.BACK, PI * 0.5)
	var rest := Transform3D(flat, Vector3(hand.x, global_position.y + 0.045, hand.z) + Basis(Vector3.UP, _lying_yaw) * Vector3(0.16, 0.0, -0.05))
	var held := _drop if fallen else Transform3D(global_basis, hand)
	_gun.global_transform = held.interpolate_with(rest, k)

func _pose_weapon() -> void:
	var frame := _weapon_frame
	var right := _sk.to_global(_sk.get_bone_global_pose(_knuckle).origin)
	if _weapon_id in SHORT:
		# The pistol is lower and shorter than the revolver: without the lift both gloves cover it.
		var lift := frame.y * 0.042 - frame.z * 0.02 if _weapon_id == &"pistol" else Vector3.ZERO
		_gun.global_transform = Transform3D(frame.scaled(Vector3.ONE * (1.0 if _weapon_id == &"pistol" else 0.9)), right - frame.x * 0.021 + lift)
	else:
		_gun.global_transform = Transform3D(frame, right - frame.y * 0.04)
