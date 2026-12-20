extends RefCounted

const Rise := preload("res://game/modes/survival_rise.gd")
const Breach := preload("res://game/modes/survival_breach.gd")
const Wave := preload("res://game/modes/survival_wave.gd")
const Routes := preload("res://tests/test_level_routes.gd")

# Exercise director timing independently of rendering, sound and the live world.
class Hatch extends "res://game/modes/survival_rise.gd":
	var available := true
	var checks := 0

	func reserve(_player: Node3D, now: float) -> Dictionary:
		checks += 1
		return {"kind": &"rise", "due": now + WARNING}

	func release(_player: Node3D, _now: float) -> bool:
		return available

class Run extends Node:
	var wave := 2
	var kills := 0
	var _quota := 6
	var _player := Node3D.new()
	var spawned := 0

	func _spawn_infected(_item: Dictionary) -> void:
		spawned += 1

func run() -> Array:
	var failures: Array = []
	if not Rise.eligible(2, 4):
		failures.append("wave two must allow a ground approach after the opening pack")
	for wave in range(1,21):
		var count := 0
		for i in 60:
			if Rise.eligible(wave, i):
				count += 1
				if wave == 1 or i < 4 or Wave.runner(wave,i) or Wave.elite_wave(wave):
					failures.append("ground entry conflicts with a protected encounter")
		if count > 6:
			failures.append("service hatches must remain secondary to windows")
	var at: Vector3 = Rise.CENTERS[0]
	if Rise.safe_distance(at + Vector3.UP*9, at) or Rise.safe_distance(at + Vector3.RIGHT*6, at):
		failures.append("ground entry under player or gallery")
	if not Rise.safe_distance(at + Vector3.RIGHT*9, at):
		failures.append("valid floor approach rejected")
	_check_navigation(failures)
	_check_reservations(failures)
	return failures

func _check_navigation(failures: Array) -> void:
	var def := preload("res://game/world/survival_compound.gd").definition()
	ChunkLibrary.bake_nav(def)
	var data := Routes.components(def.nav_mesh)
	var origin := Routes.poly_at(data, Vector3(0,0,-2))
	for point: Vector3 in Rise.CENTERS:
		var polygon := Routes.poly_at(data, point)
		if origin < 0 or polygon < 0 or data.comp[polygon] != data.comp[origin] or point.z >= 0:
			failures.append("hatch outside the connected yard %s" % point)

func _check_reservations(failures: Array) -> void:
	var run_state := Run.new()
	var director := Breach.new()
	var hatch := Hatch.new()
	director._rise = hatch
	for allowed in [true, false]:
		director.begin()
		director.issued = 4
		hatch.available = allowed
		var full := Wave.limit(run_state.wave)
		var before := hatch.checks
		director.advance(0.1, run_state, full)
		if hatch.checks != before:
			failures.append("ground approach ignored active cap")
		director.advance(0.1, run_state, full-1)
		if director.pending.size() != 1 or director.issued != 5:
			failures.append("ground approach must consume one normal slot")
		director.advance(Rise.WARNING-0.01, run_state, full-1)
		if run_state.spawned != 0:
			failures.append("enemy emerged before the warning ended")
		director.advance(0.02, run_state, full-1)
		if run_state.spawned != int(allowed) or not director.pending.is_empty():
			failures.append("arrival did not revalidate the hatch")
		run_state.spawned = 0
	run_state._player.free()
	run_state.free()
	hatch.free()
