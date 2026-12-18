extends Node3D
## Headless, Dummy audio. Validate trigger counts, bus gains and timing without listening.
var failures: Array[String] = []

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)

func _ready() -> void:
	add_child(Camera3D.new())
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	wall.add_child(shape)
	wall.position.z = -4.5
	add_child(wall)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(is_instance_valid(Sfx._pool) and Sfx._pool.is_inside_tree(), "pool ready for first shot")
	_rooms()
	_steps()
	_fade()
	add_to_group(&"player")
	var point := Vector3.FORWARD * 4.0
	for material in FxSurface.KINDS:
		wall.set_meta(&"surface", material)
		Sfx._last_ms.clear()
		AudioDirector._enemy_impact_cool = 0.0
		var slot := Sfx._cursor
		var count := AudioDirector.impact_plays
		AudioDirector._on_enemy_shot(self, Vector3.ZERO, point)
		_check(AudioDirector.impact_plays == count + 1, "miss hit " + String(material))
		var voice := Sfx._spatial.get_child(slot) as AudioStreamPlayer3D
		_check(voice.stream.resource_path.contains("impact_" + String(material)), "wrong surface " + String(material))
		Sfx._last_ms[StringName("@impact_" + String(material))] = Time.get_ticks_msec()
		AudioDirector.play_impact(self, point, material)
		_check(AudioDirector.impact_plays == count + 1, "duplicate pellet")
	var count := AudioDirector.impact_plays
	AudioDirector._enemy_impact_cool = 0.0
	AudioDirector._on_enemy_shot(self, Vector3.ZERO, Vector3.RIGHT * 4.0)
	_check(AudioDirector.impact_plays == count, "open air produced impact")
	for message in failures:
		printerr("SFX FAIL ", message)
	if failures.is_empty():
		print("SW SFX PASSED (20 weapon/room pairs, 4 surfaces, open air, footsteps, fades)")
	AudioDirector.quit_game(0 if failures.is_empty() else 1)

func _rooms() -> void:
	var mix := FxDirector.mix
	var levels := {}
	for room in AudioMix.REVERBS:
		mix.set_reverb(room, true)
		for id in ["ar", "smg", "sniper", "pump", "revolver"]:
			Sfx._last_ms.clear()
			var count := Sfx.plays
			Events.shot_fired.emit(load("res://game/data/weapons/" + id + ".tres"))
			var tail: String = id + "_tail_indoor" if id != "pump" else "gun_tail_indoor"
			var has_tail: bool = room == &"outdoor" or id != "revolver"
			var expected := 1 + int(id != "pump") + int(has_tail)
			_check(Sfx.plays == count + expected, "%s %s layer count" % [room, id])
			if has_tail:
				_check(Sfx.last_name == ("gun_tail_outdoor" if room == &"outdoor" else tail), "wrong room tail")
			if id == "ar":
				levels[room] = Sfx._pool.get_child((Sfx._next + Sfx.POOL_SIZE - 1) % Sfx.POOL_SIZE).volume_db
	_check(levels[&"small"] < levels[&"tunnel"] and levels[&"tunnel"] < levels[&"hall"], "indoor levels")
	Sfx._last_ms[&"smg_tail_indoor"] = Time.get_ticks_msec() - 69
	var count := Sfx.plays
	Sfx.play(&"smg_tail_indoor")
	_check(Sfx.plays == count, "SMG tails stack at full fire rate")
	Sfx.play(&"smg_shot")
	_check(Sfx.plays == count + 1, "SMG shot suppressed with tail")
	var rv := AudioBuses.effect(&"SFX", "AudioEffectReverb") as AudioEffectReverb
	mix.set_reverb(&"hall", true)
	mix.set_reverb(&"outdoor")
	mix._process(0.20)
	var wet := rv.wet
	mix.set_reverb(&"hall", true)
	mix.set_reverb(&"outdoor")
	for i in 4:
		mix._process(0.05)
	_check(is_equal_approx(wet, rv.wet), "reverb transition depends on frame rate")

func _steps() -> void:
	Sfx._last_ms.clear()
	var before := Sfx.plays
	Sfx._last_ms[&"land_heavy"] = Time.get_ticks_msec()
	Sfx.play(&"footstep_metal")
	_check(Sfx.plays == before, "step stacked on landing")
	Sfx._last_ms.clear()
	Sfx.play(&"footstep_concrete")
	Sfx.play(&"footstep_metal")
	_check(Sfx.plays == before + 1, "surface seam double step")
	_check(Sfx.play_at(self, Vector3.LEFT, &"enemy_step"), "left step missing")
	_check(Sfx.play_at(self, Vector3.RIGHT, &"enemy_step"), "right step missing")
	_check(not Sfx.play_at(self, Vector3.RIGHT, &"enemy_step_heavy"), "same-side step stack")

func _fade() -> void:
	var loop := SfxLoop.new()
	add_child(loop)
	loop.setup(&"slide_loop")
	loop.set_state(true)
	loop._process(0.025)
	var ratio := db_to_linear(loop.volume_db - Sfx.BASE_DB[&"slide_loop"])
	_check(absf(ratio - 0.5) < 0.01, "loop attack gain")
	loop.set_state(true, 1.4)
	loop._process(0.025)
	_check(loop.pitch_scale > 1.0 and loop.pitch_scale < 1.4, "abrupt pitch change")
	loop.set_state(false)
	loop._process(0.05)
	_check(loop.playing, "loop cut early")
	loop._process(0.06)
	_check(not loop.playing, "loop failed to fade out")
