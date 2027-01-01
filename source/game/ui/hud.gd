class_name Hud
extends CanvasLayer
## Minimal HUD: crosshair + hitmarker (settings-driven), health bar bottom-left, weapon + ammo bottom-right.
## Everything is drawn procedurally (no textures). Sizes scale with viewport height (1080 = 1.0).

const ZombieOverlay := preload("res://game/ui/survival_hud.gd")
const Juice := preload("res://game/fx/juice.gd")
const Kiln := preload("res://game/weapons/kiln_arsenal.gd")
const HM_DURATION := 0.28
const LOW_HP := 0.3
const VITAL_HISTORY := 2.4

var _cross: Control
var _panel: Control
var _hm_time := 0.0     ## remaining hitmarker display time
var _hm_kind := 0       ## 0 none, 1 body, 2 head, 3 kill

var hp := 100.0          ## target values (latest event)
var hp_max := 100.0
var hp_shown := 100.0    ## smoothed values used for drawing
var hp_ghost := 100.0    ## trailing damage chunk
var _ghost_hold := 0.0
var _hp_events: Array[Vector2] = [] # seconds and signed change as a fraction of max health
var _t := 0.0
var mag := -1
var reserve := -1
var _weapon_label_time := 0.0
var _punch := 0.0        ## ammo number pop after a change
var _weapon: Resource    ## current WeaponDef (or any Resource with display_name / id)
var _other: Resource     ## weapon in the other slot (shown faintly)
var _training: Node          ## TrainingRange in the scene (group "training_range"), null elsewhere
var _tr_stats := {}
var _tr_search := 0.0
var _holder: WeaponHolder
var _locomotion: Locomotion
var _pickup: WeaponDef
var _pickup_text := ""
var _pickup_rounds := -1
var _pickup_pad := false
var _heal := 0.0         ## health of the last medkit, shown for a moment
var _heal_t := 9.0
var survival: Control
var only_weapon := false: ## the perk choice covers the lower left corner
	set(value):
		only_weapon = value
		_panel.queue_redraw()

func _ready() -> void:
	layer = 1
	_cross = _full_control()
	_cross.draw.connect(_draw_cross)
	_panel = _full_control()
	_panel.draw.connect(_draw_panel)
	if get_tree().get_meta(&"oms_survival", false) and get_parent().get_parent() is EnemyArena:
		survival = ZombieOverlay.new()
		survival.name = "SurvivalHud"
		add_child(survival)
	Events.ammo_changed.connect(_on_ammo)
	Events.hit.connect(_on_hit)
	Events.health_changed.connect(_on_health)
	Events.weapon_changed.connect(_on_weapon)
	Events.loadout_changed.connect(func(active: Resource, other: Resource) -> void:
		if _weapon != null and active != _weapon:
			_weapon_label_time = 2.4
		_weapon = active
		_other = other)
	GameSettings.changed.connect(func(key: StringName) -> void:
		if String(key).begins_with("crosshair_") or String(key).begins_with("hitmarker") or key == &"hud_scale":
			_cross.queue_redraw())

func _full_control() -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	return c

func _on_health(cur: float, mx: float) -> void:
	if hp <= 0.0 or not is_equal_approx(mx, hp_max):
		_hp_events.clear()
	elif not is_equal_approx(cur, hp) and GameSettings.get_value(&"flash_reduction") != true:
		var change := (cur - hp) / maxf(mx, 1.0)
		if not _hp_events.is_empty() and _t - _hp_events.back().x < 0.12:
			change += _hp_events.pop_back().y
		_hp_events.append(Vector2(_t, change))
	if cur < hp:
		_ghost_hold = 0.45
	elif cur - hp >= Juice.HEAL_FROM and hp > 0.0 and is_equal_approx(mx, hp_max) and Juice.on(&"pickup"):
		_heal = cur - hp + (_heal if _heal_t < 0.2 else 0.0)
		_heal_t = 0.0
	hp = cur
	hp_max = maxf(mx, 1.0)

func _on_weapon(def: Resource) -> void:
	if _weapon == null and _weapon_id(def) == "pistol":
		_weapon_label_time = 3.0
	if _weapon != null and def != _weapon:
		_weapon_label_time = 2.4
		_other = _weapon
	if def is WeaponDef and Kiln.about(def.id) != "" and def != _weapon:
		_weapon_label_time = 5.0      # its sentence has to be read
	_weapon = def
	_punch = 0.0 if GameSettings.get_value(&"flash_reduction") else 1.0

func _on_ammo(m: int, r: int) -> void:
	if m != mag:
		_punch = 0.0 if GameSettings.get_value(&"flash_reduction") else 1.0
	mag = m
	reserve = r

## Hitmarker for the player's own shots only: body = small white X, head = bigger orange X. A kill belongs to fx/kill_mark.gd.
func _on_hit(target: Node, info: Dictionary) -> void:
	if not info.get("player_shot", false) or not NetShare.mine(info):
		return
	if info.get("kiln_secondary", false) and not info.get("lethal", false):
		return            # current that jumps on and burning are no hits of his aim
	if info.get("lethal", false) and Juice.on(&"kill") and Juice.living(target):
		_hm_time = 0.0
		_cross.queue_redraw()
		return
	if info.get("lethal", false) and not Juice.on(&"kill"):
		_hm_kind = 3
	elif info.get("zone", WeaponDef.Zone.BODY) == WeaponDef.Zone.HEAD:
		_hm_kind = 2
	else:
		_hm_kind = 1
	_hm_time = HM_DURATION * (1.5 if _hm_kind == 3 else 1.0)
	_cross.queue_redraw()

