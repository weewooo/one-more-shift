extends RefCounted

const SUPPORTED := [&"ar", &"carbine", &"smg", &"lmg", &"dmr", &"sniper"]

func run() -> Array:
	var failures := []
	var old_path := Loadout._path
	var old_parts := Loadout._progress_path
	var path := "user://test_holo_%s.cfg" % Time.get_ticks_usec()
	Loadout._path = path
	Loadout._progress_path = path + ".parts"
	Loadout.reset()
	for id in Loadout.WEAPONS:
		if Loadout.set_optic(id, &"holo") != (id in SUPPORTED):
			failures.append("Holo compatibility %s" % id)
	if not Loadout.save() or not Loadout.create_profile("Glass", true):
		failures.append("Holo save and duplicate")
	Loadout.reset()
	var tree := Engine.get_main_loop() as SceneTree
	for id in SUPPORTED:
		var def := Loadout.def_for(id)
		if def.optic != &"holo" or def.is_scoped() or def.ads_fov() != def.ads_fov_scale:
			failures.append("Holo persistence or zoom %s" % id)
		if tree != null and tree.root != null and tree.root.has_node("GameSettings"):
			_check_view(id, tree.root, failures)
	for file in [path, Loadout._progress_path]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	Loadout._path = old_path
	Loadout._progress_path = old_parts
	Loadout.reset()
	return failures

func _check_view(id: StringName, root: Node, failures: Array) -> void:
	var view = load("res://game/weapons/revolver_view.gd").new()
	view.style = id
	view.optic = &"scope" if id in [&"sniper", &"dmr"] else &"red_dot"
	root.add_child(view)
	if view.scope != null:
		for i in 80:
			view.update_view(0.01, 0.0, true, true, 0.0, false)
		if view.model.visible or view._sight_node.name != &"SightPoint_Scope":
			failures.append("Missing raised scope %s" % id)
	view.set_optic(&"holo")
	var mount := view.model.find_child("Holo", true, false) as Node3D
	if view.scope != null or not mount.is_visible_in_tree() or view._sight_node.name != &"SightPoint_Holo":
		failures.append("Hidden or missing holographic sight %s" % id)
	for i in 80:
		view.update_view(0.01, 0.0, true, true, 0.0, false)
	var center: Vector3 = mount.get_node("HoloLens").global_position
	if Vector2(center.x, center.y).length() > 0.0001 or center.z >= -view.ads_cut():
		failures.append("Holo lens clipped or off-axis %s" % id)
	view.set_optic(&"red_dot")
	if mount.visible or not view._collimator.get_parent().is_visible_in_tree():
		failures.append("Reflex restoration %s" % id)
	view.free()
