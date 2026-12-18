extends RefCounted
## Headless tests for adaptive music (CombatIntensity levels, track files, loop-exact stems), the new bus effects
## (Ambience bus, Master limiter last, Music side-chain) and the player weapon sound aliases.

func run() -> Array:
	var f := []
	# --- intensity model
	var ci := CombatIntensity.new()
	ci.observe(0, 0, 1.0)
	if ci.step(0.1) != CombatIntensity.EXPLORE:
		f.append("no enemies, no heat must be explore")
	ci.observe(2, 0, 1.0)
	if ci.step(0.1) != CombatIntensity.ALERT:
		f.append("aware enemies must give alert")
	ci.observe(2, 1, 1.0)
	if ci.step(0.1) != CombatIntensity.COMBAT:
		f.append("an engaged enemy must give combat")
	ci.observe(3, 3, 1.0)
	if ci.step(0.1) != CombatIntensity.PEAK:
		f.append("three engaged must give peak")
	ci.observe(0, 0, 1.0)
	ci.heat = 0.0
	if ci.step(1.0) != CombatIntensity.PEAK:
		f.append("level must hold before falling")
	for i in 70:
		ci.step(0.1)
	if ci.level() != CombatIntensity.COMBAT:
		f.append("level must fall one step after the hold (got %d)" % ci.level())
	for i in 200:
		ci.step(0.1)
	if ci.level() != CombatIntensity.EXPLORE:
		f.append("level must return to explore when calm")
	ci.observe(0, 1, 0.2)
	if ci.step(0.1) != CombatIntensity.PEAK:
		f.append("engaged at low health must give peak")
	ci.reset()
	for i in 8:
		ci.add_heat(1.0)
	if ci.target() != CombatIntensity.PEAK:
		f.append("heavy activity heat must reach peak")
	# A complete optional library is checked strictly. Partial imports must still fail.
	var tracks_present := false
	if DirAccess.dir_exists_absolute(MusicDirector.DIR):
		for file in DirAccess.get_files_at(MusicDirector.DIR):
			if file.ends_with(".ogg") or file.ends_with(".ogg.import"):
				tracks_present = true
	if tracks_present:
		for t in [&"foundry", &"skyline"]:
			if not MusicDirector.has_track(t):
				f.append("music track missing: %s" % t)
				continue
			var len0 := -1.0
			for s in MusicDirector.STEMS:
				var st := load(MusicDirector.DIR + "%s_%s.ogg" % [t, s]) as AudioStream
				if st == null:
					f.append("stem not loadable %s_%s" % [t, s])
					continue
				if len0 < 0.0:
					len0 = st.get_length()
				elif absf(st.get_length() - len0) > 0.002:
					f.append("stems of %s differ in length (%f vs %f)" % [t, st.get_length(), len0])
		for b in MusicDirector.BIOME_TRACK.values():
			if not MusicDirector.has_track(b):
				f.append("biome maps to missing track %s" % b)
		for s in [&"music_sting_combat", &"music_sting_clear"]:
			if not ResourceLoader.exists(MusicDirector.DIR + String(s) + ".ogg"):
				f.append("stinger missing: %s" % s)
	else:
		var optional := MusicDirector.new()
		if MusicDirector.has_library() or optional.play_track(&"foundry") or optional.track != &"":
			f.append("music-free package must stay silent without trying to start a track")
		optional.free()
	if MusicDirector.MIX.size() != 4:
		f.append("one mix row per intensity level")
	for row in MusicDirector.MIX:
		if row.size() != MusicDirector.STEMS.size():
			f.append("mix row width must match stems")
	# --- buses
	AudioBuses.ensure()
	AudioBuses.ensure()
	if AudioServer.get_bus_index(&"Ambience") < 0 or AudioServer.get_bus_send(AudioServer.get_bus_index(&"Ambience")) != &"SFX":
		f.append("Ambience bus must exist and feed SFX")
	var mi := AudioServer.get_bus_index(&"Master")
	var li := AudioBuses.effect_index(&"Master", "AudioEffectHardLimiter")
	if li != AudioServer.get_bus_effect_count(mi) - 1:
		f.append("Master limiter must be the last effect (index %d of %d)" % [li, AudioServer.get_bus_effect_count(mi)])
	var comp := AudioBuses.effect(&"Music", "AudioEffectCompressor") as AudioEffectCompressor
	if comp == null or comp.sidechain != &"Weapons":
		f.append("Music compressor must side-chain from Weapons")
	if AudioBuses.bus_for(&"impact_metal") != &"Weapons" or AudioBuses.bus_for(&"amb_roof") != &"Ambience" or AudioBuses.bus_for(&"enemy_whiz") != &"Enemies":
		f.append("new sound names route to wrong buses")
	# --- weapon aliases
	var old := Sfx.weapon_id
	Sfx.weapon_id = &"revolver"
	if Sfx.weapon_alias(&"revolver_shot") != &"revolver_shot":
		f.append("revolver must keep its own shot")
	Sfx.weapon_id = &"pump"
	if Sfx.weapon_alias(&"revolver_shot") != &"pump_shot" or Sfx.weapon_alias(&"revolver_reload_close") != &"pump_rack":
		f.append("pump must use its own shot and rack")
	if Sfx.weapon_alias(&"hit_body") != &"hit_body":
		f.append("non-weapon names must not be aliased")
	Sfx.weapon_id = &"smg"
	if Sfx.weapon_alias(&"revolver_reload_insert") != &"":
		f.append("magazine weapons mute per-round insert sounds")
	Sfx.weapon_id = old
	return f
