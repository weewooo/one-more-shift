extends RefCounted
## Body shots to kill, every gun against every enemy (owner 2026-12-31: "vielleicht 1, 2 Schuss weniger bei einer AR", heads as they
## were). The environment variable OMS_TABLE prints the whole table: before (body_multiplier 1) > now.
const Rules := preload("res://game/modes/survival_rules.gd")
const GUNS := ["ar", "carbine", "smg", "midge", "lmg", "tacker", "pistol", "kiln_arc", "revolver", "ridgeback", "dmr", "sniper", "pump", "splitter", "kiln_scatter"]
const FOES := ["rifleman", "flanker", "rusher", "marksman", "shotgunner", "shieldbearer", "heavy", "brute", "infected", "infected_runner", "infected_elite"]
const WAVES := [1, 5, 10]
const HEADS := {"ar": 56.0, "carbine": 66.6, "smg": 36.0, "midge": 28.9, "lmg": 56.1, "tacker": 50.0, "pistol": 52.0, "kiln_arc": 82.8, "revolver": 137.5}
const NEAR := 8.0
const PELLETS := 0.62         ## share of a shotgun load that lands, as in sim_zombie_rounds.gd

static func shots(gun: WeaponDef, health: float, armor: float) -> int:
	return ceili(health / (gun.damage_at(WeaponDef.Zone.BODY, NEAR) * (1.0 - armor) * (gun.pellets * PELLETS if gun.pellets > 1 else 1.0)) - 0.0001)

func run() -> Array:
	var out: Array = []
	var foes := {}
	for id: String in FOES:
		var cfg := load("res://game/data/enemies/%s.tres" % id) as EnemyConfig
		foes[id] = [cfg.max_health, cfg.armor]
	for wave: int in WAVES:
		foes["zombie r%d" % wave] = [Rules.health(wave), 0.0]
	var table := OS.has_environment("OMS_TABLE")
	if table:
		print("BODY | gun | " + " | ".join(PackedStringArray(foes.keys())) + " |")
	for id: String in GUNS:
		var gun := load("res://game/data/weapons/%s.tres" % id) as WeaponDef
		var old := gun.duplicate() as WeaponDef
		old.body_multiplier = 1.0
		var row: Array[String] = []
		for foe: String in foes:
			var was := shots(old, foes[foe][0], foes[foe][1])
			var now := shots(gun, foes[foe][0], foes[foe][1])
			row.append("%d>%d" % [was, now] if was != now else str(now))
			if was > 1 and now == 1:
				out.append("%s kills a %s with one body shot, it needed %d" % [id, foe, was])
		if table:
			print("BODY | %s x%.2f | %s |" % [id, gun.body_multiplier, " | ".join(PackedStringArray(row))])
		if HEADS.has(id) and not is_equal_approx(gun.damage_at(WeaponDef.Zone.HEAD, 0.0), HEADS[id]):
			out.append("%s: head damage changed to %.1f" % [id, gun.damage_at(WeaponDef.Zone.HEAD, 0.0)])
		if gun.body_multiplier > 1.0 and gun.head_multiplier < gun.body_multiplier * 1.4:
			out.append("%s: a head shot is hardly worth more than the body" % id)
		_limb(out, id, gun)
	var ar := load("res://game/data/weapons/ar.tres") as WeaponDef
	for want: Array in [["rifleman", 3], ["rusher", 2], ["heavy", 8]]:
		if shots(ar, foes[want[0]][0], foes[want[0]][1]) != want[1]:
			out.append("AR needs %d body shots for a %s instead of %d" % [shots(ar, foes[want[0]][0], foes[want[0]][1]), want[0], want[1]])
	return out

## A limb never takes more health than the trunk, and its own pool still sees the plain damage: nothing comes off sooner.
func _limb(out: Array, id: String, gun: WeaponDef) -> void:
	var hit := gun.damage_at(WeaponDef.Zone.BODY, NEAR, &"arm_l")
	var info := {"weapon": gun, "hit_bone": EnemyRig.P + "LeftArm"}
	if gun.pellets > 1:
		hit *= EnemyTrauma.PELLET_LIMB
		info["pellet_zones"] = {&"arm_l": 1}
	var pool: float = EnemyTrauma.limb_damage(info, hit).get(&"arm_l", 0.0)
	if not is_equal_approx(pool, gun.damage * gun.falloff_mult(NEAR)):
		out.append("%s: %.1f damage against the limb pool instead of %.1f" % [id, pool, gun.damage])
	if hit > gun.damage_at(WeaponDef.Zone.BODY, NEAR, &"torso") + 0.001:
		out.append("%s: limbs take more than the trunk" % id)
