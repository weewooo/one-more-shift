class_name EnemyReact
extends RefCounted
## Pure reaction state of a human enemy (no nodes, headless testable): poise (stagger after a heavy beating), suppression
## (player rounds cracking past make it sloppy and duck), aim threat (rushers break line when the player draws a bead on
## them) and wounded state. The body feeds it events and reads flags; all time is the owner's LocalTime-scaled dt.

enum Stagger { NONE, FLINCH, STUMBLE, KNEE }

var cfg: EnemyConfig
var poise := 0.0          ## accumulated recent damage (decays); crossing cfg.stagger_threshold staggers
var suppression := 0.0    ## 0..1, rises with near misses, decays
var stagger_t := 0.0      ## s left of the current stagger (movement + fire blocked)
var stagger_kind := Stagger.NONE
var shot := false         ## a bullet caused it: he reels on the spot, nothing pushes him
var stagger_cd := 0.0
var evade_cd := 0.0
var _under_aim := false
var duck_cd := 0.0
var near_misses := 0
var staggers := 0

func _init(config: EnemyConfig = null) -> void:
	cfg = config if config != null else EnemyConfig.new()

func tick(dt: float) -> void:
	poise = maxf(0.0, poise - cfg.poise_recover * dt)
	suppression = maxf(0.0, suppression - cfg.suppression_decay * dt)
	stagger_cd = maxf(0.0, stagger_cd - dt)
	evade_cd = maxf(0.0, evade_cd - dt)
	duck_cd = maxf(0.0, duck_cd - dt)
	if stagger_t > 0.0:
		stagger_t = maxf(0.0, stagger_t - dt)
		if stagger_t <= 0.0:
			stagger_kind = Stagger.NONE

## A weapon hit landed. `legs` = the leg hitboxes took it. Returns the stagger it causes (NONE / STUMBLE / KNEE).
func on_hit(amount: float, legs: bool, lethal: bool) -> Stagger:
	if lethal or cfg.stagger_threshold <= 0.0:
		return Stagger.NONE
	poise += amount * (cfg.leg_poise_factor if legs else 1.0)
	suppression = minf(1.0, suppression + 0.25)
	if stagger_cd > 0.0 or poise < cfg.stagger_threshold:
		return Stagger.NONE
	poise = 0.0
	stagger_cd = cfg.stagger_cooldown
	staggers += 1
	stagger_kind = Stagger.KNEE if legs else Stagger.STUMBLE
	stagger_t = cfg.knee_time if legs else cfg.stumble_time
	return stagger_kind

## A player round passed `miss_dist` metres from the chest without hitting. Adds suppression (closer = more).
func on_near_miss(miss_dist: float, radius := 1.6) -> void:
	if miss_dist >= radius:
		return
	near_misses += 1
	suppression = minf(1.0, suppression + (1.0 - miss_dist / radius) * 0.45 * (1.0 - cfg.suppression_resist))

func staggered() -> bool:
	return stagger_t > 0.0

## Should it duck into cover now (heavily suppressed, not right after the last duck)?
func wants_duck() -> bool:
	if staggered() or cfg.suppression_resist >= 0.99 or duck_cd > 0.0 or suppression < 0.7:
		return false
	duck_cd = 6.0
	return true

## Spread multiplier from suppression: rounds go wide while it is under fire.
func spread_mult() -> float:
	return 1.0 + suppression * 1.6 * (1.0 - cfg.suppression_resist)

## Longer pause between bursts while suppressed.
func pause_mult() -> float:
	return 1.0 + suppression * 0.8 * (1.0 - cfg.suppression_resist)

## Is the player's aim ray (`origin`, unit `dir`) on this enemy's chest (within `radius` m), in front of the camera?
static func aimed_at(origin: Vector3, dir: Vector3, chest: Vector3, radius := 0.9) -> bool:
	var rel := chest - origin
	var along := rel.dot(dir)
	if along <= 0.5:
		return false
	return (rel - dir * along).length() < radius

## Perpendicular distance of point `p` from the segment origin + dir * [0, length] (INF behind the origin).
static func miss_distance(origin: Vector3, dir: Vector3, length: float, p: Vector3) -> float:
	var along := (p - origin).dot(dir)
	if along <= 0.0 or along > length:
		return INF
	return (p - origin - dir * along).length()

## Rusher break: when aimed at beyond close range, sidestep (cooldown). Returns true when it should evade now.
func want_evade(aimed: bool, dist: float) -> bool:
	if not aimed or dist < 3.5:
		_under_aim = false
		return false
	if cfg.evade_chance <= 0.0 or evade_cd > 0.0 or staggered():
		return false
	# Break the line on acquisition. Sustained aim warrants a second dodge only under fire.
	if _under_aim and suppression < 0.7:
		return false
	_under_aim = true
	evade_cd = cfg.evade_cooldown
	return true

## Below this health fraction it limps: slower, more careful.
func speed_mult(health_frac: float) -> float:
	if health_frac > cfg.wounded_frac or cfg.wounded_frac <= 0.0:
		return 1.0
	return cfg.wounded_speed
