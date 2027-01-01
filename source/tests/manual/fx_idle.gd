extends Node
## Idle + first-blast capture of the arena (run via tools\bg.ps1 res://tests/manual/fx_idle.tscn -- [--fx-nowarm]):
## docs/reports/qa-shots/fx_idle.png, fx_blast.png and a "FX FIRST BLAST max_ms" line (worst frame in the 12 frames after the first blast).
func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://docs/reports/qa-shots/")
	get_viewport().get_texture().get_image().save_png("%sfx_%s.png" % [dir, n])
func _ready() -> void:
	var a: Node = (load("res://game/world/enemy_arena.tscn") as PackedScene).instantiate()
	add_child(a)
	for i in 150:
		await get_tree().process_frame
	await _shot("idle")
	var pl := a.get_node("Player") as Player
	var pos := pl.global_position - pl.camera_rig.camera.global_basis.z * 8.0
	pos.y = 0.1
	get_tree().call_group(&"hanging_fixtures", &"blast", pos)
	var worst := 0.0
	var last := Time.get_ticks_usec()
	for i in 12:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		worst = maxf(worst, (now - last) / 1000.0)
		last = now
	print("FX FIRST BLAST max_ms=%.1f warm=%s" % [worst, not OS.get_cmdline_user_args().has("--fx-nowarm")])
	await _shot("blast")
	get_tree().quit()
