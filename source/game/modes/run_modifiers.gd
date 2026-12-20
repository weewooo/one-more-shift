class_name RunModifiers
extends RefCounted
## Arena roguelike run modifiers: plain multipliers that gameplay reads. No autoload: the active instance lives in tree meta
## `run_modifiers`; `RunModifiers.of(tree)` returns it, or a neutral instance when no arena run is active (Endless/Training).
## All values are 1.0 / 0.0 / false = neutral. Gameplay only multiplies; never writes.

const TUNE := preload("res://game/data/arena_rewards.tres")
var base_reload_speed := 1.0

const META := &"run_modifiers"

var damage_mult := 1.0            ## weapon damage dealt by the player
var headshot_mult := 1.0          ## extra multiplier on HEAD zone hits (on top of damage_mult)
var fire_rate_mult := 1.0         ## rounds/s multiplier (cooldown / mult)
var mag_size_mult := 1.0          ## magazine capacity multiplier (round up)
var reload_speed_mult := 1.0      ## >1 = faster reload
var kick_distance_mult := 1.0     ## kick launch speed / reach
var kick_force_mult := 1.0        ## kick damage + impulse
var super_kick_charges := 0       ## stored super kicks (kick that launches x3, pierces through enemies); consumed one per kick
var super_kick_mult := 3.0        ## force multiplier of a super kick
var lash_range_mult := 1.0
var lash_cooldown_mult := 1.0     ## <1 = faster
var slowmo_window_mult := 1.0     ## per-entity slow-mo duration multiplier (LocalTime)
var max_health_bonus := 0.0       ## added to PlayerHealth max
var regen_enabled := false        ## arena default: no passive regen; the trade-off upgrade turns it on at a cost
var regen_rate_mult := 1.0
var ammo_drop_mult := 0.5         ## scales drop chance/size from kills and skillshot ammo rewards (arena: scarce)
var health_drop_mult := 0.4       ## scales health pickup chance/size (arena: scarce)
var damage_taken_mult := 1.0
var taken: Array = []             ## upgrade ids picked so far (with repeats)

static func of(tree: SceneTree) -> RunModifiers:
	if tree != null and tree.has_meta(META):
		return tree.get_meta(META) as RunModifiers
	return RunModifiers.new_neutral()

## Neutral values: what Endless/Training use (drops 1.0, regen as the player tuning says).
static func new_neutral() -> RunModifiers:
	var m := RunModifiers.new()
	m.regen_enabled = true
	m.ammo_drop_mult = 1.0
	m.health_drop_mult = 1.0
	return m

static func install(tree: SceneTree, m: RunModifiers) -> void:
	tree.set_meta(META, m)

static func clear(tree: SceneTree) -> void:
	if tree.has_meta(META):
		tree.remove_meta(META)

func count(id: StringName) -> int:
	return taken.count(id)

func to_dict() -> Dictionary:
	var d := {}
	for p in get_property_list():
		if p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			d[p["name"]] = get(p["name"])
	return d


func update_reload(sliding: bool) -> void:
	reload_speed_mult = base_reload_speed
	if sliding and count(&"slide_reload") > 0:
		reload_speed_mult *= TUNE.slide_reload_mult

func trap_reward() -> void:
	if count(&"salvage") > 0 and super_kick_charges < TUNE.trap_charge_limit:
		super_kick_charges += 1

func movement(base: MovementTuning) -> MovementTuning:
	var t := base.duplicate() as MovementTuning
	var slide := count(&"drift")
	var swing := count(&"sling")
	t.slide_steer_rate *= 1.0 + TUNE.steer_bonus * slide
	t.slide_friction_ramp *= 1.0 + TUNE.slide_ramp_bonus * slide
	t.reel_ang_momentum = minf(1.0, base.reel_ang_momentum + TUNE.momentum_bonus * swing)
	t.grapple_cap_grace += TUNE.release_bonus * swing
	return t
