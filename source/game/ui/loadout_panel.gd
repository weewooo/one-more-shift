class_name LoadoutPanel
extends Control
## LOADOUT, the one screen for guns. The chosen gun is large in the middle with small points for sight and parts, on top
## the five profiles, on the left the two guns of the active one. The lower part shows one thing at a time: the skins of
## this gun, or what was just opened (guns, sights or one kind of part).
## Every click counts at once and is saved into the active profile. Mouse, keyboard and controller.
## Positions are virtual pixels of a 1280 x 720 page, drawn in real pixels, so text stays sharp at every size.

signal closed

const Mods := preload("res://game/weapons/attachment_catalog.gd")
const Progress := preload("res://game/progress/attachment_progress.gd")
const Pictures := preload("res://game/ui/loadout_preview.gd")
const Stage := preload("res://game/ui/bench_preview.gd")
const U := preload("res://game/ui/ui_style.gd")
const Unlocks := preload("res://game/progress/unlocks.gd")
const HOLD_SECONDS := 0.7      ## a purchase needs a held button, never a stray click
const HOLD_NAMES: Array[String] = ["PRIMARY", "SECONDARY"]
const HOME: StringName = &"skin"                                             ## what the lower part shows by itself
const POINTS: Array[StringName] = [&"sight", &"muzzle", &"fore", &"grip"]   ## places on the gun
const PLACE_NAMES := {&"gun": "GUN", &"sight": "SIGHT", &"skin": "SKIN", &"muzzle": "MUZZLE", &"fore": "FOREND", &"grip": "GRIP"}
const TILES := 16
const ROW := 8                 ## profiles on screen. There are five, an older save may bring more
## Label, WeaponDef field, more is better, format. The first four are always shown, the rest on request.
const STATS := [
	["DAMAGE", "damage", true, "%.0f"],
	["SHOTS / MIN", "rpm", true, "%.0f"],
	["MAGAZINE", "mag_size", true, "%.0f"],
	["RECOIL", "recoil_pitch", false, "%.1f°"],
	["RANGE", "range_m", true, "%.0f m"],
	["RECOVERY", "recoil_recovery", true, "%.1f"],
	["RELOAD", "reload_time", false, "%.1f s"],
]
const MAIN_STATS := 4
## Fictional model names per weapon id (the def's display_name stays the weapon class).
const MODEL_NAMES := {
	&"dmr": "Sable D6", &"lmg": "Forge H60", &"revolver": "Marshal .44", &"pump": "Bulwark 12", &"ar": "Harrow AR-7",
	&"carbine": "Kestrel C3", &"smg": "Wasp S9", &"sniper": "Longwatch LR", &"midge": "Midge 9", &"splitter": "Splitter 12",
	&"ridgeback": "Ridgeback .45", &"pistol": "Gale P9", &"tacker": "Tacker N40", &"kiln_arc": "Rivet Arc", &"kiln_scatter": "Furnace 8",
}
const KINDS := {&"midge": "Machine pistol", &"splitter": "Sawn-off shotgun", &"ridgeback": "Lever rifle"}
const OPTIC_INFO := {
	&"iron": "Open sights. Fast, no zoom.", &"red_dot": "Bright dot. Clear view, quick target pickup.",
	&"holo": "Green circle and dot. Wide window for moving targets.",
	&"scope": "Magnified view. Slower to raise.",
}

var in_run := false            ## opened from the pause menu: changes count from the next start
var hold := 0                  ## 0 primary, 1 secondary
var place: StringName = HOME   ## what the tiles below offer
var unlocks: Unlocks = UnlockShop.new()   ## wages, prices and ownership. The base class = everything is free
var look: StringName = &""     ## locked gun or skin in the middle that is not carried
var unlock_button: Button
var preview := Stage.new()
var tiles: Array[Button] = []
var profiles: Array[Button] = []
var holds: Array[Button] = []
var change: Array[Button] = [] ## opens the gun list for the primary or secondary
var pins := {}                 ## place on the gun -> Button
var done_button: Button        ## closes what is open below
var more_button: Button        ## all values or the four main ones
var all_values := false
var back: Button
var rename_button: Button
var name_edit := LineEdit.new()

var _pictures := Pictures.new()
var _overlay := Control.new()
var _options: Array = []       ## ids behind the tiles
var _names: Array = []
var _snaps := {}               ## profile name -> data for its pictures
var _try := -1                 ## tile under the mouse or the focus, shown on the gun before it is chosen
var _held := 0.0
var _keys := false             ## last input came from keyboard or controller
var _pad := false
var _message := ""
var _bad := false
var _defs := {}
var _k := 1.0
var _w := 1280.0
var _h := 720.0
var _margin := 36.0
var _first := 0                ## first profile shown, only above 0 with more than ROW profiles
var _fitted := {}              ## weapon -> parts, read once per refresh
var _status := {}              ## weapon -> {part: progress}

