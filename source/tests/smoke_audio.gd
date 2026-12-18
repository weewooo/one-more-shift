extends Node
## AU smoke (headless, real scene): AudioDirector starts music + ambience in the enemy arena, an engaged enemy raises
## the music level to combat (drum stem audible), suppression plays the whiz, player shots play surface impacts, and
## the level falls back to explore once the fight is over.
## godot --headless --path . res://tests/smoke_audio.tscn --audio-driver Dummy

var fails: Array = []

func _check(ok: bool, msg: String) -> void:
	if not ok:
		fails.append(msg)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _ready() -> void:
	var ad := get_node("/root/AudioDirector")
	var arena := (load("res://game/world/enemy_arena.tscn") as PackedScene).instantiate() as EnemyArena
	arena.spawn_on_start = false
	add_child(arena)
	await _frames(30)
	var player := arena.get_node("Player") as Player
	var with_music := MusicDirector.has_library() and not OS.get_cmdline_user_args().has("--no-music")
	if with_music:
		_check(ad.music.track != &"", "music track must start in a level")
	else:
		_check(not ad.music.enabled and ad.music.track == &"", "no optional music should start")
	_check(ad.ambience.biome != &"", "ambience bed must start in a level")
	_check(not ad.music.menu, "in a level the music is not in menu mode")
	_check(ad.music.level == CombatIntensity.EXPLORE, "no enemies: explore (got %d)" % ad.music.level)
	# an enemy that sees the player
	var e := (load("res://game/enemies/rifleman.tscn") as PackedScene).instantiate() as Rifleman
	arena.add_child(e)
	e.global_position = player.global_position + Vector3(10, 0, 0)
	e.home = e.global_position
	e.look_at(player.global_position, Vector3.UP)
	var reached := false
	for i in 600:
		await get_tree().physics_frame
		if ad.music.level >= CombatIntensity.COMBAT:
			reached = true
			break
	_check(reached, "an engaged enemy must raise the music to combat (level %d, aware %d engaged %d)" % [ad.music.level, ad.intensity.aware, ad.intensity.engaged])
	await _frames(120)
	if with_music:
		_check(ad.music.stem_volume(2) > -20.0, "drum stem must be audible in combat (%f dB)" % ad.music.stem_volume(2))
	else:
		_check(ad.music.sting_plays == 0 and ad.music.stem_volume(2) <= MusicDirector.SILENT, "music bus must stay idle")
	# whiz + impacts via the public hooks
	ad._whiz_cool = 0.0
	var w0: int = ad.whiz_plays
	Events.player_suppressed.emit(0.8)
	_check(ad.whiz_plays == w0 + 1, "suppression must play a whiz")
	var i0: int = ad.impact_plays
	ad.play_impact(player, player.global_position + Vector3(0, 1, -4), &"metal")
	_check(ad.impact_plays == i0 + 1, "impact must play")
	# fight over
	e.queue_free()
	await _frames(5)
	ad.intensity.heat = 0.0
	ad.intensity.fall_hold = 0.1
	for i in 120:
		await get_tree().physics_frame
	_check(ad.music.level == CombatIntensity.EXPLORE, "calm must fall back to explore (got %d)" % ad.music.level)
	ad.intensity.fall_hold = 6.0
	if fails.is_empty():
		print("SMOKE AUDIO PASSED (track %s, biome %s, stings %d)" % [ad.music.track, ad.ambience.biome, ad.music.sting_plays])
		get_node("/root/AudioDirector").quit_game(0)
	else:
		for m in fails:
			printerr("FAIL " + m)
		get_node("/root/AudioDirector").quit_game(1)
