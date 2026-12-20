extends RefCounted
## Stable pairs chosen from the same workshop parts the player can recover.
const Mods = preload("res://game/weapons/attachment_catalog.gd")
const PAIRS := {
	&"revolver": [["brake", "wrap"], ["extension", "brace"], ["rail", "quickgrip"]],
	&"dmr": [["extension", "brace"], ["extension", "quickgrip"], ["brace", "wrap"], ["brake", "rail"]],
	&"lmg": [["brake", "brace"], ["extension", "wrap"], ["rail", "quickgrip"]],
	&"carbine": [["brake", "rail"], ["extension", "wrap"], ["brace", "quickgrip"]],
	&"sniper": [["extension", "brace"], ["extension", "wrap"], ["brace", "wrap"], ["brake", "rail"], ["extension", "quickgrip"]],
	&"ar": [["brake", "brace"], ["extension", "wrap"], ["rail", "wrap"], ["brace", "quickgrip"]],
	&"smg": [["brake", "rail"], ["extension", "quickgrip"], ["rail", "wrap"], ["brace", "quickgrip"]],
	&"pump": [["brace", "quickgrip"], ["rail", "wrap"], ["brake", "quickgrip"], ["extension", "quickgrip"]],
}

static func select_parts(cfg: EnemyConfig, seed_: int) -> Array[String]:
	if cfg.melee_range > 0.0 or not PAIRS.has(cfg.weapon):
		return []
	var choices: Array = PAIRS[cfg.weapon]
	var index := posmod(hash([cfg.role, cfg.weapon, seed_]), choices.size())
	return Mods.sanitize(cfg.weapon, choices[index])

## AI recovers between bursts. Map the workshop's reload changes to only part of
## that pause. The weapon's damage, pellet pattern and warning times stay stock.
static func tune(cfg: EnemyConfig, ids: Array) -> float:
	if ids.is_empty():
		return 1.0
	var stock := Loadout.def_for(cfg.weapon)
	var gun := Mods.apply(stock, ids)
	var reach := gun.range_m / maxf(stock.range_m, 0.01)
	var cap := cfg.fire_range if cfg.pellets > 1 else cfg.sight_range
	cfg.fire_range = minf(cap, cfg.fire_range * reach)
	cfg.spread_tighten_time *= stock.recoil_recovery / maxf(gun.recoil_recovery, 0.01)
	cfg.spread_min_deg *= lerpf(1.0, gun.recoil_pitch / maxf(stock.recoil_pitch, 0.01), 0.5)
	return lerpf(1.0, gun.reload_time / maxf(stock.reload_time, 0.01), 0.35)
