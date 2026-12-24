extends Control
## Six big slots for a lobby code. Shows a code, or takes one from the keyboard. Capital and small letters are the same.
signal changed
signal submitted
signal paste_wanted

const Text := preload("res://game/ui/online_text.gd")
const GAP := 9.0

var code := ""
var editable := false
var wrong := false
var note := ""                 ## short hint after a key that no code contains
var _t := 0.0

func _init(slot := Vector2(74, 92), can_edit := false) -> void:
	custom_minimum_size = Vector2((slot.x + GAP) * Text.CODE_LENGTH - GAP, slot.y)
	editable = can_edit
	focus_mode = FOCUS_ALL if can_edit else FOCUS_NONE
	mouse_filter = MOUSE_FILTER_STOP if can_edit else MOUSE_FILTER_IGNORE
	mouse_default_cursor_shape = CURSOR_IBEAM if can_edit else CURSOR_ARROW
	accessibility_name = "Code"

func _ready() -> void:
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)

func full() -> bool:
	return code.length() == Text.CODE_LENGTH

func set_code(value: String) -> void:
	value = value.to_upper().left(Text.CODE_LENGTH)
	if value == code:
		return
	code = value
	wrong = false
	note = ""
	accessibility_description = " ".join(code.split(""))
	queue_redraw()
	changed.emit()

func type(letter: String) -> bool:
	letter = letter.to_upper()
	if letter.length() != 1 or not letter in "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ":
		return false
	if not letter in Text.LETTERS:
		note = "Codes never contain 0, O, 1, I or L."
		changed.emit()
	elif not full():
		set_code(code + letter)
	return true

func erase() -> void:
	set_code(code.left(-1))

## True when the key belonged to the code. The page also sends keys here while something else has the focus.
func take_key(event: InputEvent) -> bool:
	var key := event as InputEventKey
	if not editable or key == null or not key.pressed:
		return false
	if (key.ctrl_pressed and key.keycode == KEY_V) or (key.shift_pressed and key.keycode == KEY_INSERT):
		paste_wanted.emit()
		return true
	if key.ctrl_pressed or key.meta_pressed:
		return false
	if key.keycode == KEY_BACKSPACE:
		erase()
		return true
	return key.unicode > 32 and type(char(key.unicode))

func _gui_input(event: InputEvent) -> void:
	if take_key(event):
		accept_event()
	elif event.is_action_pressed("ui_accept") and full():
		accept_event()
		submitted.emit()

func _process(delta: float) -> void:
	if editable or code.is_empty():
		_t += delta
		queue_redraw()

## Letters without boxes, each on its own thin line. The next free line is amber.
func _draw() -> void:
	var slot := Vector2((size.x + GAP) / Text.CODE_LENGTH - GAP, size.y)
	var font := UiStyle.head_font()
	var fs := int(slot.y * 0.86)
	var line := maxf(2.0, roundf(slot.y * 0.03))
	for i in Text.CODE_LENGTH:
		var x := roundf(i * (slot.x + GAP))
		var here := editable and has_focus() and i == mini(code.length(), Text.CODE_LENGTH - 1)
		var tone := UiStyle.DANGER if wrong else (UiStyle.ACCENT if here else Color(UiStyle.TEXT, 0.4))
		draw_rect(Rect2(x, slot.y - line, roundf(slot.x), line), tone)
		if i < code.length():
			var w := font.get_string_size(code[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(font, Vector2(roundf(x + (slot.x - w) * 0.5), roundf(slot.y * 0.46 + fs * 0.34)), code[i],
				HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiStyle.TEXT)
		elif here:
			if fmod(_t, 1.0) < 0.55:
				UiStyle.leaning(self, Rect2(x + slot.x * 0.42, slot.y * 0.3, slot.x * 0.16, slot.y * 0.42), UiStyle.ACCENT)
		elif not editable:
			UiStyle.leaning(self, Rect2(x + slot.x * 0.42, slot.y * 0.36, slot.x * 0.16, slot.y * 0.3), Color(UiStyle.ACCENT, 0.2 + 0.6 * maxf(0.0, sin(_t * 5.0 - i * 0.7))))