func _init() -> void:
	name = "Loadout"
	visible = false
	mouse_filter = MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var ground := ColorRect.new()
	ground.color = U.INK
	ground.mouse_filter = MOUSE_FILTER_IGNORE
	ground.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(ground)
	var glow := GradientTexture2D.new()
	glow.width = 384
	glow.height = 192
	glow.gradient = Gradient.new()
	glow.gradient.offsets = PackedFloat32Array([0.0, 0.44, 0.79, 1.0])
	glow.gradient.colors = PackedColorArray([U.EDGE, U.PREVIEW, U.PANEL, U.INK])
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1.08, 0.5)
	var light := TextureRect.new()
	light.name = "Glow"
	light.texture = glow
	light.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	light.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(light)
	add_child(preview)
	add_child(_pictures)
	_overlay.mouse_filter = MOUSE_FILTER_IGNORE
	_overlay.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_overlay.draw.connect(_paint)
	add_child(_overlay)
	back = _button("Back", "Back", close, _paint_back)
	for i in ROW:
		profiles.append(_button("Profile_%d" % i, "", _press_profile.bind(i), _paint_profile.bind(i)))
	rename_button = _button("Rename", "Rename profile", start_rename, _paint_rename)
	for i in 2:
		holds.append(_button("Hold_%d" % i, HOLD_NAMES[i], show_hold.bind(i), _paint_hold.bind(i)))
		change.append(_button("Change_%d" % i, "Change " + HOLD_NAMES[i].to_lower(), open_guns.bind(i), _paint_text.bind("CHANGE")))
	for id in POINTS:
		pins[id] = _button("Point_" + String(id), PLACE_NAMES[id], show_place.bind(id), _paint_point.bind(id))
	more_button = _button("More", "All values", func() -> void:
		all_values = not all_values
		refresh(), func(b: Button) -> void: _paint_text(b, "LESS" if all_values else "MORE"))
	done_button = _button("Done", "Done", go_home, _paint_text.bind("DONE"))
	unlock_button = _button("Unlock", "Unlock", _press_unlock, _paint_unlock)
	unlock_button.hide()
	for i in TILES:
		var tile := _button("Tile_%d" % i, "", press_tile.bind(i), _paint_tile.bind(i))
		tile.mouse_entered.connect(func() -> void: _hover(i))
		tile.mouse_exited.connect(func() -> void: _leave(i))
		tile.focus_entered.connect(func() -> void:
			if _keys:
				_hover(i))
		tile.focus_exited.connect(func() -> void: _leave(i))
		tiles.append(tile)
	name_edit.max_length = Loadout.NAME_LIMIT
	name_edit.hide()
	name_edit.text_submitted.connect(func(_text: String) -> void: _finish_rename(true))
	name_edit.focus_exited.connect(func() -> void: _finish_rename(true))
	add_child(name_edit)
	if unlocks is UnlockShop:
		unlocks.changed.connect(refresh)
	resized.connect(_layout)

func _button(key: String, title: String, press: Callable, paint: Callable) -> Button:
	var b := Button.new()
	b.name = key
	b.accessibility_name = title
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.pressed.connect(press)
	b.draw.connect(func() -> void: paint.call(b))
	for sig in [b.mouse_entered, b.mouse_exited, b.focus_entered, b.focus_exited]:
		sig.connect(b.queue_redraw)
		sig.connect(_overlay.queue_redraw)      # the name of a point appears beside it
	add_child(b)
	return b

# ---------------------------------------------------------------- texts other screens use too

## Display name of the model (fictional), e.g. "Harrow AR-7".
static func model_name(id: StringName) -> String:
	return MODEL_NAMES.get(id, String(id).capitalize())

## What the name does not say already, often nothing.
static func fire_mode(d: WeaponDef) -> String:
	return "%d-round burst" % d.burst_size if d.burst_size > 1 else String(KINDS.get(d.id, ""))

static func burst_rates(d: WeaponDef) -> String:
	var interval := maxf(d.fire_interval, 0.01)
	var cycle := interval * (d.burst_size - 1) + d.burst_recovery
	return "%d RPM within burst   /   %d RPM sustained" % [roundi(60.0 / interval), roundi(60.0 * d.burst_size / cycle)]

# ---------------------------------------------------------------- open, close, save

func open() -> void:
	hold = 0
	place = HOME
	all_values = false
	look = &""
	_try = -1
	_message = ""
	_bad = not Loadout.fill_places()
	if unlocks is UnlockShop:
		unlocks.refresh()
		_message = unlocks.notice()          # a damaged account says so once
		unlocks.clear_notice()
	_read_profiles()
	show()
	_layout()
	refresh()
	holds[0].grab_focus.call_deferred()
	UiStyle.arrive(self)

func close() -> void:
	if not visible:
		return
	_finish_rename(true)
	hide()
	closed.emit()

func weapon() -> StringName:
	return Loadout.slots()[hold]

func _read_profiles() -> void:
	_names = Loadout.profile_names()
	_snaps = Loadout._profiles.duplicate()
	_snaps[Loadout.active_profile()] = Loadout.snapshot()
	var at := _names.find(Loadout.active_profile())
	_first = clampi(_first, maxi(0, at - profiles.size() + 1), at)

## After every change. The profile keeps what is on screen, there is nothing to confirm.
func _save(message := "Saved") -> void:
	_bad = not Loadout.save()
	_message = message
	_read_profiles()
	refresh()

# ---------------------------------------------------------------- choosing

func _press_profile(index: int) -> void:
	load_profile(_first + index)

func load_profile(index: int) -> void:
	if index < 0 or index >= _names.size() or _names[index] == Loadout.active_profile():
		return
	_finish_rename(true)
	_bad = not Loadout.select_profile(_names[index])
	_message = ""
	place = HOME
	look = &""
	_read_profiles()
	refresh()

func show_hold(index: int) -> void:
	hold = index
	go_home()

## The gun list for one hand. A second click closes it.
func open_guns(index: int) -> void:
	var again := place == &"gun" and hold == index
	hold = index
	if again:
		go_home()
	else:
		_open(&"gun")

func show_place(id: StringName) -> void:
	if place == id:
		go_home()
	else:
		_open(id)

func _open(id: StringName) -> void:
	place = id
	look = &""
	_message = ""
	refresh()
	if _keys:
		tiles[maxi(0, _options.find(_worn(id)))].grab_focus()

## Back to the calm view: the gun and its skins.
func go_home() -> void:
	var from: Button = change[hold] if place == &"gun" else pins.get(place, holds[hold])
	place = HOME
	look = &""
	_message = ""
	refresh()
	if _keys and is_inside_tree():
		from.grab_focus()

## What is on the gun at one of its places.
func _worn(at: StringName) -> StringName:
	match at:
		&"gun":
			return weapon()
		&"sight":
			return Loadout.optic_of(weapon())
		&"skin":
			var skin := Loadout.skin_of(weapon())
			return skin.id if skin != null else &""
	for part in _parts_on(weapon()):
		if Mods.slot_of(part) == String(at):
			return StringName(part)
	return &""

