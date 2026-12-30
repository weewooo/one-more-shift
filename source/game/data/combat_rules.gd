class_name CombatRules
extends Resource
## Per-mode limits on top of CombatTuning. The default values are the generous feel. A mode that needs less hands its own
## copy to `use` with a node that lives as long as the mode. When that node leaves the tree the default rules are back.

@export var hook := true                   ## false: this mode has no hook, neither rope nor pull nor marker

@export_group("Sling and magnet")
@export var magnet_mult := 1.0             ## on top of the player's magnet setting, 0 = no magnet
@export var hook_assist_mult := 1.0        ## on top of the player's hook assist setting, 0 = exact aim only
@export var sling_hold_time := 6.0         ## s a soldier can be held on the hook, then he tears himself free
@export var sling_cooldown := 1.0          ## s until the hook can grab again after a throw
@export var sling_speed_mult := 1.0
@export var throw_hits := 1                ## enemies one thrown body can knock over (0 or 1)
@export_group("Strong enemies")
@export var strong_health := 0.0           ## max_health from which an enemy counts as strong, 0 = nobody
@export var strong_can_hang := true        ## false: holding the key only pulls a strong enemy, he is never held
@export var strong_magnet := true          ## false: hazards do not attract strong enemies
@export_range(0.0, 1.0) var strong_hazard_damage := 1.0   ## share of max_health one hazard contact takes, 1 = kill
@export var strong_hazard_gap := 1.2       ## s until the next hazard contact can hurt the same strong enemy
@export var can_rip_parts := true          ## false: the hook never tears shields off
@export_group("Rewards")
@export var trap_points := 1.0             ## factor on the points of environmental kills

static var _owner: WeakRef
static var _rules: CombatRules
static var _standard: CombatRules

static func use(owner: Node, rules: CombatRules) -> void:
	_owner = weakref(owner)
	_rules = rules

static func current() -> CombatRules:
	var owner := _owner.get_ref() as Node if _owner != null else null
	if _rules != null and owner != null and owner.is_inside_tree():
		return _rules
	if _standard == null:
		_standard = CombatRules.new()
	return _standard

func is_strong(n: Node) -> bool:
	if strong_health <= 0.0 or not is_instance_valid(n):
		return false
	var health: Variant = n.get("damageable")
	return health is Damageable and health.max_health >= strong_health
