extends RefCounted

func run() -> Array:
	var failures := []
	# The pure runner executes in SceneTree._init, before any autoloads exist.
	# The integrated viewmodel scene runs the holder checks below after startup.
	var stock := WeaponState.new(preload("res://game/data/weapons/pistol.tres"))
	if stock.def.id != &"pistol" or stock.def.optic != &"iron" or stock.mag != 12 or stock.reserve != 36:
		failures.append("Stock survival handgun must start loaded with irons")
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null or not tree.root.has_node("GameSettings"):
		return failures
	var saved: Variant = tree.get_meta(&"oms_survival") if tree.has_meta(&"oms_survival") else null
	var saved_mods: Variant = tree.get_meta(RunModifiers.META) if tree.has_meta(RunModifiers.META) else null
	var mods := RunModifiers.new_neutral()
	mods.mag_size_mult = 1.5
	tree.set_meta(RunModifiers.META, mods)
	tree.set_meta(&"oms_survival", true)
	var holder = load("res://game/weapons/weapon_holder.gd").new()
	var rifle := preload("res://game/data/weapons/ar.tres")
	var pump := preload("res://game/data/weapons/pump.tres")
	holder.defs.append(rifle)
	holder.defs.append(pump)
	tree.root.add_child(holder)
	if holder.defs.size() != 1 or holder.current_def().id != &"pistol" or holder.current_def().optic != &"iron":
		failures.append("Survival must start with a single stock Gale P9")
	if holder.view.style != &"pistol" or holder.view.anim.slide == null or holder.view.anim.mag == null:
		failures.append("Gale P9 requires its own slide and magazine")
	var pistol: WeaponState = holder.state()
	var spare: int = preload("res://game/modes/survival_rules.gd").TUNE.reserves[&"pistol"]
	if pistol.mag != 12 or pistol.reserve != spare:
		failures.append("Survival must start with 12 loaded and %d in reserve" % spare)
	holder._swap(1)
	if holder.current != 0 or holder.state() != pistol:
		failures.append("An empty second slot must leave the Gale P9 equipped")
	pistol.mag = 0
	holder._start_reload()
	if not holder.view.anim.slide_locked or holder.view.reload_events != [&"mag_out", &"mag_in", &"charge"]:
		failures.append("Empty Gale P9 needs a locked slide and a box magazine reload")
	holder.survival_buy(rifle)
	if holder.states.size() != 2 or holder.views.size() != 2 or holder._reward_carry.size() != 2 or holder.current != 1:
		failures.append("Second slot not initialized")
	if pistol.reloading or holder.state().mag != holder.state().mag_cap() or holder.current_def().id != rifle.id or holder.state().reserve != preload("res://game/modes/survival_rules.gd").TUNE.reserves[rifle.id]:
		failures.append("Wall purchase did not equip a loaded rifle")
	holder.survival_buy(pump)
	if holder.states[0] != pistol or holder.current_def().id != pump.id or holder.view != holder.views[1]:
		failures.append("Buying at capacity must replace only the held weapon")
	# A simultaneous reload and sustained attack both keep their current state.
	pistol.mag = 0
	pistol.reserve = 1
	pistol.start_reload()
	var reload_time := pistol.reload_left
	var firing: WeaponState = holder.state()
	firing.mag = 3
	firing.reserve = 5
	firing.cooldown = 0.13
	holder.grant_max_ammo()
	if firing.mag != 3 or firing.reserve != firing.def.reserve_max or firing.cooldown != 0.13:
		failures.append("MAX AMMO interrupted fire or altered magazine")
	if not pistol.reloading or pistol.mag != 0 or pistol.reserve != pistol.def.reserve_max or pistol.reload_left != reload_time:
		failures.append("MAX AMMO interrupted holstered reload")
	pistol.tick(10.0)
	if pistol.mag != 1 or pistol.reserve != pistol.def.reserve_max - 1:
		failures.append("MAX AMMO replaced the reload insert plan")
	holder.free()
	tree.set_meta(&"oms_survival", saved)
	tree.set_meta(RunModifiers.META, saved_mods)
	return failures
