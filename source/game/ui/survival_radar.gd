extends Control
## North-up schematic of Kiln 09. Locked wings show their access gate.
## Stations use the actual interaction points, in the same frame as the map.
const Shop := preload("res://game/world/survival_shop.gd")
const UI := preload("res://game/ui/ui_style.gd")
const ORIGIN := Vector2(81, 69)
const UNIT := 1.53
const OPEN := Color("394e52")
const CLOSED := Color("232e32")
const BOX := Color("76d9fd")
var site: Node3D
var player: Node3D
var partner: Node3D
var _mask := -1
var _stations: Array[Dictionary]
var _timer := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func _process(dt: float) -> void:
	_timer -= dt
	if _timer > 0.0:
		return
	_timer = 0.05
	if is_instance_valid(site) and _mask != site.gate_mask():
		_mask = site.gate_mask()
		_stations = site.stations()
	queue_redraw()

func _at(world: Vector3) -> Vector2:
	var point := site.to_local(world)
	return ORIGIN + Vector2(point.x, point.z) * UNIT

func _block(x: float, z: float, width: float, depth: float, open: bool) -> void:
	var shape := Rect2(ORIGIN + UNIT * Vector2(x, z), UNIT * Vector2(width, depth))
	draw_rect(shape.grow(-0.65), OPEN if open else CLOSED)

func _draw() -> void:
	if not is_instance_valid(site) or not is_instance_valid(player) or _mask < 0:
		return
	var k := minf(size.y / 865.0, size.x / 1410.0)
	draw_set_transform(Vector2(40 * k, size.y * 0.49 - 123 * k), 0.0, Vector2.ONE * k)
	UI.hud_plate(self, Rect2(0, 0, 162, 246), 1.0, 0.82)
	_block(-13.5, -36.5, 27, 36.5, true)
	_block(-4.0, 0, 8, 6.8, true)
	for branch in 2:
		var side := 2 * branch - 1
		var hall: bool = site._is_open(side)
		_block(-34 if side < 0 else 4, 0, 30, 6.8, hall)
		_block(-34 if side < 0 else 14, -11, 20, 11, hall)
		for j in 4:
			var width := 15.0 if j == 0 else 27.0
			var start: float = Shop.DOOR_Z[j]
			var end: float = Shop.DOOR_Z[j+1] if j < 3 else 75.0
			_block(-width - 1.0 if side < 0 else 1.0, start, width, end - start, site.annex_open(side * (j+1)))
	for j in 4:
		if site._is_open(Shop.LINKS[j]):
			_block(-2, Shop.CROSS_Z[j] - 1.8, 4, 3.6, true)
	for station in _stations:
		var at := _at(station.at)
		if station.door:
			draw_rect(Rect2(at - Vector2.ONE * 2.2, Vector2.ONE * 4.4), UI.ACCENT)
		elif station.side in [Shop.FORGE, Shop.SALVAGE]:
			var left: bool = station.side == Shop.FORGE
			draw_circle(at, 5, UI.ACCENT if left else BOX, true, -1, true)
			draw_circle(at, 2, UI.INK)
		elif station.has("id"):
			draw_circle(at, 2, UI.TEXT)
	if is_instance_valid(partner):
		draw_circle(_at(partner.global_position), 4, BOX)
	var pos := _at(player.global_position)
	var rig := player.get_node_or_null("CameraRig") as Node3D
	var aim := site.global_basis.inverse() * (-rig.global_basis.z if rig else -player.global_basis.z)
	var front := Vector2(aim.x, aim.z).normalized()
	if front.is_zero_approx():
		front = Vector2.UP
	var wing := front.orthogonal() * 4.3
	draw_colored_polygon(PackedVector2Array([pos + front * 7, pos - front * 4 + wing, pos - front * 4 - wing]), UI.VITAL)
	var west: bool = site._is_open(-1)
	var east: bool = site._is_open(1)
	var font := UI.head_font()
	var forge := "FORGE   /   UPGRADE" if west else "FOUNDRY   /   %d" % Shop.WINGS[-1][1]
	var box := "WEAPON BOX" if east else "SECURITY   /   %d" % Shop.WINGS[1][1]
	UI.hud_text(self, forge, Vector2(0, 210), 16, UI.ACCENT, HORIZONTAL_ALIGNMENT_CENTER, 162, font)
	UI.hud_text(self, box, Vector2(0, 233), 16, BOX, HORIZONTAL_ALIGNMENT_CENTER, 162, font)
