class_name Keybinds
extends RefCounted
## Remapping logic over the InputMap. Pure of UI. Each action has up to MAX_SLOTS bindings (slot 0 = primary).
## Two key/mouse slots (wheel = buttons 4..7) and a separate joypad button or axis.

const ACTIONS: Array[StringName] = [
	&"move_forward", &"move_back", &"move_left", &"move_right", &"jump", &"sprint", &"crouch", &"combat_roll",
	&"fire", &"ads", &"reload", &"weapon_1", &"weapon_2", &"weapon_3", &"grapple", &"kick", &"grenade",
]
const MAX_SLOTS := 2
## Project actions that are never listed for remapping (pause = Esc).
const HIDDEN_ACTIONS: Array[StringName] = [&"pause", &"look_left", &"look_right", &"look_up", &"look_down"]

## Remappable actions: the fixed list above (stable order) plus any other InputMap action declared in project.godot
## (e.g. weapon_next/weapon_prev added by gameplay), so new actions show up in the remap list without UI edits.
static func actions() -> Array[StringName]:
	var out: Array[StringName] = ACTIONS.duplicate()
	var extra: Array[String] = []
	for a in InputMap.get_actions():
		var n := String(a)
		if n.begins_with("ui_") or n.begins_with("spatial_editor") or StringName(n) in out or StringName(n) in HIDDEN_ACTIONS:
			continue
		if ProjectSettings.has_setting("input/" + n):
			extra.append(n)
	extra.sort()
	for n in extra:
		out.append(StringName(n))
	return out

const RESERVED_KEYS: Array[int] = [KEY_ESCAPE]  ## Esc stays "pause"/cancel, never bindable

enum Mode { REJECT, SWAP }

static func encode(ev: InputEvent) -> String:
	if ev is InputEventKey:
		var k: int = ev.physical_keycode if ev.physical_keycode != KEY_NONE else ev.keycode
		return "key:%d" % k
	if ev is InputEventMouseButton:
		return "mouse:%d" % ev.button_index
	if ev is InputEventJoypadButton:
		return "joy:%d" % ev.button_index
	if ev is InputEventJoypadMotion:
		return "axis:%d:%d" % [ev.axis, 1 if ev.axis_value >= 0.0 else -1]
	return ""

static func is_pad_code(code: String) -> bool:
	return code.begins_with("joy:") or code.begins_with("axis:")

static func decode(s: String) -> InputEvent:
	var parts := s.split(":")
	if parts.size() == 3 and parts[0] == "axis" and parts[1].is_valid_int() and parts[2].is_valid_int():
		var a := int(parts[1])
		# Godot exposes trigger travel as 0..1. A negative trigger never fires.
		if a < 0 or a > 5 or parts[2] not in ["1", "-1"] or (a >= JOY_AXIS_TRIGGER_LEFT and parts[2] == "-1"):
			return null
		var m := InputEventJoypadMotion.new()
		m.axis = a as JoyAxis
		m.axis_value = 1.0 if int(parts[2]) >= 0 else -1.0
		return m
	if parts.size() != 2 or not parts[1].is_valid_int():
		return null
	var n := int(parts[1])
	if parts[0] == "key" and n > 0:
		var e := InputEventKey.new()
		e.physical_keycode = n as Key
		return e
	if parts[0] == "mouse" and n >= 1 and n <= 9:
		var m := InputEventMouseButton.new()
		m.button_index = n as MouseButton
		return m
	if parts[0] == "joy" and n >= 0 and n <= 20:
		var j := InputEventJoypadButton.new()
		j.button_index = n as JoyButton
		return j
	return null

static func is_bindable(code: String) -> bool:
	var ev := decode(code)
	if ev == null or encode(ev) != code:
		return false
	if ev is InputEventJoypadButton and ev.button_index == JOY_BUTTON_GUIDE:
		return false
	if is_pad_code(code):
		for a in HIDDEN_ACTIONS:
			if code == default_pad(a):
				return false
	return not (ev is InputEventKey and ev.physical_keycode in RESERVED_KEYS)

const PAD_BUTTONS := {0: "A", 1: "B", 2: "X", 3: "Y", 4: "Back", 5: "Guide", 6: "Start", 7: "L3", 8: "R3", 9: "LB", 10: "RB",
	11: "D-pad Up", 12: "D-pad Down", 13: "D-pad Left", 14: "D-pad Right"}
const PAD_AXES := {0: ["Left Stick Left", "Left Stick Right"], 1: ["Left Stick Up", "Left Stick Down"],
	2: ["Right Stick Left", "Right Stick Right"], 3: ["Right Stick Up", "Right Stick Down"], 4: ["", "LT"], 5: ["", "RT"]}

