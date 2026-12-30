extends RigidBody3D
## A firearm stays with its corpse. Taking it retires the body without invalidating the
## mesh references the corpse still uses for its fade. Knives remain ordinary props.
## Scarce ammo rules: the host decides who gets the rounds (claim_*), the PC of that player puts them into his guns (hand).

const Mods = preload("res://game/weapons/attachment_catalog.gd")
const Scarce := preload("res://game/combat/scarce_ammo.gd")
const DIFFICULTY := preload("res://game/settings/difficulty.gd")
const GROUP := &"weapon_drop"
const NET_CALLS: Array[StringName] = [&"claim_rounds", &"claim_gun", &"hand"]
const ASK_AGAIN := 400     ## ms before the same gun is asked for a second time

signal taken(who: Node)    ## host: it changed hands
signal handed              ## PC of the player who got it

var weapon: WeaponDef
var center := Vector3.ZERO
var rounds := 0            ## scarce ammo rules only: what is left inside
var display := false       ## a gun on offer (locker): walking over it never empties it
var gone := false          ## somebody carries it now
var allow := Callable()    ## host: may this player take it? (locker)
var _asked := -ASK_AGAIN
var _left := -1.0          ## s until an abandoned gun disappears, below 0 = its body still owns it

## `look` is the equipment seed of its owner: both PCs know it, so both see the same rounds.
func offer(id: StringName, local_center: Vector3, attachment_ids: Array = [], look := -1) -> void:
	if not Loadout.can_carry(id) or not ResourceLoader.exists(Loadout.def_path(id)):
		return
	var daily := is_inside_tree() and not DailySeed.active(get_tree()).is_empty()
	weapon = Mods.apply(Loadout.def_for(id), [] if daily else attachment_ids)
	center = local_center
	if is_inside_tree() and Scarce.active(get_tree()):
		var level := DIFFICULTY.scale(get_tree(), &"ammo")
		var roll := float(posmod(hash([look, 4099]), 1000)) / 999.0 if look >= 0 else randf()
		rounds = clampi(roundi(Scarce.rounds_in(weapon, roll, Scarce.paired(get_tree())) * level), 1, Scarce.cap(weapon))
		if look >= 0:
			share(StringName("gun_%d" % look))
	add_to_group(GROUP)

## The same gun on both PCs under one key.
func share(key: StringName) -> void:
	NetShare.sync(self, key, [&"rounds", &"gone"], _changed)

func _changed() -> void:
	if gone:
		_vanish()
	elif rounds == 0:
		remove_from_group(GROUP)

## Local player: true when a request may go out now.
func may_ask() -> bool:
	var now := Time.get_ticks_msec()
	if gone or rounds <= 0 or (NetShare.online() and now - _asked < ASK_AGAIN):
		return false
	_asked = now
	return true

## Host: somebody walks over it and has room for `wanted` rounds.
func claim_rounds(wanted: int, who: Node) -> void:
	var n := mini(wanted, rounds)
	if n <= 0 or weapon == null or display:
		return
	spend(n)
	_pass(who, n, false)

## Host: somebody swaps for it. `old` is the gun he puts down: {id, parts, rounds, at, velocity}, at in world generation space.
func claim_gun(old: Dictionary, who: Node) -> void:
	if weapon == null or gone or rounds <= 0 or (allow.is_valid() and not allow.call(who)):
		return
	_pass(who, rounds, true)
	var home := get_parent()
	taken.emit(who)
	_vanish()
	if int(old.get("rounds", 0)) > 0 and Loadout.can_carry(StringName(str(old.get("id", "")))):
		NetShare.spawn(&"gun", old, get_tree().current_scene if NetShare.online() or home == null else home)

func _pass(who: Node, n: int, whole: bool) -> void:
	if NetShare.seat_of(who) == NetShare.seat():
		hand(n, whole)
	else:
		NetShare.tell(self, &"hand", [n, whole])

## PC of the player who got it.
func hand(n: int, whole: bool) -> void:
	var player := NetShare.player(NetShare.seat())
	if player == null or weapon == null:
		return
	if whole:
		player.weapon_holder.accept_gun(weapon, n)
		handed.emit()
	else:
		player.weapon_holder.accept_rounds(weapon.id, n)

