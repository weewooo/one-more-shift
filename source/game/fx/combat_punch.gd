class_name CombatPunch
extends Node
## Weight of the local player's hits: freezes the struck target for a moment on its own LocalTime (never the world), kicks
## the camera, layers existing sounds and marks the kill. Presentation only, damage and score are decided elsewhere.
## Child of the local Player. Numbers: CombatTuning group Punch. Camera parts follow motion_scale, shake_scale and
## fov_kick_scale. Kills by a hazard count when the victim's flight carries a kick, a hook or a sling.

const FLIGHT_TAGS := ["kick", "slide_kick", "lash", "sling"]
const Mark := preload("res://game/fx/kill_mark.gd")

var player: CharacterBody3D
var rig: CameraRig
var tuning: CombatTuning
var kicks := 0          ## tests
var hazard_kills := 0
var gun_kills := 0
var net_slot := 0       ## this player's slot in a two-player match
var _mark: Mark

func _t() -> CombatTuning:
	if tuning == null:
		tuning = load("res://game/data/default_combat.tres")
	return tuning

func _ready() -> void:
	var events := get_node_or_null("/root/Events")
	if events != null:
		events.killed.connect(_on_killed)
		events.hit.connect(_on_hit)
		events.shot_fired.connect(_on_shot)
	_watch.call_deferred()
	if DisplayServer.get_name() != "headless":
		_mark = Mark.new()
		add_child(_mark)

## The body drops onto the floor when a slide begins, and swings with a kick that meets nothing.
func _watch() -> void:
	var body := player as Player
	if body == null or body.kick == null:
		return
	body.locomotion.slide_started.connect(func() -> void:
		var t := _t()
		rig.impact(t.slide_view, t.slide_fov, t.view_spring * 0.7)
		Sfx.play(&"slide_drop", 0.05)
		Sfx.play(&"slide_cloth", 0.05))
	body.kick.kicked.connect(func(targets: Array) -> void:
		if targets.is_empty():
			rig.impact(_t().kick_view * 0.35, _t().kick_fov * 0.3, _t().view_spring * 0.8))

static func caused_by_player(info: Dictionary) -> bool:
	if str(info.get("source", "")) != "hazard":
		return false
	for tag in info.get("tags", []):
		if tag in FLIGHT_TAGS:
			return true
	return false

const LIMBS := ["LeftArm", "LeftForeArm", "LeftHand", "RightArm", "RightForeArm", "RightHand",
	"LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase", "RightUpLeg", "RightLeg", "RightFoot", "RightToeBase"]
const AUTO_GAP := 36      ## physics ticks (0.3 s) between two freezes of the same body under automatic and burst fire: a hit reads, nobody is held in place
const NEAR := 5.0         ## m: full strength of a hit up to here
const FAR := 24.0
var hits := 0             ## tests
var _froze := {}          ## instance id -> physics tick of the last freeze

## What a shot met: head, limb or body.
static func part(info: Dictionary) -> StringName:
	if info.get("zone", WeaponDef.Zone.BODY) == WeaponDef.Zone.HEAD:
		return &"head"
	return &"limb" if String(info.get("hit_bone", "")).trim_prefix(EnemyRig.P) in LIMBS else &"body"

## 1 at arm's length, 0 far away.
static func closeness(distance: float) -> float:
	return 1.0 - smoothstep(NEAR, FAR, distance)

## Own shot on a living body. A guest sees the same on his puppet: only presentation happens here.
func _on_hit(target: Node, info: Dictionary) -> void:
	var gun := info.get("weapon") as WeaponDef
	if gun == null or not info.get("player_shot", false) or target == player or not is_instance_valid(target):
		return
	if info.has("net_actor") and int(info["net_actor"]) != net_slot:
		return
	hits += 1
	if part(info) == &"limb" and _mark != null:
		_mark.show_limb()
	if info.get("lethal", false):
		return
	var near := closeness(float(info.get("distance", 0.0)))
	var tough := 0.5 if CombatRules.current().is_strong(target) else 1.0
	if target is Rifleman or gun.knock_speed <= 0.0 or near < 0.95:   # what a shotgun throws back (dummies) must not stand still first
		_freeze(target, gun, lerpf(0.5, 1.0, near) * tough)

func _freeze(target: Node, gun: WeaponDef, share: float) -> void:
	if gun.feel.hit_stop <= 0.0:
		return
	var now := Engine.get_physics_frames()
	var id := target.get_instance_id()
	if (gun.auto or gun.burst_size > 1) and now - int(_froze.get(id, -100000)) < AUTO_GAP:
		return
	if _froze.size() > 64:
		_froze.clear()
	_froze[id] = now
	Launch.hit_stop(target, gun.feel.hit_stop * share, _t().hit_stop_scale)

## Heavy guns tear more out of a wall right in front of the player.
func _on_shot(def: Resource) -> void:
	if def is WeaponDef and (def as WeaponDef).hit_impulse >= 1.0:
		_wall.call_deferred(def)