func _choices(at: StringName) -> Array:
	match at:
		&"gun":
			return Array(Loadout.available())     # guns that are only found in a run would be dead tiles here
		&"sight":
			return Loadout.optics_for(weapon())
		&"skin":
			return [&""] + Loadout.skins().map(func(skin: WeaponSkin) -> StringName: return skin.id)
	var out: Array = [&""]
	for part: String in Mods.IDS + Mods.MASTERY.keys():
		if Mods.slot_of(part) == String(at) and Mods.compatible(weapon(), part):
			out.append(StringName(part))
	return out if out.size() > 1 else []

func _parts_on(id: StringName) -> Array[String]:
	if not _fitted.has(id):
		_fitted[id] = Progress.equipped(id)
	return _fitted[id]

func _part_status(part: StringName) -> Dictionary:
	var key := "%s/%s" % [weapon(), part]
	if not _status.has(key):
		_status[key] = Progress.status(part, weapon())
	return _status[key]

static func item_id(at: StringName, id: StringName) -> String:
	if id == &"" or not at in [&"gun", &"skin"]:
		return ""
	return ("weapon/" if at == &"gun" else "skin/") + String(id)

func for_sale(at: StringName, id: StringName) -> bool:
	var item := item_id(at, id)
	return item != "" and not unlocks.owned(item)

func is_new(at: StringName, id: StringName) -> bool:
	var item := item_id(at, id)
	return item != "" and unlocks.fresh(item)

## Why a tile cannot be chosen: [short, long], empty when it can.
func locked(at: StringName, id: StringName) -> Array:
	if at in [&"gun", &"sight", &"skin"] or id == &"":
		return []
	var status := _part_status(id)
	if not status.unlocked:
		return ["%d / %d" % [status.current, status.goal], "Locked. %s: %d of %d." % [status.task, status.current, status.goal]]
	if _worn(at) == &"" and _parts_on(weapon()).size() >= Mods.MAX_EQUIPPED:
		return ["2 PARTS MAX", "A gun carries two parts. Take one off first, then this one fits."]
	return []

func press_tile(index: int) -> void:
	if index >= _options.size():
		return
	var id: StringName = _options[index]
	var why := locked(place, id)
	if not why.is_empty():
		_message = why[1]
		_bad = false
		look = &""
		refresh()
		return
	if for_sale(place, id):
		look = id                # shown in the middle with its price, the loadout stays as it is
		_message = ""
		refresh()
		return
	choose(id)

func choose(id: StringName) -> void:
	if is_new(place, id):
		unlocks.mark_seen(item_id(place, id))
	look = &""
	var done := true
	match place:
		&"gun":
			var pair := Loadout.slots()
			if id == pair[1 - hold]:
				pair.reverse()       # the gun in the other hand: they trade places
			pair[hold] = id
			done = Loadout.set_slots(pair[0], pair[1])
			go_home()
		&"sight":
			done = Loadout.set_optic(weapon(), id)
		&"skin":
			done = Loadout.set_skin(weapon(), id)
		_:
			var parts := _parts_on(weapon()).filter(func(part: String) -> bool: return Mods.slot_of(part) != String(place))
			if id != &"":
				parts.append(String(id))
			done = Progress.equip(weapon(), parts)
	if done:
		_save()
	else:
		_bad = true
		refresh()

## Click = carry or wear what was just unlocked. Unlocking itself happens in _process while the button is held.
func _press_unlock() -> void:
	if _held < 0.0:              # the release that ends a purchase
		_held = 0.0
		return
	if look != &"" and not for_sale(place, look):
		choose(look)
	elif look != &"" and for_sale(place, look) and unlocks.offer(item_id(place, look)).why == "":
		_message = "Hold the button to unlock."
		_overlay.queue_redraw()
	_held = 0.0

func _process(delta: float) -> void:
	if not visible:
		return
	_place_points()
	if not unlock_button.visible:
		return
	if not unlock_button.is_pressed() or unlock_button.disabled:
		if _held != 0.0:
			_held = 0.0
			unlock_button.queue_redraw()
		return
	if _held < 0.0 or not for_sale(place, look):
		return
	_held += delta
	unlock_button.queue_redraw()
	if _held >= HOLD_SECONDS:
		_held = -1.0             # nothing more happens until the button is released
		var why: String = unlocks.buy(item_id(place, look))
		_message = "%s unlocked" % title_of(place, look) if why == "" else why
		refresh()

func _hover(index: int) -> void:
	_try = index
	_show_gun()

func _leave(index: int) -> void:
	if _try == index:
		_try = -1
		_show_gun()

# ---------------------------------------------------------------- renaming

func start_rename() -> void:
	name_edit.text = Loadout.active_profile()
	name_edit.show()
	name_edit.grab_focus()
	name_edit.edit()             # the first key already types
	name_edit.select_all()
	_layout()

func _finish_rename(keep: bool) -> void:
	if not name_edit.visible:
		return
	name_edit.hide()
	var title := name_edit.text.strip_edges()
	if keep and title != Loadout.active_profile() and not title.is_empty():
		if Loadout.valid_name(title, Loadout.active_profile()):
			_bad = not Loadout.rename_profile(title)
			_message = "Renamed"
			_read_profiles()
		else:
			_message = "Another profile already has this name."
	refresh()
	if is_visible_in_tree():
		rename_button.grab_focus.call_deferred()

