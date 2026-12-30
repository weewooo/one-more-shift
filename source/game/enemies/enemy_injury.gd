extends RefCounted
## What a body still does with its wounds: the one place for states, transitions and their numbers (rules: docs/MODES.md,
## values: WoundTuning). No nodes. Fed per zone with a stage 0..3 or "gone", for soldiers, zombies and the co-op horde alike.
## Zones: head, torso, hips, l_arm, r_arm, leg_l, leg_r.
##
##   zombie   FIT -> ONE_ARM (slower attacks) -> BITER (teeth only)     human   FIT -> ONE_ARM (wild aim, no reload)
##            any -> CRAWLER (one leg) -> DRAGGER (both)                        any -> SIDEARM (gun arm gone) -> FLEEING (both arms)
##            a fourth lost limb kills (WoundModel)                             any -> PRONE (a leg gone)
## Only a foot or shin gone: he keeps the state of his arms (LIMPER with both) and limps, see WoundModel.gait_of.
##
## Every transition can only go on, never back. `left` is the time until he bleeds out.

enum State { FIT, ONE_ARM, BITER, CRAWLER, DRAGGER, SIDEARM, PRONE, FLEEING, LIMPER }
const TUNE: WoundTuning = preload("res://game/data/gore/wound_tuning.tres")
const ZONES := [&"head", &"torso", &"hips", &"l_arm", &"r_arm", &"leg_l", &"leg_r"]
const FROM_TRAUMA := {&"arm_l": &"l_arm", &"arm_r": &"r_arm"}   ## EnemyTrauma's name -> own, others are equal
const MELEE := [&"melee_range", &"melee_damage", &"melee_windup", &"melee_cooldown", &"melee_lunge"]
const GROUP := &"maimed"

var stage := {}
var gone := {}
var low := {}            ## legs that lost only the foot or the shin
var infected := false
var born_low := false       ## EnemyConfig.crawls: on the ground with all his limbs
var boss := false        ## never bleeds out and always counts against the alive cap
var left := INF
var since := 0           ## order of the first lost limb
var _whole := {}         ## melee numbers of the config before the first loss
static var _serial := 0

## Returns true when the zone got worse. Wounds never heal within a life.
func set_wound(zone: StringName, level: int, severed := false, only_low := false) -> bool:
	if not ZONES.has(zone):
		return false
	var worse := level > int(stage.get(zone, 0)) or (severed and not gone.has(zone))
	stage[zone] = 3 if severed else maxi(int(stage.get(zone, 0)), clampi(level, 0, 3))
	if severed and not gone.has(zone):
		gone[zone] = true
		if only_low:
			low[zone] = true
		left = minf(left, life())
	return worse

func level(zone: StringName) -> int:
	return int(stage.get(zone, 0))

func clear() -> void:
	stage.clear()
	gone.clear()
	low.clear()
	left = INF
	since = 0

func legs_lost() -> int:
	return int(gone.has(&"leg_l")) + int(gone.has(&"leg_r"))

func arms_lost() -> int:
	return int(gone.has(&"l_arm")) + int(gone.has(&"r_arm"))

func maimed() -> bool:
	return legs_lost() + arms_lost() > 0

func state() -> State:
	var legs := legs_lost()
	var arms := arms_lost()
	if infected:
		if crawling():
			return State.DRAGGER if legs == 2 else State.CRAWLER
		return [State.LIMPER if legs > 0 else State.FIT, State.ONE_ARM, State.BITER][arms]
	if arms == 2:
		return State.FLEEING
	if crawling():
		return State.PRONE
	if gone.has(&"r_arm"):
		return State.SIDEARM
	return State.ONE_ARM if arms == 1 else State.LIMPER if legs > 0 else State.FIT

## Seconds from the first lost limb until he has bled out.
func life() -> float:
	return TUNE.maimed_seconds if maimed() and not boss else INF

## True once he has bled out.
func tick(dt: float) -> bool:
	if left == INF:
		return false
	left -= dt
	return left <= 0.0

func _gait() -> int:
	return WoundModel.gait_of(WoundModel.SEVERED if gone.has(&"leg_l") else level(&"leg_l"), WoundModel.SEVERED if gone.has(&"leg_r") else level(&"leg_r"),
			low.has(&"leg_l"), low.has(&"leg_r"))

func crawling() -> bool:
	return born_low or (legs_lost() > 0 and _gait() == 2)

## On his feet with a stump: -1 = the left foot is missing, 1 = the right one, 0 = he has both or lies.
func stump() -> int:
	return 0 if legs_lost() != 1 or crawling() else _gait()

