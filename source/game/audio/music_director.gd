class_name MusicDirector
extends Node
## Optional music bus. The Windows build and source package have no track library.
## Effects and ambient sounds are controlled independently by AudioDirector.

const DIR := "res://assets/audio/music/"
const STEMS: Array[String] = ["amb", "pulse", "drums", "lead"]
const SILENT := -80.0
## Stem volume (dB) per intensity level: explore, alert, combat, peak.
const MIX := [
	[0.0, SILENT, SILENT, SILENT],
	[-2.0, -1.0, SILENT, SILENT],
	[-5.0, -1.5, 0.0, SILENT],
	[-8.0, -2.0, 0.0, -0.5],
]
const MENU_MIX := [-3.0, SILENT, SILENT, SILENT]
## Biome -> track. Unknown biomes keep the current track.
const BIOME_TRACK := {
	&"hall": &"foundry", &"factory": &"foundry", &"tunnel": &"foundry", &"roof": &"skyline", &"street": &"skyline",
}
const RISE_DB_PER_S := 60.0      ## layers come in within ~1.3 s
const FALL_DB_PER_S := 14.0      ## and leave over ~5 s
const XFADE_TIME := 3.0
const STING_GAP := 25.0          ## min seconds between combat stingers

var track := &""
var level := 0
var menu := false                ## title / pause: explore layer only, quieter
var enabled := true
var sting_plays := 0             ## tests
var _players: Array[AudioStreamPlayer] = []
var _active := 0
var _xfade := 1.0
var _vol := PackedFloat32Array([SILENT, SILENT, SILENT, SILENT])
var _sting: AudioStreamPlayer
var _sting_cool := 0.0
var _streams := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.name = "Music%d" % i
		p.bus = _bus()
		p.volume_db = SILENT
		add_child(p)
		_players.append(p)
	_sting = AudioStreamPlayer.new()
	_sting.name = "Sting"
	_sting.bus = _bus()
	add_child(_sting)

static func _bus() -> StringName:
	return &"Music" if AudioServer.get_bus_index(&"Music") >= 0 else &"Master"

static func has_library() -> bool:
	return has_track(&"foundry") and has_track(&"skyline")

static func has_track(name: StringName) -> bool:
	for s in STEMS:
		if not ResourceLoader.exists(DIR + "%s_%s.ogg" % [name, s]):
			return false
	return true

func _stream(name: StringName) -> AudioStreamSynchronized:
	if _streams.has(name):
		return _streams[name]
	if not has_track(name):
		return null
	var sync := AudioStreamSynchronized.new()
	sync.stream_count = STEMS.size()
	for i in STEMS.size():
		var st := load(DIR + "%s_%s.ogg" % [name, STEMS[i]]) as AudioStream
		if st and "loop" in st:
			st.set("loop", true)
		sync.set_sync_stream(i, st)
		sync.set_sync_stream_volume(i, SILENT)
	_streams[name] = sync
	return sync

## Starts or crossfades to `name`. Same track: no-op.
func play_track(name: StringName) -> bool:
	if name == track or not enabled:
		return name == track
	var sync := _stream(name)
	if sync == null:
		return false
	var had := track != &""
	track = name
	if had:
		_active = 1 - _active
		_xfade = 0.0
	else:
		_xfade = 1.0
	var p := _players[_active]
	p.stream = sync
	for i in STEMS.size():
		sync.set_sync_stream_volume(i, _vol[i] if had else _target()[i])
	if not had:
		for i in STEMS.size():
			_vol[i] = _target()[i]
	p.volume_db = SILENT if had else 0.0
	p.play()
	return true

func track_for_biome(biome: StringName) -> StringName:
	return BIOME_TRACK.get(biome, track if track != &"" else &"foundry")

func set_level(l: int) -> void:
	l = clampi(l, 0, MIX.size() - 1)
	if l >= 2 and level < 2 and _sting_cool <= 0.0:
		sting(&"music_sting_combat", -4.0)
		_sting_cool = STING_GAP
	level = l

func sting(name: StringName, db := 0.0) -> void:
	if not enabled:
		return
	var path := DIR + String(name) + ".ogg"
	if not ResourceLoader.exists(path):
		return
	_sting.stream = load(path)
	_sting.volume_db = db
	_sting.play()
	sting_plays += 1

func _target() -> Array:
	return MENU_MIX if menu else MIX[level]

func stem_volume(i: int) -> float:
	return _vol[i]

func stop() -> void:
	for p in _players:
		p.stop()
	_sting.stop()
	track = &""

func _process(dt: float) -> void:
	_sting_cool = maxf(_sting_cool - dt, 0.0)
	if track == &"":
		return
	var tgt := _target()
	for i in STEMS.size():
		var rate := RISE_DB_PER_S if tgt[i] > _vol[i] else FALL_DB_PER_S
		# fade in linear-ish loudness: fast from silence to -30 dB, then the set rate
		var v := _vol[i]
		if tgt[i] > v and v < -30.0:
			v = -30.0
		_vol[i] = move_toward(v, tgt[i], rate * dt)
		if tgt[i] <= SILENT + 1.0 and _vol[i] < -45.0:
			_vol[i] = SILENT
	var cur := _players[_active]
	var sync := cur.stream as AudioStreamSynchronized
	if sync:
		for i in STEMS.size():
			sync.set_sync_stream_volume(i, _vol[i])
	if _xfade < 1.0:
		_xfade = minf(_xfade + dt / XFADE_TIME, 1.0)
		cur.volume_db = linear_to_db(maxf(_xfade, 0.0001))
		var old := _players[1 - _active]
		old.volume_db = linear_to_db(maxf(1.0 - _xfade, 0.0001))
		if _xfade >= 1.0:
			old.stop()