# ---------------------------------------------------------------- input

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton or event is InputEventMouseMotion:
		var pad := event is InputEventJoypadButton
		_keys = pad or event is InputEventKey
		if pad != _pad and not event is InputEventMouseMotion:
			_pad = pad
			_overlay.queue_redraw()
	if name_edit.visible:
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_finish_rename(false)
		return
	var step := 0
	if event is InputEventJoypadButton and event.pressed:
		step = int(event.button_index == JOY_BUTTON_RIGHT_SHOULDER) - int(event.button_index == JOY_BUTTON_LEFT_SHOULDER)
	elif event is InputEventKey and event.pressed and not event.echo:
		step = int(event.physical_keycode == KEY_E) - int(event.physical_keycode == KEY_Q)
	if step != 0:
		get_viewport().set_input_as_handled()
		load_profile(posmod(_names.find(Loadout.active_profile()) + step, _names.size()))

func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
		get_viewport().set_input_as_handled()
		if place != HOME or look != &"":
			go_home()
		else:
			close()

# ---------------------------------------------------------------- showing

func refresh() -> void:
	if not visible:
		return
	_fitted.clear()
	_status.clear()
	var id := weapon()
	_options = _choices(place)
	if _options.is_empty():          # the new gun has no such place
		place = HOME
		_options = _choices(place)
	for i in profiles.size():
		profiles[i].visible = _first + i < _names.size()
		if profiles[i].visible:
			var title: String = _names[_first + i]
			profiles[i].accessibility_name = "Profile %d, %s%s" % [_first + i + 1, title, ", active" if title == Loadout.active_profile() else ""]
	for i in 2:
		holds[i].accessibility_name = "%s, %s" % [HOLD_NAMES[i].capitalize(), model_name(Loadout.slots()[i])]
	done_button.visible = place != HOME
	more_button.visible = look == &"" or place == HOME
	for at: StringName in pins:
		pins[at].visible = _choices(at).size() > 1 and not (place == &"gun" and look != &"")
		pins[at].accessibility_name = "%s, %s" % [PLACE_NAMES[at].capitalize(), title_of(at, _worn(at))]
	_link_points()
	for i in tiles.size():
		tiles[i].visible = i < _options.size()
		if tiles[i].visible:
			tiles[i].accessibility_name = "%s%s" % [title_of(place, _options[i]), ", locked" if for_sale(place, _options[i]) or not locked(place, _options[i]).is_empty() else ""]
	if _try >= _options.size():
		_try = -1
	unlock_button.visible = look != &""
	if look != &"":
		unlock_button.disabled = for_sale(place, look) and unlocks.offer(item_id(place, look)).why != ""
		unlock_button.accessibility_name = _unlock_text()
	_layout()
	_show_gun()
	_pictures.trim()
	if _keys and is_inside_tree():
		var at := get_viewport().gui_get_focus_owner()
		if at == null or not at.is_visible_in_tree():
			holds[hold].grab_focus()
	for b: Button in [back, rename_button, unlock_button, done_button, more_button] + profiles + holds + change + pins.values() + tiles:
		b.queue_redraw()

func title_of(at: StringName, id: StringName) -> String:
	match at:
		&"gun":
			return model_name(id)
		&"sight":
			return "Own sights" if Loadout.optics_for(weapon()).size() == 1 else String(Loadout.OPTIC_NAMES[id])
		&"skin":
			return "Stock" if id == &"" else Loadout.skin_named(id).title
	return "No part" if id == &"" else String(Mods.PARTS[String(id)].name)

## The gun with everything on it, plus the choice under the mouse.
func _setup(with_try := true) -> Dictionary:
	var id := weapon()
	var out := {"id": id, "optic": Loadout.optic_of(id), "parts": _parts_on(id), "skin": Loadout.skin_of(id)}
	if look != &"" and place == &"gun":
		return {"id": look, "optic": Loadout.optic_of(look), "parts": _parts_on(look), "skin": Loadout.skin_of(look)}
	if look != &"":
		out.skin = Loadout.skin_named(look)
	if with_try and _try >= 0 and place != &"gun":
		var choice: StringName = _options[_try]
		match place:
			&"sight":
				out.optic = choice
			&"skin":
				out.skin = Loadout.skin_named(choice)
			_:
				out.parts = out.parts.filter(func(part: String) -> bool: return Mods.slot_of(part) != String(place))
				if choice != &"":
					out.parts.append(String(choice))
	return out

func _show_gun() -> void:
	if not visible:
		return
	more_button.modulate.a = 0.0 if _try >= 0 and place in [&"muzzle", &"fore", &"grip"] else 1.0      # only changes are shown
	var now := _setup()
	preview.show_weapon(now.id, now.parts, now.optic, now.skin)
	_overlay.queue_redraw()

func _def(id: StringName) -> WeaponDef:
	if not _defs.has(id):
		_defs[id] = load(Loadout.def_path(id)) as WeaponDef
	return _defs[id]

static func _value(d: WeaponDef, field: String) -> float:
	match field:
		"damage":
			return d.damage * d.pellets
		"rpm":
			return 60.0 * d.burst_size / maxf(0.01, d.fire_interval * (d.burst_size - 1) + d.burst_recovery) if d.burst_size > 1 else 60.0 / maxf(0.01, d.fire_interval)
	return float(d.get(field))

# ---------------------------------------------------------------- layout, all in virtual pixels

func _place(c: Control, x: float, y: float, w: float, h: float) -> void:
	c.position = (Vector2(x, y) * _k).round()
	c.size = (Vector2(w, h) * _k).round()
	c.queue_redraw()

