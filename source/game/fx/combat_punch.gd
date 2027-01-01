class_name CombatPunch
extends Node
## Weight of the local player's hits: freezes the struck target for a moment on its own LocalTime (never the world), kicks
## the camera, layers existing sounds and marks the kill. Presentation only, damage and score are decided elsewhere.
## Child of the local Player. Numbers: CombatTuning group Punch. Camera parts follow motion_scale, shake_scale and
## fov_kick_scale. Kills by a hazard count when the victim's flight carries a kick, a hook or a sling.

const FLIGHT_TAGS := ["kick", "slide_kick", "lash", "sling"]
const Mark := preload("res://game/fx/kill_mark.gd")
const Juice := preload("res://game/fx/juice.gd")
const Sound := preload("res://game/fx/juice_sound.gd")

var player: CharacterBody3D
var rig: CameraRig
var tuning: CombatTuning
var kicks := 0          ## tests
var hazard_kills := 0
var gun_kills := 0
var net_slot := 0       ## this player's slot in a two-player match
var streak := 0         ## own kills within Juice.MULTI_WINDOW
var last_kind := &""    ## tests: how the last own kill was shown
var _mark: Mark
var _body: Node         ## fx/juice_body.gd
var _kills: Array[float] = []
var _clock := 0.0
var _heard := -1.0      ## when the last kill sounded, and how strong it was
var _heard_rank := -1
var _own_blasts: Array = []      ## [[point, time]] barrels this player shot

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
	_body = (load("res://game/fx/juice_body.gd") as GDScript).new()
	add_child(_body)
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
	if gun == null or info.get("kiln_secondary", false) or not info.get("player_shot", false) or target == player or not is_instance_valid(target):
		return
	if info.has("net_actor") and int(info["net_actor"]) != net_slot:
		return
	hits += 1
	if info.get("lethal", false) and target is ExplosiveBarrel:
		_own_blasts.append([(target as Node3D).global_position, _clock])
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
	# A zombie walks on through it, slowed. Standing quite still under every round is what made him look stuck.
	var undead: bool = target is Rifleman and (target as Rifleman).hunt != null
	Launch.hit_stop(target, gun.feel.hit_stop * share, Juice.STOP_FALL if undead else _t().hit_stop_scale)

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
	near *= preload("res://game/fx/impact_fx.gd").close_share(at.distance_to(rig.global_position))
	_fx("dust", at, hit["normal"], 0.45 * gun.hit_impulse * near)
	if gun.hit_impulse >= 1.5:
		_fx("spark", at, hit["normal"], 0.7 * gun.hit_impulse * near)

## Boot on body. `strong` = overdrive or super kick.
func kick_contact(targets: Array, direction: Vector3, strong := false) -> void:
	kicks += 1
	Juice.pad(&"kick")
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
	var living := Juice.living(target)
	if caused_by_player(info):
		_hazard_kill(target, info)
	elif info.get("player_shot", false) and (living or not Juice.on(&"kill")):
		_gun_kill(target, info)
	elif living and own_kill(info) and Juice.on(&"kill"):
		_confirm(&"own")
	else:
		return
	if living:
		_count()
		_stand(target, info)

func _physics_process(dt: float) -> void:
	_clock += dt

## No bullet and no trap, but still this player's doing: his boot, hook or grenade, or a barrel he shot.
func own_kill(info: Dictionary) -> bool:
	if str(info.get("source", "")) in ["enemy", "team", "trap", "bleed"]:
		return false
	if str(info.get("source", "")) in Juice.OWN_SOURCES:
		return true
	for tag in info.get("tags", []):
		if str(tag) in Juice.OWN_TAGS:
			return true
	if info.get("blast_origin") is Vector3:
		_own_blasts = _own_blasts.filter(func(b: Array) -> bool: return _clock - b[1] < 0.5)
		return _own_blasts.any(func(b: Array) -> bool: return (b[0] as Vector3).distance_to(info["blast_origin"]) < 1.5)
	return false

## What dies in a special way stands still for a moment. A normal kill does not.
func _stand(target: Node, info: Dictionary) -> void:
	if _body.stop == null:
		return
	var gun := info.get("weapon") as WeaponDef if info.get("player_shot", false) else null
	var kind := &""
	if target is Rifleman and (target as Rifleman).config.role == &"infected_elite":
		kind = &"boss"
	elif streak > 1:
		kind = &"multi"
	elif gun == null:
		kind = &"own"
	elif info.get("zone", WeaponDef.Zone.BODY) == WeaponDef.Zone.HEAD:
		kind = &"head"
	elif gun.hit_impulse >= _t().heavy_impulse:
		kind = &"heavy"
	if kind != &"":
		_body.stop.kill(target, kind, gun != null and gun.auto)

