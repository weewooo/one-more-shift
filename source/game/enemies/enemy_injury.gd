extends RefCounted
## What a body can still do with its wounds (pure, no nodes). Fed per zone with a stage 0..3 or "gone"; answers with a limp,
## a speed factor, one-handed or no weapon, crawling and the place the free hand presses on. Zones are the keys of
## EnemyTrauma: head, torso, hips, l_arm, r_arm, leg_l, leg_r. Infected share the leg and arm rules but never hold a wound.

const ZONES := [&"head", &"torso", &"hips", &"l_arm", &"r_arm", &"leg_l", &"leg_r"]

var stage := {}
var gone := {}
var infected := false

## Returns true when the zone got worse. Wounds never heal within a life.
func set_wound(zone: StringName, level: int, severed := false) -> bool:
	if not ZONES.has(zone):
		return false
	var worse := level > int(stage.get(zone, 0)) or (severed and not gone.has(zone))
	stage[zone] = 3 if severed else maxi(int(stage.get(zone, 0)), clampi(level, 0, 3))
	if severed:
		gone[zone] = true
	return worse

func level(zone: StringName) -> int:
	return int(stage.get(zone, 0))

func clear() -> void:
	stage.clear()
	gone.clear()

func crawling() -> bool:
	return gone.has(&"leg_l") or gone.has(&"leg_r")

## -1 = left leg gives way, 1 = right leg, scaled by how bad it is.
func limp() -> float:
	var left := level(&"leg_l")
	var right := level(&"leg_r")
	if maxi(left, right) < 2 or crawling():
		return 0.0
	return (-1.0 if left >= right else 1.0) * (0.75 if maxi(left, right) == 2 else 1.0)

func speed() -> float:
	if crawling():
		return 1.0      # the crawl has its own speed
	var worst := maxi(level(&"leg_l"), level(&"leg_r"))
	var both := mini(level(&"leg_l"), level(&"leg_r")) >= 2
	var legs: float = [1.0, 1.0, 0.78, 0.58][worst]
	return legs * (0.8 if both else 1.0)

## The support hand no longer reaches the gun.
func one_handed() -> bool:
	return level(&"l_arm") >= 3

## No trigger hand, or lying on the ground: a human drops the gun.
func disarmed() -> bool:
	return not infected and (gone.has(&"r_arm") or crawling())

## Zone the free left hand presses on, or empty. The worst wound wins, the trunk first.
func clutch() -> StringName:
	if infected or one_handed():
		return &""
	var best := &""
	var worst := 1
	for zone: StringName in [&"torso", &"hips", &"r_arm"]:
		if level(zone) > worst:
			worst = level(zone)
			best = zone
	return best

func spread_mult() -> float:
	return (1.7 if one_handed() else 1.0) * (1.25 if level(&"r_arm") >= 2 else 1.0)

## Share of the maximum health lost per second. Only a human who can no longer fight bleeds out.
func bleed_rate() -> float:
	return 0.08 if disarmed() else 0.0
