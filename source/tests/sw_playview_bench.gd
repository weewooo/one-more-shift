extends Node
## Silent, temporary workbench fixture. No user save file or existing attachment counters are touched.
const Progress := preload("res://game/progress/attachment_progress.gd")
const SETUPS := {
	"revolver": ["brake", "brace"],
	"smg": ["brake", "wrap"],
	"ar": ["brake", "wrap"],
	"pump": ["brace", "wrap"],
	"sniper": ["brake", "brace"],
}
var directory: String
var failures: Array[String] = []
var shots: Dictionary = {}
var bench: Control

func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame

func _prepare() -> bool:
	var appdata := OS.get_environment("APPDATA").replace("\\", "/")
	var profile := ProjectSettings.globalize_path(Progress.PATH).replace("\\", "/")
	if not appdata.get_file().begins_with("sw_bench_") or not profile.begins_with(appdata + "/") or FileAccess.file_exists(Progress.PATH):
		return false
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", 1)
	var counts := {"brake": 1, "extension": 2, "brace": 3, "rail": 2, "wrap": 2, "quickgrip": 1}
	for id in counts:
		cfg.set_value("counts", id, counts[id])
	if cfg.save(Progress.PATH) != OK:
		return false
	for id in SETUPS:
		if not Progress.equip(StringName(id), SETUPS[id]):
			return false
		if Progress.equipped(StringName(id)) != SETUPS[id]:
			return false
	var locked := Progress.status(&"extension")
	return not locked["unlocked"] and locked["current"] == 2 and locked["goal"] == 3

func _pad(button: JoyButton) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		Input.parse_input_event(event)
		await _frames(2)

func _take(id: String, size: Vector2i) -> void:
	await _frames(8)
	await RenderingServer.frame_post_draw
	var filename := "%s_%d.jpg" % [id, size.y]
	var image := get_viewport().get_texture().get_image()
	if image.get_size() != size or image.save_jpg(directory.path_join(filename), 0.96) != OK:
		failures.append("Frame unavailable " + filename)
		return
	var screen := get_viewport().get_visible_rect().grow(1)
	for child in bench.find_children("*", "Button", true, false):
		var button := child as Button
		if button.is_visible_in_tree() and not screen.encloses(button.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, button.size)):
			failures.append("Outside screen " + filename + " " + str(button.get_path()))
	shots[filename] = {"weapon": id, "size": str(size), "equipped": Progress.equipped(StringName(id)), "preview": String(bench.get("attachment_id")), "controller": bench.get("_pad")}
	print("BENCH FRAME ", filename)

func _ready() -> void:
	if OS.get_environment("FPS_NO_MOUSE_LOCK") != "1" or DisplayServer.get_name() == "headless" or not _prepare():
		printerr("BENCH isolated fixture not available")
		AudioDirector.quit_game(1)
		return
	GameSettings.set_value(&"fps_cap", 30, false)
	directory = "res://docs/reports/SWARM/playview/" + Time.get_datetime_string_from_system(true).replace(":", "-") + "_bench"
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(directory)) != OK:
		AudioDirector.quit_game(1)
		return
	for size: Vector2i in [Vector2i(2560, 1440), Vector2i(1280, 720)]:
		get_window().mode = Window.MODE_WINDOWED
		get_window().size = size
		await _frames(7)
		bench = load("res://game/ui/weapon_bench.gd").new() as Control
		bench.set("initial_weapon", &"revolver")
		add_child(bench)
		await _frames(10)
		await _pad(JOY_BUTTON_LEFT_SHOULDER)
		for id in SETUPS:
			await _pad(JOY_BUTTON_RIGHT_SHOULDER)
			if String(bench.get("weapon_id")) != String(id) or bench.get("_pad") != true:
				failures.append("Controller weapon selection failed for " + String(id))
				bench.call("pick_weapon", StringName(id))
			await _frames(3)
			if id == "revolver":
				bench.call("pick_slot", &"muzzle")
				bench.call("preview_attachment", &"extension")
			elif id == "smg":
				bench.call("pick_slot", &"fore")
				bench.call("preview_attachment", &"rail")
			elif id == "pump":
				bench.call("pick_slot", &"grip")
				bench.call("preview_attachment", &"wrap")
			elif id == "sniper":
				bench.call("pick_slot", &"fore")
				bench.call("preview_attachment", &"brace")
			else:
				bench.call("pick_slot", &"muzzle")
				bench.call("preview_attachment", &"brake")
			await _take(id, size)
		bench.queue_free()
		await _frames(3)
	var manifest := FileAccess.open(directory.path_join("run.json"), FileAccess.WRITE)
	if manifest != null:
		manifest.store_string(JSON.stringify({"shots": shots, "failures": failures}, "  "))
		manifest.close()
	for issue in failures:
		printerr("BENCH ", issue)
	var ok := failures.is_empty() and shots.size() == 10 and manifest != null
	print("BENCH ", "PASSED" if ok else "INCOMPLETE", " ", directory)
	AudioDirector.quit_game(0 if ok else 1)
