extends Node
## Exercise lobby controls without opening a socket or reading the clipboard.
const Lobby := preload("res://game/ui/online_lobby.gd")
var failures: Array[String] = []

class HostProbe extends Node:
	var map := -1
	var mode := []
	func set_map(index: int) -> void:
		map = index
	func set_display_name(_value: String) -> void:
		pass
	func display_name() -> String:
		return "Player"
	func host_online(duel: bool, coop: bool, endless: bool) -> Error:
		mode = [duel, coop, endless]
		return OK

func _ready() -> void:
	var title := preload("res://game/ui/title_screen.tscn").instantiate() as TitleScreen
	title.background = DisplayServer.get_name() != "headless"
	add_child(title)
	await get_tree().process_frame
	title.open_lobby()
	var lobby := title._root.get_child(-1) as Lobby
	for i in 12:
		await get_tree().process_frame
	if OS.get_cmdline_user_args().has("--capture") and title.background:
		await RenderingServer.frame_post_draw
		var folder := ProjectSettings.globalize_path("res://docs/reports/online")
		DirAccess.make_dir_recursive_absolute(folder)
		if get_viewport().get_texture().get_image().save_png(folder.path_join("lobby.png")) != OK:
			failures.append("lobby screenshot")
	if lobby.nickname.max_length != 16 or lobby.map_choice.item_count != 5 or lobby.map_choice.get_item_text(4) != "Relay Court":
		failures.append("lobby configuration")
	if lobby.host.find_valid_focus_neighbor(SIDE_TOP) != lobby.map_choice or lobby.duel.find_valid_focus_neighbor(SIDE_BOTTOM) != lobby.coop:
		failures.append("controller order")
	if lobby.coop.find_valid_focus_neighbor(SIDE_BOTTOM) != lobby.endless:
		failures.append("endless controller focus")
	lobby.entry.text = "0IO123"
	lobby._start(false)
	if Net.active or lobby.pending or not lobby.entry.has_focus():
		failures.append("invalid invite")
	for size in [Vector2(800, 450), Vector2(1024, 768), Vector2(1280, 720), Vector2(2560, 1440)]:
		lobby.size = size
		for i in 3:
			await get_tree().process_frame
		for c: Control in [lobby.nickname, lobby.map_choice, lobby.host, lobby.duel, lobby.coop, lobby.endless, lobby.entry, lobby.back]:
			if not Rect2(Vector2.ZERO, size).encloses(c.get_global_rect()):
				failures.append("%s clipped at %s" % [c.name, size])
	var probe := HostProbe.new()
	lobby.map_choice.select(4)
	lobby.net = probe
	lobby.duel.pressed.emit()
	if probe.map != 4 or probe.mode != [true, false, false]:
		failures.append("Relay Court duel selection")
	lobby.pending = false
	lobby.endless.pressed.emit()
	if probe.map != 0 or probe.mode != [false, true, true]:
		failures.append("endless host mode")
	lobby.net = Net
	lobby.pending = false
	probe.free()
	lobby._cancel()
	if failures.is_empty():
		print("LOBBY UI PASSED")
	else:
		printerr("LOBBY UI FAILED ", failures)
	AudioDirector.quit_game(int(not failures.is_empty()))
