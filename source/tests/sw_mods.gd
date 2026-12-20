extends Node
## Run only with an isolated, empty user:// profile. No editor import is needed.
const Mods = preload("res://game/weapons/attachment_catalog.gd")
const Fittings = preload("res://game/weapons/attachment_visuals.gd")
const Progress = preload("res://game/progress/attachment_progress.gd")
const Drop = preload("res://game/combat/weapon_drop.gd")
const U = preload("res://tests/combat_util.gd")
var failures := 0

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("MODS FAIL ", message)

func _catalog() -> void:
	var total := 0
	for id in Loadout.WEAPONS:
		var base := Loadout.def_for(id)
		var original := _stats(base)
		_check(Mods.sanitize(id, [9, "invalid", "brake", "extension", "brake", "wrap", "rail"]) == ["brake", "wrap"], "Slot or count limit")
		for first in Mods.IDS:
			_check(Mods.compatible(id, first) and not Mods.slot_of(first).is_empty(), "Missing slot")
			for second in Mods.IDS:
				var chosen := [first] if first == second else [first, second]
				if first != second and Mods.slot_of(first) == Mods.slot_of(second):
					continue
				var item := Mods.apply(base, chosen)
				var repeated := Mods.apply(item, chosen)
				var reset := Mods.apply(item, [])
				_check(Mods.ids_of(item) == chosen and item != base, "Fitted definition identity")
				_check(_stats(item) != original and _stats(repeated) == _stats(item), "Missing or stacked modifier")
				_check(_stats(base) == original and _stats(reset) == original and Mods.ids_of(reset).is_empty(), "Stock mutation")
				_check(item.optic == base.optic and item.damage == base.damage and item.fire_interval == base.fire_interval, "Optic or fire change")
				_check(item.pellets == base.pellets and item.mag_size == base.mag_size and item.reserve_max == base.reserve_max, "Ammo change")
				total += 1
	_check(total == 30 * Loadout.WEAPONS.size() and Mods.sanitize(&"missing", ["rail"]).is_empty(), "Catalog coverage")
	print("MODS ordered builds=", total)

func _models() -> void:
	var total := 0
	for id in Loadout.WEAPONS:
		var inst := RevolverView.weapon_model(id)
		var muzzle := inst.find_child("Muzzle", true, false) as Node3D
		_check(muzzle != null, "Missing muzzle marker on " + String(id))
		if muzzle == null:
			inst.free()
			continue
		var stock := muzzle.position
		for part in Mods.IDS:
			var group := Fittings.fit(inst, id, [part])
			var piece := inst.get_node_or_null("Attachments/" + part) as MeshInstance3D
			_check(group != null and group.get_child_count() == 1, "Stale attachment after swap")
			_check(piece != null and piece.mesh != null and piece.mesh.get_surface_count() > 0, "Empty mounted geometry")
			if Mods.slot_of(part) == "muzzle":
				_check(muzzle.position.z < stock.z, "Muzzle flash inside " + part)
			else:
				_check(muzzle.position == stock, "Old muzzle offset after replacement")
			total += 1
		Fittings.fit(inst, id, [])
		_check(muzzle.position == stock and not inst.has_node("Attachments"), "Stock restoration")
		inst.free()
	_check(total == 6 * Loadout.WEAPONS.size(), "Missing model combinations")
	print("MODS mounted variants=", total)

func _stats(d: WeaponDef) -> Array:
	return [d.recoil_pitch, d.recoil_recovery, d.range_m, d.reload_time, d.reload_empty_extra, d.recoil_climb]

