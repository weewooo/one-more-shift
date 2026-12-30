extends Node
## The result page arrives in order: the rows one after the other, then the score with a press stroke. Buttons work from the first
## frame, any press skips the rest. Knows nothing of the page but its nodes: rows are the panels in a row, the score is the
## largest figure. Values: game/fx/juice.gd.

const Juice := preload("res://game/fx/juice.gd")
const Sound := preload("res://game/fx/juice_sound.gd")

var steps: Array[CanvasItem] = []
var score: Label
var _t := 0.0
var _said := 0
var _struck := false

static func attach(page: Control) -> Node:
	if not Juice.on(&"record"):
		return null
	var me: Node = (load("res://game/ui/result_feel.gd") as GDScript).new()
	me.name = "ResultFeel"
	page.add_child(me)
	return me

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	var most := 60
	for l: Label in get_parent().find_children("*", "Label", true, false):
		var size := l.get_theme_font_size("font_size")
		if size > most:
			most = size
			score = l
	for p: PanelContainer in get_parent().find_children("*", "PanelContainer", true, false):
		if p.get_parent() is HBoxContainer and steps.size() < 6:
			steps.append(p)
			p.modulate.a = 0.0
	if score != null:
		score.resized.connect(func() -> void: score.pivot_offset = score.size * 0.5)
		score.modulate.a = 0.0

func _input(event: InputEvent) -> void:
	if event.is_pressed() and not event.is_echo() and not event is InputEventMouseMotion:
		_t = 99.0
		_process(0.0)

func _process(dt: float) -> void:
	_t += dt
	var still := Juice.calm() or Juice.motion() < 0.05
	for i in steps.size():
		var age := _t - Juice.RESULT_STEP * (i + 1)
		if not is_instance_valid(steps[i]):
			continue
		steps[i].modulate.a = clampf(age / 0.1, 0.0, 1.0)
		if age >= 0.0 and _said <= i:
			_said = i + 1
			if _t < 50.0:
				Sound.play(&"juice_relay_up", 1.12, -7.0, 0.0, &"UI")
	var hit := _t - maxf(Juice.RESULT_SCORE, Juice.RESULT_STEP * (steps.size() + 1))
	if hit >= 0.0 and not _struck:
		_struck = true
		Sound.play(&"juice_press_lock", 1.0, 1.0, 0.0, &"UI")
		Juice.pad(&"score")
	if is_instance_valid(score):
		score.modulate.a = clampf(hit / 0.03, 0.0, 1.0)
		score.scale = Vector2.ONE * (1.0 if still or hit < 0.0 else 1.0 + Juice.RESULT_POP * Juice.motion() * (1.0 - smoothstep(0.0, 1.0, hit / Juice.RESULT_SETTLE)))
	if hit > 0.3:
		queue_free()
