extends RefCounted

func _gun(id: String, magazines: int) -> WeaponState:
	var def := load("res://game/data/weapons/%s.tres" % id) as WeaponDef
	var state := WeaponState.new(def, 0)
	state.mag = def.mag_size if magazines > 0 else 0
	state.reserve = maxi(0, magazines - 1) * def.mag_size
	return state

func run() -> Array:
	var failures := []
	var rifle := _gun("ar", 2)
	var pistol := _gun("pistol", 2)
	var burst := _gun("carbine", 2)
	if not (AmmoDrop.weapon_need(rifle) > AmmoDrop.weapon_need(burst) and AmmoDrop.weapon_need(burst) > AmmoDrop.weapon_need(pistol)):
		failures.append("two magazines should reflect category consumption")
	if not is_equal_approx(AmmoDrop.weapon_need(rifle), AmmoDrop.weapon_need(_gun("lmg", 2))):
		failures.append("magazine size should not dominate equal category need")
	var balanced: Array[WeaponState] = [rifle, pistol]
	var split: Array[WeaponState] = [_gun("ar", 4), _gun("pistol", 0)]
	var base := AmmoDrop.drop_chance(balanced, &"rifleman", false)
	var busy := AmmoDrop.drop_chance(balanced, &"rifleman", false, 1.0)
	var fresh := AmmoDrop.drop_chance(balanced, &"rifleman", false, 0.0, 1.0)
	if not (fresh < base and busy > base and busy == AmmoDrop.drop_chance(balanced, &"rifleman", false, 10.0)):
		failures.append("pressure and pickup history must have bounded opposite effects")
	if AmmoDrop.drop_chance(split, &"rifleman", false) <= base:
		failures.append("a stocked weapon masked the other empty weapon")
	if AmmoDrop.drop_chance(balanced, &"heavy", false) <= base or AmmoDrop.drop_chance(balanced, &"rifleman", true) >= base:
		failures.append("heavy and nearby modifiers lost")
	var dry: Array[WeaponState] = [_gun("pump", 0), _gun("sniper", 1)]
	if AmmoDrop.drop_chance(dry, &"rifleman", true, 0.0, 1.0) != 1.0:
		failures.append("last magazine must bypass all supply penalties")
	dry[1].mag = 0
	if AmmoDrop.survival_chance(dry, false) != 0.65 or AmmoDrop.survival_chance(dry, true) != 0.12:
		failures.append("Survival must keep its own economy")
	var tree := Engine.get_main_loop() as SceneTree
	var first := Node.new()
	var second := Node.new()
	var recent := tree.create_timer(AmmoDrop.HISTORY_SECONDS, false, true)
	first.set_meta(AmmoDrop.HISTORY, [recent])
	if not is_equal_approx(AmmoDrop.recent_weight(first), 1.0 / AmmoDrop.HISTORY_LIMIT) or AmmoDrop.recent_weight(second) != 0.0:
		failures.append("pickup history leaked across holders")
	recent.time_left = 0.0
	if AmmoDrop.recent_weight(first) != 0.0:
		failures.append("expired pickups should have no weight")
	first.free()
	second.free()
	return failures
