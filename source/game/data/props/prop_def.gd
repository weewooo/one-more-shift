class_name PropDef
extends Resource
## One placeable environment prop (CC0 or own build). Scenes load lazily via scene_path.
## Conventions: metres, +Y up; size = (W x H x D) along Godot X/Y/Z. origin: base = bottom centre (floor), top = top centre
## (ceiling), back = back plane centre (wall at z=0, prop extends to +Z), center = bbox centre (kit pieces).
## Collision: imported `-convcolonly` children become StaticBody3D + ConvexPolygonShape3D; collision == "none" is dressing only.

@export var id: StringName
@export_file("*.glb", "*.gltf", "*.tscn") var scene_path: String
@export var category: StringName
@export var size := Vector3.ONE
@export_enum("base", "top", "back", "center") var origin := "base"
@export var collision := "convex"
@export var tris := 0
@export var tags := PackedStringArray()
@export_multiline var note := ""
@export var source := ""


var _scene: PackedScene   ## loaded once and kept (instances do not hold their PackedScene: it would be re-parsed for every instance)

func instantiate() -> Node3D:
	if _scene == null:
		_scene = load(scene_path) as PackedScene
	var ps := _scene
	var model := ps.instantiate() as Node3D if ps else null
	if model != null and (scene_path.begins_with("res://assets/models/env/") or scene_path.begins_with("res://assets/models/props/kit/")):
		PropMats.style_environment(model)
	return model