func _layout() -> void:
	if size.x < 2 or size.y < 2 or not visible:
		return
	_k = minf(size.x / 1280.0, size.y / 720.0)
	_w = size.x / _k
	_h = size.y / _k
	_margin = maxf(44.0, (_w - 1500.0) * 0.5)
	var right := _w - _margin
	var width := right - _margin
	var low := _h - 200.0                       # top of the lower part
	var left := _margin + 244.0                 # the gun has everything right of the two slots
	_place(back, _margin - 8, 14, 96, 38)
	var shown := mini(profiles.size(), _names.size())
	var active := _names.find(Loadout.active_profile()) - _first
	var wide := 330.0
	var narrow := (width - wide - 10.0 * (shown - 1)) / maxf(1.0, shown - 1)
	var x := _margin
	for i in profiles.size():
		var w := wide if i == active else narrow
		_place(profiles[i], x, 66, w, 44)
		if i == active:
			_place(rename_button, x + w - 38.0, 74, 32, 28)
			_place(name_edit, x + 6.0, 70, w - 12.0, 36)
		x += w + 10.0
	for i in profiles.size():
		profiles[i].focus_neighbor_right = profiles[i].get_path_to(rename_button) if i == active and is_inside_tree() else NodePath()
	if is_inside_tree() and active >= 0:
		rename_button.focus_neighbor_left = rename_button.get_path_to(profiles[active])
		rename_button.focus_neighbor_right = rename_button.get_path_to(profiles[mini(active + 1, shown - 1)])
	for i in 2 if is_inside_tree() else 0:
		holds[i].focus_neighbor_right = holds[i].get_path_to(change[i])
		change[i].focus_neighbor_left = change[i].get_path_to(holds[i])
	name_edit.add_theme_font_size_override("font_size", roundi(20 * _k))
	name_edit.add_theme_stylebox_override("normal", U.box(U.INK, U.ACCENT, maxi(1, roundi(_k)), 1, roundi(4 * _k)))
	var tall := (low - 134.0 - 12.0 - 18.0) * 0.5
	for i in 2:
		_place(holds[i], _margin, 134 + (tall + 12.0) * i, 210, tall)
		_place(change[i], _margin + 126.0, 138 + (tall + 12.0) * i, 80, 32)
	_place(get_node("Glow") as Control, 0, 116, _w, low - 116)
	var top := 246.0 if all_values and look == &"" else 200.0
	_place(preview, left, top, right - left, low - top - (76.0 if look != &"" else 12.0))
	_place(more_button, right - 60.0, 184.0 if not all_values else 236.0, 64, 30)
	_place(unlock_button, right - 236.0, low - 68.0, 220, 52)
	_place(done_button, right - 70.0, low + 2.0, 74, 32)
	var columns := maxi(6, ceili(_options.size() * 0.5)) if place == &"gun" else maxi(4, _options.size())
	var across := (width + 10.0) / columns
	for i in tiles.size():
		if place == &"gun":
			_place(tiles[i], _margin + across * (i % columns), low + 38.0 + 78.0 * floorf(float(i) / columns), across - 10.0, 70)
		else:
			_place(tiles[i], _margin + across * i, low + 38.0, across - 10.0, 120 if place == HOME else 142)
	_place_points()
	_overlay.queue_redraw()

## Left and right walk from the two slots along the gun, the points are too scattered to find each other by direction.
func _link_points() -> void:
	if not is_inside_tree():
		return
	var way: Array = [&"muzzle", &"fore", &"sight", &"grip"].map(func(at: StringName) -> Button: return pins[at]).filter(func(b: Button) -> bool: return b.visible)
	for i in 2:
		change[i].focus_neighbor_right = change[i].get_path_to(way[0]) if not way.is_empty() else NodePath()
	for i in way.size():
		var b: Button = way[i]
		b.focus_neighbor_left = b.get_path_to(way[i - 1] if i > 0 else change[hold])
		b.focus_neighbor_right = b.get_path_to(way[i + 1] if i + 1 < way.size() else more_button)

## The points follow the gun while it turns.
func _place_points() -> void:
	for at: StringName in pins:
		var b: Button = pins[at]
		var point: Vector2 = (preview.position + preview.hotspot(at) - Vector2.ONE * 17.0 * _k).round()
		if b.visible and point.is_finite() and point != b.position:
			b.position = point
			b.size = Vector2.ONE * roundf(34.0 * _k)
			_overlay.queue_redraw()

# ---------------------------------------------------------------- drawing

func _rect(c: CanvasItem, x: float, y: float, w: float, h: float, col: Color) -> void:
	c.draw_rect(Rect2(Vector2(x, y) * _k, Vector2(w, h) * _k), col)

func _line(c: CanvasItem, a: Vector2, b: Vector2, col: Color, width := 1.0) -> void:
	c.draw_line(a * _k, b * _k, col, maxf(1, width * _k), true)

## One line of text, centred on y. It shrinks before it would be cut off.
func _type(c: CanvasItem, value: String, x: float, y: float, pts: int, tint: Color,
		width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT, bold := false) -> void:
	var font := U.head_font() if bold else U.hud_font()
	var px := maxi(1, roundi(pts * _k))
	var limit := width * _k
	if width > 0:
		var measured := U.text_width(value, px, font)
		if measured > limit:
			px = maxi(1, floori(px * limit / measured))
	var baseline := y * _k + (font.get_ascent(px) - font.get_descent(px)) * 0.5
	var left := x * _k
	if width > 0 and align != HORIZONTAL_ALIGNMENT_LEFT:
		left += (limit - U.text_width(value, px, font)) * (1.0 if align == HORIZONTAL_ALIGNMENT_RIGHT else 0.5)
	c.draw_string(font, Vector2(left, baseline).round(), value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)

func _picture(c: CanvasItem, box: Rect2, id: StringName, optic: StringName, parts: Array, skin: WeaponSkin, focus := &"", tint := Color.WHITE) -> void:
	var px := Vector2i((box.size * _k).round()).max(Vector2i(8, 8))
	c.draw_texture_rect(_pictures.picture(id, optic, parts, skin, px, focus), Rect2((box.position * _k).round(), px), false, tint)

func _focus(b: Button) -> void:
	if b.has_focus() and _keys:
		b.draw_rect(Rect2(Vector2.ZERO, b.size).grow(2.0 * _k), U.TEXT, false, 2.0 * _k)

