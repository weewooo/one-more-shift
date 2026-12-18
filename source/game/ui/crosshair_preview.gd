class_name CrosshairPreview
extends Control
## Live crosshair preview for the options menu: a bright and a dark backdrop, the real painter output on top.

var settings: Object = null   ## GameSettings (or a test instance); null = the autoload

func _init() -> void:
	custom_minimum_size = Vector2(300, 150)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
	var gs := _src()
	if gs != null and gs.has_signal("changed"):
		gs.connect("changed", func(_k: StringName) -> void: queue_redraw())

func _src() -> Object:
	return settings if settings != null else get_node_or_null("/root/GameSettings")

## Primitive list that is drawn for the current settings, centred on each half.
func shape_lists() -> Array:
	var gs := _src()
	if gs == null:
		return []
	var cfg := CrosshairPainter.config_from(gs)
	var half := size.x * 0.5
	return [CrosshairPainter.shapes(cfg, Vector2(half * 0.5, size.y * 0.5)), CrosshairPainter.shapes(cfg, Vector2(half * 1.5, size.y * 0.5))]

func _draw() -> void:
	var half := size.x * 0.5
	draw_rect(Rect2(0, 0, half, size.y), Color(0.78, 0.8, 0.72))
	draw_rect(Rect2(half, 0, half, size.y), Color(0.09, 0.1, 0.12))
	for l in shape_lists():
		CrosshairPainter.paint(self, l)
