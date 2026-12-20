extends CanvasLayer
## Optional bonus goal per warehouse (10 kills or 500 skill points). It never blocks progress: the main route to the next
## hall is always open (window / breach / catwalk). Completing the goal opens the roller-door shortcut and pays an ammo
## cache; an explosion next to the door opens it too. The next scene receives only the run total and room index.
const KILLS := 10
const POINTS := 500
const DOOR := Vector3(25.0, 0.0, 0.0)
const CACHE_AT := [Vector3(28.0, 0.05, -1.0), Vector3(28.0, 0.05, 1.0)]
@onready var arena: EnemyArena = get_parent()
@onready var player: Player = arena.get_node("Player")
@onready var shutter: RollerDoor = arena.get_node("NavigationRegion3D/Shutter")
var kills := 0
var starting_points := 0
var unlocked := false      ## bonus goal complete
var _transition := false
var _dry := 0.0
var _caches := false
var _sign := Label3D.new()
var _hud := Control.new()
var _light := OmniLight3D.new()

func _ready() -> void:
	layer = 1
	starting_points = player.skillshots.total
	Events.killed.connect(_on_killed)
	_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hud)
	_hud.draw.connect(_draw)
	_sign.text = "BONUS ROUTE   /   SHUTTER"
	_sign.position = DOOR + Vector3(-0.2, 4.4, 0)
	_sign.rotation.y = -PI * 0.5
	_sign.pixel_size = 0.008
	_sign.font_size = 48
	_sign.modulate = UiStyle.ACCENT
	_sign.shaded = false
	arena.add_child(_sign)
	_light.position = DOOR + Vector3(-0.9, 3.6, 0)
	_light.omni_range = 5
	_light.light_color = UiStyle.ACCENT
	_light.light_energy = 1.4
	arena.add_child(_light)
	shutter.opened.connect(_on_door_opened)

func _on_killed(target: Node, info: Dictionary) -> void:
	if unlocked or not target is Rifleman or target.get_parent() != arena or info.get("source") == "enemy":
		return
	if not target.is_dead() or target.has_meta(&"counted"):
		return
	target.set_meta(&"counted", true)
	kills += 1
	_hud.queue_redraw()
	var complete := kills >= KILLS if arena.room_number % 2 else player.skillshots.total - starting_points >= POINTS
	if complete:
		unlocked = true
		shutter.open("goal")

func _on_door_opened() -> void:
	_sign.text = "BONUS ROUTE   /   OPEN"
	_sign.modulate = Color("7de0be")
	_light.light_color = _sign.modulate
	_light.position.x = DOOR.x + 1.2
	_light.omni_range = 8.0
	if _caches:
		return
	_caches = true
	for at in CACHE_AT:
		var cache := AmmoDrop.new()
		cache.lifetime = 600.0
		arena.add_child(cache)
		cache.global_position = at

func _physics_process(dt: float) -> void:
	if _transition or not player.health.damageable.alive:
		return
	if not unlocked:
		_dry = _dry + dt if player.weapon_holder.total_ammo() == 0 else 0.0
		if _dry >= 3.0:
			_dry = 0.0
			player.weapon_holder.add_ammo(1.0)
	_hud.queue_redraw()
	if in_exit(player.global_position):
		_transition = true
		_advance.call_deferred()

## True inside the main route trigger, or inside the roller-door tunnel once the door is open.
func in_exit(p: Vector3) -> bool:
	return arena.exit_zone.has_point(p) or (shutter.is_open and shutter.collision_layer == 0 and arena.bonus_zone.has_point(p))

func _advance() -> void:
	if not is_inside_tree() or not player.health.damageable.alive:
		return
	var tree := get_tree()
	tree.set_meta(&"next_arena", {"room": arena.room_number + 1, "points": player.skillshots.total})
	if preload("res://game/ui/shift_loading.gd").go(tree, tree.current_scene.scene_file_path) != OK:
		tree.remove_meta(&"next_arena")
		_transition = false
		push_error("Could not load the next warehouse")

func _draw() -> void:
	var gs := get_node_or_null("/root/GameSettings")
	var k := clampf(_hud.size.y / 1080.0, 0.6, 3.0) * (float(gs.get_value(&"hud_scale")) if gs != null else 1.0)
	var point_room := arena.room_number % 2 == 0
	var current := player.skillshots.total - starting_points if point_room else kills
	var limit := POINTS if point_room else KILLS
	var good := Color("7de0be")
	var target: Vector3 = arena.main_exit.get("point", DOOR)
	var delta := target - player.global_position
	var local := player.camera_rig.global_basis.inverse() * delta
	var angle := atan2(local.x, -local.z)   # 0 = straight ahead, positive = to the right
	var kind := str(arena.main_exit.get("kind", "exit")).to_upper()
	var o := Vector2(48.0, 56.0) * k
	var w := 380.0 * k
	var h := 124.0 * k
	var pad := 18.0 * k
	UiStyle.hud_plate(_hud, Rect2(o, Vector2(w, h)), k, 1.0, UiStyle.ACCENT)
	UiStyle.hud_text(_hud, "HALL %02d" % arena.room_number, o + Vector2(pad, 26.0 * k), int(16.0 * k), UiStyle.ACCENT)
	UiStyle.hud_text(_hud, "REACH THE EXIT", o + Vector2(pad, 58.0 * k), int(30.0 * k), UiStyle.TEXT)
	UiStyle.hud_text(_hud, "via %s" % kind, o + Vector2(pad, 80.0 * k), int(17.0 * k), UiStyle.TEXT_DIM)
	# direction arrow + distance, right side
	var ac := o + Vector2(w - pad - 96.0 * k, 50.0 * k)
	var s := 17.0 * k
	var pts := PackedVector2Array()
	for p in [Vector2(0, -1.0), Vector2(0.75, 0.85), Vector2(0, 0.4), Vector2(-0.75, 0.85)]:
		pts.append(ac + (p * s).rotated(angle))
	_hud.draw_colored_polygon(pts, UiStyle.ACCENT)
	UiStyle.hud_text(_hud, "%d m" % ceili(delta.length()), o + Vector2(w - pad - 62.0 * k, 58.0 * k), int(26.0 * k), UiStyle.TEXT)
	# optional bonus goal
	_hud.draw_rect(Rect2(o + Vector2(pad, 92.0 * k), Vector2(w - 2.0 * pad, maxf(1.0, k))), Color(1, 1, 1, 0.08))
	var text := "BONUS  %s  %d / %d" % ["POINTS" if point_room else "KILLS", mini(current, limit), limit]
	var accent := UiStyle.ACCENT
	if unlocked:
		text = "BONUS DONE  -  SHORTCUT OPEN"
		accent = good
	UiStyle.hud_text(_hud, text, o + Vector2(pad, 112.0 * k), int(16.0 * k), accent)
	if not unlocked:
		UiStyle.hud_text(_hud, "opens shortcut + ammo", o + Vector2(pad, 112.0 * k), int(15.0 * k), UiStyle.TEXT_DIM, HORIZONTAL_ALIGNMENT_RIGHT, w - 2.0 * pad)
	var frac := 1.0 if unlocked else clampf(float(current) / limit, 0.0, 1.0)
	_hud.draw_rect(Rect2(o + Vector2(pad, h - 6.0 * k), Vector2((w - 2.0 * pad) * frac, 3.0 * k)), accent)