func _process(dt: float) -> void:
	_t += dt
	_heal_t += dt
	_weapon_label_time = maxf(0.0, _weapon_label_time - dt)
	while not _hp_events.is_empty() and _t - _hp_events.front().x >= VITAL_HISTORY:
		_hp_events.pop_front()
	_poll_training(dt)
	_poll_pickup()
	if _hm_time > 0.0:
		_hm_time = maxf(0.0, _hm_time - dt)
		_cross.queue_redraw()
	# exponential smoothing, frame-rate independent
	hp_shown = lerpf(hp, hp_shown, exp(-12.0 * dt))
	if absf(hp_shown - hp) < 0.05:
		hp_shown = hp
	_ghost_hold = maxf(0.0, _ghost_hold - dt)
	if hp_ghost < hp_shown:
		hp_ghost = hp_shown
	elif _ghost_hold <= 0.0:
		hp_ghost = lerpf(hp_shown, hp_ghost, exp(-3.5 * dt))
		if hp_ghost - hp_shown < 0.05:
			hp_ghost = hp_shown
	_redraw_left -= dt
	if _panel_moves() or _redraw_left <= 0.0 or _punch > 0.0:
		_redraw_left = REDRAW_GAP
		_panel.queue_redraw()
	_punch = maxf(0.0, _punch - dt * 6.0)

const REDRAW_GAP := 0.2
var _redraw_left := 0.0
var _drawn := []

## Text and icons are only drawn again while something on the panel changes. A slow refresh covers rare changes such as a
## new key binding or HUD size.
func _panel_moves() -> bool:
	if hp_shown != hp or hp_ghost != hp_shown or _heal_t < Juice.HEAL_END or _took() < 0.7 or _weapon_label_time > 0.0 or not _hp_events.is_empty() or _training != null \
			or (hp > 0.0 and hp <= hp_max * LOW_HP) or (is_instance_valid(_locomotion) and _locomotion.roll_cooldown > 0.0):
		_drawn = []
		return true
	var now := [hp, hp_max, mag, reserve, _weapon, _other, _pickup, _pickup_text, survival != null and survival.has_prompt(), _panel.size, _other_dry()]
	if now == _drawn:
		return false
	_drawn = now
	return true

# ---------- panel (health + weapon) ----------
func _ui_scale() -> float:
	return clampf(_panel.size.y / 1080.0, 0.6, 3.0) * float(GameSettings.get_value(&"hud_scale"))

## Layout bounds only. Health and weapon glyphs sit directly on the scene.
static func left_plate(sz: Vector2, k: float) -> Rect2:
	var extent := Vector2(248, 66) * k
	return Rect2(Vector2(48.0 * k, sz.y - 48.0 * k - extent.y), extent)

static func grenade_center(sz: Vector2, k: float) -> Vector2:
	return left_plate(sz, k).position + Vector2(13.0 * k, 18.0 * k)

static func right_plate(sz: Vector2, k: float) -> Rect2:
	var extent := Vector2(246, 66) * k
	return Rect2(sz - Vector2.ONE * (48.0 * k) - extent, extent)

func _draw_panel() -> void:
	var k := _ui_scale()
	var sz := _panel.size
	if not only_weapon:
		_draw_health(left_plate(sz, k), k)
	_draw_weapon(right_plate(sz, k), k)
	if _training != null:
		_draw_training(sz, k)

	if _pickup != null and (survival == null or not survival.has_prompt()):
		var font_size := maxi(13, roundi(19 * k))
		font_size = mini(font_size, floori(font_size * (sz.x * 0.62 - 32.0 * k) / maxf(UiStyle.text_width(_pickup_text, font_size), 1.0)))
		var width := UiStyle.text_width(_pickup_text, font_size) + 32.0 * k
		var r := Rect2((sz.x - width) * 0.5, sz.y * 0.63, width, font_size + 16 * k)
		UiStyle.hud_plate(_panel, r, k, 1.0, UiStyle.ACCENT)
		if _pickup_rounds >= 0 and is_instance_valid(_holder) and _holder.swap_hold > 0.0:
			var part := clampf(_holder.swap_hold / WeaponHolder.ScarceAmmo.SWAP_HOLD, 0.0, 1.0)
			_panel.draw_rect(Rect2(r.position, Vector2(r.size.x * part, r.size.y)), Color(UiStyle.ACCENT, 0.35))
		UiStyle.hud_text(_panel, _pickup_text, r.position + Vector2(0, 8 * k + font_size * 0.85),
			font_size, UiStyle.TEXT, HORIZONTAL_ALIGNMENT_CENTER, width)

