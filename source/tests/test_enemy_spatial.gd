extends RefCounted

func run() -> Array:
	var failures := []
	var sectors := [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]
	var names := ["left", "right", "front", "back"]
	var previous := Sfx._last_ms
	Sfx._last_ms = {}
	var dropped := Sfx.dropped
	for i in sectors.size():
		var direction: Vector3 = sectors[i]
		var side := Sfx._sector(direction * 8.0 + Vector3.DOWN * 1.6)
		if side != names[i]:
			failures.append("wrong listener sector for " + names[i])
		for cue in [&"enemy_step", &"enemy_callout", &"enemy_shot"]:
			var key := StringName("@" + Sfx._cue_group(cue) + "_" + side)
			if Sfx._too_soon(key) or not Sfx._too_soon(key):
				failures.append("sector cooldown failed for " + String(key))
	Sfx._last_ms = previous
	Sfx.dropped = dropped
	if Sfx._cue_group(&"enemy_step_heavy") != "step" or Sfx._cue_group(&"enemy_spotted") != "call":
		failures.append("variants must share step and call limits")
	for warning in [&"enemy_husk_windup", &"enemy_tyrant_windup", &"enemy_grenade_beep"]:
		if not Sfx.exists(warning) or AudioBuses.bus_for(warning) != &"Enemies" or Sfx._cue_group(warning) not in ["windup", "grenade"]:
			failures.append("missing directional warning %s" % warning)
	if Sfx._cue_group(&"revolver_shot") != "shot" or Sfx._cue_group(&"impact_metal") != "":
		failures.append("duel shots must be directional without masking impacts")
	if not (Sfx._range_m(&"enemy_step") < Sfx._range_m(&"enemy_callout") and Sfx._range_m(&"enemy_callout") < Sfx._range_m(&"enemy_shot")):
		failures.append("footsteps should fade before calls and shots")
	var last := Sfx._last_threat_ms
	Sfx._last_threat_ms = Time.get_ticks_msec()
	if Sfx._detail_trim(&"gun_mech") >= 0.0 or Sfx._detail_trim(&"revolver_shot") != 0.0:
		failures.append("close threats should duck details only")
	Sfx._last_threat_ms -= 400
	if Sfx._detail_trim(&"gun_mech") != 0.0:
		failures.append("duck did not release")
	Sfx._last_threat_ms = last
	_burst_pressure(failures)
	return failures

func _burst_pressure(failures: Array) -> void:
	var cursor := Sfx._cursor
	var saved := Sfx._protected_until
	Sfx._protected_until = PackedInt64Array()
	Sfx._protected_until.resize(Sfx.POOL_SIZE)
	Sfx._cursor = 0
	var protected_slots := {}
	# Four directions every 25 ms. Hit the pool twice over between bursts.
	for burst in 8:
		var now := burst * Sfx.MIN_GAP_MS
		for side in ["left", "right", "front", "back"]:
			var slot := Sfx._claim_slot(now, true)
			if slot < 0 or protected_slots.has(slot):
				failures.append("premature shot eviction at " + side)
			protected_slots[slot] = side
		for i in Sfx.POOL_SIZE * 2:
			var slot := Sfx._claim_slot(now, false)
			if protected_slots.has(slot) or (slot < 0) != (protected_slots.size() == Sfx.POOL_SIZE):
				failures.append("effects must use only unprotected slots")
				break
	var replacement := Sfx._claim_slot(Sfx.SHOT_ATTACK_MS - 1, true)
	if replacement < 0 or replacement >= 4:
		failures.append("full shot pool should replace an oldest attack")
	if Sfx._claim_slot(Sfx.SHOT_ATTACK_MS, false) < 0:
		failures.append("expired attacks should release their slots")
	Sfx._protected_until = saved
	Sfx._cursor = cursor
