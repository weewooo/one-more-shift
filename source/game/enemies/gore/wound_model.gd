class_name WoundModel
extends RefCounted
## Wound rules without nodes: load per zone, stages, severing and death. Never reads graphics or gore settings, so host and
## replicas agree and a player with gore off plays the same game.

const ZONES: Array[StringName] = [&"head", &"torso", &"arm_l", &"arm_r", &"leg_l", &"leg_r"]
const LIMBS: Array[StringName] = [&"arm_l", &"arm_r", &"leg_l", &"leg_r"]
const SEVERED := 4
const TUNE: WoundTuning = preload("res://game/data/gore/wound_tuning.tres")
const KINDS: Array[StringName] = [&"bullet", &"puncture", &"tear", &"blast", &"crush", &"slice", &"impale", &"burn", &"shock"]

enum Cut { UPPER, LOWER, FOOT }   ## thigh or upper arm, shin or forearm, just above the ankle

var undead := false
var limit := 76.0        ## load a zone of the trunk or head takes
var full := 85.0         ## full health, the measure of every limb
var tough := 1.0
var loads := {}          ## head and torso: load, limbs: share of their pool
var stages := {}
var kinds := {}
var cuts := {}           ## lost limb -> Cut
var fatal := false

func setup(threshold: float, health: float, is_undead: bool, limb_mult := 1.0) -> void:
	undead = is_undead
	full = maxf(1.0, health)
	tough = limb_mult
	# Zombie health changes every round. Everything about them is a share of it, so round 20 tears like round 1.
	limit = maxf(1.0, threshold) * (full / TUNE.health_reference if undead else clampf(full / TUNE.health_reference, 1.0, TUNE.toughness_max))

static func is_limb(zone: StringName) -> bool:
	return zone in LIMBS

## Limb damage that takes a limb off when it is hit at `bone`.
func pool(bone: String) -> float:
	var arm := bone.contains("Arm") or bone.contains("Hand")
	var part: float = (TUNE.limb_pool[&"arm"] if undead else TUNE.human_arm_pool) if arm \
			else TUNE.limb_pool[&"thigh" if bone.contains("UpLeg") else &"foot"]
	return full * part * tough

## Weapon factor for limbs. Shotguns only tear at close range.
static func limb_mult(gun: WeaponDef, distance: float) -> float:
	if gun.pellets > 1:
		return TUNE.limb_pellets if distance <= TUNE.limb_close else 1.0
	return float(TUNE.limb_weapon.get(gun.id, 1.0))

## `along`: how far down the bone the hit sits, 0 joint to 1 next joint.
static func cut_of(bone: String, along := 0.0) -> int:
	if bone.contains("Foot") or bone.contains("Toe") or (bone.ends_with("tLeg") and along >= TUNE.foot_line):
		return Cut.FOOT
	return Cut.LOWER if is_low(bone) else Cut.UPPER

static func zone_of(bone: String) -> StringName:
	if bone.begins_with("Head") or bone.begins_with("Neck"):
		return &"head"
	var arm := bone.contains("Arm") or bone.contains("Hand")
	if arm or bone.contains("Leg") or bone.contains("Foot") or bone.contains("Toe"):
		return StringName(("arm_" if arm else "leg_") + ("l" if bone.begins_with("Left") else "r"))
	return &"torso"

static func is_low(bone: String) -> bool:
	return bone.contains("ForeArm") or bone.contains("Hand") or bone.contains("Foot") or bone.ends_with("tLeg") or bone.contains("Toe")

static func kind_of(info: Dictionary) -> StringName:
	var gun := info.get("weapon") as WeaponDef
	if gun != null:
		if info.get("kiln_secondary", false) and gun.id == &"kiln_scatter":
			return &"burn"
		if gun.pellets > 1:
			return &"tear"
		if gun.id == &"kiln_arc":
			return &"shock"
		return &"puncture" if gun.id in [&"revolver", &"sniper", &"dmr", &"ridgeback", &"tacker"] else &"bullet"
	if info.get("source") == "explosion":
		return &"blast"
	if info.get("source") == "hazard":
		match String(info.get("environment", "")):
			"spikes", "glass": return &"impale"
			"fan", "saw": return &"slice"
			"electric", "live_wire", "transformer": return &"shock"
			"fire", "furnace", "steam", "flame", "burn": return &"burn"
		return &"crush"
	if info.get("source") == "glass":
		return &"slice"
	return &"crush"

