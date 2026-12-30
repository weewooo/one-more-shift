extends Node3D
## Run with tests/qa_spatial_audio.ps1. Measure the actual stereo enemy bus before room reverb.
## The Dummy mixer needs wall time. Compare identical shots without pitch or variant changes.

const CASES := {
	"left": Vector3.LEFT * 8, "right": Vector3.RIGHT * 8,
	"front": Vector3.FORWARD * 8, "rear": Vector3.BACK * 8, "far": Vector3.FORWARD * 24,
	"turned": Vector3.LEFT * 8, "listener": Vector3.LEFT * 8,
}
var capture := AudioEffectCapture.new()
var failures: Array[String] = []

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)

func _ready() -> void:
	if AudioServer.get_driver_name() != "Dummy":
		printerr("Spatial audio QA requires the Dummy driver")
		get_tree().quit(1)
		return
	var bus := AudioServer.get_bus_index(&"Enemies")
	if bus < 0:
		printerr("Missing Enemies bus")
		get_tree().quit(1)
		return
	capture.buffer_length = 2.0
	var slot := AudioServer.get_bus_effect_count(bus)
	AudioServer.add_bus_effect(bus, capture)
	await get_tree().create_timer(0.15).timeout
	var levels := {}
	for label in CASES:
		if label == "turned":
			$Camera3D.rotation.y = PI
			await get_tree().physics_frame
		elif label == "listener":
			# The explicit listener faces forward while the camera still faces back.
			var listener := AudioListener3D.new()
			add_child(listener)
			listener.make_current()
			await get_tree().physics_frame
		var result := await _shot(CASES[label])
		if result.is_empty():
			failures.append("Missing mixer output for " + label)
			break
		levels[label] = result
		print("SPATIAL %s L %.2f R %.2f mono %.2f dBFS brightness %.2f dB" % [label, result.l, result.r, result.mono, result.bright])
		_check(result.mono > -80 and result.mono >= maxf(result.l, result.r) - 6.1, label + " mono cancellation")
	await _warnings()
	AudioServer.remove_bus_effect(bus, slot)
	if levels.size() == CASES.size():
		_check(levels.left.l - levels.left.r > 8, "left shot insufficiently separated")
		_check(levels.right.r - levels.right.l > 8, "right shot insufficiently separated")
		_check(absf(levels.left.l - levels.right.r) < 1, "asymmetric side gain")
		_check(levels.turned.r - levels.turned.l > 8, "direction ignored camera turn")
		_check(levels.listener.l - levels.listener.r > 8, "ignored explicit listener")
		for label in ["front", "rear", "far"]:
			_check(absf(levels[label].l - levels[label].r) < 1, label + " off center")
		_check(levels.front.mono - levels.far.mono > 6, "distance cue too weak")
		_check(levels.front.bright - levels.rear.bright > 1, "rear lacks spectral cue")
	for problem in failures:
		printerr("SPATIAL FAIL ", problem)
	if failures.is_empty():
		print("SPATIAL AUDIO PASSED")
	AudioDirector.quit_game(int(not failures.is_empty()))

## The attack warning of the dead must say from which side the claw comes, at arm's length.
func _warnings() -> void:
	for role: StringName in [&"infected", &"infected_runner", &"infected_elite"]:
		var heard := {}
		for side: String in ["left", "right", "front", "rear"]:
			var at: Vector3 = $Camera3D.global_position + (CASES[side] as Vector3).normalized() * 1.8
			heard[side] = await _shot(at, func() -> bool: return Sfx.creature_warning(self, at, role))
			if heard[side].is_empty():
				failures.append("no warning %s %s" % [role, side])
				return
			print("SPATIAL warning %s %s L %.2f R %.2f brightness %.2f dB" % [role, side, heard[side].l, heard[side].r, heard[side].bright])
		_check(heard.left.l - heard.left.r > 6 and heard.right.r - heard.right.l > 6, "warning %s does not tell the side" % role)
		_check(absf(heard.front.l - heard.front.r) < 1 and absf(heard.rear.l - heard.rear.r) < 1, "warning %s off center" % role)
		_check(heard.front.bright - heard.rear.bright > 1, "warning %s sounds the same in front and behind" % role)

func _shot(at: Vector3, play := Callable()) -> Dictionary:
	await get_tree().physics_frame
	capture.clear_buffer()
	seed(42)
	Sfx._last.clear()          # the same variant for every side
	if not (play.call() if play.is_valid() else Sfx.play_at(self, at, &"enemy_shot", &"", 0.0, -7.0)):
		return {}
	await get_tree().create_timer(0.65).timeout
	var frames := capture.get_buffer(capture.get_frames_available())
	for voice in Sfx._spatial.get_children():
		voice.stop()
	await get_tree().create_timer(0.12).timeout
	# Align to the attack, then integrate the same quarter second on each run.
	var n := int(AudioServer.get_mix_rate() * 0.25)
	var start := 0
	while start < frames.size() and frames[start].length_squared() < 1e-10:
		start += 1
	if start + n > frames.size():
		printerr("SPATIAL available=", frames.size(), " onset=", start)
		return {}
	var stereo := Vector2.ZERO
	var mono := 0.0
	var diff := 0.0
	var prev := 0.0
	for i in range(start, start + n):
		var s := frames[i]
		stereo += s * s
		var m := (s.x + s.y) * 0.5
		mono += m * m
		# First difference emphasizes high frequencies independently of gain.
		diff += (m - prev) * (m - prev)
		prev = m
	return {"l": _db(stereo.x / n), "r": _db(stereo.y / n), "mono": _db(mono / n), "bright": _db(diff / maxf(mono, 1e-20))}

func _db(power: float) -> float:
	return linear_to_db(sqrt(maxf(power, 1e-20)))