func _poll_pickup() -> void:
	if get_tree().paused or hp <= 0.0:
		_pickup = null
		return
	if not is_instance_valid(_holder):
		var player := get_tree().get_first_node_in_group(&"player")
		_holder = player.get("weapon_holder") as WeaponHolder if player != null else null
		_locomotion = player.get("locomotion") as Locomotion if player != null else null
	var next := _holder.pickup_candidate() if _holder != null else null
	var rounds := _holder.pickup_rounds() if next != null else -1
	if next == _pickup and _pickup_pad == ToggleState.using_pad and rounds == _pickup_rounds:
		return
	_pickup_rounds = rounds
	_pickup_pad = ToggleState.using_pad
	_pickup = next
	if _pickup == null:
		return
	var binding := Keybinds.prompt(&"weapon_pickup")
	_pickup_text = "[%s]   Swap for %s" % [binding, _pickup.display_name] if rounds < 0 \
			else "Hold [%s]   %s   %d rounds" % [binding, _pickup.display_name, rounds]

## Slanted cells echo the loading-bay markings. The last cell can be partially filled.
func _cell(at: Vector2, width: float, height: float, skew: float, col: Color) -> void:
	if width < 0.1:
		return
	var edge := Vector2(width, 0.0)
	var up := Vector2(skew, -height)
	_panel.draw_colored_polygon(PackedVector2Array([at, at + edge, at + up + edge, at + up]), col)

func _draw_health(p: Rect2, k: float) -> void:
	UiStyle.hud_shadow(_panel, Rect2(p.position - Vector2(70, 30) * k, Vector2(374, 148) * k))
	var frac := clampf(hp_shown / hp_max, 0.0, 1.0)
	var ghost := clampf(hp_ghost / hp_max, 0.0, 1.0)
	var critical := frac <= LOW_HP and hp > 0.0
	var pulse := 0.0
	if critical and GameSettings.get_value(&"flash_reduction") != true:
		pulse = 0.5 + 0.5 * sin(_t * 6.0)
	var tone := UiStyle.VITAL.lerp(UiStyle.TEXT, 0.48)
	if frac < 0.55:
		tone = UiStyle.ACCENT.lerp(UiStyle.TEXT, 0.2)
	if critical:
		tone = UiStyle.DANGER.lerp(UiStyle.TEXT, pulse * 0.25)
	var base := Vector2(p.position.x, p.end.y - 5.0 * k)
	var border := maxf(1.0, k)
	for i in 10:
		var step := Vector2(16.0 * i, 0.0) * k
		var h := (16.0 if i == 4 or i == 9 else 13.0) * k
		var span := 13.0 * k
		var skew := h * 0.27
		var fill := clampf(frac * 10.0 - i, 0.0, 1.0)
		var trail := clampf(ghost * 10.0 - i, 0.0, 1.0)
		_cell(base + step + Vector2(-border, border), span + 2.0 * border, h + 2.0 * border, skew, Color(UiStyle.INK, 0.85))
		_cell(base + step, span, h, skew, Color(UiStyle.TEXT, 0.19))
		if trail > fill:
			_cell(base + step, span * trail, h, skew, Color(UiStyle.ACCENT, 0.62))
		_cell(base + step, span * fill, h, skew, tone)
	var digits := str(ceili(hp_shown))
	var fs := maxi(17, roundi(32.0 * k))
	var anchor := base + Vector2(174, 4) * k
	UiStyle.hud_text(_panel, digits, anchor, fs, tone if critical else UiStyle.TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1.0, UiStyle.head_font())
	anchor.x += UiStyle.text_width(digits, fs, UiStyle.head_font()) + 6.0 * k
	UiStyle.hud_text(_panel, "HP", anchor, maxi(10, roundi(15.0 * k)), UiStyle.TEXT_DIM)
	var grenade := grenade_center(_panel.size, k)
	if hp > 0.0 and is_instance_valid(_locomotion):
		var roll := grenade if HudFeedback.no_grenade(get_tree()) else grenade + Vector2(86.0 * k, 0.0)
		UiStyle.ability(_panel, roll, k, &"combat_roll", _locomotion.roll_cooldown, Locomotion.ROLL_COOLDOWN)
	if _heal_t < Juice.HEAL_END:
		var still: bool = GameSettings.get_value(&"flash_reduction") == true
		var a := 1.0 - clampf((_heal_t - Juice.HEAL_HOLD) / (Juice.HEAL_END - Juice.HEAL_HOLD), 0.0, 1.0)
		if not still and _heal_t < 0.22:                  # a bright edge where the bar grows
			var x := 160.0 * k * frac
			_cell(base + Vector2(x, 0.0), 3.0 * k, 16.0 * k, 4.3 * k, Color(Color.WHITE, 1.0 - _heal_t / 0.22))
		UiStyle.hud_text(_panel, "+%d HP" % roundi(_heal), Vector2(base.x + 174.0 * k, grenade.y + 6.0 * k + _rise(_heal_t, k)), maxi(12, roundi(20.0 * k)), Color(UiStyle.VITAL, a), HORIZONTAL_ALIGNMENT_LEFT, -1.0, UiStyle.head_font())
	elif critical:
		UiStyle.hud_text(_panel, "CRITICAL", Vector2(base.x + 174.0 * k, grenade.y + 6.0 * k), maxi(10, roundi(16.0 * k)), tone)
	elif not _hp_events.is_empty() and GameSettings.get_value(&"flash_reduction") != true:
		_draw_vitals(Vector2(base.x + 174.0 * k, grenade.y), k, tone)