## The answer to one kill: cross, sound, controller. Several at once are one answer, the strongest.
func _confirm(kind: StringName) -> void:
	last_kind = kind
	if _mark != null:
		_mark.show_cross(kind)
	if _clock - _heard < Juice.SAME and Juice.RANK[kind] <= _heard_rank:
		return
	_heard = _clock
	_heard_rank = Juice.RANK[kind]
	var d: Dictionary = Juice.KILL[kind]
	Sound.play(&"kill_confirm", d.pitch, d.db)
	Sound.play(&"kill_thump", 1.0, d.low - 2.0, 0.022)
	Juice.pad(kind)

## Kills in a row: the word under the kill feed and a ratchet one tooth higher each time.
func _count() -> void:
	_kills = _kills.filter(func(at: float) -> bool: return _clock - at <= Juice.MULTI_WINDOW)
	_kills.append(_clock)
	streak = _kills.size()
	var from := Juice.MULTI_HORDE if get_tree().has_meta(&"oms_survival") else 2
	if streak < from or not Juice.on(&"multi"):
		return
	get_tree().call_group(&"kill_feed", &"show_streak", streak)
	var step := mini(streak, 4)
	var d: Dictionary = Juice.MULTI[step]
	Sound.drop(&"juice_ratchet")
	Sound.play(&"juice_ratchet", d.pitch, d.db if streak <= 4 else -1.0, Juice.MULTI_AT)
	if streak == 4:
		Sound.play(&"juice_press_lock", 1.0, -1.0, 0.135)
	Juice.pad(StringName("multi%d" % step))

func _hazard_kill(target: Node, info: Dictionary) -> void:
	hazard_kills += 1
	var t := _t()
	var at: Vector3 = info.get("point", player.global_position)
	var near := 1.0 - smoothstep(t.punch_range * 0.3, t.punch_range, at.distance_to(player.global_position))
	if not Juice.on(&"stop"):
		Launch.hit_stop.call_deferred(target, t.hazard_hit_stop, t.hit_stop_scale)
	if near > 0.0:
		rig.add_shake(t.hazard_shake * near)
		rig.impact(t.hazard_view * near, t.hazard_fov * near, t.view_spring)
	var normal := at.direction_to(rig.global_position)
	_fx("spark", at, normal, 1.5)
	_fx("dust", at, normal, 0.7)
	Sfx.play_at(target as Node3D, at, &"trap_kill_slam", &"", 0.05, 0.0)
	Sfx.play(&"trap_kill_sub", 0.03, lerpf(-10.0, 0.0, near))
	if Juice.on(&"kill"):
		_confirm(&"own")
		return
	Sfx.play(&"kill_confirm", 0.0)
	if _mark != null:
		_mark.show_kill(true)

func _gun_kill(target: Node, info: Dictionary) -> void:
	gun_kills += 1
	var t := _t()
	var gun := info.get("weapon") as WeaponDef
	var power := gun.hit_impulse if gun != null else 1.0
	var head: bool = info.get("zone", WeaponDef.Zone.BODY) == WeaponDef.Zone.HEAD
	if (head or power >= t.heavy_impulse) and not Juice.on(&"stop"):
		Launch.hit_stop.call_deferred(target, t.kill_hit_stop, t.hit_stop_scale)
	rig.add_shake(t.kill_shake * clampf(power, 0.6, 1.6))
	rig.impact(Vector3.ZERO, t.kill_fov * clampf(power, 0.6, 1.6), t.view_spring)
	if Juice.on(&"kill"):
		_confirm(&"head" if head else &"body")     # the skull itself sounds with the hit (player_audio.gd)
		return
	Sfx.play(&"kill_confirm", 0.0)
	if head:
		Sfx.play(&"kill_crack", 0.03)
	Sfx.play(&"kill_thump", 0.04, lerpf(-4.0, 2.0, clampf(power / 2.0, 0.0, 1.0)))

func _fx(kind: String, at: Vector3, normal: Vector3, size: float) -> void:
	HazardKit.fx(get_tree(), kind, at, normal, size)
