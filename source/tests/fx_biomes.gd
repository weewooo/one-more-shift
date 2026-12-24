extends Node
## Biome look capture in Endless (bg.ps1): fx_biome_<name>.png, plus a count of player_entered_chunk signals while walking.
var entered := 0
func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://docs/reports/qa-shots/")
	get_viewport().get_texture().get_image().save_png("%sfx_biome_%s.png" % [dir, n])
func _ready() -> void:
	var a: Node = (load("res://game/world/gen/endless_rooms.tscn") as PackedScene).instantiate()
	add_child(a)
	for i in 120:
		await get_tree().process_frame
	a.streamer.player_entered_chunk.connect(func(_i: int, _c: Node3D) -> void: entered += 1)
	var d := get_node("/root/FxDirector")
	for b in ["hall", "factory", "street", "roof", "tunnel"]:
		d.set_biome(StringName(b))
		for i in 80:
			await get_tree().process_frame
		await _shot(b)
	print("FX BIOMES done; current=", d.biome, " chunk=", a.streamer.cur, " video_mb=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0, " tex_mb=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0)
	get_tree().quit()
