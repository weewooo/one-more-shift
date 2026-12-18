class_name DamageIndicator
extends CanvasLayer
## Red arcs around the crosshair that point at whoever (or whatever) hurt the player. The arc tracks the source in world
## space while it fades, so turning toward it moves the arc to the top. Off with setting `damage_indicator`.

const LIFE := 1.3
const MAX_ENTRIES := 6
const MERGE_DEG := 20.0

var entries: Array[Dictionary] = []   ## {pos: Vector3, age: float, strength: float}
var _draw_ctl: Control

func _ready() -> void:
	layer = 1
	_draw_ctl = Control.new()
	_draw_ctl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_draw_ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_draw_ctl.draw.connect(_draw_arcs)
	add_child(_draw_ctl)
	Events.player_damaged.connect(_on_damaged)

## World position the damage came from, or null if the info has none (debug damage, falling).
static func source_of(info: Dictionary, victim_pos: Vector3) -> Variant:
	var s: Variant = info.get("shooter")
	if s is Node3D and is_instance_valid(s):
		return (s as Node3D).global_position
	for key in ["origin", "source_pos"]:
		if info.get(key) is Vector3:
			return info[key]
	if info.get("dir") is Vector3 and (info["dir"] as Vector3).length_squared() > 0.0001:
		return victim_pos - (info["dir"] as Vector3).normalized() * 8.0
	if info.get("point") is Vector3 and victim_pos.distance_to(info["point"]) > 0.5:
		return info["point"]
	return null

## Screen angle (radians, 0 = straight up, clockwise positive) of a world point seen from `cam`.
static func screen_angle(cam_xform: Transform3D, world: Vector3) -> float:
	var local := cam_xform.basis.inverse() * (world - cam_xform.origin)
	return atan2(local.x, -local.z)

func _on_damaged(amount: float, info: Dictionary) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var src: Variant = source_of(info, cam.global_position)
	if src == null:
		return
	var strength := clampf(amount / 30.0, 0.35, 1.0)
	var ang := screen_angle(cam.global_transform, src)
	for e in entries:
		if absf(angle_difference(screen_angle(cam.global_transform, e["pos"]), ang)) < deg_to_rad(MERGE_DEG):
			e["pos"] = src
			e["age"] = 0.0
			e["strength"] = minf(1.0, float(e["strength"]) + strength * 0.5)
			return
	entries.append({"pos": src, "age": 0.0, "strength": strength})
	while entries.size() > MAX_ENTRIES:
		entries.pop_front()

func _process(dt: float) -> void:
	if entries.is_empty():
		return
	for e in entries:
		e["age"] += dt
	entries = entries.filter(func(e: Dictionary) -> bool: return e["age"] < LIFE)
	_draw_ctl.queue_redraw()

func _draw_arcs() -> void:
	if entries.is_empty() or GameSettings.get_value(&"damage_indicator") == false:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var k := clampf(_draw_ctl.size.y / 1080.0, 0.6, 3.0) * float(GameSettings.get_value(&"hud_scale"))
	var c := _draw_ctl.size * 0.5
	var radius := 150.0 * k
	var soft: bool = GameSettings.get_value(&"flash_reduction") == true
	for e in entries:
		var t := float(e["age"]) / LIFE
		var a := (1.0 - t * t) * float(e["strength"]) * (0.6 if soft else 0.9)
		var ang := screen_angle(cam.global_transform, e["pos"]) - PI * 0.5   # draw_arc: 0 = right
		var half := deg_to_rad(lerpf(26.0, 18.0, t))
		var w := 9.0 * k * lerpf(1.0, 0.7, t)
		var r := radius + t * 10.0 * k
		_draw_ctl.draw_arc(c, r, ang - half, ang + half, 24, Color(0, 0, 0, a * 0.45), w + 4.0 * k, true)
		_draw_ctl.draw_arc(c, r, ang - half, ang + half, 24, Color(1.0, 0.18, 0.12, a), w, true)
		# small pointer tick on the outside
		var dir := Vector2(cos(ang), sin(ang))
		var tip := c + dir * (r + w * 1.6)
		var side := Vector2(-dir.y, dir.x) * w * 0.8
		_draw_ctl.draw_colored_polygon(PackedVector2Array([tip, c + dir * (r + w * 0.4) + side, c + dir * (r + w * 0.4) - side]), Color(1.0, 0.18, 0.12, a))