func _wall(gun: WeaponDef) -> void:
	var holder: Object = player.get("weapon_holder") if is_instance_valid(player) else null
	var hit: Dictionary = holder.last_shot.get("hit", {}) if holder != null and holder.last_shot.get("def") == gun else {}
	var met: Variant = hit.get("collider")
	if hit.is_empty() or not is_instance_valid(met) or met is Hitbox or met is PhysicalBone3D or (met as Object).has_method("apply_hit"):
		return
	var at: Vector3 = hit["position"]
	var near := 1.0 - smoothstep(2.0, 9.0, at.distance_to(rig.global_position))
	if near <= 0.0:
		return
	_fx("dust", at, hit["normal"], 0.45 * gun.hit_impulse * near)
	if gun.hit_impulse >= 1.5:
		_fx("spark", at, hit["normal"], 0.7 * gun.hit_impulse * near)

## Boot on body. `strong` = overdrive or super kick.
func kick_contact(targets: Array, direction: Vector3, strong := false) -> void:
	kicks += 1
	var t := _t()
	var gain := 1.3 if strong else 1.0
	for n in targets:
		# Props leave at once. A barrel has to be clear of the player before it can go off.
		if not is_instance_valid(n) or not HazardMagnet.steers(n):
			continue
		Launch.fold(n, direction, t.kick_fold * gain)
		Launch.hit_stop(n, t.kick_hit_stop * gain, t.hit_stop_scale)
		# Floor dust only. A puff on the body itself would hide the hit.
		_fx("landing", Vector3(n.global_position.x, player.global_position.y + 0.05, n.global_position.z), Vector3.UP, 1.1)
	rig.add_shake(t.kick_shake * gain)
	rig.impact(t.kick_view * gain, t.kick_fov * gain, t.view_spring)
	Sfx.play_or(&"kick_impact", &"hit_body", 0.06, 6.0)
	Sfx.play(&"kick_thud", 0.04)
	Sfx.play(&"kick_crack", 0.05)
	Sfx.play(&"kick_body", 0.05)

func sling() -> void:
	var t := _t()
	rig.add_shake(t.kick_shake * 0.6)
	rig.impact(t.kick_view * Vector3(0.5, 2.2, 1.0), t.kick_fov * 0.6, t.view_spring)
	Sfx.play_or(&"lash_yank", &"grapple_fire", 0.05, 2.0)
	Sfx.play(&"sling_whip", 0.05)
	Sfx.play(&"kick_thud", 0.04, -4.0)

## A shield torn out of the hands.
func rip(at: Vector3, toward: Vector3) -> void:
	var t := _t()
	rig.add_shake(t.kick_shake * 0.7)
	rig.impact(t.kick_view * Vector3(-0.6, 0.5, 0.8), t.kick_fov * 0.7, t.view_spring)
	_fx("spark", at, toward, 1.2)
	Sfx.play_at(player, at, &"shield_rip", &"hit_body", 0.04, 2.0)
	Sfx.play(&"kick_thud", 0.04, -3.0)

func _on_killed(target: Node, info: Dictionary) -> void:
	if target == player or not is_instance_valid(target):
		return
	if not NetShare.mine(info):
		return   # the partner's kill
	if caused_by_player(info):
		_hazard_kill(target, info)
	elif info.get("player_shot", false):
		_gun_kill(target, info)

func _hazard_kill(target: Node, info: Dictionary) -> void:
	hazard_kills += 1
	var t := _t()
	var at: Vector3 = info.get("point", player.global_position)
	var near := 1.0 - smoothstep(t.punch_range * 0.3, t.punch_range, at.distance_to(player.global_position))
	Launch.hit_stop.call_deferred(target, t.hazard_hit_stop, t.hit_stop_scale)
	if near > 0.0:
		rig.add_shake(t.hazard_shake * near)
		rig.impact(t.hazard_view * near, t.hazard_fov * near, t.view_spring)
	var normal := at.direction_to(rig.global_position)
	_fx("spark", at, normal, 1.5)
	_fx("dust", at, normal, 0.7)
	Sfx.play_at(target as Node3D, at, &"trap_kill_slam", &"", 0.05, 0.0)
	Sfx.play(&"trap_kill_sub", 0.03, lerpf(-10.0, 0.0, near))
	Sfx.play(&"kill_confirm", 0.0)
	if _mark != null:
		_mark.show_kill(true)

func _gun_kill(target: Node, info: Dictionary) -> void:
	gun_kills += 1
	var t := _t()
	var gun := info.get("weapon") as WeaponDef
	var power := gun.hit_impulse if gun != null else 1.0
	var head: bool = info.get("zone", WeaponDef.Zone.BODY) == WeaponDef.Zone.HEAD
	if head or power >= t.heavy_impulse:
		Launch.hit_stop.call_deferred(target, t.kill_hit_stop, t.hit_stop_scale)
	rig.add_shake(t.kill_shake * clampf(power, 0.6, 1.6))
	rig.impact(Vector3.ZERO, t.kill_fov * clampf(power, 0.6, 1.6), t.view_spring)
	Sfx.play(&"kill_confirm", 0.0)
	if head:
		Sfx.play(&"kill_crack", 0.03)
	Sfx.play(&"kill_thump", 0.04, lerpf(-4.0, 2.0, clampf(power / 2.0, 0.0, 1.0)))

func _fx(kind: String, at: Vector3, normal: Vector3, size: float) -> void:
	HazardKit.fx(get_tree(), kind, at, normal, size)
