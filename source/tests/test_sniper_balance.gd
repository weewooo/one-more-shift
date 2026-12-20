extends RefCounted

const Volley := preload("res://game/weapons/pellet_volley.gd")
const RIFLE := preload("res://game/data/weapons/sniper.tres")
const STANDARD := preload("res://game/data/enemies/rifleman.tres")

func run() -> Array:
	var failures: Array = []
	if RIFLE.base_spread(true) != 0.0 or not (RIFLE.base_spread(false) > 0.5 and RIFLE.base_spread(false) <= 1.0):
		failures.append("stationary sniper spread")
	var bone := BoneAttachment3D.new()
	var box := Hitbox.new()
	bone.add_child(box)
	for name: String in ["Spine2", "Spine", "Hips", "LeftArm", "RightForeArm", "LeftUpLeg", "RightLeg"]:
		bone.bone_name = EnemyRig.P + name
		var damage := RIFLE.damage_at(box.zone, 30.0, Volley.region(box, box.zone))
		var torso := name in ["Spine2", "Spine", "Hips"]
		if damage <= 0.0 or (damage >= STANDARD.max_health) != torso:
			failures.append("sniper damage on %s was %.2f" % [name, damage])
	bone.free()
	var model := Node3D.new()
	for part: String in ["Bolt", "Trigger"]:
		var node := Node3D.new()
		node.name = part
		model.add_child(node)
	var anim := SniperAnim.new(model, RIFLE.fire_interval)
	for missing in range(1, RIFLE.mag_size + 1):
		var state := WeaponState.new(RIFLE)
		state.mag -= missing
		state.start_reload()
		if not is_equal_approx(state.reload_total, 1.1 + 0.46 * missing):
			failures.append("sniper insert cadence for %d rounds" % missing)
		var plan := WeaponState.reload_plan(state.reload_total, missing)
		anim.begin_reload(missing, state.mag, state.reload_total, plan)
		for i in range(1, missing + 1):
			anim.update(0.01, 1.0, true, plan[i])
			if anim.back_amount() < 0.99 or anim.hand_amount() < 0.99:
				failures.append("bolt must stay open for each insert")
		anim.update(0.01, 1.0, true, plan.back())
		if anim.bolt_amount() > 0.001:
			failures.append("bolt must lock on the close cue")
		anim.update(0.01, 1.0, true, state.reload_total)
		if anim.hand_amount() > 0.001:
			failures.append("hand must return to the grip before firing")
		state.tick(plan[missing] + 0.01)
		if state.cancel_reload() != missing or state.mag != RIFLE.mag_size or state.reserve != RIFLE.reserve_max - missing:
			failures.append("sniper cancellation lost or duplicated rounds")
	var partial := WeaponState.new(RIFLE)
	partial.mag -= 1
	partial.start_reload()
	partial.tick(0.44)
	if partial.cancel_reload() != 0 or partial.mag != RIFLE.mag_size - 1 or partial.reserve != RIFLE.reserve_max:
		failures.append("cancel before first insert must leave ammunition unchanged")
	anim.begin_reload(1, 4, 1.56, WeaponState.reload_plan(1.56, 1))
	anim.update(0.01, 1.0, true, 0.45)
	anim.update(0.01, 1.0, false, 0.0)
	if anim.bolt_amount() < 0.8:
		failures.append("cancel snapped the bolt shut in a frame")
	anim.update(0.2, 1.0, false, 0.0)
	if anim.hand_amount() > 0.001 or anim.bolt_amount() > 0.001:
		failures.append("cancel left the bolt open")
	model.free()
	return failures
