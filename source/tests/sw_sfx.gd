extends Node3D
## Headless, Dummy audio. Validate trigger counts, bus gains and timing without listening.
var failures: Array[String] = []

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)

## The rules of Sfx count real time, --fixed-fps runs faster than that.
func _real(ms: int) -> void:
	var until := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame

## The next own shot turns the one before down, a fast one steps back behind the first, a slow one does not.
func _choke() -> void:
	await _real(300)
	var voices: Array[AudioStreamPlayer] = []
	for pause: int in [80, 300, 0]:
		Sfx.play(&"ar_shot", 0.0)
		voices.append(Sfx._own_shot)
		_check(voices[-1] != null and voices[-1].playing, "an own shot must play")
		await _real(pause)
	var full := Sfx._gain(&"ar_shot")
	_check(absf(voices[0].volume_db - (full - Sfx.CHOKE_DB)) < 0.1, "the second shot must turn the first down (%.1f dB)" % voices[0].volume_db)
	_check(voices[1].volume_db < full + Sfx.BURST_DB + 0.1, "a fast second round steps back (%.1f dB)" % voices[1].volume_db)
	_check(absf(voices[2].volume_db - full) < 0.1, "a new shot after a pause is at full strength (%.1f dB)" % voices[2].volume_db)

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
	await _burst()
	await _choke()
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

## What lies under a shot since the new gun sounds: steel of the action (the pump has none, it is worked by hand and has its bass in the shot), then the room.
const LAYERS := {"ar": ["gun_action_medium", "ar_tail_indoor"], "smg": ["gun_action_light", "smg_tail_indoor"], "sniper": ["gun_action_heavy", "sniper_tail_indoor"],
	"pump": ["gun_tail_indoor"], "revolver": ["gun_action_light", "gun_tail_indoor"]}

func _rooms() -> void:
	var mix := FxDirector.mix
	var levels := {}
	for room in AudioMix.REVERBS:
		mix.set_reverb(room, true)
		for id in ["ar", "smg", "sniper", "pump", "revolver"]:
			Sfx._last_ms.clear()
			var slot := Sfx._next
			var count := Sfx.plays
			Events.shot_fired.emit(load("res://game/data/weapons/" + id + ".tres"))
			var want: Array = LAYERS[id].duplicate()
			if room == &"outdoor":
				want[-1] = "gun_tail_outdoor"
			_check(Sfx.plays == count + want.size(), "%s %s layer count" % [room, id])
			for i in want.size():   # the very files that sound now, not only their number
				var voice := Sfx._pool.get_child((slot + i) % Sfx.POOL_SIZE) as AudioStreamPlayer
				var file := String(Sfx._cache.find_key(voice.stream)).get_file()
				_check(file.begins_with(want[i]) and voice.playing and voice.bus == &"Weapons" and voice.volume_db > -30.0,
					"%s %s: %s expected, %s at %.1f dB" % [room, id, want[i], file, voice.volume_db])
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

## Four quick shots of the rifle: a quiet tail with the first, none in between, the full one behind the last.
func _burst() -> void:
	FxDirector.mix.set_reverb(&"hall", true)
	Sfx._last_ms.clear()
	var tail := Sfx.load_stream(&"ar_tail_indoor")
	var tails := func() -> Array:
		return Sfx._pool.get_children().filter(func(v: AudioStreamPlayer) -> bool: return v.playing and v.stream == tail)
	for v: AudioStreamPlayer in Sfx._pool.get_children():
		v.stop()
	var gun := load("res://game/data/weapons/ar.tres") as WeaponDef
	for i in 4:
		var next := Time.get_ticks_msec() + int(gun.fire_interval * 1000.0)
		Events.shot_fired.emit(gun)
		_check(tails.call().size() == 1, "burst shot %d: %d tails" % [i + 1, tails.call().size()])
		while Time.get_ticks_msec() < next:      # the rule counts real time, --fixed-fps does not
			OS.delay_msec(1)
	var level: float = tails.call()[0].volume_db if not tails.call().is_empty() else 0.0
	for i in 60:
		await get_tree().process_frame
	_check(tails.call().size() == 2 and tails.call().any(func(v: AudioStreamPlayer) -> bool: return v.volume_db > level + 5.0), "no full tail behind the burst")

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
