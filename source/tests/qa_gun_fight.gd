extends "res://tests/qa_sound_check.gd"
## Records a real fight: the player strafes and shoots four soldiers who shoot back (nobody dies), with music, room tone, steps, hits, shells.
## Movie only, so that bursts are timed as on a real sound card (head of qa_gun_mix.gd). Silent.
##   .\tools\bg.ps1 -TimeoutSec 280 res://tests/qa_gun_fight.tscn --audio-driver Dummy --write-movie ./m.avi --fixed-fps 100 --resolution 320x180 '--' --fx-nowarm --out=./x [--guns=ar:hall,ar:small,ar:outdoor,pump:hall] [--swap=<folder with wav>]
## <gun>_<room>.wav = what leaves the Master bus before the fader, <gun>_<room>_<bus>.wav = that bus alone, before the final limiter.
const TAPS: Array[StringName] = [&"Weapons", &"Enemies", &"Music", &"Ambience", &"SFX", &"Master"]
const LENGTH := 10.0                 ## s per scene
var taps := {}
var _late := 0.0
var _wall := 0

func _process(delta: float) -> void:
	var now := Time.get_ticks_usec()
	_late = maxf(0.0, _late + delta - (now - _wall) / 1e6)
	_wall = now
	if _late > 0.0:
		OS.delay_usec(int(_late * 1e6))   # the rules against repeats count real time

func _ready() -> void:
	var out := _arg("out", "user://")
	DirAccess.make_dir_recursive_absolute(out)
	Loadout.reset(false)
	var arena := (load("res://game/world/enemy_arena.tscn") as PackedScene).instantiate() as Node3D
	arena.set("spawn_on_start", false)
	add_child(arena)
	player = arena.get_node("Player") as Player
	h = player.weapon_holder
	h._survival = true
	for bus in TAPS:
		var tap := AudioEffectCapture.new()
		tap.buffer_length = LENGTH + 6.0
		AudioServer.add_bus_effect(AudioServer.get_bus_index(bus), tap)
		taps[bus] = tap
	await _wait(2.0)
	var swap := _arg("swap", "")
	if swap != "":
		for name_ in DirAccess.get_files_at(swap):
			var path := Sfx.DIR + name_.get_basename() + ".ogg"
			if name_.ends_with(".wav") and ResourceLoader.exists(path):
				Sfx._cache[path] = AudioStreamWAV.load_from_file(swap + "/" + name_)
	var dir := _wide()
	var home := player.global_position
	var foes: Array[Rifleman] = []
	for i in 4:
		var one := (load("res://game/enemies/rifleman.tscn") as PackedScene).instantiate() as Rifleman
		one.equipment_seed = 11 + i
		add_child(one)
		one.global_position = home + dir.rotated(Vector3.UP, 0.3 * (i - 1.5)) * (8.0 + 1.5 * i) + Vector3.UP * 0.02
		foes.append(one)
	hand.drives_look = true
	player.input = hand
	AudioDirector.music._rest = 0.0      # one interlude runs under all scenes, in a fight at its quiet level
	for i in 200:
		AudioDirector.music.level = CombatIntensity.EXPLORE
		await get_tree().physics_frame
	print("FIGHT music ", AudioDirector.music.playing)
	for scene: String in _arg("guns", "ar:hall,ar:small,ar:outdoor").split(","):
		var id := scene.get_slice(":", 0)
		var room := scene.get_slice(":", 1)
		await _take(id)
		seed(hash(id))
		var s := h.state()
		s.reserve = s.def.reserve_max
		s.mag = s.mag_cap()
		for bus in TAPS:
			taps[bus].clear_buffer()
		var t := 0.0
		var from := h.shots_fired
		var press := 0
		while t < LENGTH:
			await get_tree().physics_frame
			t += 1.0 / Engine.physics_ticks_per_second
			(get_node("/root/FxDirector").mix as AudioMix).set_reverb(StringName(room), true)
			AudioDirector.music.level = CombatIntensity.COMBAT
			player.health.damageable.health = player.health.damageable.max_health
			for one in foes:
				if is_instance_valid(one):
					one.damageable.health = 100000.0
			# Two of three bursts go past the first man into the wall: men who are hit all the time do not shoot back.
			foe = foes[int(t / 3.3) % 4]
			_aim(Vector3.ZERO, "Spine2")
			if fmod(t, 3.3) < 1.9:
				hand.yaw += 0.12
			hand.move = Vector2(1.0 if fmod(t, 2.4) < 1.2 else -1.0, 0.0)
			# One second of only the others, then single shots, short bursts and a long one.
			var beat := fmod(t, 3.3)
			press += 1
			if t < 1.0:
				hand.fire = false
			elif s.def.auto:
				hand.fire = beat < 0.05 or (beat > 0.9 and beat < 1.35) or (beat > 1.9 and beat < 2.8)
			else:
				hand.fire = press % 14 == 0
		hand.fire = false
		await _wait(0.6)
		print("FIGHT %s %s shots %d" % [id, room, h.shots_fired - from])
		for bus in TAPS:
			_save("%s/%s_%s%s.wav" % [out, id, room, "" if bus == &"Master" else "_" + String(bus).to_lower()], taps[bus])
	print("FIGHT DONE")
	AudioDirector.quit_game(0)

func _save(path: String, tap: AudioEffectCapture) -> void:
	var frames := tap.get_buffer(tap.get_frames_available())
	var bytes := PackedByteArray()
	bytes.resize(frames.size() * 4)
	for i in frames.size():
		bytes.encode_s16(i * 4, clampi(roundi(frames[i].x * 32767.0), -32768, 32767))
		bytes.encode_s16(i * 4 + 2, clampi(roundi(frames[i].y * 32767.0), -32768, 32767))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.stereo = true
	wav.mix_rate = int(AudioServer.get_mix_rate())
	wav.data = bytes
	if frames.is_empty() or wav.save_to_wav(path) != OK:
		push_error("FIGHT no recording " + path)
