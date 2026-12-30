extends CanvasLayer
## Push, both guns without a round: where the nearest loaded gun lies, or that a kick gets one. Design: Astra, 2026-12-29.
## Drawn only while it is needed. The corner with the two zeros belongs to ui/hud.gd.

const ScarceAmmo := preload("res://game/combat/scarce_ammo.gd")
const SEARCH := 0.2          ## s between two searches. They ask the navigation mesh for the way
const CUE := 0.65            ## s the two empty guns stand under the crosshair
const FADE := 0.1
const CLEAR := 56.0          ## px around the crosshair that stay free

var gun: Node3D              ## the one the marker points at
var shown := false
var _ctl: Control
var _holder: WeaponHolder
var _player: Player
var _age := 0.0
var _next := 0.0
var _hidden := false         ## a wall stands in between
var _side := 1.0             ## edge for a gun behind the player

func _ready() -> void:
	layer = 1
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_ctl = Control.new()
	_ctl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ctl.draw.connect(_paint)
	add_child(_ctl)

func _process(dt: float) -> void:
	if not is_instance_valid(_holder):
		_player = get_tree().get_first_node_in_group(&"player") as Player
		_holder = _player.weapon_holder if _player != null else null
	var dry := _holder != null and _player.health.damageable.health > 0.0 and _holder.all_dry()
	if not dry:
		if shown:
			shown = false
			gun = null
			_ctl.queue_redraw()
		return
	if not shown:
		shown = true
		_age = 0.0
		_next = 0.0
	_age += dt
	_next -= dt
	if _next <= 0.0 or (gun != null and not _loaded()):
		_next = SEARCH
		gun = ScarceAmmo.nearest_gun(_player, gun if _loaded() else null)
		if gun != null:
			var eye := _holder.rig.camera.global_position
			_hidden = not _player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye, _place(), 1)).is_empty()
	_ctl.queue_redraw()

func _loaded() -> bool:
	return is_instance_valid(gun) and gun.is_inside_tree() and gun.get("weapon") != null and int(gun.get("rounds")) > 0

func _place() -> Vector3:
	return gun.to_global(gun.get("center"))

func _paint() -> void:
	if not shown:
		return
	var sz := _ctl.size
	var k := clampf(sz.y / 1080.0, 0.6, 3.0) * float(GameSettings.get_value(&"hud_scale"))
	var calm: bool = GameSettings.get_value(&"flash_reduction") == true
	var a := 1.0 if _age < CUE else (0.0 if calm else clampf(1.0 - (_age - CUE) / FADE, 0.0, 1.0))
	if a > 0.0:
		_cue(sz, k, a, 0.0 if calm else 8.0 * k * pow(1.0 - clampf(_age / 0.12, 0.0, 1.0), 2.0))
	if not _loaded():
		_kick(sz, k)
	elif _holder.pickup_candidate() == null:        # the plate "Hold [G]" says the rest
		_marker(sz, k)

## Both guns and their zeros under the crosshair, once.
func _cue(sz: Vector2, k: float, a: float, slide: float) -> void:
	var r := Rect2(sz.x * 0.5 - 88.0 * k, sz.y * 0.5 + 44.0 * k, 176.0 * k, 40.0 * k)
	_plate(r, k, a)
	var font := maxi(15, roundi(28.0 * k))
	for i in mini(2, _holder.states.size()):
		var x := r.position.x + (12.0 + 80.0 * i) * k
		Hud.icon(_ctl, _holder.states[i].def, Rect2(x + (slide if i == 1 else -slide), r.position.y + 10.0 * k, 44.0 * k, 20.0 * k), Color(UiStyle.TEXT, a))
		UiStyle.hud_text(_ctl, "0", Vector2(x + 52.0 * k, r.position.y + 30.0 * k), font, Color(UiStyle.DANGER, a), HORIZONTAL_ALIGNMENT_LEFT, -1.0, UiStyle.head_font())

func _kick(sz: Vector2, k: float) -> void:
	var font := maxi(13, roundi(22.0 * k))
	var key := Keybinds.prompt(&"kick")
	var text := "KICK INTO WALL"
	var cap := maxf(28.0 * k, UiStyle.text_width(key, font) + 14.0 * k)
	var wide := UiStyle.text_width(text, font)
	var w := maxf(280.0 * k, cap + wide + (12.0 + 12.0 + 14.0 + 38.0 + 12.0) * k)
	var r := Rect2((sz.x - w) * 0.5, sz.y * 0.5 + 99.0 * k, w, 42.0 * k)
	_plate(r, k, 1.0)
	var x := r.position.x + 12.0 * k
	_key(key, Rect2(x, r.position.y + 7.0 * k, cap, 28.0 * k), font)
	x += cap + 12.0 * k
	UiStyle.hud_text(_ctl, text, Vector2(x, r.position.y + 29.0 * k), font, UiStyle.TEXT)
	Hud.icon(_ctl, _holder.current_def(), Rect2(r.end.x - 50.0 * k, r.position.y + 13.0 * k, 38.0 * k, 16.0 * k), UiStyle.ACCENT)