## -1 = left leg gives way, 1 = right leg, scaled by how bad it is.
func limp() -> float:
	var side := _gait()
	if side == 0 or side == 2:
		return 0.0
	return side * (0.75 if maxi(level(&"leg_l"), level(&"leg_r")) == 2 else 1.0)

## Factor on the running speed. A human on the ground has his own fixed pace instead (WoundTuning.prone_speed).
func speed() -> float:
	if crawling():
		return (TUNE.crawl_share[legs_lost()] if infected else 1.0) * (TUNE.armless_crawl if arms_lost() == 2 else 1.0)
	if legs_lost() > 0:
		return (TUNE.limp_share if infected else TUNE.human_limp_share) * (0.8 if mini(level(&"leg_l"), level(&"leg_r")) >= 2 else 1.0)
	var worst := maxi(level(&"leg_l"), level(&"leg_r"))
	var both := mini(level(&"leg_l"), level(&"leg_r")) >= 2
	var legs: float = [1.0, 1.0, 0.78, 0.58][worst]
	return legs * (0.8 if both else 1.0)

## The support hand no longer reaches the gun.
func one_handed() -> bool:
	return level(&"l_arm") >= 3

## A human without hands: out of the fight.
func disarmed() -> bool:
	return not infected and arms_lost() == 2

## Zone the free left hand presses on, or empty. The worst wound wins, the trunk first.
func clutch() -> StringName:
	if infected or one_handed() or crawling() or gone.has(&"r_arm"):
		return &""
	var best := &""
	var worst := 1
	for zone: StringName in [&"torso", &"hips", &"r_arm"]:
		if level(zone) > worst:
			worst = level(zone)
			best = zone
	return best

func spread_mult() -> float:
	var wide := 1.0
	if gone.has(&"r_arm"):
		wide = 1.0 / TUNE.sidearm_accuracy
	elif gone.has(&"l_arm"):
		wide = TUNE.one_hand_spread
	elif one_handed():
		wide = 1.7
	if level(&"r_arm") >= 2 and not gone.has(&"r_arm"):
		wide *= 1.25
	return wide / (TUNE.prone_accuracy if crawling() else TUNE.limp_accuracy if legs_lost() > 0 else 1.0)

func rate_mult() -> float:
	return TUNE.sidearm_rate if gone.has(&"r_arm") else 1.0

## Boards take longer without hands.
func tear_time() -> float:
	return TUNE.bite_tear if arms_lost() == 2 else 1.0

## Puts the state into a zombie's own attack numbers, so telegraph, reach and damage always agree. Safe to repeat.
func refit(cfg: EnemyConfig) -> void:
	if not infected or not maimed():
		return
	if _whole.is_empty():
		for key: StringName in MELEE:
			_whole[key] = cfg.get(key)
	var slow: float = TUNE.one_arm_time if arms_lost() == 1 else 1.0
	var bite := arms_lost() == 2
	cfg.melee_range = maxf(TUNE.bite_reach, float(_whole.melee_range) * 0.48) if bite else float(_whole.melee_range)
	cfg.melee_windup = TUNE.bite_windup if bite else float(_whole.melee_windup) * slow
	cfg.melee_cooldown = float(_whole.melee_cooldown) * slow
	cfg.melee_damage = float(_whole.melee_damage) * (TUNE.bite_damage if bite else 1.0) * (TUNE.crawl_damage if crawling() else 1.0)
	cfg.melee_lunge = 0.0 if bite or legs_lost() > 0 else float(_whole.melee_lunge)

# ---- the crowd: up to a limit maimed zombies stand outside the alive cap (survival_match.gd counts them) ----

## Call when a zombie loses a limb. Beyond the limit the one that has been maimed longest bleeds out now.
static func admit(unit: Node3D) -> void:
	var own: RefCounted = unit.get("injury")
	if own.boss or not own.infected or own.since > 0:
		return
	_serial += 1
	own.since = _serial
	unit.add_to_group(GROUP)
	unit.set_meta(&"zombie_maimed", true)     # survival_match.gd leaves him out of the alive cap
	var mates := unit.get_tree().get_nodes_in_group(GROUP).filter(func(m: Node) -> bool:
		return m.get_parent() == unit.get_parent() and m.injury.left > 0.0)
	if mates.size() > TUNE.maimed_outside:
		mates.sort_custom(func(a: Node, b: Node) -> bool: return a.injury.since < b.injury.since)
		mates[0].injury.left = 0.0