## The pulse trace appears only when actual damage or healing was recorded.
func _draw_vitals(start: Vector2, k: float, color: Color) -> void:
	var width := 64.0 * k
	var right := start.x + width
	var line := PackedVector2Array([start])
	for sample in _hp_events:
		var x := right - width * (_t - sample.x) / VITAL_HISTORY
		var span := minf(2.4 * k, minf(x - line[-1].x, right - x))
		if span <= 0.0:
			continue
		var height := 9.0 * k * clampf(sample.y * 5.0, -1.0, 1.0)
		line.append(Vector2(x - span, start.y))
		line.append(Vector2(x, start.y - height))
		line.append(Vector2(x + span, start.y + height * 0.45))
	line.append(Vector2(right, start.y))
	_panel.draw_polyline(line, Color(UiStyle.INK, 0.65), maxf(3.0, 4.0 * k), true)
	_panel.draw_polyline(line, color, maxf(1.5, 2.0 * k), true)

func _draw_weapon(p: Rect2, k: float) -> void:
	var weapon: Resource = _weapon
	var zombie := survival != null and weapon != null
	var capacity := int(weapon.get("mag_size")) if weapon != null and weapon.get("mag_size") != null else 0
	if zombie and is_instance_valid(_holder) and not _holder.states.is_empty() and _holder.current_def() == weapon:
		capacity = _holder.state().mag_cap()
	var right := p.end.x
	var low := mag >= 0 and mag <= 2
	var col := UiStyle.TEXT
	if low:
		col = UiStyle.DANGER if mag == 0 else UiStyle.ACCENT
	var two := is_instance_valid(_holder) and _holder.two_guns_only()
	if two and _holder.all_dry():
		_draw_both_empty(p, k)
		return
	var empty := two and mag == 0 and reserve == 0
	var base_y := p.end.y - 10.0 * k
	var big := maxi(21, roundi(40.0 * k * (1.0 + 0.08 * _punch)))
	var small := maxi(11, roundi(21.0 * k))
	var endless := reserve >= WeaponHolder.ENDLESS
	var reserve_text := "/ " + ("∞" if endless else (str(reserve) if reserve >= 0 else "--"))
	var mag_text := str(mag) if mag >= 0 else "--"
	var reserve_x := right - UiStyle.text_width(reserve_text, small)
	var mag_x := reserve_x - 8.0 * k - UiStyle.text_width(mag_text, big, UiStyle.head_font())
	var icon_x := mag_x - 72.0 * k
	var other_x := icon_x - 60.0 * k
	var width := right - other_x
	UiStyle.hud_shadow(_panel, Rect2(other_x - 54.0 * k, p.position.y - 28.0 * k, width + 108.0 * k, 138.0 * k))
	var fresh := clampf(1.0 - _took() / Juice.TAKE_TINT, 0.0, 1.0) if Juice.on(&"pickup") else 0.0
	UiStyle.hud_text(_panel, reserve_text, Vector2(reserve_x, base_y), small, col if empty else UiStyle.TEXT_DIM.lerp(UiStyle.ACCENT, fresh))
	UiStyle.hud_text(_panel, mag_text, Vector2(mag_x, base_y), big, col, HORIZONTAL_ALIGNMENT_LEFT, -1.0, UiStyle.head_font())
	if _other != null:
		_draw_icon(_other, Rect2(Vector2(other_x, base_y - 19.0 * k), Vector2(36.0, 16.0) * k), UiStyle.TEXT if empty else Color(UiStyle.TEXT_DIM, 0.78))
		if _other_dry():
			UiStyle.hud_text(_panel, "0", Vector2(other_x - 8.0 * k - UiStyle.text_width("0", small), base_y), small, UiStyle.DANGER)
		var split := Vector2(icon_x - 14.0 * k, base_y - 2.0 * k)
		_panel.draw_line(split, split + Vector2(5, -21) * k, Color(UiStyle.TEXT, 0.53), maxf(1.0, 1.6 * k), true)
	if weapon != null:
		_draw_icon(weapon, Rect2(Vector2(icon_x, base_y - 25.0 * k), Vector2(58.0, 25.0) * k), UiStyle.TEXT)
	# Names appear briefly after switching. A reload warning takes priority.
	var label_size := maxi(11, roundi(17.0 * k))
	var row := Vector2(p.position.x, p.end.y - 47.0 * k)
	if zombie:
		# Current tier is persistent. Low ammo warnings have their own baseline.
		var grade := ZombieOverlay.weapon_title(weapon)
		var tint := UiStyle.ACCENT if int(weapon.get_meta(&"kiln_tier", 0)) > 0 else UiStyle.TEXT
		var text_size := mini(label_size, floori(label_size * p.size.x / maxf(UiStyle.text_width(grade, label_size), 1.0)))
		UiStyle.hud_text(_panel, grade, row, maxi(8, text_size), tint, HORIZONTAL_ALIGNMENT_RIGHT, p.size.x)
		row.y -= maxf(23.0 * k, label_size * 1.35)
	var about := Kiln.about(StringName(_weapon_id(weapon)), clampi(int(weapon.get_meta(&"kiln_tier", 0)), 0, 2)) if _weapon_label_time > 0.0 else ""
	if about != "":
		var wide := UiStyle.text_width(about, label_size) + 8.0
		UiStyle.hud_text(_panel, about, Vector2(p.end.x - wide, row.y - 25.0 * k), label_size, Color(UiStyle.ACCENT, minf(1.0, _weapon_label_time * 3.0)), HORIZONTAL_ALIGNMENT_RIGHT, wide)
	if low:
		var message := "RELOAD  [%s]" % Keybinds.prompt(&"reload")
		if reserve == 0:
			message = "NO RESERVE" if mag > 0 else ("EMPTY" if empty else "NO AMMO")
		var fs := mini(label_size, floori(label_size * p.size.x / maxf(UiStyle.text_width(message, label_size), 1.0)))
		UiStyle.hud_text(_panel, message, row, maxi(8, fs), col, HORIZONTAL_ALIGNMENT_RIGHT, p.size.x)
	elif zombie and reserve >= 0 and mag + reserve <= ceili(1.5 * capacity):
		var message := "LOW AMMO"
		var fs := mini(label_size, floori(label_size * p.size.x / maxf(UiStyle.text_width(message, label_size), 1.0)))
		UiStyle.hud_text(_panel, message, row, maxi(9, fs), UiStyle.ACCENT, HORIZONTAL_ALIGNMENT_RIGHT, p.size.x)
	elif not zombie and is_instance_valid(_holder) and Time.get_ticks_msec() - int(_holder.last_take.get("at", -9999)) < 1400:
		var got := "+%d %s" % [_holder.last_take.rounds, String(_holder.last_take.id).to_upper()]
		if Juice.on(&"pickup"):
			row.y += _rise(_took(), k)
		UiStyle.hud_text(_panel, got, row, label_size, UiStyle.ACCENT, HORIZONTAL_ALIGNMENT_RIGHT, p.size.x)
	elif not zombie and _weapon_label_time > 0.0:
		var alpha := minf(1.0, _weapon_label_time * 3.0)
		var title := _weapon_name(weapon)
		if _other != null:
			title = _weapon_name(_other) + "   /   " + title
		var fs := mini(label_size, floori(label_size * p.size.x / maxf(UiStyle.text_width(title, label_size), 1.0)))
		UiStyle.hud_text(_panel, title, row, maxi(8, fs), Color(UiStyle.TEXT, alpha), HORIZONTAL_ALIGNMENT_RIGHT, p.size.x)
	if capacity > 0 and mag >= 0:
		var track := Rect2(icon_x, p.end.y - 3.0 * k, right - icon_x, maxf(2.0, 3.0 * k))
		_panel.draw_rect(track.grow(maxf(1.0, k)), Color(UiStyle.INK, 0.75))
		UiStyle.segments(_panel, track, capacity if capacity <= 12 else 1, float(mag) / capacity, col)