## Tiles are lighter than the page, the stock guns are nearly black.
func _ground(marked: bool, b: Button) -> Color:
	return U.EDGE.darkened(0.1) if marked else (U.PREVIEW.lightened(0.08) if b.is_hovered() else U.PREVIEW.darkened(0.2))

func _paint() -> void:
	var c := _overlay
	var right := _w - _margin
	var left := _margin + 244.0
	var low := _h - 200.0
	for i in 3:
		U.leaning(c, Rect2(Vector2(_margin + 104.0 + i * 7.5, 24) * _k, Vector2(9.5, 18) * _k), U.ACCENT)
	_type(c, "LOADOUT", _margin + 138, 33, 30, U.TEXT, 200, HORIZONTAL_ALIGNMENT_LEFT, true)
	var end := right
	if unlocks.active():
		var words := "%s  %s" % [UnlockShop.amount(unlocks.balance()), UnlockShop.NAME]
		_type(c, words, right - 260, 33, 24, U.ACCENT, 260, HORIZONTAL_ALIGNMENT_RIGHT, true)
		_wage(c, right - U.text_width(words, roundi(24 * _k), U.head_font()) / _k - 26.0, 33, 22, U.ACCENT)
		end -= 280.0
	var note := _message if _message != "" else ("Counts from your next start or restart." if in_run else "")
	if _bad:
		note = "Could not save. Your choice counts until you quit the game."
	_type(c, note, end - 620, 33, 20, U.DANGER if _bad else (U.VITAL if _message in ["Saved", "Renamed"] else U.TEXT_DIM), 620, HORIZONTAL_ALIGNMENT_RIGHT)
	_type(c, "LB" if _pad else "Q", _margin - 32, 88, 16, U.TEXT_DIM, 24, HORIZONTAL_ALIGNMENT_CENTER)
	_type(c, "RB" if _pad else "E", right + 8, 88, 16, U.TEXT_DIM, 24, HORIZONTAL_ALIGNMENT_CENTER)
	var id: StringName = _setup(false).id
	_type(c, model_name(id).to_upper(), left, 152, 44, U.TEXT, 420, HORIZONTAL_ALIGNMENT_LEFT, true)
	_type(c, fire_mode(_def(id)), left + 1, 186, 20, U.TEXT_DIM, 420)
	_values(right)
	for at: StringName in pins:
		var b: Button = pins[at]
		if b.visible and (place == at or b.is_hovered() or (b.has_focus() and _keys)):
			_name_point(at, b)
	if look != &"":
		_offer(left, low - 68.0, right - 252.0 - left)
	_rect(c, 0, low - 6.0, _w, _h - low + 6.0, U.INK)
	var head: String = {&"gun": HOLD_NAMES[hold] + " GUN", HOME: "SKINS"}.get(place, PLACE_NAMES[place])
	_type(c, head, _margin, low + 18, 20, U.ACCENT, 240, HORIZONTAL_ALIGNMENT_LEFT, true)
	_type(c, _explain(), right - 860.0 - (90.0 if place != HOME else 0.0), low + 18, 20, U.TEXT_DIM, 860, HORIZONTAL_ALIGNMENT_RIGHT)

## Name of a point beside it, only for the one under the mouse and the open one.
func _name_point(at: StringName, b: Button) -> void:
	var worn: StringName = _worn(at) if place != at or _try < 0 else _options[_try]
	var words := "%s   %s" % [PLACE_NAMES[at], title_of(at, worn) if worn != &"" else "Add a part"]
	var w := U.text_width(words, roundi(20 * _k)) / _k + 24.0
	var center := (b.position + b.size * 0.5) / _k
	var x := clampf(center.x - w * 0.5, _margin + 244.0, _w - _margin - w)
	var y := center.y - 52.0 if at == &"sight" else center.y + 22.0
	_rect(_overlay, x, y, w, 30, U.INK)
	_type(_overlay, words, x + 12, y + 15, 20, U.ACCENT if place == at else U.TEXT, w)

## The four values that matter. While a part is looked at, only what it changes.
func _values(right: float) -> void:
	var c := _overlay
	var now := _setup()
	var before := Mods.apply(_def(now.id), _setup(false).parts)
	var after := Mods.apply(_def(now.id), now.parts)
	var trying := _try >= 0 and place in [&"muzzle", &"fore", &"grip"]
	var shown: Array = STATS.filter(func(row: Array) -> bool: return not is_equal_approx(_value(before, row[1]), _value(after, row[1]))) if trying else STATS.slice(0, STATS.size() if all_values else MAIN_STATS)
	var pitch := 190.0 if trying else 112.0
	var first := mini(MAIN_STATS, shown.size())
	for i in shown.size():
		var row: Array = shown[i]
		var x := right - pitch * (first - i % MAIN_STATS)
		var y := 142.0 + 52.0 * floorf(float(i) / MAIN_STATS)
		var a := _value(before, row[1])
		var b := _value(after, row[1])
		_type(c, row[0], x, y, 16, U.TEXT_DIM, pitch - 8.0, HORIZONTAL_ALIGNMENT_RIGHT)
		var better := (b > a) == bool(row[2])
		var text: String = row[3] % b if not trying else "%s  >  %s" % [row[3] % a, row[3] % b]
		_type(c, text, x, y + 23, 24, U.TEXT if not trying else (U.VITAL if better else U.DANGER), pitch - 8.0, HORIZONTAL_ALIGNMENT_RIGHT, true)

## The sign of the wages, centred on y.
func _wage(c: CanvasItem, x: float, y: float, h: float, col: Color) -> void:
	UnlockShop.draw_icon(c, Rect2(Vector2(x, y - h * 0.5) * _k, Vector2(h * 0.74, h) * _k), col)

