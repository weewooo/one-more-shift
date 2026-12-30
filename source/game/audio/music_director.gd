class_name MusicDirector
extends AudioStreamPlayer
## Quiet keyboard interludes. Keep combat and spatial cues in the foreground.

const SCORE := "res://assets/audio/score/bwv846.ogg"
const LEVEL_DB := [-13.0, -18.0, -26.0, -31.0]
const MENU_DB := -11.0
const REST_SECONDS := 65.0
var enabled := true
var menu := true
var level := 0
var _rest := 0.0
var _under := 0.0                ## s left in which a sting of the zombie mode plays over it

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	bus = &"Music"
	volume_db = -42.0
	if not enabled:
		set_process(false)
		return
	finished.connect(func(): _rest = REST_SECONDS)

## 10 dB down for a signal of `seconds`.
func duck(seconds: float) -> void:
	_under = maxf(_under, seconds)

func _process(dt: float) -> void:
	_under -= dt
	if not enabled:
		return
	if stream == null:
		if get_tree().current_scene == null or Engine.is_editor_hint():
			return
		stream = load(SCORE)
	if not playing:
		_rest -= dt
		if _rest <= 0.0 and (menu or level == CombatIntensity.EXPLORE):
			volume_db = -42.0
			play()
		return
	var target: float = MENU_DB if menu else LEVEL_DB[level]
	if _under > 0.0:
		target -= 10.0
	# Fast attenuation when danger appears, gradual recovery after the fight.
	volume_db = move_toward(volume_db, target, dt * (48.0 if target < volume_db else 6.0))