## Push: the gun in the other slot has nothing left.
func _other_dry() -> bool:
	return is_instance_valid(_holder) and _holder.two_guns_only() and _holder.states.size() == 2 \
			and WeaponHolder.ScarceAmmo.dry(_holder.states[1 - _holder.current])

## Push, nothing left at all: both guns side by side, each with its zero. ui/empty_guns.gd shows the way out.
func _draw_both_empty(p: Rect2, k: float) -> void:
	var big := maxi(21, roundi(40.0 * k))
	var zero := UiStyle.text_width("0", big, UiStyle.head_font())
	var group := 64.0 * k + 8.0 * k + zero
	var x := p.end.x - 2.0 * group - 20.0 * k
	var base_y := p.end.y - 10.0 * k
	UiStyle.hud_shadow(_panel, Rect2(x - 54.0 * k, p.position.y - 28.0 * k, p.end.x - x + 108.0 * k, 138.0 * k))
	for s in _holder.states:
		icon(_panel, s.def, Rect2(Vector2(x, base_y - 27.0 * k), Vector2(64.0, 26.0) * k), UiStyle.TEXT)
		UiStyle.hud_text(_panel, "0", Vector2(x + 72.0 * k, base_y), big, UiStyle.DANGER, HORIZONTAL_ALIGNMENT_LEFT, -1.0, UiStyle.head_font())
		x += group + 20.0 * k
	UiStyle.hud_text(_panel, "BOTH EMPTY", Vector2(p.position.x, p.end.y - 47.0 * k), maxi(11, roundi(17.0 * k)), UiStyle.DANGER, HORIZONTAL_ALIGNMENT_RIGHT, p.size.x)
## Seconds since rounds were picked up by walking over them.
func _took() -> float:
	return (Time.get_ticks_msec() - int(_holder.last_take.get("at", -9999))) * 0.001 if is_instance_valid(_holder) else 99.0

## New words come up from below into their place.
func _rise(age: float, k: float) -> float:
	return 0.0 if GameSettings.get_value(&"flash_reduction") == true else Juice.TAKE_RISE * k * Juice.motion() * (1.0 - Juice.out(age / Juice.TAKE_TIME))

func _weapon_name(def: Resource) -> String:
	if def == null:
		return "-"
	var n: Variant = def.get("display_name")
	return String(n).to_upper() if n != null else "WEAPON"

static func _weapon_id(def: Resource) -> String:
	if def == null:
		return ""
	var i: Variant = def.get("id")
	if i != null and String(i) != "":
		return String(i).to_lower()
	var n: Variant = def.get("display_name")
	return String(n).to_lower() if n != null else ""

