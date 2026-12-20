extends RefCounted

func run() -> Array:
	var failures := []
	var old_gaps := Sfx._last_ms
	var old_dropped := Sfx.dropped
	Sfx._last_ms = {}
	for action in ["shot", "dry", "equip", "mag_out", "mag_in", "charge", "tail_indoor"]:
		var sounds := {}
		for id in [&"carbine", &"dmr", &"lmg"]:
			var cue := StringName("%s_%s" % [id, action])
			var signature := "%s@%.2f" % [Sfx._source(cue), Sfx._rate(cue)]
			if sounds.has(signature) or not Sfx.exists(cue):
				failures.append("missing or duplicate profile %s" % cue)
			sounds[signature] = true
			if AudioBuses.bus_for(cue) != &"Weapons":
				failures.append("wrong bus for %s" % cue)
			for i in maxi(1, Sfx.variant_count(cue)):
				if Sfx.load_stream(cue, i + 1) == null:
					failures.append("missing stream %s variant %d" % [cue, i + 1])
			if action == "shot" and (Sfx.variant_count(cue) < 3 or Sfx._cue_group(cue) != "shot"):
				failures.append("missing spatial shot protection or variants for %s" % id)
			if action == "tail_indoor":
				Sfx._last_ms[cue] = Time.get_ticks_msec() - 70
				if not Sfx._too_soon(cue) or Sfx._too_soon(StringName("%s_shot" % id)):
					failures.append("burst tail throttle failed for %s" % id)
	Sfx._last_ms = old_gaps
	Sfx.dropped = old_dropped
	return failures
