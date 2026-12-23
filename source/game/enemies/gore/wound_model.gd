class_name WoundModel
extends RefCounted
## Wound rules without nodes: load per zone, stages, severing and death. Never reads graphics or gore settings, so host and
## replicas agree and a player with gore off plays the same game.

const ZONES: Array[StringName] = [&"head", &"torso", &"arm_l", &"arm_r", &"leg_l", &"leg_r"]
const SEVERED := 4
const TUNE: WoundTuning = preload("res://game/data/gore/wound_tuning.tres")
const KINDS: Array[StringName] = [&"bullet", &"puncture", &"tear", &"blast", &"crush", &"slice", &"impale", &"burn", &"shock"]

var undead := false
var limit := 76.0
var loads := {}
var stages := {}
var kinds := {}
var low := {}            ## limb cut below the elbow or knee
var fatal := false

func setup(threshold: float, health: float, is_undead: bool) -> void:
	undead = is_undead
	limit = maxf(1.0, threshold) * clampf(health / TUNE.health_reference, 1.0, TUNE.toughness_max)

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

func lost_limbs() -> int:
	var n := 0
	for zone in [&"arm_l", &"arm_r", &"leg_l", &"leg_r"]:
		n += int(is_severed(zone))
	return n

func share(zone: StringName) -> float:
	return float(loads.get(zone, 0.0)) / (limit * float(TUNE.zone_limit[zone]))

## Adds one hit. Returns {zone, stage, previous, kind, severed, fatal}; empty when the zone is already gone.
func hit(bone: String, load_value: float, kind: StringName) -> Dictionary:
	var zone := zone_of(bone)
	var before := int(stages.get(zone, 0))
	if load_value <= 0.0 or not is_finite(load_value) or before == SEVERED:
		return {}
	var amount := load_value * float(TUNE.load_mult.get(kind, 1.0)) * (TUNE.head_load if zone == &"head" else 1.0)
	loads[zone] = float(loads.get(zone, 0.0)) + amount
	kinds[zone] = kind
	var s := share(zone)
	var now := 3 if s >= TUNE.stage_three else (2 if s >= TUNE.stage_two else 1)
	now = mini(maxi(now, int(TUNE.least_stage.get(kind, 1))), int(TUNE.most_stage.get(kind, 3)))
	now = maxi(now, before)
	var cut: bool = zone != &"torso" and TUNE.sever_at.has(kind) and s >= float(TUNE.sever_at[kind])
	if cut:
		now = SEVERED
		low[zone] = is_low(bone)
	stages[zone] = now
	fatal = fatal or _deadly(zone)
	return {"zone": zone, "stage": mini(3, now), "previous": mini(3, before), "kind": kind, "severed": cut, "fatal": fatal}

## A direct cut: blasts and machines that take limbs on death.
func sever(zone: StringName, kind: StringName, below := false) -> bool:
	if zone == &"torso" or is_severed(zone):
		return false
	stages[zone] = SEVERED
	kinds[zone] = kind
	low[zone] = below
	fatal = fatal or _deadly(zone)
	return true

func _deadly(zone: StringName) -> bool:
	if is_severed(&"head"):
		return true
	if undead:
		return lost_limbs() >= TUNE.limbs_lost_fatal or share(&"torso") >= TUNE.torso_destroyed
	return is_severed(zone) or stage(&"torso") == 3