func stage(zone: StringName) -> int:
	return mini(3, int(stages.get(zone, 0)))

func is_severed(zone: StringName) -> bool:
	return int(stages.get(zone, 0)) == SEVERED

## How a body with these legs moves, the one rule for solo, co-op and animation: 0 walk, -1 or 1 limp on the left or right, 2 crawl.
## Stages are 0..4, `low` = that leg lost only its foot or shin. One stump limps, unless the other leg is open to the bone.
static func gait_of(left: int, right: int, low_l: bool, low_r: bool) -> int:
	if left == SEVERED or right == SEVERED:
		if left == SEVERED and (right >= 3 or not low_l) or right == SEVERED and (left >= 3 or not low_r):
			return 2
		return -1 if left == SEVERED else 1
	if maxi(left, right) < 2:
		return 0
	return -1 if left >= right else 1

func gait() -> int:
	return gait_of(int(stages.get(&"leg_l", 0)), int(stages.get(&"leg_r", 0)), cuts.get(&"leg_l", Cut.UPPER) != Cut.UPPER, cuts.get(&"leg_r", Cut.UPPER) != Cut.UPPER)

func lost_limbs() -> int:
	var n := 0
	for zone in LIMBS:
		n += int(is_severed(zone))
	return n

func share(zone: StringName) -> float:
	if is_limb(zone):
		return float(loads.get(zone, 0.0))
	return float(loads.get(zone, 0.0)) / (limit * float(TUNE.zone_limit[zone]))

## Adds one hit. Returns {zone, stage, previous, kind, severed, fatal}; empty when the zone is already gone.
## `load_value` is weapon damage, for limbs with the weapon's limb factor in it. `along` see cut_of. `gun`: every gun takes limbs
## off, also one whose kind never does (the arc gun, while a live wire only burns).
func hit(bone: String, load_value: float, kind: StringName, along := 0.0, gun := false) -> Dictionary:
	var zone := zone_of(bone)
	var before := int(stages.get(zone, 0))
	if load_value <= 0.0 or not is_finite(load_value) or before == SEVERED:
		return {}
	kinds[zone] = kind
	var now := 0
	var cut := false
	if is_limb(zone):
		var worn := float(loads.get(zone, 0.0))
		var sum := worn + load_value / pool(bone)
		if not gun and not TUNE.sever_at.has(kind):
			sum = maxf(worn, minf(sum, TUNE.limb_blunt_cap))
		loads[zone] = sum
		sum += 0.0001                # ten tenths are a whole
		cut = sum >= 1.0
		now = 3 if sum >= TUNE.limb_bone else (2 if sum >= TUNE.limb_open else 1)
	else:
		loads[zone] = float(loads.get(zone, 0.0)) + load_value * float(TUNE.load_mult.get(kind, 1.0)) * (TUNE.head_load if zone == &"head" else 1.0)
		var s := share(zone)
		now = maxi(3 if s >= TUNE.stage_three else (2 if s >= TUNE.stage_two else 1), int(TUNE.least_stage.get(kind, 1)))
		cut = zone == &"head" and TUNE.sever_at.has(kind) and s >= float(TUNE.sever_at[kind])
	now = maxi(mini(now, int(TUNE.most_stage.get(kind, 3))), before)
	if cut:
		now = SEVERED
		cuts[zone] = cut_of(bone, along)
	stages[zone] = now
	fatal = fatal or _deadly()
	return {"zone": zone, "stage": mini(3, now), "previous": mini(3, before), "kind": kind, "severed": cut, "fatal": fatal}

## A direct cut: blasts and machines that take limbs on death.
func sever(zone: StringName, kind: StringName, cut: int = Cut.UPPER) -> bool:
	if zone == &"torso" or is_severed(zone):
		return false
	stages[zone] = SEVERED
	kinds[zone] = kind
	cuts[zone] = cut
	fatal = fatal or _deadly()
	return true

## A lost limb kills nobody at once (enemy_injury.gd says how long he has left), four of them do.
func _deadly() -> bool:
	if is_severed(&"head") or lost_limbs() >= TUNE.limbs_lost_fatal:
		return true
	return share(&"torso") >= TUNE.torso_destroyed if undead else stage(&"torso") == 3
