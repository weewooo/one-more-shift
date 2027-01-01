extends RefCounted

const Kiln := preload("res://game/weapons/kiln_arsenal.gd")
const Progress := preload("res://game/progress/attachment_progress.gd")

func run() -> Array:
	var failures := []
	for id: StringName in Kiln.SPECIAL:
		if id in Loadout.available() or Loadout.is_valid_pair(id, &"ar"):
			failures.append("Zombie receiver leaked into the normal bench: %s" % id)
	for list: Array in [Loadout.WEAPONS, Loadout.FIELD, Kiln.SPECIAL.keys()]:
		for id: StringName in list:
			_check_upgrade(id, failures)
	# docs/MODES.md, Zombie: "wall rifle 36, first refit 63, second refit 108".
	var first := Kiln.upgrade(Kiln.stock(&"carbine"))
	if Kiln.stock(&"carbine").damage != 36.0 or first.damage != 63.0 or Kiln.upgrade(first).damage != 108.0:
		failures.append("Wall rifle left the refit damage of docs/MODES.md")
	var arc := Kiln.stock(&"kiln_arc")
	var pump := Kiln.stock(&"kiln_scatter")
	if arc.auto or arc.burst_size != 1 or arc.pellets != 1 or arc.reload_kind != &"mag" or arc.damage != 46:
		failures.append("Rivet Arc must be a semi-automatic that hits below the Sable")
	if pump.mag_size != 8 or pump.pellets != 8 or pump.reload_kind != &"rounds" or pump.damage != 10:
		failures.append("Furnace 8 tube or volley changed")
	if Kiln.effect(arc.id) != &"chain_spark" or Kiln.effect(pump.id) != &"hot_pellets":
		failures.append("Wrong primary effect identities")
	var tube := WeaponState.new(pump)
	tube.mag = 6
	tube.start_reload()
	tube.tick(0.5)
	if tube.cancel_reload() != 1 or tube.mag != 7 or tube.reserve != pump.reserve_max - 1:
		failures.append("Cancel should retain exactly one inserted shell")
	var cycle := WeaponState.new(Kiln.stock(&"carbine"))
	cycle.try_fire()
	Kiln.install(cycle, Kiln.upgrade(cycle.def))
	if cycle.burst_left != 0 or cycle.cooldown < cycle.def.burst_recovery:
		failures.append("Refit should not issue a queued burst or bypass recovery")
	var cfg := ConfigFile.new()
	Progress.credit(cfg, arc.id, true, false)
	Progress.credit(cfg, &"ar", false, false, true)
	if Progress.mastery(cfg, "ar") != 0 or Progress.mastery(cfg, "kiln_arc") != 0:
		failures.append("Exclusive and upgraded receivers cannot award bench mastery")
	if Progress.mastery(cfg, "dispatch") != 2 or Progress.mastery(cfg, "sightline") != 1:
		failures.append("Direct Zombie kills still earn universal achievements")
	Progress.credit(cfg, &"ar", false, false)
	if Progress.mastery(cfg, "ar") != 1:
		failures.append("Normal bench mastery stopped counting direct shots")
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null and tree.root.has_node("GameSettings"):
		_check_holder(tree, failures)
	return failures

## Every stored value of a resource and of the resources inside it.
func _values(res: Resource) -> Dictionary:
	var out := {"meta": res.get_meta_list()}
	for p in res.get_property_list():
		if p.usage & PROPERTY_USAGE_STORAGE:
			var v: Variant = res.get(p.name)
			if v is Array or v is Dictionary:
				v = v.duplicate(true)
			out[p.name] = _values(v) if v is Resource and not v is Script else v
	return out