## Procedural silhouettes in a unit box (x right, y down), facing right. Unknown ids get a generic carbine shape.
const ICONS := {
	"pistol": [
		[Vector2(0.13, 0.09), Vector2(0.92, 0.09), Vector2(0.92, 0.32), Vector2(0.08, 0.32)],
		[Vector2(0.13, 0.31), Vector2(0.77, 0.31), Vector2(0.74, 0.43), Vector2(0.14, 0.43)],
		[Vector2(0.20, 0.39), Vector2(0.40, 0.39), Vector2(0.29, 0.96), Vector2(0.09, 0.96)],
		[Vector2(0.37, 0.41), Vector2(0.56, 0.41), Vector2(0.51, 0.60), Vector2(0.35, 0.60)],
		[Vector2(0.83, 0.02), Vector2(0.89, 0.02), Vector2(0.89, 0.12), Vector2(0.83, 0.12)],
	],
	"revolver": [
		[Vector2(0.40, 0.10), Vector2(1.00, 0.10), Vector2(1.00, 0.28), Vector2(0.40, 0.28)],                      # barrel
		[Vector2(0.14, 0.04), Vector2(0.50, 0.04), Vector2(0.50, 0.46), Vector2(0.24, 0.46), Vector2(0.14, 0.32)], # frame + cylinder
		[Vector2(0.12, 0.30), Vector2(0.30, 0.42), Vector2(0.24, 0.98), Vector2(0.04, 0.90)],                      # grip
		[Vector2(0.14, 0.04), Vector2(0.06, 0.00), Vector2(0.08, 0.14), Vector2(0.16, 0.16)],                      # hammer
		[Vector2(0.32, 0.42), Vector2(0.50, 0.42), Vector2(0.46, 0.56), Vector2(0.34, 0.56)],                      # trigger guard
	],
	"pump": [
		[Vector2(0.34, 0.12), Vector2(1.00, 0.12), Vector2(1.00, 0.22), Vector2(0.34, 0.22)],                      # barrel
		[Vector2(0.34, 0.25), Vector2(0.92, 0.25), Vector2(0.92, 0.31), Vector2(0.34, 0.31)],                      # magazine tube
		[Vector2(0.50, 0.33), Vector2(0.74, 0.33), Vector2(0.74, 0.46), Vector2(0.50, 0.46)],                      # forend
		[Vector2(0.18, 0.10), Vector2(0.38, 0.10), Vector2(0.38, 0.42), Vector2(0.18, 0.42)],                      # receiver
		[Vector2(0.00, 0.14), Vector2(0.20, 0.14), Vector2(0.20, 0.50), Vector2(0.06, 0.62)],                      # stock
		[Vector2(0.24, 0.42), Vector2(0.34, 0.42), Vector2(0.32, 0.66), Vector2(0.26, 0.66)],                      # grip
	],
	"dmr": [
		[Vector2(0, 0.26), Vector2(0.28, 0.25), Vector2(0.28, 0.42), Vector2(0, 0.63)],
		[Vector2(0.25, 0.22), Vector2(0.71, 0.22), Vector2(0.71, 0.39), Vector2(0.25, 0.44)],
		[Vector2(0.7, 0.25), Vector2(1, 0.25), Vector2(1, 0.32), Vector2(0.7, 0.32)],
		[Vector2(0.30, 0.03), Vector2(0.55, 0.03), Vector2(0.55, 0.15), Vector2(0.30, 0.15)],
		[Vector2(0.36, 0.15), Vector2(0.47, 0.15), Vector2(0.47, 0.22), Vector2(0.36, 0.22)],
		[Vector2(0.32, 0.42), Vector2(0.40, 0.42), Vector2(0.36, 0.73), Vector2(0.28, 0.73)],
		[Vector2(0.46, 0.4), Vector2(0.56, 0.4), Vector2(0.57, 0.61), Vector2(0.47, 0.61)],
	],
	"lmg": [
		[Vector2(0, 0.25), Vector2(0.26, 0.18), Vector2(0.26, 0.41), Vector2(0, 0.59)],
		[Vector2(0.22, 0.1), Vector2(0.65, 0.1), Vector2(0.65, 0.46), Vector2(0.22, 0.46)],
		[Vector2(0.65, 0.18), Vector2(0.89, 0.18), Vector2(0.89, 0.39), Vector2(0.65, 0.39)],
		[Vector2(0.88, 0.2), Vector2(1, 0.2), Vector2(1, 0.32), Vector2(0.88, 0.32)],
		[Vector2(0.4, 0.45), Vector2(0.62, 0.45), Vector2(0.62, 0.92), Vector2(0.40, 0.92)],
		[Vector2(0.25, 0.45), Vector2(0.33, 0.45), Vector2(0.29, 0.83), Vector2(0.21, 0.83)],
	],
	"carbine": [
		[Vector2(0, 0.24), Vector2(0.27, 0.18), Vector2(0.27, 0.36), Vector2(0, 0.53)],
		[Vector2(0.24, 0.12), Vector2(0.83, 0.12), Vector2(0.83, 0.39), Vector2(0.24, 0.39)],
		[Vector2(0.83, 0.19), Vector2(1, 0.19), Vector2(1, 0.31), Vector2(0.83, 0.31)],
		[Vector2(0.51, 0.39), Vector2(0.64, 0.39), Vector2(0.69, 0.82), Vector2(0.57, 0.86)],
		[Vector2(0.31, 0.39), Vector2(0.41, 0.39), Vector2(0.35, 0.76), Vector2(0.25, 0.76)],
	],
	"ar": [
		[Vector2(0.52, 0.14), Vector2(1.00, 0.14), Vector2(1.00, 0.22), Vector2(0.52, 0.22)],                      # barrel
		[Vector2(0.30, 0.10), Vector2(0.56, 0.10), Vector2(0.56, 0.34), Vector2(0.30, 0.34)],                      # receiver
		[Vector2(0.00, 0.12), Vector2(0.32, 0.14), Vector2(0.32, 0.38), Vector2(0.06, 0.50)],                      # stock
		[Vector2(0.38, 0.34), Vector2(0.50, 0.34), Vector2(0.46, 0.80), Vector2(0.34, 0.80)],                      # magazine
		[Vector2(0.54, 0.34), Vector2(0.62, 0.34), Vector2(0.60, 0.62), Vector2(0.54, 0.62)],                      # grip
		[Vector2(0.34, 0.04), Vector2(0.50, 0.04), Vector2(0.50, 0.10), Vector2(0.34, 0.10)],                      # sight
	],
	"smg": [
		[Vector2(0.56, 0.16), Vector2(1.00, 0.16), Vector2(1.00, 0.24), Vector2(0.56, 0.24)],                      # barrel
		[Vector2(0.20, 0.12), Vector2(0.60, 0.12), Vector2(0.60, 0.36), Vector2(0.20, 0.36)],                      # body
		[Vector2(0.00, 0.14), Vector2(0.22, 0.14), Vector2(0.22, 0.30), Vector2(0.02, 0.30)],                      # stock
		[Vector2(0.32, 0.36), Vector2(0.42, 0.36), Vector2(0.40, 0.90), Vector2(0.30, 0.90)],                      # long magazine
		[Vector2(0.48, 0.36), Vector2(0.58, 0.36), Vector2(0.54, 0.66), Vector2(0.48, 0.66)],                      # grip
	],
	"sniper": [
		[Vector2(0.46, 0.20), Vector2(1.00, 0.20), Vector2(1.00, 0.27), Vector2(0.46, 0.27)],                      # long barrel
		[Vector2(0.22, 0.14), Vector2(0.50, 0.14), Vector2(0.50, 0.36), Vector2(0.22, 0.36)],                      # receiver
		[Vector2(0.00, 0.14), Vector2(0.24, 0.16), Vector2(0.24, 0.40), Vector2(0.04, 0.54)],                      # stock
		[Vector2(0.26, 0.02), Vector2(0.62, 0.02), Vector2(0.62, 0.12), Vector2(0.26, 0.12)],                      # scope
		[Vector2(0.38, 0.36), Vector2(0.46, 0.36), Vector2(0.44, 0.66), Vector2(0.38, 0.66)],                      # grip
	],
	"midge": [
		[Vector2(0.14, 0.1), Vector2(0.74, 0.1), Vector2(0.74, 0.36), Vector2(0.14, 0.36)],
		[Vector2(0.74, 0.13), Vector2(0.96, 0.13), Vector2(0.96, 0.33), Vector2(0.74, 0.33)],
		[Vector2(0.24, 0.36), Vector2(0.42, 0.36), Vector2(0.33, 0.98), Vector2(0.17, 0.98)],
		[Vector2(0.6, 0.36), Vector2(0.71, 0.36), Vector2(0.71, 0.62), Vector2(0.6, 0.62)],
		[Vector2(0.42, 0.36), Vector2(0.56, 0.36), Vector2(0.53, 0.5), Vector2(0.41, 0.5)],
	],
	"splitter": [
		[Vector2(0.42, 0.16), Vector2(1.0, 0.16), Vector2(1.0, 0.27), Vector2(0.42, 0.27)],
		[Vector2(0.42, 0.3), Vector2(1.0, 0.3), Vector2(1.0, 0.4), Vector2(0.42, 0.4)],
		[Vector2(0.44, 0.4), Vector2(0.74, 0.4), Vector2(0.7, 0.54), Vector2(0.46, 0.54)],
		[Vector2(0.18, 0.18), Vector2(0.42, 0.12), Vector2(0.42, 0.52), Vector2(0.22, 0.48)],
		[Vector2(0.16, 0.24), Vector2(0.3, 0.48), Vector2(0.14, 0.96), Vector2(0.0, 0.86)],
	],
	"ridgeback": [
		[Vector2(0.54, 0.14), Vector2(1.0, 0.14), Vector2(1.0, 0.21), Vector2(0.54, 0.21)],
		[Vector2(0.7, 0.25), Vector2(0.92, 0.25), Vector2(0.92, 0.31), Vector2(0.7, 0.31)],
		[Vector2(0.52, 0.22), Vector2(0.72, 0.22), Vector2(0.72, 0.38), Vector2(0.52, 0.38)],
		[Vector2(0.3, 0.1), Vector2(0.53, 0.1), Vector2(0.53, 0.38), Vector2(0.3, 0.38)],
		[Vector2(0, 0.18), Vector2(0.31, 0.16), Vector2(0.31, 0.38), Vector2(0, 0.6)],
		[Vector2(0.27, 0.42), Vector2(0.45, 0.42), Vector2(0.38, 0.72), Vector2(0.24, 0.72)],
	],
	"tacker": [
		[Vector2(0, 0.16), Vector2(0.26, 0.16), Vector2(0.26, 0.4), Vector2(0, 0.4)],
		[Vector2(0.28, 0.08), Vector2(0.66, 0.08), Vector2(0.66, 0.42), Vector2(0.28, 0.42)],
		[Vector2(0.67, 0.14), Vector2(0.94, 0.14), Vector2(0.94, 0.34), Vector2(0.67, 0.34)],
		[Vector2(0.93, 0.1), Vector2(1.0, 0.1), Vector2(1.0, 0.38), Vector2(0.93, 0.38)],
		[Vector2(0.3, 0.44), Vector2(0.41, 0.44), Vector2(0.36, 0.88), Vector2(0.25, 0.88)],
		[Vector2(0.5, 0.44), Vector2(0.68, 0.44), Vector2(0.74, 0.62), Vector2(0.66, 0.84), Vector2(0.52, 0.84), Vector2(0.46, 0.62)],
	],
	"generic": [
		[Vector2(0.00, 0.12), Vector2(1.00, 0.12), Vector2(1.00, 0.30), Vector2(0.00, 0.30)],
		[Vector2(0.28, 0.30), Vector2(0.48, 0.30), Vector2(0.44, 0.90), Vector2(0.30, 0.90)],
		[Vector2(0.00, 0.30), Vector2(0.20, 0.30), Vector2(0.14, 0.70), Vector2(0.02, 0.70)],
	],
}

