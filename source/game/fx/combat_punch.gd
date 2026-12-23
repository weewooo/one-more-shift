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
	if DisplayServer.get_name() != "headless":
		_mark = Mark.new()
		add_child(_mark)

static func caused_by_player(info: Dictionary) -> bool:
	if str(info.get("source", "")) != "hazard":
		return false
	for tag in info.get("tags", []):
		if tag in FLIGHT_TAGS:
			return true
	return false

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
	if info.has("net_actor") and int(info["net_actor"]) != net_slot:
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
	_shove.call_deferred(target, info.get("dir", Vector3.ZERO) * t.kill_shove * power, head or power >= t.heavy_impulse)
	rig.add_shake(t.kill_shake * clampf(power, 0.6, 1.6))
	rig.impact(Vector3.ZERO, t.kill_fov * clampf(power, 0.6, 1.6), t.view_spring)
	Sfx.play(&"kill_confirm", 0.0)
	Sfx.play(&"kill_thump", 0.04)

func _shove(target: Node, dv: Vector3, freeze: bool) -> void:
	if not is_instance_valid(target) or not target.is_inside_tree():
		return
	if dv.is_finite() and Launch.is_launched(target):
		Launch.add_velocity(target, dv)
	if freeze:
		Launch.hit_stop(target, _t().kill_hit_stop, _t().hit_stop_scale)

func _fx(kind: String, at: Vector3, normal: Vector3, size: float) -> void:
	HazardKit.fx(get_tree(), kind, at, normal, size)
