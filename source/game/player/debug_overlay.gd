class_name DebugOverlay
extends CanvasLayer
## Compact movement debug sandbox overlay. F3 toggles. Shows speed, state, timers, grounded.

var player: Player
var locomotion: Locomotion
var _label: Label
var feed: HitFeed
var _feed_label: Label

func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_label = Label.new()
	_label.position = Vector2(12, 120)
	_label.add_theme_font_size_override("font_size", 14)
	_label.add_theme_color_override("font_color", Color(0.7, 1.0, 0.7))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_label.add_theme_constant_override("outline_size", 4)
	add_child(_label)
	feed = HitFeed.new()
	add_child(feed)
	_feed_label = Label.new()
	_feed_label.position = Vector2(12, 330)
	_feed_label.add_theme_font_size_override("font_size", 14)
	_feed_label.add_theme_color_override("font_color", Color(1.0, 0.8, 0.4))
	_feed_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_feed_label.add_theme_constant_override("outline_size", 4)
	add_child(_feed_label)
	visible = false

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_F3: visible = not visible
			KEY_F9: player.health.take_debug_damage()

func _process(_dt: float) -> void:
	if not visible or player == null:
		return
	var v := player.velocity
	var h := Vector2(v.x, v.z).length()
	_label.text = "speed %.1f m/s  (h %.1f, v %.1f)\nstate %s\nwallrun %.2f / %.2f s\nslide %.2f s  boost %s\ngrounded %s  air jumps %d\nfov %.1f" % [
		v.length(), h, v.y, Locomotion.State.keys()[locomotion.state],
		locomotion.wallrun_time(), locomotion.tuning.wallrun_max_time,
		locomotion.slide_time(), "ready" if locomotion.slide_boost_ready() else "cooling",
		str(player.is_on_floor()), locomotion.air_jumps_left, player.get_viewport().get_camera_3d().fov]
	_feed_label.text = "events (last 5):\n" + "\n".join(feed.lines)
