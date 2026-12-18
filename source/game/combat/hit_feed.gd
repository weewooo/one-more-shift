class_name HitFeed
extends Node
## Debug feed: last N hit / kill events with their tags (shown in the F3 overlay).

const MAX_LINES := 5
var lines: Array[String] = []

static func format(kind: String, target: Node, info: Dictionary) -> String:
	var tags: Array = info.get("tags", [])
	var nm := str(target.name) if target != null and is_instance_valid(target) else "?"
	return "%s %s [%s]" % [kind, nm, ", ".join(PackedStringArray(tags.map(func(t): return str(t))))]

func _ready() -> void:
	var ev := get_node_or_null("/root/Events")
	if ev != null:
		ev.hit.connect(func(t, i): push("hit", t, i))
		ev.killed.connect(func(t, i): push("KILL", t, i))

func push(kind: String, target: Node, info: Dictionary) -> void:
	lines.append(format(kind, target, info))
	while lines.size() > MAX_LINES:
		lines.pop_front()
