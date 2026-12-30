extends SceneTree
## Use a disposable APPDATA and Dummy audio. No real window focus changes.
var failures: Array[String] = []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)

func run() -> void:
	if AudioServer.get_driver_name() != "Dummy":
		quit(1)
		return
	var room := Node3D.new()
	root.add_child(room)
	current_scene = room
	var cam := Camera3D.new()
	room.add_child(cam)
	await physics_frame
	var settings := root.get_node("GameSettings")
	var master := AudioServer.get_bus_index(&"Master")
	var ambient := AudioServer.get_bus_index(&"Ambience")
	settings.path = "user://qa_survival_audio.cfg"
	settings.set_value(&"vol_ambience", 0.0, false)
	settings.set_value(&"background_audio", false, false)
	settings.set_value(&"vol_master", 0.6, false)
	settings.set_value(&"night_mode", true, false)
	check(AudioServer.is_bus_mute(ambient), "ambience mute")
	check(DisplayApplier.night_mode_active(), "night mode")
	check(AudioBuses.effect_index(&"Master", "AudioEffectHardLimiter") == AudioServer.get_bus_effect_count(master) - 1, "limiter order")
	settings._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(AudioServer.is_bus_mute(master), "focus loss")
	settings.set_value(&"background_audio", true, false)
	check(not AudioServer.is_bus_mute(master), "background opt-in")
	settings.set_value(&"vol_master", 0.0, false)
	settings._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	check(AudioServer.is_bus_mute(master), "zero master on return")
	settings.set_value(&"vol_master", 0.6, false)
	check(settings.save_settings() == OK, "save")
	settings.set_value(&"vol_ambience", 1.0, false)
	settings.set_value(&"background_audio", false, false)
	check(settings.load_settings() and settings.get_value(&"background_audio") and settings.get_value(&"vol_ambience") == 0.0, "reload")
	settings.apply_all()
	var beds := Ambience.new()
	room.add_child(beds)
	check(beds.set_biome(&"hall") and beds.set_biome(&"tunnel"), "load environments")
	beds._process(Ambience.XFADE / 2.0)
	check(is_equal_approx(beds._beds[0].volume_db, -12.0 + linear_to_db(0.5)), "outgoing environment jumped")
	check(is_equal_approx(beds._beds[1].volume_db, -10.0 + linear_to_db(0.5)), "incoming environment gain")
	set_meta(&"oms_survival", true)
	beds._play_detail()
	check(beds.detail_plays == 1 and Sfx.last_name in [&"amb_pipe_leak", &"amb_outbreak_echo"], "survival detail")
	check(AudioServer.is_bus_mute(ambient), "ambient detail changed mute")
	remove_meta(&"oms_survival")
	beds.stop()
	var mix := AudioMix.new()
	mix.setup(load("res://game/fx/data/fx_tuning.tres"))
	mix.duck()
	mix._process(0.08)
	check(AudioServer.is_bus_mute(ambient), "duck changed mute")
	check(AudioBuses.effect(&"Weapons","AudioEffectAmplify").volume_db < 0 and AudioBuses.effect(&"Ambience","AudioEffectAmplify").volume_db < 0, "duck attack")
	check(not (&"Enemies" in AudioBuses.DUCKED or &"SFX" in AudioBuses.DUCKED), "warnings ducked")
	for i in 100:
		mix._process(0.02)
	check(mix.duck_depth() == 0.0, "duck release")
	mix.free()
	await _survival_cues(room, cam)
	var count := 0
	for burst in 3:
		cam.position.x += 1.0
		cam.rotation.y += PI * 0.5
		await physics_frame
		Sfx._last_ms.clear()
		var refs := []
		for dir in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			var at := cam.to_global(dir * 1.6)
			var role: StringName = [&"infected", &"infected_elite", &"infected_runner"][burst]
			check(Sfx.creature_warning(room, at, role, false), "alert")
			check(Sfx.creature_warning(room, at, role), "windup")
			var voice := Sfx._spatial.get_child((Sfx._cursor + Sfx.POOL_SIZE - 1) % Sfx.POOL_SIZE) as AudioStreamPlayer3D
			check(voice.bus == &"Enemies" and voice.global_position.is_equal_approx(at), "warning position")
			check((voice.attenuation_filter_cutoff_hz < 4000) == (dir == Vector3.BACK), "rear shelf")
			check((voice.pitch_scale < 0.8) == (burst == 1), "elite pitch")
			check(voice.stream.resource_path.contains(["windup_normal", "windup_heavy", "windup_light"][burst]) or voice.stream is AudioStreamWAV, "body of the warning")
			refs.append([voice, at, voice.stream])
			check(Sfx.play_at(room, at, &"enemy_grenade_beep"), "grenade")
			check(Sfx.play_at(room, at, &"enemy_shot"), "shot")
		for i in 48:
			Sfx._last_ms.clear()
			Sfx.play_at(room, cam.to_global(Vector3.FORWARD * 4.0), &"explosion" if i % 2 == 0 else &"impact_metal")
		await physics_frame
		for row in refs:
			check(row[0].playing and row[0].global_position.is_equal_approx(row[1]) and row[0].stream == row[2], "warning stolen")
			count += 1
		await create_timer(0.2).timeout
	print("SURVIVAL AUDIO warnings=", count, " pool=", Sfx._spatial.get_child_count(), " failures=", failures)
	root.get_node("AudioDirector").quit_game(int(not failures.is_empty()))