static func label(code: String) -> String:
	var ev := decode(code)
	if ev == null:
		return "Unbound"
	if ev is InputEventKey:
		return OS.get_keycode_string(ev.physical_keycode)
	if ev is InputEventJoypadButton:
		return "Pad " + String(PAD_BUTTONS.get(int(ev.button_index), "Button %d" % ev.button_index))
	if ev is InputEventJoypadMotion:
		var n: String = PAD_AXES[int(ev.axis)][1 if ev.axis_value > 0.0 else 0]
		return "Pad " + (n if n != "" else "Axis %d" % ev.axis)
	var names := {1: "Mouse 1", 2: "Mouse 2", 3: "Mouse 3 (middle)", 4: "Wheel Up", 5: "Wheel Down",
		6: "Wheel Left", 7: "Wheel Right", 8: "Mouse 4", 9: "Mouse 5"}
	return names.get(int(code.split(":")[1]), code)

## Compact, device-aware labels for the HUD. Options keep the full device names.
static func prompt(action: StringName) -> String:
	if ToggleState.using_pad:
		var pad := get_pad_binding(action)
		if pad != "":
			return label(pad).trim_prefix("Pad ").replace("D-pad ", "D-").replace("Left Stick ", "LS ")
	var keys := get_bindings(action)
	if keys.is_empty():
		return ""
	return label(keys[0]).trim_suffix(" (middle)")

## Current keyboard/mouse bindings (encoded strings) of an action, in slot order. Gamepad bindings: see get_pad_binding.
static func get_bindings(action: StringName) -> Array[String]:
	var out: Array[String] = []
	for ev in InputMap.action_get_events(action):
		var s := encode(ev)
		if s != "" and not is_pad_code(s):
			out.append(s)
	return out

## The action's gamepad binding (one slot), "" if none.
static func get_pad_binding(action: StringName) -> String:
	for ev in InputMap.action_get_events(action):
		var s := encode(ev)
		if is_pad_code(s):
			return s
	return ""

static func default_bindings(action: StringName) -> Array[String]:
	var out: Array[String] = []
	var d: Variant = ProjectSettings.get_setting("input/" + action)
	if d is Dictionary:
		for ev in d["events"]:
			var s := encode(ev)
			if s != "" and not is_pad_code(s):
				out.append(s)
	return out

static func default_pad(action: StringName) -> String:
	var d: Variant = ProjectSettings.get_setting("input/" + action)
	if d is Dictionary:
		for ev in d["events"]:
			var s := encode(ev)
			if is_pad_code(s):
				return s
	return ""

## Replaces the keyboard/mouse events; the gamepad event is kept.
static func _apply(action: StringName, codes: Array[String]) -> void:
	var pad := get_pad_binding(action)
	InputMap.action_erase_events(action)
	for c in codes:
		var ev := decode(c)
		if ev != null:
			# Match project.godot's wildcard. Newly created events can target a single device.
			ev.device = -1
			InputMap.action_add_event(action, ev)
	_set_pad(action, pad)

static func _set_pad(action: StringName, code: String) -> void:
	for ev in InputMap.action_get_events(action):
		if is_pad_code(encode(ev)):
			InputMap.action_erase_event(action, ev)
	var ev := decode(code) if code != "" else null
	if ev != null:
		ev.device = -1
		InputMap.action_add_event(action, ev)

## Which other remappable action already uses this binding (empty if none).
static func find_conflict(action: StringName, code: String) -> StringName:
	var pad := is_pad_code(code)
	for a in actions():
		if a == action:
			continue
		if (pad and get_pad_binding(a) == code) or (not pad and code in get_bindings(a)):
			return a
	return &""

## Gamepad binding (one per action). Conflict: SWAP gives the other action our previous pad binding.
static func _bind_pad(action: StringName, code: String, mode: Mode) -> Dictionary:
	var res := {"ok": false, "reason": "", "conflict": &"", "swapped": false}
	var old := get_pad_binding(action)
	if code == old:
		res["ok"] = true
		return res
	var other := find_conflict(action, code)
	res["conflict"] = other
	if other != &"":
		if mode == Mode.REJECT or old == "":
			res["reason"] = "in use by " + String(other)
			return res
		_set_pad(other, old)
		res["swapped"] = true
	_set_pad(action, code)
	res["ok"] = true
	return res

