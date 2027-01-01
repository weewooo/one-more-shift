extends RefCounted
## Headless tests for the bus layout, ducking, low-HP / suppression lowpass and sound-to-bus routing.

func run() -> Array:
	var f := []
	AudioBuses.ensure()
	for b in [&"Master", &"SFX", &"Weapons", &"Enemies", &"UI", &"Music"]:
		if AudioServer.get_bus_index(b) < 0:
			f.append("bus missing: %s" % b)
	if AudioServer.get_bus_send(AudioServer.get_bus_index(&"Weapons")) != &"SFX":
		f.append("Weapons must feed SFX so vol_sfx scales it")
	AudioBuses.ensure()
	var count := 0
	for i in AudioServer.get_bus_effect_count(AudioServer.get_bus_index(&"SFX")):
		if AudioServer.get_bus_effect(AudioServer.get_bus_index(&"SFX"), i) is AudioEffectReverb:
			count += 1
	if count != 1:
		f.append("ensure() must be idempotent (reverb x%d)" % count)
	if AudioBuses.bus_for(&"revolver_shot") != &"Weapons" or AudioBuses.bus_for(&"enemy_shot") != &"Enemies" \
			or AudioBuses.bus_for(&"ui_click") != &"UI" or AudioBuses.bus_for(&"jump") != &"SFX":
		f.append("bus routing by name wrong")
	var t := load("res://game/fx/data/fx_tuning.tres") as FxTuning
	var mix := AudioMix.new()
	mix.tuning = t
	mix.set_health(100, 100)
	if mix.target_cutoff() < t.lowpass_open_hz * 0.99:
		f.append("full health must leave the mix open")
	mix.set_health(0, 100)
	if mix.target_cutoff() > t.lowpass_closed_hz * 1.2:
		f.append("near death must muffle (cutoff %f)" % mix.target_cutoff())
	mix.set_health(100, 100)
	mix.suppress()
	if absf(mix.target_cutoff() - t.suppress_cutoff_hz) > 5.0:
		f.append("suppression must clamp the cutoff")
	mix.own_shot()
	if mix.target_cutoff() < 9000.0:
		f.append("near misses must not muffle the own shot (cutoff %f)" % mix.target_cutoff())
	for i in 50:
		mix._process(0.01)
	if mix.target_cutoff() > t.suppress_cutoff_hz * 1.01:
		f.append("after the own shot the suppression must be back")
	if t.hit_gap_db < -4.0 or t.hit_gap_hold > 0.08:
		f.append("a shot that hits must keep its body (gap %.1f dB, %.2f s)" % [t.hit_gap_db, t.hit_gap_hold])
	mix.duck(1.0)
	for i in 10:
		mix._process(0.01)
	if mix.duck_depth() < 0.99:
		f.append("duck must reach full depth after the attack time")
	for i in 400:
		mix._process(0.02)
	if mix.duck_depth() > 0.01:
		f.append("duck must release")
	var guns := AudioBuses.effect(&"Weapons", "AudioEffectAmplify") as AudioEffectAmplify
	mix.make_room(1.0)
	mix._process(0.01)
	if absf(guns.volume_db - t.hit_gap_db) > 0.1:
		f.append("a heavy gun must give way for its own hit (%.1f dB)" % guns.volume_db)
	for i in 30:
		mix._process(0.01)
	if absf(guns.volume_db) > 0.1:
		f.append("the gun must be back at once after its hit (%.1f dB)" % guns.volume_db)
	if mix.reverb_name != &"hall":
		f.append("default reverb is hall")
	mix.set_reverb(&"tunnel", true)
	var rv := AudioBuses.effect(&"SFX", "AudioEffectReverb") as AudioEffectReverb
	if rv == null or absf(rv.wet - AudioMix.REVERBS[&"tunnel"]["wet"]) > 0.001:
		f.append("reverb zone preset not applied")
	mix.free()
	return f