func _survival_cues(room: Node3D, cam: Camera3D) -> void:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	wall.add_child(shape)
	wall.position.x = 2.0
	room.add_child(wall)
	await physics_frame
	await physics_frame
	var enemy_bus := AudioServer.get_bus_index(&"Enemies")
	AudioServer.set_bus_mute(enemy_bus, true)
	for event in Sfx.SURVIVAL_CUES:
		Sfx._last_ms.clear()
		var slot := Sfx._cursor
		var cue: StringName = Sfx.SURVIVAL_CUES[event]
		if not Sfx.survival_cue(room, Vector3.RIGHT * 4.0, event):
			failures.append("missing cue " + String(event))
			continue
		var voice := Sfx._spatial.get_child(slot) as AudioStreamPlayer3D
		check(voice.stream.resource_path.contains(String(Sfx._source(cue))), "asset " + String(event))
		check(voice.attenuation_filter_cutoff_hz <= 1500.0, "wall occlusion " + String(event))
		check(voice.bus == AudioBuses.bus_for(cue), "bus " + String(event))
		check(AudioServer.is_bus_mute(enemy_bus), "enemy mute overridden")
	AudioServer.set_bus_mute(enemy_bus, false)
	Sfx._last_ms.clear()
	check(Sfx.survival_cue(room, Vector3.LEFT * 4, &"breach"), "left breach")
	check(not Sfx.survival_cue(room, Vector3.LEFT * 6, &"breach"), "stacked breach")
	check(Sfx.survival_cue(room, Vector3.RIGHT * 6, &"breach"), "opposite breach")
	check(not Sfx.survival_cue(room, Vector3.LEFT * 50, &"buy"), "distant shop sound")
	for event in Sfx.STINGS:
		var before := Sfx.stings
		check(Sfx.survival_cue(room, Vector3.ZERO, event) and not Sfx.survival_cue(room, Vector3.ZERO, event), "signal " + String(event))
		check(Sfx.stings == before + 1 and Sfx._sting.playing and Sfx.last_name == Sfx.STINGS[event][0], "signal twice " + String(event))
	print("SURVIVAL CUES ", Sfx.SURVIVAL_CUES.size(), " and signals ", Sfx.STINGS.size(), " checked")
	wall.queue_free()
	await create_timer(0.25).timeout