func _ready() -> void:
	if DisplayServer.get_name() != "headless" or OS.get_environment("FPS_NO_MOUSE_LOCK") != "1" or FileAccess.file_exists(Progress.PATH):
		printerr("MODS requires a fresh headless test profile")
		AudioDirector.quit_game(1)
		return
	Loadout.reset(false)
	Loadout.set_optic(&"ar", &"red_dot")
	_catalog()
	_models()
	var tracker := Progress.new()
	add_child(tracker)
	tracker.start(Events)
	for i in 3:
		var target := Node3D.new()
		add_child(target)
		target.add_to_group(&"enemy")
		tracker._on_killed(target, {"player_shot": true, "distance": 17.0, "tags": ["headshot"]})
		target.queue_free()
	_check(Progress.equip(&"revolver", ["brake", "rail"]) and Progress.equip(&"ar", ["extension"]), "Equip unlocked bench parts")
	_check(not Progress.equip(&"revolver", ["brake", "extension"]), "Competing parts")
	_check(not Progress.equip(&"revolver", ["wrap"]), "Locked part")
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(30, 1, 30)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	add_child(floor_body)
	await _spawn_and_take(false)
	DailySeed.begin(get_tree())
	await _spawn_and_take(true)
	DailySeed.clear(get_tree())
	_check(Progress.equipped(&"ar") == ["extension"] and Progress.equipped(&"revolver") == ["brake", "rail"], "Pickup or daily changed saved parts")
	print("SW-MODS ", "PASSED" if failures == 0 else "FAILED", " ", failures)
	AudioDirector.quit_game(failures)

func _spawn_and_take(daily: bool) -> void:
	var pl := preload("res://game/player/player.tscn").instantiate() as Player
	pl.position.y = 0.1
	add_child(pl)
	await U.wait(self, 32)
	var holder := pl.weapon_holder
	var gun := holder.state()
	var stock := Loadout.def_for(&"revolver")
	var expected := [] if daily else ["brake", "rail"]
	_check(Mods.ids_of(gun.def) == expected and holder.view.attachment_ids == expected, "Spawn or daily attachment set")
	_check(holder.view._inst.has_node("Attachments") == (not daily), "First-person mount mismatch")
	_check(is_equal_approx(gun.def.recoil_pitch, stock.recoil_pitch * (1.0 if daily else 0.88 * 1.09)), "Live recoil")
	# The catalog compares full reloads. A partial cylinder has a shorter insert plan.
	gun.mag = 0
	_check(holder._start_reload() and gun.reload_rounds == gun.mag_cap(), "Full cylinder reload")
	_check(is_equal_approx(gun.reload_total, stock.reload_time * (1.0 if daily else 0.92)), "Live reload")
	holder._swap(1)
	holder._swap(0)
	_check(holder.state() == gun and Mods.ids_of(gun.def) == expected, "Holster reapplied selection")
	var drop := Drop.new()
	drop.freeze = true
	drop.position = Vector3(0, 1.65, -1.7)
	add_child(drop)
	drop.offer(&"ar", Vector3.ZERO, ["brace", "wrap"])
	_check(Mods.ids_of(drop.weapon) == ([] if daily else ["brace", "wrap"]), "Drop lost its own selection")
	if daily:
		# A stale fitted weapon entering a daily run must also be neutral at pickup.
		drop.weapon = Mods.apply(drop.weapon, ["brace", "wrap"])
	await U.wait(self, 3)
	Input.action_press("weapon_pickup")
	await U.wait(self, 2)
	Input.action_release("weapon_pickup")
	await U.wait(self, 2)
	var received := holder.current_def()
	var carry := [] if daily else ["brace", "wrap"]
	_check(received.id == &"ar" and received.optic == &"red_dot", "Drop or optics")
	_check(Mods.ids_of(received) == carry and holder.view.attachment_ids == carry, "Loot parts replaced by saved gear")
	_check(holder.view._inst.has_node("Attachments") == (not daily), "Dropped first-person mount mismatch")
	_check(holder.state().mag == received.mag_size and holder.state().reserve == 0, "Loot supplied extra reserve")
	print("MODS daily=", daily, " equipped=", expected, " drop=", Mods.ids_of(received), " ammo=", holder.total_ammo())
	pl.queue_free()
	drop.queue_free()
	await U.wait(self, 4)