func _draw_icon(def: Resource, r: Rect2, col: Color) -> void:
	icon(_panel, def, r, col)

static func icon(c: CanvasItem, def: Resource, r: Rect2, col: Color) -> void:
	var id := _weapon_id(def)
	match id:
		"kiln_arc": id = "dmr"
		"kiln_scatter": id = "pump"
	var shape: Array = ICONS.get(id, ICONS["generic"])
	var pieces: Array[PackedVector2Array] = []
	for poly in shape:
		var pts := PackedVector2Array()
		for p in poly:
			pts.append(r.position + p * r.size)
		pieces.append(pts.duplicate())
		pts.append(pts[0])
		c.draw_polyline(pts, Color(UiStyle.INK, col.a * 0.82), maxf(2.0, r.size.y * 0.13), true)
	for piece in pieces:
		c.draw_colored_polygon(piece, col)

# ---------- crosshair ----------
func _draw_cross() -> void:
	var c := _cross.size * 0.5
	CrosshairPainter.paint(_cross, CrosshairPainter.shapes(CrosshairPainter.config_from(GameSettings), c, 1.0))
	_draw_hitmarker(c)

func _draw_hitmarker(c: Vector2) -> void:
	if _hm_time <= 0.0 or GameSettings.get_value(&"hitmarker") != true:
		return
	var life := _hm_time / (HM_DURATION * (1.5 if _hm_kind == 3 else 1.0))   # 1 -> 0
	var col := Color(1, 1, 1)
	var arm := 6.0
	var th := 2.0
	var hm_scale := float(GameSettings.get_value(&"hitmarker_size"))
	match _hm_kind:
		2:
			col = UiStyle.ACCENT
			arm = 9.0
			th = 2.5
		3:
			col = UiStyle.DANGER
			arm = 10.0
			th = 3.0
	if GameSettings.get_value(&"hitmarker_kill_color") != true:
		col = Color(1, 1, 1)
	arm *= hm_scale
	if _hm_kind == 3 and not GameSettings.get_value(&"flash_reduction"):
		arm *= 1.0 + 0.35 * clampf((life - 0.75) / 0.25, 0.0, 1.0)   # brief pop on a kill
	col.a = clampf(life * 2.0, 0.0, 1.0) * float(GameSettings.get_value(&"hitmarker_opacity"))
	var gap := 6.0 if GameSettings.get_value(&"flash_reduction") else 6.0 + (1.0 - life) * 3.0   # slight outward drift as it fades
	for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var n: Vector2 = d.normalized()
		_cross.draw_line(c + n * gap, c + n * (gap + arm), Color(0, 0, 0, col.a * 0.6), th + 2.0)
		_cross.draw_line(c + n * gap, c + n * (gap + arm), col, th)

