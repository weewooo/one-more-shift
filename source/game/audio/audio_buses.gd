class_name AudioBuses
extends RefCounted
## Bus layout: Master <- SFX <- (Weapons, Enemies), Master <- UI, Master <- Music. Weapons and Enemies feed SFX so the
## existing vol_sfx setting scales them, and one shared reverb on SFX gives every room sound its tail.
## Effects (all created here, tuned by AudioMix at runtime):
##   Master: LowPass (low HP / suppression muffle, disabled when open)
##   SFX: Reverb (per room zone)
##   Weapons, Ambience, Music: Amplify (explosion ducking)
##   Music: Compressor side-chained from Weapons (gunfire pushes the music down a few dB)
##   Master: HardLimiter last (no clipping when explosions, shots and music peak together)
## Ambience (biome room tone) feeds SFX so the SFX volume setting scales it.
const LAYOUT := {
	&"SFX": &"Master", &"Weapons": &"SFX", &"Enemies": &"SFX", &"UI": &"Master", &"Music": &"Master", &"Ambience": &"SFX",
}
const DUCKED: Array[StringName] = [&"Weapons", &"Ambience", &"Music"]

static func ensure() -> void:
	if AudioServer.get_bus_index(&"Master") < 0:
		return
	for b in [&"SFX", &"Weapons", &"Enemies", &"UI", &"Music", &"Ambience"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
		AudioServer.set_bus_send(AudioServer.get_bus_index(b), LAYOUT[b])
	if effect_index(&"Master", "AudioEffectLowPassFilter") < 0:
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 20500.0
		AudioServer.add_bus_effect(AudioServer.get_bus_index(&"Master"), lp)
		AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(&"Master"), AudioServer.get_bus_effect_count(AudioServer.get_bus_index(&"Master")) - 1, false)
	if effect_index(&"SFX", "AudioEffectReverb") < 0:
		var rv := AudioEffectReverb.new()
		rv.wet = 0.1
		rv.dry = 1.0
		AudioServer.add_bus_effect(AudioServer.get_bus_index(&"SFX"), rv)
	for b in DUCKED:
		if effect_index(b, "AudioEffectAmplify") < 0:
			var amp := AudioEffectAmplify.new()
			amp.volume_db = 0.0
			AudioServer.add_bus_effect(AudioServer.get_bus_index(b), amp)
	if effect_index(&"Music", "AudioEffectCompressor") < 0:
		var comp := AudioEffectCompressor.new()
		comp.sidechain = &"Weapons"
		comp.threshold = -30.0
		comp.ratio = 3.0
		comp.attack_us = 2000.0
		comp.release_ms = 350.0
		comp.gain = 0.0
		AudioServer.add_bus_effect(AudioServer.get_bus_index(&"Music"), comp)
	var mi := AudioServer.get_bus_index(&"Master")
	var li := effect_index(&"Master", "AudioEffectHardLimiter")
	if li < 0:
		var lim := AudioEffectHardLimiter.new()
		lim.ceiling_db = -1.0
		lim.pre_gain_db = 0.0
		lim.release = 0.12
		AudioServer.add_bus_effect(mi, lim)
	elif li != AudioServer.get_bus_effect_count(mi) - 1:
		var lim := AudioServer.get_bus_effect(mi, li)
		AudioServer.remove_bus_effect(mi, li)
		AudioServer.add_bus_effect(mi, lim)

## Fold stereo to (L+R)/2 before the final limiter. Disable the effect entirely
## for stereo so no delay or spatial processing touches the default output.
static func set_mono(enabled: bool) -> void:
	var master := AudioServer.get_bus_index(&"Master")
	var slot := effect_index(&"Master", "AudioEffectStereoEnhance")
	if slot < 0:
		if not enabled:
			return
		var fold := AudioEffectStereoEnhance.new()
		fold.pan_pullout = 0.0
		fold.time_pullout_ms = 0.0
		fold.surround = 0.0
		slot = effect_index(&"Master", "AudioEffectHardLimiter")
		if slot < 0:
			slot = AudioServer.get_bus_effect_count(master)
		AudioServer.add_bus_effect(master, fold, slot)
	AudioServer.set_bus_effect_enabled(master, slot, enabled)

static func effect_index(bus: StringName, effect_class: String) -> int:
	var bi := AudioServer.get_bus_index(bus)
	if bi < 0:
		return -1
	for i in AudioServer.get_bus_effect_count(bi):
		if AudioServer.get_bus_effect(bi, i).get_class() == effect_class:
			return i
	return -1

static func effect(bus: StringName, effect_class: String) -> AudioEffect:
	var i := effect_index(bus, effect_class)
	return AudioServer.get_bus_effect(AudioServer.get_bus_index(bus), i) if i >= 0 else null

## Bus a sound belongs to, by file stem.
static func bus_for(base: StringName) -> StringName:
	var s := String(base)
	if s.begins_with("ui_") or s.begins_with("music_"):
		return &"UI" if s.begins_with("ui_") else &"Music"
	if s.begins_with("amb_"):
		return &"Ambience"
	if s.begins_with("ui_"):
		return &"UI"
	if s.begins_with("enemy_") or (s.begins_with("zombie_") and s != "zombie_heartbeat"):
		return &"Enemies"
	if s.begins_with("revolver") or s.begins_with("pump") or s.begins_with("ar_") or s.begins_with("smg") \
			or s.begins_with("carbine_") or s.begins_with("dmr_") or s.begins_with("lmg_") or s.begins_with("pistol_") \
			or s.begins_with("sniper") or s.begins_with("explosion") or s.begins_with("shell") or s.begins_with("impact_") \
			or s.begins_with("shot_") or s.begins_with("gun_") or s.begins_with("kiln_") or s.begins_with("midge_") \
			or s.begins_with("splitter_") or s.begins_with("ridgeback_") or s.begins_with("tacker_"):
		return &"Weapons"
	return &"SFX"