func _check_upgrade(id: StringName, failures: Array) -> void:
	var base := Kiln.stock(id)
	var sibling := Kiln.stock(id)
	if base == null or base == sibling or base.feel == sibling.feel:
		failures.append("Independent stock required for %s" % id)
		return
	var shared: WeaponDef = Kiln.SPECIAL[id] if Kiln.SPECIAL.has(id) else load(Loadout.def_path(id))
	var untouched := _values(shared)
	var slot := WeaponState.new(base)
	slot.mag_size_mult = 1.5
	for level in [1, 2]:
		var quote := Kiln.quote(slot.def, 1)
		if quote.slot != 1 or quote.gun != slot.def or quote.cost != 2500 * level or quote.tier != level:
			failures.append("Incorrect tier quote for %s" % id)
		slot.mag = 0
		slot.start_reload()
		var old := slot.def
		var next := Kiln.upgrade(old)
		if not Kiln.install(slot, next) or Kiln.install(slot, next):
			failures.append("Tier installation must be one step and idempotent on retry")
		slot.tick(10.0)
		if slot.mag != slot.mag_cap() or slot.reserve != slot.def.reserve_max or slot.reloading:
			failures.append("Old reload leaked across a refit on %s" % id)
		# Two barrels round up to 3 at both tiers (KilnArsenal.CAPACITY).
		if next.damage <= old.damage or (next.mag_size <= old.mag_size and shared.mag_size > 2) or next.reserve_max <= old.reserve_max or next.recoil_pitch >= old.recoil_pitch:
			failures.append("Missing stat progression on %s" % id)
		# Every tier counts from the stock damage, with a least damage per shot for light guns.
		var want := maxf(shared.damage * [1.75, 3.0][level - 1], [54.0, 90.0][level - 1] / shared.pellets)
		if not is_equal_approx(next.damage, want):
			failures.append("Tiers compounded on %s: %.1f instead of %.1f at tier %d" % [id, next.damage, want, level])
		var info := {}
		Kiln.mark_hit(next, info)
		if info.kiln_tier != level or info.get("kiln_effect", &"") != Kiln.effect(id):
			failures.append("Wrong attack identity on %s" % id)
		if next.reload_kind == &"rounds":
			slot.mag = 0
			slot.start_reload()
			var times := WeaponState.reload_plan(slot.reload_total, slot.reload_rounds)
			if times[-2] >= times[-1] or times[-1] >= slot.reload_total:
				failures.append("Tiered reload insert exceeds close cue on %s" % id)
			slot.tick(10.0)
	if not Kiln.quote(slot.def, 1).is_empty() or Kiln.upgrade(slot.def) != null:
		failures.append("Third tier must be rejected")
	if Kiln.tier(base) != 0 or _values(shared) != untouched or sibling.damage != shared.damage or base.damage != shared.damage:
		failures.append("Stock mutated on %s" % id)

func _check_holder(tree: SceneTree, failures: Array) -> void:
	var saved: Variant = tree.get_meta(&"oms_survival") if tree.has_meta(&"oms_survival") else null
	tree.set_meta(&"oms_survival", true)
	var holder = load("res://game/weapons/weapon_holder.gd").new()
	tree.root.add_child(holder)
	var stale: Dictionary = holder.survival_upgrade_quote()
	holder.survival_buy(Kiln.stock(&"kiln_arc"))
	if holder.survival_upgrade(stale) or holder.survival_tier() != 0:
		failures.append("An old quote must not follow the player to a different gun")
	if not holder.survival_upgrade() or holder.survival_tier() != 1 or holder.survival_tier(0) != 0:
		failures.append("Forge must modify only the held weapon")
	if holder.current_def() != holder.state().def or holder.view.kiln_tier != 1:
		failures.append("Weapon slot, state and view diverged")
	holder._swap(0)
	holder._swap(1)
	if holder.survival_tier() != 1:
		failures.append("Holstering lost the upgrade")
	holder.survival_buy(Kiln.stock(&"kiln_scatter"))
	if holder.survival_tier() != 0 or holder.current_def().id != &"kiln_scatter":
		failures.append("Replacement inherited the previous receiver's tier")
	holder.free()
	tree.set_meta(&"oms_survival", saved)