## Result: {ok: bool, reason: String, conflict: StringName, swapped: bool}. mode decides what happens on conflict.
## Slots 0..MAX_SLOTS-1 take key/mouse codes; slot MAX_SLOTS (2) takes the single gamepad code (joy:/axis:).
static func bind(action: StringName, slot: int, code: String, mode: Mode = Mode.REJECT) -> Dictionary:
	var res := {"ok": false, "reason": "", "conflict": &"", "swapped": false}
	if not action in actions() or slot < 0 or slot >= MAX_SLOTS + 1:
		res["reason"] = "invalid action or slot"
		return res
	if not is_bindable(code):
		res["reason"] = "input is invalid or reserved"
		return res
	if is_pad_code(code) != (slot >= MAX_SLOTS):
		res["reason"] = "wrong kind of input for this slot"
		return res
	if is_pad_code(code):
		return _bind_pad(action, code, mode)
	if slot >= MAX_SLOTS:
		res["reason"] = "gamepad slot takes gamepad input only"
		return res
	var mine := get_bindings(action)
	var old := mine[slot] if slot < mine.size() else ""
	if code == old:
		res["ok"] = true
		return res
	if code in mine:
		res["reason"] = "already bound to this action"
		return res
	var other := find_conflict(action, code)
	res["conflict"] = other
	if other != &"":
		if mode == Mode.REJECT or old == "":
			res["reason"] = "in use by " + String(other)
			return res
		var theirs := get_bindings(other)
		theirs[theirs.find(code)] = old   # other action takes our previous binding: nobody ends up unbound
		_apply(other, theirs)
		res["swapped"] = true
	if slot < mine.size():
		mine[slot] = code
	else:
		mine.append(code)
	_apply(action, mine)
	res["ok"] = true
	return res

## Refuses to remove the last binding of an action.
static func unbind(action: StringName, slot: int) -> bool:
	var mine := get_bindings(action)
	if mine.size() <= 1 or slot < 0 or slot >= mine.size():
		return false
	mine.remove_at(slot)
	_apply(action, mine)
	return true

static func reset_action(action: StringName) -> void:
	var current := serialize()
	current[String(action)] = default_bindings(action)
	current["pad_" + String(action)] = default_pad(action)
	deserialize(current, action)

static func reset_all() -> void:
	for a in actions():
		_apply(a, default_bindings(a))
		_set_pad(a, default_pad(a))

static func serialize() -> Dictionary:
	var d := {}
	for a in actions():
		d[String(a)] = get_bindings(a)
		d["pad_" + String(a)] = get_pad_binding(a)
	return d

## Load explicit choices before filling missing defaults. Resetting one row gives its defaults priority.
static func deserialize(d: Dictionary, reset_first: StringName = &"") -> void:
	var order := actions()
	if reset_first in order:
		order.erase(reset_first)
		order.push_front(reset_first)
	var keys := _restore(d, order, false)
	var pads := _restore(d, order, true)
	for a in order:
		_apply(a, keys[a])
		_set_pad(a, pads[a][0] if not pads[a].is_empty() else "")

static func _restore(d: Dictionary, order: Array[StringName], pad: bool) -> Dictionary:
	var result := {}
	var defaults := {}
	var owners := {}
	for a in order:
		var codes: Array[String] = []
		if pad:
			var standard := default_pad(a)
			defaults[a] = [standard] if standard != "" else []
		else:
			defaults[a] = default_bindings(a)
		# Older saves list both actions. Preserve the player's Q-side remap.
		var key := "lash" if a == &"grapple" and d.has("lash") else String(a)
		var pad_key := "pad_" + String(a)
		if a == &"grenade":
			# Carry over each device independently. Explicit grenade choices have priority.
			if not d.has(key):
				key = "ability_heal"
			if not d.has(pad_key):
				pad_key = "pad_ability_heal"
		var raw: Variant = [d.get(pad_key, "")] if pad else d.get(key)
		if raw is Array:
			for code in raw:
				if code is String and is_pad_code(code) == pad and is_bindable(code) and not owners.has(code):
					codes.append(code)
					owners[code] = a
					if codes.size() == MAX_SLOTS:
						break
		result[a] = codes
	for a in order:
		if not result[a].is_empty() or defaults[a].is_empty():
			continue
		for code in defaults[a]:
			if not owners.has(code):
				result[a].append(code)
				owners[code] = a
		if not result[a].is_empty():
			continue
		# An older profile can already use the default of a newly added action.
		# Follow the displaced defaults to the free key, e.g. G -> Jump -> Space.
		var free: String = defaults[a][0]
		for _hop in order.size():
			if not owners.has(free):
				break
			var other: StringName = owners[free]
			if result[other].size() > 1 or defaults[other].is_empty():
				result[other].erase(free)
				owners.erase(free)
				break
			free = defaults[other][0]
		if owners.has(free):
			push_error("Duplicate default bindings in project.godot for " + String(a))
			continue
		result[a].append(free)
		owners[free] = a
	return result
