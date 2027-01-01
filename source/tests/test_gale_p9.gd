extends RefCounted

const P9 := preload("res://game/data/weapons/pistol.tres")
const PistolAnim := preload("res://game/weapons/pistol_anim.gd")

func run() -> Array:
	var failures := []
	if P9.auto or P9.burst_size != 1 or P9.pellets != 1 or P9.spread_for(true, 0.0, 0.0) != 0.0:
		failures.append("Gale P9 must fire a single accurate shot per press")
	if not is_equal_approx(P9.damage_for_zone(WeaponDef.Zone.BODY), 26.0 * P9.body_multiplier) or P9.damage != 26.0 or P9.damage_for_zone(WeaponDef.Zone.HEAD) != 52.0:
		failures.append("Gale P9 damage changed")
	if P9.id in Loadout.WEAPONS or P9.id != &"pistol" or P9.sound != P9.id or P9.view_style != P9.id:
		failures.append("Gale P9 must have dedicated survival-only presentation")
	var slot := WeaponState.new(P9)
	for i in 12:
		if not slot.try_fire() or slot.try_fire() or slot.burst_left != 0:
			failures.append("Gale P9 cooldown or trigger gate failed on shot %d" % (i + 1))
		slot.tick(P9.fire_interval)
	if slot.mag != 0 or slot.try_fire() or not slot.start_reload():
		failures.append("Gale P9 must lock empty after 12 shots")
	slot.tick(0.3)
	if slot.cancel_reload() != 0 or slot.mag != 0 or slot.reserve != 36:
		failures.append("Early cancellation must retain the reserve")
	slot.start_reload()
	if not slot.tick(1.52) or slot.mag != 12 or slot.reserve != 24:
		failures.append("Empty magazine reload must seat 12 rounds and release the slide")
	slot.try_fire()
	slot.start_reload()
	if not slot.tick(1.25) or slot.mag != 12 or slot.reserve != 23:
		failures.append("Tactical reload must replenish only missing rounds")
	_check_slide(failures)
	return failures

func _check_slide(failures: Array) -> void:
	var model := Node3D.new()
	var slide := Node3D.new()
	slide.name = "Slide"
	slide.position = Vector3(0, 0.056, -0.05)
	model.add_child(slide)
	var mag := MeshInstance3D.new()
	mag.name = "Magazine"
	mag.position = Vector3(0, -0.061, 0.012)
	model.add_child(mag)
	var rest := slide.position
	var seated := mag.transform
	var anim := PistolAnim.new(model, P9.fire_interval)
	anim.on_fire()
	anim.update(0.04, 0.0, false, 0.0)
	if slide.position.z <= rest.z or not mag.transform.is_equal_approx(seated):
		failures.append("The slide must cycle without moving the magazine")
	anim.update(0.2, 1.0, false, 0.0)
	if not slide.position.is_equal_approx(rest):
		failures.append("Loaded slide failed to return")
	anim.slide_locked = true
	anim.on_fire()
	anim.update(0.2, 1.0, false, 0.0)
	if slide.position.z <= rest.z:
		failures.append("Last shot must hold the slide open")
	anim.moves = ReloadMoves.make(&"pistol", &"pistol", [0.1875, 0.75, 1.26], 1.51, 12, 0)
	anim.update(0.01, 1.0, true, 1.35)
	if not slide.position.is_equal_approx(rest):
		failures.append("Release cue failed to close the slide")
	model.free()
