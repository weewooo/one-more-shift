class_name Ambience
extends Node
## Biome room tone on the "Ambience" bus (feeds SFX, so the SFX volume setting scales it): one looping bed per biome
## (assets/audio/ambience/amb_<biome>.ogg) crossfaded on biome change, plus sparse positional one-shots
## (amb_<set>_detail_N.ogg: distant clanks, creaks, drips, gusts) placed 12-35 m around the listener.
## All files are synthesized by audio/scripts/build_ambience.py (original, see ASSET_LICENSES.md).

const DIR := "res://assets/audio/ambience/"
const BED_DB := {&"hall": -12.0, &"factory": -11.0, &"tunnel": -10.0, &"roof": -10.0, &"street": -11.0, &"title": -14.0}
## Which detail set a biome uses.
const DETAIL_SET := {&"hall": &"metal", &"factory": &"metal", &"tunnel": &"drip", &"roof": &"wind", &"street": &"wind"}
const XFADE := 2.5
const DETAIL_GAP := Vector2(4.0, 11.0)

var biome := &""
var enabled := true
var detail_plays := 0                    ## tests
var _beds: Array[AudioStreamPlayer] = []
var _active := 0
var _x := 1.0
var _bed_db := -80.0
var _outgoing_db := -80.0
var _detail_t := 6.0
var _details: Array[AudioStreamPlayer3D] = []
var _rng := RandomNumberGenerator.new()
var _detail_counts := {}

func _ready() -> void:
	_rng.randomize()
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = _bus()
		p.volume_db = -80.0
		add_child(p)
		_beds.append(p)

static func _bus() -> StringName:
	for b in [&"Ambience", &"SFX"]:
		if AudioServer.get_bus_index(b) >= 0:
			return b
	return &"Master"

static func bed_path(b: StringName) -> String:
	return DIR + "amb_%s.ogg" % b

func set_biome(b: StringName) -> bool:
	if b == biome or not enabled:
		return false
	if not ResourceLoader.exists(bed_path(b)):
		return false
	var st := load(bed_path(b)) as AudioStream
	if st and "loop" in st:
		st.set("loop", true)
	var had := biome != &""
	biome = b
	_bed_db = float(BED_DB.get(b, -15.0))
	if had:
		# Preserve the actual outgoing level, even when crossing a second zone
		# before the previous transition has completed.
		_outgoing_db = _beds[_active].volume_db
		_active = 1 - _active
		_x = 0.0
	var p := _beds[_active]
	p.stream = st
	p.volume_db = -60.0 if had else _bed_db
	p.play(_rng.randf() * maxf(st.get_length() - 1.0, 0.0))
	return true

func detail_count(set_name: StringName) -> int:
	if not _detail_counts.has(set_name):
		var n := 0
		while n < 12 and ResourceLoader.exists(DIR + "amb_%s_detail_%d.ogg" % [set_name, n + 1]):
			n += 1
		_detail_counts[set_name] = n
	return _detail_counts[set_name]

func _process(dt: float) -> void:
	if biome == &"":
		return
	if _x < 1.0:
		_x = minf(_x + dt / XFADE, 1.0)
		_beds[_active].volume_db = _bed_db + linear_to_db(maxf(_x, 0.0001))
		_beds[1 - _active].volume_db = _outgoing_db + linear_to_db(maxf(1.0 - _x, 0.0001))
		if _x >= 1.0:
			_beds[1 - _active].stop()
	_detail_t -= dt
	if _detail_t <= 0.0:
		_detail_t = _rng.randf_range(DETAIL_GAP.x, DETAIL_GAP.y)
		_play_detail()

func _play_detail() -> void:
	var set_name: StringName = DETAIL_SET.get(biome, &"")
	var n := detail_count(set_name)
	var cam := get_viewport().get_camera_3d() if get_viewport() else null
	if n == 0 or cam == null or not cam.is_inside_tree():
		return
	var scene := get_tree().current_scene
	if scene == null or not (scene is Node3D or scene.get_child_count() > 0):
		return
	if get_tree().get_meta(&"oms_survival", false):
		# Overhead pipes and settling sheet metal share the world occlusion and
		# voice budget. No phantom footsteps or additional looping channels.
		var angle := _rng.randf() * TAU
		var offset := Vector3(cos(angle), 0.32, sin(angle)) * _rng.randf_range(6.0, 13.0)
		var cue := &"amb_pipe_leak" if _rng.randf() < 0.55 else &"amb_outbreak_echo"
		if Sfx.play_at(cam, cam.global_position + offset, cue, &"", 0.11):
			detail_plays += 1
		return
	var voice: AudioStreamPlayer3D
	for v in _details:
		if is_instance_valid(v) and not v.playing:
			voice = v
			break
	if voice == null or not is_instance_valid(voice) or not voice.is_inside_tree():
		if _details.size() >= 4:
			for i in range(_details.size() - 1, -1, -1):
				if not is_instance_valid(_details[i]) or not _details[i].is_inside_tree():
					_details.remove_at(i)
			if _details.size() >= 4:
				return
		voice = AudioStreamPlayer3D.new()
		voice.bus = _bus()
		voice.unit_size = 14.0
		voice.max_distance = 70.0
		voice.attenuation_filter_cutoff_hz = 6000.0
		voice.attenuation_filter_db = -12.0
		scene.add_child(voice)
		_details.append(voice)
	var ang := _rng.randf() * TAU
	var dist := _rng.randf_range(12.0, 35.0)
	voice.global_position = cam.global_position + Vector3(cos(ang) * dist, _rng.randf_range(-2.0, 8.0), sin(ang) * dist)
	voice.stream = load(DIR + "amb_%s_detail_%d.ogg" % [set_name, _rng.randi_range(1, n)])
	voice.volume_db = _bed_db + 8.0 + _rng.randf_range(-4.0, 2.0)
	voice.pitch_scale = _rng.randf_range(0.85, 1.1)
	voice.play()
	detail_plays += 1

func stop() -> void:
	for p in _beds:
		p.stop()
	biome = &""