## Price on the left, the challenge as the other way in the middle, the button is drawn beside it.
func _offer(x: float, y: float, w: float) -> void:
	var c := _overlay
	if not for_sale(place, look):
		_type(c, "UNLOCKED", x, y + 26, 26, U.VITAL, 200, HORIZONTAL_ALIGNMENT_LEFT, true)
		return
	var deal: Dictionary = unlocks.offer(item_id(place, look))
	_lock(c, Vector2(x + 7, y + 27), U.ACCENT)
	_wage(c, x + 24, y + 26, 22, U.ACCENT)
	_type(c, "%s  %s" % [UnlockShop.amount(deal.price), UnlockShop.NAME], x + 46, y + 26, 24, U.ACCENT, 146, HORIZONTAL_ALIGNMENT_LEFT, true)
	if deal.task != "":
		var from := x + 206.0
		var across := w - 222.0
		var task := "or free:  " + String(deal.task)
		if U.text_width(task, 20) <= across:
			_type(c, task, from, y + 18, 20, U.TEXT, across)
		else:                     # two lines instead of tiny letters
			var cut := task.rfind(" ", int(task.length() * 0.58))
			_type(c, task.left(cut), from, y + 11, 16, U.TEXT, across)
			_type(c, task.substr(cut + 1), from, y + 27, 16, U.TEXT, across)
		_type(c, "%d / %d" % [deal.current, deal.goal], from + across - 70, y + 41, 16, U.TEXT_DIM, 70, HORIZONTAL_ALIGNMENT_RIGHT)
		_rect(c, from, y + 39, across - 78, 5, U.EDGE)
		_rect(c, from, y + 39, (across - 78) * clampf(float(deal.current) / maxf(1.0, deal.goal), 0.0, 1.0), 5, U.VITAL)

func _unlock_text() -> String:
	if not for_sale(place, look):
		return "CARRY THIS GUN" if place == &"gun" else "WEAR THIS SKIN"
	var why: String = unlocks.offer(item_id(place, look)).why
	return "HOLD TO UNLOCK" if why == "" else why.to_upper()

func _paint_unlock(b: Button) -> void:
	var w := b.size.x / _k
	var h := b.size.y / _k
	if b.disabled:
		_type(b, _unlock_text(), 8, h * 0.5, 19, U.TEXT_DIM, w - 16, HORIZONTAL_ALIGNMENT_CENTER, true)
		return
	_rect(b, 6, 6, w - 6, h - 12, U.ACCENT.lightened(0.12) if b.is_hovered() else U.ACCENT)
	if _held > 0.0:
		_rect(b, 6, 6, (w - 6) * minf(_held / HOLD_SECONDS, 1.0), h - 12, U.VITAL)
	_type(b, _unlock_text(), 10, h * 0.5, 22, U.INK, w - 14, HORIZONTAL_ALIGNMENT_CENTER, true)
	if b.has_focus() and _keys:
		b.draw_rect(Rect2(Vector2(3, 3) * _k, b.size - Vector2(3, 6) * _k), U.TEXT, false, 2.0 * _k)

## What the points drawn on the gun are for. The sentence and the points come from the same place, so they agree.
func _about_points() -> String:
	var parts := [&"muzzle", &"fore", &"grip"].any(func(at: StringName) -> bool: return pins[at].visible)
	if pins[&"sight"].visible:
		return "Click a point on the gun to change its sight and parts." if parts else "Click the point on the gun to change its sight."
	return "Click a point on the gun to change its parts. Its sights are fixed." if parts else "This gun has fixed sights and takes no parts."

## One sentence about the tile under the mouse.
func _explain() -> String:
	if _try < 0 or _try >= _options.size():
		if place == HOME:
			return "" if look != &"" else _about_points()
		return "" if place in [&"gun", &"sight"] else "%d of %d parts on this gun. Daily Push is played without parts." % [_parts_on(weapon()).size(), Mods.MAX_EQUIPPED]
	var id: StringName = _options[_try]
	var why := locked(place, id)
	if not why.is_empty():
		return why[1]
	if for_sale(place, id):
		return "" if id == look else "%s is locked. Click to look at it." % title_of(place, id)
	match place:
		&"gun":
			var d := _def(id)
			var more := burst_rates(d) if d.burst_size > 1 else fire_mode(d)
			return model_name(id) + ("   /   " + more if more != "" else "")
		&"sight":
			return OPTIC_INFO.get(id, "")
		&"skin":
			return "The dark finish every gun comes with." if id == &"" else "Only the look changes."
	return "Leaves this place empty." if id == &"" else "%s, %s" % [Mods.PARTS[String(id)].benefit, Mods.PARTS[String(id)].cost]

func _paint_back(b: Button) -> void:
	var tint := U.ACCENT if b.is_hovered() or b.has_focus() else U.TEXT
	_line(b, Vector2(17, 13), Vector2(11, 19), tint, 2)
	_line(b, Vector2(11, 19), Vector2(17, 25), tint, 2)
	_type(b, "BACK", 29, 19, 20, tint, 60, HORIZONTAL_ALIGNMENT_LEFT, true)

func _paint_profile(b: Button, i: int) -> void:
	if _first + i >= _names.size():
		return
	var title: String = _names[_first + i]
	var active := title == Loadout.active_profile()
	var w := b.size.x / _k
	if active or b.is_hovered():
		_rect(b, 0, 0, w, 44, _ground(active, b))
	_rect(b, 0, 42, w, 2, U.ACCENT if active else U.EDGE)
	if not active:
		_type(b, title, 8, 22, 20, U.TEXT if b.is_hovered() else U.TEXT_DIM, w - 16, HORIZONTAL_ALIGNMENT_CENTER, true)
	else:
		_type(b, title, 14, 22, 20, U.TEXT, 104, HORIZONTAL_ALIGNMENT_LEFT, true)
		var data: Dictionary = _snaps[title]
		for n in 2:
			var id := StringName(str(data.slots[n]))
			_picture(b, Rect2(122.0 + 86.0 * n, 4, 80, 34), id, data.optics.get(id, &"iron"), data.parts.get(id, []), Loadout.skin_named(data.skins.get(id, &"")))
	_focus(b)