# ---------- training stats (only when a TrainingRange exists) ----------
func _poll_training(dt: float) -> void:
	if _training != null and is_instance_valid(_training):
		_tr_stats = _training.stats()
		return
	_training = null
	_tr_search -= dt
	if _tr_search > 0.0 or not is_inside_tree():
		return
	_tr_search = 0.5
	var found := get_tree().get_first_node_in_group(&"training_range")
	if found != null and found.has_signal(&"stats_changed"):
		_training = found
		_tr_stats = found.stats()
		found.stats_changed.connect(func(s: Dictionary) -> void: _tr_stats = s)

func _draw_training(sz: Vector2, k: float) -> void:
	var s := _tr_stats
	if s.is_empty():
		return
	var secs := int(float(s.get("time", 0.0)))
	var line := "SCORE %d    ACC %d%%    KILLS %d    TIME %d:%02d    STREAK %d" % [
		int(s.get("score", 0)), roundi(float(s.get("accuracy", 0.0)) * 100.0), int(s.get("kills", 0)),
		secs / 60, secs % 60, int(s.get("streak", 0))]
	UiStyle.hud_text(_panel, line, Vector2(0.0, 40.0 * k), maxi(12, int(18.0 * k)), Color(UiStyle.TEXT, 0.9), HORIZONTAL_ALIGNMENT_CENTER, sz.x)
