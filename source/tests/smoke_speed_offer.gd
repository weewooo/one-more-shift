extends Node
## The one question about a lighter preset (settings/speed_watch.gd): when it comes, what each answer does, and that it never
## comes twice. Headless, own settings file:   .\tools\gd.ps1 res://tests/smoke_speed_offer.tscn
const Watch := preload("res://game/settings/speed_watch.gd")
var fails: Array[String] = []
var watch: Node

func _check(ok: bool, text: String) -> void:
	if not ok:
		fails.append(text)

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _send(e: InputEvent) -> void:
	for down in [true, false]:
		e = e.duplicate()
		e.pressed = down
		get_viewport().push_input(e, true)
		await get_tree().process_frame

func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	await _send(e)

func _pad(button: JoyButton) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	await _send(e)

func _fresh(preset: int) -> void:
	if watch != null:
		watch.queue_free()
		await _frames(1)
	GameSettings.set_value(&"speed_offer", 0, false)
	GameSettings.apply_preset(preset, false)
	watch = Watch.new()
	watch.need_focus = false
	get_tree().root.add_child(watch)
	watch._playing()
	watch.set_process(false)       # the test feeds the frames

func _seconds(n: int, fps: float) -> void:
	for i in n:
		for k in ceili(fps * 1.001):
			if watch.offer == null:
				watch.add_frame(1000.0 / fps)

func _open(path: String) -> void:
	get_tree().change_scene_to_file(path)
	await get_tree().scene_changed
	await _frames(20)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await _frames(50)
	GameSettings.path = "user://speed_offer_%d.cfg" % OS.get_process_id()
	GameSettings.reset_to_defaults()
	get_tree().current_scene = null
	await _open("res://game/main.tscn")

	# What counts as slow.
	await _fresh(2)
	_check(watch._playing(), "standing in the training room is no play")
	get_tree().paused = true
	_check(not watch._playing(), "a stopped world counts as play")
	get_tree().paused = false
	_seconds(20, 60.0)
	_check(watch.slow == 0 and watch.offer == null, "60 frames are slow")
	_seconds(7, 20.0)
	_check(watch.offer == null and watch.slow == 7, "asked before eight slow seconds, %d" % watch.slow)
	_seconds(2, 60.0)
	_check(watch.slow == 3, "good seconds take nothing back, %d" % watch.slow)
	for i in 20:
		watch.add_frame(1500.0)
	_check(watch.slow == 3 and watch.offer == null, "stops while a room loads count as slow")
	GameSettings.set_value(&"fps_cap", 30, false)
	_seconds(20, 29.0)
	_check(watch.offer == null, "his own limit of 30 counts as slow")
	GameSettings.set_value(&"fps_cap", 0, false)

	# First answer: no, with the controller. The trigger he is holding answers nothing.
	await _fresh(4)
	_seconds(8, 38.0)
	await _frames(2)
	_check(watch.offer != null and get_tree().paused, "no question after eight slow seconds")
	_check(watch.offer.content.find_child("Switch", true, false).title == "SWITCH TO LOW", "Ultra at 38 frames does not lead to Low")
	await _key(KEY_ENTER)
	_check(watch.offer != null, "answered before the hand was quiet")
	await get_tree().create_timer(1.0, true, false, true).timeout
	await _pad(JOY_BUTTON_DPAD_DOWN)
	_check(watch.offer.content.find_child("Keep", true, false).has_focus(), "down does not reach KEEP")
	await _pad(JOY_BUTTON_A)
	await _frames(2)
	_check(watch.offer == null and not get_tree().paused, "the question stayed")
	_check(GameSettings.get_value(&"speed_offer") == 2 and GameSettings.get_value(&"gfx_preset") == 4 and GameSettings.get_value(&"gfx_sdfgi"), "KEEP changed the picture")
	_check(not watch.is_processing(), "still watching after the answer")
	var again := Watch.new()
	get_tree().root.add_child(again)
	_check(not again.is_processing(), "asks again after a restart")
	again.queue_free()

	# Yes, with the keyboard, far too slow: straight to Laptop, and it is saved.
	await _fresh(1)
	_seconds(8, 12.0)
	await get_tree().create_timer(1.0, true, false, true).timeout
	await _key(KEY_ENTER)
	await _frames(2)
	_check(GameSettings.get_value(&"gfx_preset") == GameSettings.LAPTOP_PRESET and GameSettings.get_value(&"speed_offer") == 1, "SWITCH did not lead to Laptop")
	var saved := (GameSettings.get_script() as GDScript).new() as Node
	saved.path = GameSettings.path
	_check(saved.load_settings() and saved._values[&"gfx_preset"] == GameSettings.LAPTOP_PRESET and saved._values[&"speed_offer"] == 1, "the answer is not in the file")
	saved.free()
	await _fresh(GameSettings.LAPTOP_PRESET)
	_check(Watch.lighter(12.0) == -1, "something lighter than Laptop")
	GameSettings.set_value(&"gfx_aa", 0, false)
	_check(GameSettings.get_value(&"gfx_preset") == GameSettings.CUSTOM_PRESET and Watch.lighter(12.0) == -1, "a changed Laptop preset is asked about")

	# For two nothing stops: the question comes in the main menu.
	await _fresh(1)
	Net.active = true
	_seconds(8, 20.0)
	_check(watch.offer == null and watch.waiting > 0.0 and not get_tree().paused, "a match for two was interrupted")
	Net.active = false
	watch.set_process(true)
	await _open("res://game/ui/title_screen.tscn")
	_check(watch.offer != null and not get_tree().paused, "no question in the main menu")
	if watch.offer != null:
		await get_tree().create_timer(1.0, true, false, true).timeout
		await _key(KEY_ESCAPE)
		await _frames(2)
		_check(watch.offer == null and GameSettings.get_value(&"speed_offer") == 2 and GameSettings.get_value(&"gfx_preset") == 1, "Esc is not KEEP")
	for suffix in ["", ".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GameSettings.path + suffix))
	for f in fails:
		printerr("SPEED OFFER FAIL ", f)
	print("SPEED OFFER ", "PASSED" if fails.is_empty() else "FAILED")
	AudioDirector.quit_game(mini(fails.size(), 1))