func _marker(sz: Vector2, k: float) -> void:
	var cam := _holder.rig.camera
	var place := _place()
	var local := cam.global_transform.affine_inverse() * place
	var at := cam.unproject_position(place) if local.z < -0.05 else Vector2.INF
	var def: WeaponDef = gun.get("weapon")
	var far := ceili(_player.global_position.distance_to(place))
	var title := String(def.display_name).to_upper() + ("   %d M" % far if far > 3 else "")
	var big := maxi(12, roundi(20.0 * k))
	var small := maxi(11, roundi(17.0 * k))
	var carried := ScarceAmmo.carries(_holder.states, def.id)
	var inside := at.is_finite() and Rect2(Vector2.ZERO, sz).grow(-32.0 * k).has_point(at)
	var action := "WALK OVER" if carried else "HOLD"
	if not inside:
		if absf(atan2(local.x, -local.z)) < deg_to_rad(170.0):      # right behind: keep the side, no jumping
			_side = signf(local.x) if local.x != 0.0 else _side
		action = "TURN RIGHT" if _side > 0.0 else "TURN LEFT"
	elif _hidden:
		action = "BEHIND WALL"
	var key := Keybinds.prompt(&"weapon_pickup") if action == "HOLD" else ""
	var right := maxf(UiStyle.text_width(title, big, UiStyle.head_font()), UiStyle.text_width(action, small) + (14.0 * k + UiStyle.text_width(key, small) + 8.0 * k if key != "" else 0.0))
	var size := Vector2(maxf(156.0 * k, 64.0 * k + right), 48.0 * k)
	var r := Rect2(Vector2.ZERO, size)
	var safe := Rect2(32.0 * k, 170.0 * k, sz.x - 64.0 * k, sz.y - 320.0 * k)
	var mid := sz * 0.5
	if inside:
		r.position = Vector2(at.x - size.x * 0.5, at.y - 18.0 * k - size.y)
		if r.grow(CLEAR * k).has_point(mid) or (absf(at.x - mid.x) < size.x * 0.5 + CLEAR * k and r.position.y < mid.y + CLEAR * k and r.end.y > mid.y - CLEAR * k):
			r.position.y = mid.y - CLEAR * k - size.y
		r.position = r.position.clamp(safe.position, safe.end - size)
		_stem(Vector2(at.x, r.end.y), at, mid, k)
	else:
		var ahead := absf(atan2(local.x, -local.z)) < deg_to_rad(cam.fov * 0.5 * sz.x / sz.y) and at.is_finite()
		if ahead:                                  # above or below the picture
			var low := local.y < 0.0
			r.position = Vector2(clampf(at.x - size.x * 0.5, safe.position.x, safe.end.x - size.x), safe.end.y - size.y if low else safe.position.y)
			action = "WALK OVER" if carried else "LOOK DOWN" if low else "LOOK UP"
			_arrow(Vector2(r.get_center().x, r.end.y + 10.0 * k if low else r.position.y - 10.0 * k), Vector2(0, 1 if low else -1), k)
		else:
			r.position = Vector2(safe.end.x - size.x - 18.0 * k if _side > 0.0 else safe.position.x + 18.0 * k, mid.y - size.y * 0.5)
			_arrow(Vector2(r.end.x + 10.0 * k if _side > 0.0 else r.position.x - 10.0 * k, mid.y), Vector2(_side, 0), k)
	_plate(r, k, 1.0)
	Hud.icon(_ctl, def, Rect2(r.position + Vector2(6.0, 14.0) * k, Vector2(42.0, 20.0) * k), UiStyle.TEXT)
	var x := r.position.x + 56.0 * k
	UiStyle.hud_text(_ctl, title, Vector2(x, r.position.y + 21.0 * k), big, UiStyle.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1.0, UiStyle.head_font())
	UiStyle.hud_text(_ctl, action, Vector2(x, r.position.y + 40.0 * k), small, UiStyle.ACCENT)
	if key != "":
		var from := x + UiStyle.text_width(action, small) + 8.0 * k
		_key(key, Rect2(from, r.position.y + 25.0 * k, UiStyle.text_width(key, small) + 12.0 * k, 19.0 * k), small)

## Line from the plate to the gun, dashed behind a wall, never through the crosshair.
func _stem(from: Vector2, to: Vector2, mid: Vector2, k: float) -> void:
	var y := from.y
	var step := 4.0 * k
	while y < to.y:
		var end := minf(y + step, to.y)
		var free := Vector2(from.x, (y + end) * 0.5).distance_to(mid) >= CLEAR * k
		if free and not (_hidden and int((y - from.y) / step) % 2 == 1):
			_ctl.draw_line(Vector2(from.x, y), Vector2(from.x, end), UiStyle.ACCENT, maxf(2.0, 3.0 * k))
		y = end
	if to.distance_to(mid) >= CLEAR * k:
		_ctl.draw_rect(Rect2(to - Vector2.ONE * 3.0 * k, Vector2.ONE * 6.0 * k), UiStyle.ACCENT)

func _arrow(at: Vector2, dir: Vector2, k: float) -> void:
	var side := dir.orthogonal() * 8.0 * k
	_ctl.draw_colored_polygon(PackedVector2Array([at + dir * 6.0 * k, at - dir * 6.0 * k + side, at - dir * 6.0 * k - side]), UiStyle.ACCENT)

func _plate(r: Rect2, k: float, a: float) -> void:
	var c := 6.0 * k
	_ctl.draw_colored_polygon(PackedVector2Array([r.position + Vector2(c, 0), Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y - c), Vector2(r.end.x - c, r.end.y),
			Vector2(r.position.x, r.end.y), Vector2(r.position.x, r.position.y + c)]), Color(UiStyle.INK, 0.92 * a))

func _key(text: String, r: Rect2, font: int) -> void:
	_ctl.draw_rect(r, UiStyle.ACCENT)
	_ctl.draw_string(UiStyle.head_font(), Vector2(r.position.x, r.get_center().y + font * 0.36), text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, font, UiStyle.INK)
