extends Node3D
## Run headless with Dummy audio. A player group starts the room bed without a level.
## A successful shutdown also needs zero engine leak messages after this script exits.

func _ready() -> void:
	var audio := get_node("/root/AudioDirector")
	var args := OS.get_cmdline_user_args()
	add_child(Camera3D.new())
	var loop := SfxLoop.new()
	add_child(loop)
	loop.setup(&"slide_loop")
	loop.set_state(true)
	var hum := HazardKit.loop_player(self, "hazard_electric_hum")
	hum.play()
	Sfx.play(&"ui_hover")  # The first call creates the deferred pool.
	await get_tree().create_timer(0.35).timeout
	var before := Sfx.plays
	Sfx.play(&"explosion")
	Sfx.play_at(self, Vector3.FORWARD * 55.0, &"enemy_shot")
	await get_tree().create_timer(0.05).timeout
	if not loop.playing or not hum.playing or Sfx.plays != before + 2 or Sfx.far_layers != 1:
		printerr("Shutdown probe did not start every effect.")
		get_tree().quit(1)
		return
	if audio.music.enabled != (audio.music.track != &"") or audio.ambience.enabled != (audio.ambience.biome != &""):
		printerr("Audio state differs from the requested configuration.")
		get_tree().quit(1)
		return
	if args.has("--paused"):
		get_tree().paused = true
		await get_tree().process_frame
	if args.has("--direct"):
		print("SHUTDOWN DIRECT CONTROL")
		get_tree().quit()
		return
	audio.quit_game()
	audio.quit_game(2)  # A second request must not replace the first exit code.
	# Pending shell and spatial callbacks must not restart voices during teardown.
	Sfx.play(&"shell_brass")
	Sfx.play_at(self, Vector3.ZERO, &"impact_metal")
	await get_tree().create_timer(0.15).timeout
	if loop.playing or hum.playing or Sfx.plays != before + 2:
		printerr("An effect is active or restarted during shutdown.")
		get_tree().quit(1)
		return
	print("SHUTDOWN PROBE PASSED")
