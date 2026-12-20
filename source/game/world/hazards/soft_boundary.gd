extends CanvasLayer
## Local XZ polygon. Only the supported apron between it and the map envelope is timed.
const LIMIT := 5.0
var zone: AABB
var playable := PackedVector2Array()
var remaining := LIMIT
var warning := Label.new()

static func attach(map: Node3D, outside: AABB, outline := PackedVector2Array()) -> void:
	var guard := new()
	guard.name = "SoftBoundary"
	guard.zone = outside
	guard.playable = outline
	map.add_child(guard)

## The same vertices paint the playable edge and drive the countdown.
static func mark_edge(map: ChunkBase, outline: PackedVector2Array) -> void:
	for i in outline.size():
		var a := outline[i - 1]
		var b := outline[i]
		if is_equal_approx(a.y, b.y):
			continue # open connector at either end
		var start := Vector3(a.x, 0.016, a.y)
		var end := Vector3(b.x, 0.016, b.y)
		map.vbar(start, end, 0.42, &"hazard", 0.012)
		for j in int(a.distance_to(b) / 3.0):
			var p := start.lerp(end, (j + 0.5) / int(a.distance_to(b) / 3.0))
			map.vbox(p + Vector3(signf(p.x) * 0.34, 0, 0), Vector3(0.13, 0.03, 0.32), &"lamp_red")

func _ready() -> void:
	# A streamed area can lead straight into another playable district.
	# Its outer strip is traversable. The streamer's rim and fall guard own safety.
	var ancestor := get_parent()
	while ancestor != null:
		if ancestor is ChunkStreamer:
			set_physics_process(false)
			break
		ancestor = ancestor.get_parent()
	process_mode = Node.PROCESS_MODE_PAUSABLE
	layer = 5
	add_child(warning)
	warning.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	warning.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	warning.anchor_top = 0.29
	warning.mouse_filter = Control.MOUSE_FILTER_IGNORE
	warning.add_theme_font_size_override("font_size", 24)
	warning.add_theme_constant_override("outline_size", 6)
	warning.hide()

func on_apron(p: Vector3) -> bool:
	return zone.has_point(p) and (playable.is_empty() or not Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), playable))

func _physics_process(dt: float) -> void:
	var player = get_tree().get_first_node_in_group(&"player")
	if player == null or player.net_role != 0 or player.dead:
		_reset()
		return
	var outside := on_apron((get_parent() as Node3D).to_local(player.global_position))
	# Ignore aerial swings. Firing the hook while standing outside cannot renew the timer.
	if outside and not player.is_on_floor() and player.grapple.is_active():
		warning.hide()
		return
	tick(dt, outside, player.health.damageable)

func _reset() -> void:
	remaining = LIMIT
	warning.hide()

func tick(dt: float, outside: bool, health: Damageable) -> void:
	if not outside or not health.alive:
		_reset()
		return
	remaining -= dt
	if remaining <= 0.000001:
		warning.hide()
		health.take_damage(100000.0, {"source": "out_of_bounds"})
		return
	warning.text = "Return to the map or die in %d s" % ceili(remaining)
	warning.show()
