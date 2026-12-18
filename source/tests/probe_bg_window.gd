extends Node
# Background-window probe: renders a few frames, saves a screenshot, prints size/mean brightness. Args after "--": <out.png>
func _ready() -> void:
	var out := "user://bg_probe.png"
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		out = a[0]
	var cube := MeshInstance3D.new()
	cube.mesh = BoxMesh.new()
	add_child(cube)
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(0, 0, 3)
	var l := DirectionalLight3D.new()
	add_child(l)
	for i in 8:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out)
	var sum := 0.0
	for p in [Vector2i(img.get_width() / 2, img.get_height() / 2), Vector2i(10, 10)]:
		sum += img.get_pixelv(p).get_luminance()
	print("bg probe size=%dx%d lum=%.3f win_mode=%d pos=%s" % [img.get_width(), img.get_height(), sum, DisplayServer.window_get_mode(), DisplayServer.window_get_position()])
	print("probe_bg_window PASSED")
	get_tree().quit(0)
