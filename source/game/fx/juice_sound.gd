extends Node
## Plays the small signals of game/fx/juice.gd: own pitch, own delay, never more than three of the same family over each other. An
## ordered sound that does not exist yet has a stand-in (Juice.STAND_IN). Also turns the world down when the player dies.

const Juice := preload("res://game/fx/juice.gd")
const VOICES := 4
static var _me: Node
static var played: Array[StringName] = []      ## tests: the last few names

var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _wait: Array[Dictionary] = []
var _level := 0.0            ## dB of the world now, 0 = as always
var _from := 0.0
var _goal := 0.0
var _time := 0.0
var _gone := 0.0

static func me() -> Node:
	if not is_instance_valid(_me):
		var tree := Engine.get_main_loop() as SceneTree
		if tree == null or tree.root == null:
			return null
		_me = (load("res://game/fx/juice_sound.gd") as GDScript).new()
		_me.name = "JuiceSound"
		tree.root.add_child.call_deferred(_me)
	return _me

static func play(what: StringName, pitch := 1.0, db := 0.0, delay := 0.0, bus := &"SFX") -> void:
	if Sfx.shutting_down:
		return
	var m := me()
	if m == null:
		return
	if delay > 0.0 or not m.is_inside_tree():
		m._wait.append({"left": delay, "what": what, "pitch": pitch, "db": db, "bus": bus})
		m.set_process(true)
	else:
		m._start(what, pitch, db, bus)

static func drop(what: StringName) -> void:
	if is_instance_valid(_me):
		_me._wait = _me._wait.filter(func(w: Dictionary) -> bool: return w.what != what)

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for i in VOICES:
		var v := AudioStreamPlayer.new()
		add_child(v)
		_voices.append(v)
	set_process(not _wait.is_empty())

func _start(what: StringName, pitch: float, db: float, bus: StringName) -> void:
	var name_ := what
	var rate := pitch
	var level := db
	if not Sfx.exists(what):
		if not Juice.STAND_IN.has(what):
			return
		var s: Array = Juice.STAND_IN[what]
		name_ = s[0]
		rate *= float(s[1])
		level += float(s[2])
	else:
		level += Sfx._gain(what)
		rate *= Sfx._rate(what)
	var stream := Sfx.load_stream(name_, Sfx.pick_index(name_, randi()))
	if stream == null:
		return
	played.append(what)
	if played.size() > 40:
		played.pop_front()
	var v := _voices[_next]
	_next = (_next + 1) % VOICES
	v.stream = stream
	v.bus = bus if AudioServer.get_bus_index(bus) >= 0 else &"Master"
	v.volume_db = level
	v.pitch_scale = clampf(rate, 0.2, 4.0)
	v.play()

func _process(dt: float) -> void:
	for w in _wait.duplicate():
		w.left -= dt
		if w.left <= 0.0:
			_wait.erase(w)
			_start(w.what, w.pitch, w.db, w.bus)
	if _level != _goal:
		_gone += dt
		_set_level(_goal if _gone >= _time else lerpf(_from, _goal, _gone / _time))
	if _wait.is_empty() and _level == _goal:
		set_process(false)

# --- the world after death ------------------------------------------------------------------------------------------------
## Brings everything but menus and music to `db` within `seconds`, dull below 0. The volume settings stay untouched.
static func world(db: float, seconds := 0.0) -> void:
	var m := me() if db < 0.0 else _me
	if not is_instance_valid(m) or (db >= 0.0 and m._level >= 0.0):
		return
	m._from = m._level
	m._goal = db
	m._time = seconds
	m._gone = 0.0
	m.set_process(true)
	if seconds <= 0.0:
		m._set_level(db)

## Nothing of what still wanted to sound is heard any more.
static func cancel() -> void:
	if is_instance_valid(_me):
		_me._wait.clear()
		for v: AudioStreamPlayer in _me._voices:
			v.stop()

func _set_level(db: float) -> void:
	_level = db
	var bus := AudioServer.get_bus_index(&"SFX")
	if bus < 0:
		return
	var amp := AudioBuses.effect_index(&"SFX", "AudioEffectAmplify")
	if amp < 0:
		if db >= 0.0:
			return
		AudioServer.add_bus_effect(bus, AudioEffectAmplify.new())
		AudioServer.add_bus_effect(bus, AudioEffectLowPassFilter.new())
		amp = AudioBuses.effect_index(&"SFX", "AudioEffectAmplify")
	var low := AudioBuses.effect_index(&"SFX", "AudioEffectLowPassFilter")
	AudioServer.set_bus_effect_enabled(bus, amp, db < 0.0)
	AudioServer.set_bus_effect_enabled(bus, low, db < 0.0)
	(AudioServer.get_bus_effect(bus, amp) as AudioEffectAmplify).volume_db = db
	(AudioServer.get_bus_effect(bus, low) as AudioEffectLowPassFilter).cutoff_hz = lerpf(18000.0, 850.0, clampf(-db / 18.0, 0.0, 1.0))
