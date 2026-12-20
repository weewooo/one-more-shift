extends RefCounted

const Ability := preload("res://game/player/grenade_ability.gd")
const PISTOL := preload("res://game/data/weapons/pistol.tres")

func run() -> Array:
	var failures := []
	var ability := Ability.new()
	ability.throw_phase = 0.0
	ability.cooldown_left = Ability.COOLDOWN
	ability.tick(Ability.THROW_TIME * (Ability.RELEASE + 0.01))
	if ability.throw_phase < Ability.RELEASE:
		failures.append("Release must leave the hand busy through follow-through")
	ability.tick(Ability.THROW_TIME * (1.0 - Ability.RELEASE))
	if ability.throw_phase >= 0.0 or ability.is_ready():
		failures.append("The hand must be free well before the grenade recharges")
	ability.free()
	for after_insert in [false, true]:
		var stock := WeaponState.new(PISTOL)
		stock.mag = 1
		var total := stock.mag + stock.reserve
		stock.start_reload()
		stock.tick(PISTOL.reload_time * (WeaponState.MAG_IN_FRAC + (0.01 if after_insert else -0.01)))
		stock.cancel_reload()
		if stock.mag != (stock.mag_cap() if after_insert else 1) or stock.mag + stock.reserve != total:
			failures.append("Cancel must retain exactly the rounds already inserted")

	# The scene smoke runs this part after the autoloads are ready.
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null or not tree.root.has_node("GameSettings"):
		return failures
	var actor = load("res://game/player/player.tscn").instantiate()
	var holder = actor.get_node("CameraRig/Camera3D/WeaponHolder")
	holder.defs.append(PISTOL)
	tree.root.add_child(actor)
	var grenade: Ability = actor.grenade
	var weapon: WeaponState = holder.state()
	weapon.mag = 1
	holder._start_reload()
	holder.rig.set_ads(true, 0.6)
	holder._fire_buffer = 0.2
	if not grenade.try_throw() or not holder._throw_locked():
		failures.append("Accepted throw must lock the holder immediately")
	if holder.rig.ads or weapon.reloading or holder._fire_buffer > 0.0 or not holder._rl_times.is_empty() or not holder._rl_names.is_empty():
		failures.append("Throw must clear ADS, buffered fire and reload cues together")
	holder.view.inspect_t = 0.2
	holder.view.update_view(0.01, 0.0, true, true, 0.1, true)
	if not holder.view._throwing or holder.view.inspect_t >= 0.0 or holder.view._reload_t >= 0.0:
		failures.append("Throw pose must take precedence over inspect and reload")
	holder._fire_buffer = 0.2
	holder._try_fire()
	if holder._start_reload() or holder._fire_buffer > 0.0 or weapon.mag != 1 or holder.shots_fired != 0:
		failures.append("A blocked trigger must neither fire nor queue a delayed shot")
	grenade.interrupt()
	if holder._throw_locked() or not holder._start_reload() or grenade.try_throw() or not weapon.reloading:
		failures.append("A rejected throw during cooldown must leave the reload intact")
	actor.free()
	return failures