## Rounds left this gun by hand. An empty one stays as scenery.
func spend(n: int) -> void:
	rounds = maxi(0, rounds - n)
	if rounds == 0:
		remove_from_group(GROUP)

## The body is gone, the gun stays for a while if there is something in it. False = nobody needs it any more.
func linger(seconds: float) -> bool:
	if weapon == null or rounds <= 0 or not is_in_group(GROUP):
		return false
	_left = seconds
	return true

func _physics_process(dt: float) -> void:
	if _left < 0.0:
		return
	_left -= dt
	if _left <= 0.0:
		queue_free()

## Data of a gun lying around, for NetShare.spawn(&"gun", ...). `at` in world space.
static func note(def: WeaponDef, loaded: int, at: Vector3, velocity: Vector3) -> Dictionary:
	return {"id": def.id, "parts": Mods.ids_of(def), "rounds": loaded, "at": at + _origin(), "velocity": velocity}

static func _origin() -> Vector3:
	return NetShare.hub.origin() if NetShare.online() else Vector3.ZERO

## Maker for NetShare: a gun put down by a player. It keeps its parts and its rounds.
static func make(data: Dictionary) -> Node:
	var def := Scarce.limit(Mods.apply(load(Loadout.def_path(data.id)) as WeaponDef, data.get("parts", [])))
	var body := new()
	body.name = "DroppedWeapon"
	body.collision_layer = 0
	body.collision_mask = 1
	body.mass = 3.0
	body.continuous_cd = true
	var velocity: Vector3 = data.velocity
	body._start = (data.at as Vector3) - _origin()
	body.rotation.y = atan2(velocity.x, velocity.z) + 1.3
	var model := EnemySkin.gun(def.id, Mods.ids_of(def))
	body.add_child(model)
	var box := bounds_of(model, body)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box.size.max(Vector3.ONE * 0.04)
	cs.shape = shape
	cs.position = box.get_center()
	body.add_child(cs)
	body.weapon = def
	body.center = box.get_center()
	body.rounds = int(data.rounds)
	body._left = Scarce.DROP_SECONDS
	body.linear_velocity = velocity
	body.angular_velocity = Vector3(2.4, -3.1, 1.7)
	return body

var _start := Vector3.INF

func _ready() -> void:
	if not _start.is_finite():
		return
	global_position = _start
	reset_physics_interpolation()
	add_to_group(GROUP)
	if has_meta(&"net_key"):
		share(&"")
		NetShare.track(self)

## Lays down a gun that nobody dropped (cache, tests).
static func toss(parent: Node, def: WeaponDef, loaded: int, at: Vector3, velocity: Vector3) -> RigidBody3D:
	var body := make(note(def, loaded, at, velocity)) as RigidBody3D
	parent.add_child(body)
	return body

## Visible size of a gun model in the frame of `frame`.
static func bounds_of(model: Node3D, frame: Node3D) -> AABB:
	var box := AABB()
	for piece: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if piece.mesh == null or not piece.visible:
			continue
		var pose := piece.transform
		var up := piece.get_parent()
		while up != frame and up is Node3D:
			pose = (up as Node3D).transform * pose
			up = up.get_parent()
		var part := pose * piece.get_aabb()
		box = part if not box.has_volume() else box.merge(part)
	return box

## Taken outside the scarce rules (Arena, own routes): the holder already has it.
func take() -> void:
	taken.emit(null)
	handed.emit()
	_vanish()

func _vanish() -> void:
	gone = true
	remove_from_group(GROUP)
	weapon = null
	rounds = 0
	hide()
	freeze = true
	collision_mask = 0

## Reject another floor, a weapon behind the player, and cover between eye and gun.
## Return the angle score so the best-aligned of several drops wins.
func alignment(camera: Camera3D) -> float:
	if weapon == null or is_queued_for_deletion() or not is_visible_in_tree():
		return -1.0
	var eye := camera.global_position
	var pos := to_global(center)
	var delta := pos - eye
	if delta.length_squared() > weapon.pickup_reach * weapon.pickup_reach:
		return -1.0
	var score := -camera.global_basis.z.dot(delta.normalized())
	if score < cos(deg_to_rad(weapon.pickup_cone_deg)):
		return -1.0
	var ray := PhysicsRayQueryParameters3D.create(eye, pos, 1)
	return score if get_world_3d().direct_space_state.intersect_ray(ray).is_empty() else -1.0