func _paint_rename(b: Button) -> void:
	var tint := U.ACCENT if b.is_hovered() or b.has_focus() else U.TEXT_DIM
	_line(b, Vector2(11, 19), Vector2(20, 10), tint, 3.4)       # a small pencil
	_line(b, Vector2(8.5, 21.5), Vector2(10, 20), tint, 1.6)
	_focus(b)

func _paint_hold(b: Button, i: int) -> void:
	var id: StringName = Loadout.slots()[i]
	var active := i == hold
	var w := b.size.x / _k
	var h := b.size.y / _k
	if active or b.is_hovered():
		_rect(b, 0, 0, w, h, _ground(active, b))
	if active:
		_rect(b, 0, 0, 4, h, U.ACCENT)
	_type(b, HOLD_NAMES[i], 16, 20, 16, U.ACCENT if active else U.TEXT_DIM, 100, HORIZONTAL_ALIGNMENT_LEFT, true)
	_picture(b, Rect2(16, 40, w - 32, h - 84), id, Loadout.optic_of(id), _parts_on(id), Loadout.skin_of(id))
	_type(b, model_name(id), 16, h - 22, 24, U.TEXT if active else U.TEXT_DIM, w - 32, HORIZONTAL_ALIGNMENT_LEFT, true)
	_focus(b)

## A quiet button: only a word.
func _paint_text(b: Button, words: String) -> void:
	var lit := b.is_hovered() or b.has_focus()
	_type(b, words, 4, b.size.y / _k * 0.5, 16, U.ACCENT if lit else U.TEXT, b.size.x / _k - 12, HORIZONTAL_ALIGNMENT_RIGHT, true)
	_focus(b)

## Plus = empty, full = something is on it.
func _paint_point(b: Button, at: StringName) -> void:
	var center := b.size * 0.5
	var lit := place == at or b.is_hovered() or (b.has_focus() and _keys)
	var col := U.ACCENT if lit else U.TEXT
	b.draw_circle(center, 11.0 * _k, Color(U.INK, 0.85), true, -1, true)
	b.draw_circle(center, 10.0 * _k, col, false, 2.0 * _k, true)
	if _worn(at) == &"":
		b.draw_line(center - Vector2(4.5 * _k, 0), center + Vector2(4.5 * _k, 0), col, 2.0 * _k)
		b.draw_line(center - Vector2(0, 4.5 * _k), center + Vector2(0, 4.5 * _k), col, 2.0 * _k)
	else:
		b.draw_circle(center, 5.0 * _k, col, true, -1, true)

func _paint_tile(b: Button, i: int) -> void:
	if i >= _options.size():
		return
	var id: StringName = _options[i]
	var worn := id == _worn(place) if look == &"" else id == look
	var sale := for_sale(place, id)
	var why := locked(place, id)
	var w := b.size.x / _k
	var h := b.size.y / _k
	_rect(b, 0, 0, w, h, _ground(worn, b))
	var faded := Color(1, 1, 1, 0.38) if not why.is_empty() else (Color(1, 1, 1, 0.62) if sale else Color.WHITE)
	var picture := Rect2(8, 6, w - 16, h - 38) if place != &"gun" else Rect2(8, 4, w - 16, h - 28)
	var setup := _setup(false)
	match place:
		&"gun":
			_picture(b, picture, id, Loadout.optic_of(id), _parts_on(id), Loadout.skin_of(id), &"", faded)
		&"sight":
			_picture(b, picture, setup.id, id, setup.parts, setup.skin, &"sight", faded)
		&"skin":
			_picture(b, picture, setup.id, setup.optic, setup.parts, Loadout.skin_named(id), &"", faded)
		_:
			_picture(b, picture, setup.id, setup.optic, [] if id == &"" else [String(id)], setup.skin, place, faded)
	var side := ""
	var tint := U.TEXT_DIM
	if sale:
		side = UnlockShop.amount(unlocks.offer(item_id(place, id)).price)
		tint = U.ACCENT
	elif worn and look == &"":
		side = HOLD_NAMES[hold] if place == &"gun" else "ON"
		tint = U.ACCENT
	elif place == &"gun" and id == Loadout.slots()[1 - hold]:
		side = HOLD_NAMES[1 - hold]
	elif not why.is_empty():
		side = why[0]
	var foot := h - (13.0 if place == &"gun" else 17.0)
	var share := 0.0 if side == "" else minf(U.text_width(side, 16) + (22.0 if sale else 6.0), w * 0.46)
	_type(b, title_of(place, id), 9, foot, 18 if place == &"gun" else 20, U.TEXT if why.is_empty() else U.TEXT_DIM, w - 18 - share, HORIZONTAL_ALIGNMENT_LEFT, true)
	if sale:
		_wage(b, w - 25.0 - U.text_width(side, 14 if place == &"gun" else 16), foot, 13, tint)
	if side != "":
		_type(b, side, w - 9 - share, foot, 16 if place != &"gun" else 14, tint, share, HORIZONTAL_ALIGNMENT_RIGHT)
	if sale or not why.is_empty():
		_lock(b, Vector2(w - 16, 16), U.ACCENT if sale else U.TEXT_DIM)
	elif is_new(place, id):
		_rect(b, 0, 0, 40, 18, U.VITAL)
		_type(b, "NEW", 0, 9, 15, U.INK, 40, HORIZONTAL_ALIGNMENT_CENTER, true)
	if worn:
		_rect(b, 0, h - 3.0, w, 3, U.ACCENT)
	_focus(b)

func _lock(c: Control, center: Vector2, tint: Color) -> void:
	c.draw_arc((center + Vector2(0, -2)) * _k, 3.45 * _k, PI, TAU, 12, tint, 1.65 * _k, true)
	_rect(c, center.x - 5, center.y - 2, 10, 8, tint)
	_rect(c, center.x - 0.8, center.y, 1.6, 3, U.INK)
