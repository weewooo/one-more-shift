extends RefCounted
## Local presentation policy only. Never change damage, scoring, actor clocks,
## replication or the combat RNG. Extra particles share the existing blood ring.
const OFF := &"off"
const ARENA := &"arena"
const ZOMBIE := &"zombie"
const DAILY := &"daily"
const PUSH := &"push"
const ENDLESS := &"endless"
const ONLINE := &"online"
const THRESHOLD := 0.75
var _window := -1
var _used := 0

static func choose(gore: float, toggle: bool, training: bool, infected: bool, online: bool, daily: bool, arena: bool, push: bool) -> StringName:
	if not toggle or not is_finite(gore) or gore < THRESHOLD or training:
		return OFF
	if infected:
		return ZOMBIE
	if online:
		return ONLINE
	if daily:
		return DAILY
	if arena:
		return ARENA
	return PUSH if push else ENDLESS

static func mode(context: Node, infected := false, remote := false) -> StringName:
	if not is_instance_valid(context) or not context.is_inside_tree():
		return OFF
	var level := FxQuality.gore()
	if level < THRESHOLD or FxQuality.read_setting(&"gore_pro_max") != true:
		return OFF
	var tree := context.get_tree()
	var scene := tree.current_scene
	var net := tree.root.get_node_or_null("Net")
	var online: bool = remote or (net != null and bool(net.get("active")))
	var push: bool = scene != null and scene.has_node("Push")
	var arena: bool = tree.has_meta(&"arena_roguelike") or (scene != null and scene.scene_file_path == "res://game/world/enemy_arena.tscn")
	return choose(level, true, bool(tree.get_meta(&"training_mode", false)),
		infected or bool(tree.get_meta(&"oms_survival", false)), online, tree.has_meta(&"daily_seed"), arena, push)

static func reduced(slots: int) -> bool:
	return slots <= 4 or FxQuality.read_setting(&"gfx_preset") == 6 or bool(FxQuality.read_setting(&"flash_reduction"))

## Limit supplemental bursts per 50 ms, reserving capacity for a finisher.
## The limit cannot grow with pellet count, number of bodies, or network traffic.
func admit(mode_id: StringName, priority: bool, slots: int, tick: int, rate: int) -> bool:
	if mode_id == OFF or slots <= 0:
		return false
	var window := floori(float(tick) * 20.0 / maxi(1, rate))
	if window != _window:
		_window = window
		_used = 0
	var cap := mini(slots, 2 if mode_id in [ZOMBIE, ONLINE] else 4)
	if _used >= cap or (not priority and _used >= maxi(1, cap - 1)):
		return false
	_used += 1
	return true

## Classification uses only the hit record. Estimate excess energy once from
## landed pellets or the struck zone; never rerun the damage pipeline.
static func finisher(info: Dictionary, gun: WeaponDef) -> bool:
	if not info.get("lethal", false):
		return false
	if info.get("source") == "hazard" or info.get("source") == "explosion":
		return true
	if info.get("armor", false) or info.get("helmet", false):
		return false
	if int(info.get("impact_stage", 0)) >= 3 or info.get("zone") == WeaponDef.Zone.HEAD:
		return true
	var remaining := float(info.get("health_before", 0.0))
	if gun == null or remaining <= 0:
		return false
	var damage := float(info.get("pellet_head_damage", 0.0)) + float(info.get("pellet_body_damage", 0.0))
	if damage <= 0.0:
		damage = gun.damage_at(int(info.get("zone", WeaponDef.Zone.BODY)), float(info.get("distance", 0.0)))
	return damage >= remaining + 24.0

static func strength(mode_id: StringName, priority: bool) -> float:
	match mode_id:
		ARENA: return 1.52 if priority else 1.12
		ZOMBIE: return 1.34 if priority else 1.08
		DAILY: return 1.16
		PUSH: return 1.32 if priority else 1.20
		ENDLESS: return 1.26
		ONLINE: return 1.2 if priority else 1.07
	return 1.0

static func reach(mode_id: StringName) -> float:
	match mode_id:
		DAILY: return 1.12
		PUSH: return 1.36
		ENDLESS: return 1.48
		ARENA: return 1.18
		ZOMBIE: return 0.78
	return 1.0

static func part_cap(mode_id: StringName, low: bool) -> int:
	if mode_id == OFF:
		return 14
	if low:
		return 6
	return 8 if mode_id == ZOMBIE else 14

static func part_lifetime(mode_id: StringName, low: bool) -> float:
	if mode_id == OFF:
		return 5.5
	if low:
		return 2.5
	return 3.2 if mode_id == ZOMBIE else 5.5

## The net layer has already confirmed a hit. It supplies a world-space surface
## normal toward the attacker. No ray cast, decal attachment or simulated victim.
static func remote_hit(context: Node, point: Vector3, direction: Vector3, lethal: bool, headshot: bool = false,
		region: StringName = &"body", actor_kind: StringName = &"player") -> void:
	if not is_instance_valid(context) or not context.is_inside_tree() or actor_kind not in [&"player", &"guard"]:
		return
	if not point.is_finite() or not direction.is_finite() or region not in [&"head", &"body", &"arm", &"leg"]:
		return
	var gore := FxQuality.gore()
	if gore <= 0.01 or bool(context.get_tree().get_meta(&"training_mode", false)):
		return
	var fx := context.get_node_or_null("/root/FxDirector")
	if fx == null or not fx.visuals or fx.impacts == null:
		return
	var normal := direction.normalized() if not direction.is_zero_approx() else Vector3.UP
	var head := headshot or region == &"head"
	var amount := gore * (1.0 if head else 0.52 if region in [&"arm", &"leg"] else 0.72)
	fx.impacts.confirmed_hit(point, normal, amount, lethal, head, mode(context, false, true))
