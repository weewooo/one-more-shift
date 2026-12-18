extends RefCounted
## Headless logic for ENV-H1 (environment hazards): skillshot defs for every hazard tag + combos, hazard scenes build
## models whose every surface maps to a HazardMats KEY, kill tags (environment:<type> + launch tags), press timing tag.
## Scene-level checks (no primitive meshes, real kills, door yank) need a tree: tests/smoke_hazards_env.tscn.

const SCENES := {
	"spikes": "res://game/world/hazards/spike_wall.tscn",
	"electric": "res://game/world/hazards/fuse_cabinet.tscn",
	"live_wire": "res://game/world/hazards/hv_fence.tscn",
	"fan": "res://game/world/hazards/wall_fan.tscn",
	"press": "res://game/world/hazards/hydraulic_press.tscn",
	"void": "res://game/world/hazards/drop_edge.tscn",
}

class FakeTarget extends Node3D:
	var damageable: Damageable
	var launch_tags: Array = ["lash", "kick"]
	var launched := true
	func _init() -> void:
		damageable = Damageable.new()
		add_child(damageable)
	func is_launched() -> bool:
		return launched

func _ids(awards: Array[Dictionary]) -> Array:
	return awards.map(func(a: Dictionary) -> String: return str(a["id"]))

func _award(tags: Array, want: String, f: Array, extra := {}) -> void:
	var info := {"tags": tags}
	info.merge(extra, true)
	var ids := _ids(SkillshotScorer.new().score(info, 0.0))
	if not ids.has(want):
		f.append("tags %s should give %s, got %s" % [tags, want, ids])

func _no_award(tags: Array, unwanted: String, f: Array) -> void:
	if _ids(SkillshotScorer.new().score({"tags": tags}, 0.0)).has(unwanted):
		f.append("tags %s must not give %s" % [tags, unwanted])

func run() -> Array:
	var f: Array = []
	# skillshots
	_award(["environment:electric"], "short_circuit", f)
	_award(["environment:live_wire"], "line_check", f)
	_award(["lash", "kick", "environment:electric"], "ground_fault", f)
	_award(["lash", "kick", "environment:live_wire"], "ground_fault", f)
	_award(["environment:fan"], "cross_breeze", f)
	_award(["lash", "kick", "environment:fan"], "air_mail", f)
	_award(["environment:press"], "flat_pack", f)
	_award(["lash", "environment:press", "press_timed"], "clockwork", f)
	_award(["environment:void"], "gravity_check", f)
	_award(["kick", "environment:void"], "shove_off", f)
	_award(["lash", "environment:spikes"], "corkboard", f)
	_award(["kick", "environment:spikes"], "spike_dinner", f)
	_award(["prop_impact", "environment:fan"], "bank_shot", f)
	_no_award(["lash", "kick", "environment:spikes"], "corkboard", f)
	_no_award(["kick", "environment:fan"], "air_mail", f)
	_no_award(["environment:press"], "clockwork", f)
	_no_award(["kick", "environment:wall"], "ground_fault", f)

	# materials: every surface of every hazard model has a KEY HazardMats knows
	var keys := HazardMats.keys()
	for path in ["spike_tile", "fuse_cabinet", "hv_fence", "wall_fan", "press", "drop_edge"]:
		var ps := load("res://assets/models/hazards/%s.glb" % path) as PackedScene
		if ps == null:
			f.append("model %s.glb missing / not imported" % path)
			continue
		var root := ps.instantiate()
		for mi in root.find_children("*", "MeshInstance3D", true, false):
			var mesh: Mesh = (mi as MeshInstance3D).mesh
			for i in mesh.get_surface_count():
				if not keys.has(HazardMats.surface_key(mesh, i)):
					f.append("%s: surface %d material '%s' has no HazardMats key" % [path, i, HazardMats.surface_key(mesh, i)])
		root.free()

	# kill tags: launch tags + environment:<type> (+ extras), on a node outside the tree
	for type in SCENES:
		var t := FakeTarget.new()
		var tags: Array = HazardKit.tags_for(t, type, ["x"])
		if not tags.has("environment:" + type) or not tags.has("lash") or not tags.has("kick") or not tags.has("x"):
			f.append("%s: kill tags %s" % [type, tags])
		if not ResourceLoader.exists(SCENES[type]):
			f.append("scene missing: " + SCENES[type])
		t.free()

	# press: timing tag only when the target arrived during the warning / stamp
	var press := HydraulicPress.new()
	var a := FakeTarget.new()
	var b := FakeTarget.new()
	press._arrived[a.get_instance_id()] = HydraulicPress.Phase.STAMP
	press._arrived[b.get_instance_id()] = HydraulicPress.Phase.UP
	if not press._kill_tags(a).has("press_timed") or press._kill_tags(b).has("press_timed"):
		f.append("press_timed must follow the arrival phase")
	a.free()
	b.free()
	press.free()
	return f
