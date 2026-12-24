extends RefCounted
## How firmly a LIVING enemy stands under fire (pure, no nodes). Every hit takes some of it, by the push of the weapon and the part it hits,
## and it comes back within RECOVER seconds. Every hit bends him (struggle.gd). When nothing is left he goes down with
## working arms, lies a moment and gets up again. Nothing here is drawn by lot.

const Push := preload("res://game/data/enemies/bullet_push.gd")
enum { FIRM, STANDS, FALLS }
const FULL := 165.0             ## push that takes everything: six pellets from close by, a sniper round
const CURVE := 1.0
const PART := {&"legs": 1.7, &"head": 1.2, &"l_arm": 0.5, &"r_arm": 0.5}
const RECOVER := 1.5            ## s from nothing to full, once the fire has stopped for
const PAUSE := 0.35             ## s
const BLOW := 0.9               ## takes him down even right after he got up
const SURE := 2.0               ## s after getting up in which small hits cannot take him down again

var left := 1.0
var sure := 0.0
var _since := 9.0
var weight := 1.0               ## how much a hit counts for this body, 0 = nothing brings him down

func setup(config: EnemyConfig, infected: bool) -> void:
	weight = 0.75 if infected else 1.0
	if config.heavyweight or config.role == &"infected_elite":
		weight = 0.0
	elif config.role == &"heavy" or config.shield:
		weight = 0.3

static func cost(info: Dictionary, region: StringName) -> float:
	var push := Push.dead(info.get("weapon") as WeaponDef) * maxi(1, int(info.get("pellet_hits", 1)))
	var out := pow(push / FULL, CURVE) * float(PART.get(region, 1.0))
	return out * (0.6 if info.get("helmet", false) or info.get("armor", false) else 1.0)

func hit(info: Dictionary, region: StringName) -> int:
	var lost := cost(info, region) * weight
	left -= lost
	_since = 0.0
	if left <= 0.0:
		left = 0.0
		if sure <= 0.0 or lost >= BLOW:
			return FALLS
	return STANDS if weight > 0.0 else FIRM

func tick(dt: float) -> void:
	_since += dt
	if _since > PAUSE:
		left = minf(1.0, left + dt / RECOVER)
	sure = maxf(0.0, sure - dt)

func up_again() -> void:
	left = 1.0
	sure = SURE
