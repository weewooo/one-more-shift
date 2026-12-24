extends Node
## Registry behind NetShare for one session. Child of the autoload Net, created with the session and freed with it.
## Everything reliable leaves in one ordered stream (`flush`), so a value, a call and a spawn arrive in the order they happened.
## The guest keeps the last values of every key: things that are built later still get their state.

enum Sub { VALUES = 1, CALL = 2, SPAWN = 3, END = 4, RESET = 5 }
const TRACK_STILL := 3          ## equal places in a row until a body counts as resting

class Entry extends RefCounted:
	var node: Node
	var key := &""
	var props: Array = []
	var sent: Array = []        ## host: last values that left
	var changed := Callable()
	var calls: Array = []

class Track extends RefCounted:
	var node: Node3D
	var last := Transform3D(Basis.IDENTITY, Vector3.INF)
	var still := 0
	var moved := false
	var stream := InterpBuffer.new()

var net: Node
var seat := 0
var live := false               ## host: the guest stands in the world and gets every change
var entries := {}               ## key hash -> Entry
var memory := {}                ## key hash -> {property index: value}, latest state
var makers := {}
var spawned := {}               ## id -> {node, kind, data, parent}
var tracks := {}                ## id, or key hash | TRACK_KEY -> Track
var stats := {"values": 0, "calls": 0, "spawns": 0, "unknown": 0, "refused": 0}
const TRACK_KEY := 1 << 32
var _next := 1
var _out := Wire.Writer.new()
var _waiting: Array[Dictionary] = []   ## guest: spawns whose maker or world does not exist yet

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

func _exit_tree() -> void:
	if NetShare.hub == self:
		NetShare.hub = null

## A new world or a new match: nothing of the old one may leak into it.
func clear() -> void:
	entries.clear()
	memory.clear()
	makers.clear()
	spawned.clear()
	tracks.clear()
	_waiting.clear()
	_out = Wire.Writer.new()
	live = false

# --- people ------------------------------------------------------------------------------------------------------------

func player(at_seat: int) -> Node:
	return net.body_of(at_seat)

func players() -> Array[Node]:
	var out: Array[Node] = []
	for i in NetRules.MAX_PLAYERS:
		var p: Node = net.body_of(i)
		if p != null:
			out.append(p)
	return out

func seat_of(who: Node) -> int:
	for i in NetRules.MAX_PLAYERS:
		if who != null and net.body_of(i) == who:
			return i
	return -1

func origin() -> Vector3:
	return net.world_offset()

# --- values ------------------------------------------------------------------------------------------------------------

static func hash_of(key: StringName) -> int:
	return String(key).hash() & 0xFFFFFFFF

static func calls_of(node: Node) -> Array:
	var script := node.get_script() as Script
	while script != null:
		var found: Variant = script.get_script_constant_map().get("NET_CALLS")
		if found is Array:
			return found
		script = script.get_base_script()
	return []

func bind(node: Node, key: StringName, props: Array, on_change: Callable) -> void:
	if key == &"":
		key = node.get_meta(&"net_key", &"")
	if key == &"":
		push_error("NetShare.sync: %s needs a key" % node)
		return
	var h := hash_of(key)
	var old: Entry = entries.get(h)
	if old != null and is_instance_valid(old.node) and old.node != node and old.node.is_inside_tree():
		push_warning("NetShare: key %s was taken by %s" % [key, old.node])
	var e := Entry.new()
	e.node = node
	e.key = key
	e.props = props.duplicate()
	e.changed = on_change
	e.calls = calls_of(node)
	entries[h] = e
	node.set_meta(&"net_hash", h)
	if not node.has_meta(&"net_watched"):
		node.set_meta(&"net_watched", true)
		node.tree_exited.connect(_left.bind(node))
	if seat != 0 and memory.has(h):
		_apply(e, memory[h])

func _left(node: Node) -> void:
	_forget.call_deferred(int(node.get_meta(&"net_hash", 0)), node.get_instance_id())

## A node that only changes its parent is back in the same frame.
func _forget(h: int, id: int) -> void:
	var e: Entry = entries.get(h)
	if e != null and (not is_instance_valid(e.node) or (e.node.get_instance_id() == id and not e.node.is_inside_tree())):
		entries.erase(h)

static func _copy(v: Variant) -> Variant:
	return v.duplicate(true) if v is Array or v is Dictionary else v

static func _same(a: Variant, b: Variant) -> bool:
	return typeof(a) == typeof(b) and a == b

## Host: looks for changed values.
func scan() -> void:
	for h: int in entries:
		var e: Entry = entries[h]
		if e.props.is_empty() or not is_instance_valid(e.node):
			continue
		var first := e.sent.size() != e.props.size()
		if first:
			e.sent.resize(e.props.size())
		var fresh := {}
		for i in e.props.size():
			var v: Variant = e.node.get(e.props[i])
			if first or not _same(v, e.sent[i]):
				e.sent[i] = _copy(v)
				fresh[i] = e.sent[i]
		if fresh.is_empty():
			continue
		if not memory.has(h):
			memory[h] = {}
		(memory[h] as Dictionary).merge(fresh, true)
		if live:
			_values(h, fresh)

func _values(h: int, values: Dictionary) -> void:
	stats["values"] += 1
	_put(Wire.Writer.new().u8(Sub.VALUES).u32(h).variant(values))

func _apply(e: Entry, values: Dictionary) -> void:
	if not is_instance_valid(e.node):
		return
	for i: Variant in values:
		if i is int and i >= 0 and i < e.props.size():
			var v: Variant = _copy(values[i])
			var now: Variant = e.node.get(e.props[i])
			if now is Array and v is Array and (now as Array).is_typed():
				var typed: Array = now.duplicate()
				typed.assign(v)
				v = typed
			e.node.set(e.props[i], v)
	if e.changed.is_valid():
		e.changed.call()

# --- calls -------------------------------------------------------------------------------------------------------------

func send_call(node: Node, method: StringName, args: Array) -> void:
	var h: int = node.get_meta(&"net_hash", -1)
	var e: Entry = entries.get(h)
	if e == null:
		push_error("NetShare: call %s on %s before NetShare.sync()" % [method, node])
		return
	var index := e.calls.find(method)
	if index < 0:
		push_error("NetShare: %s is not in NET_CALLS of %s" % [method, node])
		return
	if seat == 0 and not live:
		return
	stats["calls"] += 1
	_put(Wire.Writer.new().u8(Sub.CALL).u32(h).u8(index).variant(args))

func _call(h: int, index: int, args: Array) -> void:
	var e: Entry = entries.get(h)
	if e == null or not is_instance_valid(e.node) or not e.node.is_inside_tree():
		stats["unknown"] += 1         # already gone on this side
		return
	if index >= e.calls.size():
		stats["refused"] += 1
		return
	var method: StringName = e.calls[index]
	if seat == 0:
		args = args + [player(1)]
	if not e.node.has_method(method) or e.node.get_method_argument_count(method) < args.size():
		stats["refused"] += 1
		push_warning("NetShare: %s does not take %d values" % [method, args.size()])
		return
	e.node.callv(method, args)

# --- spawned things ----------------------------------------------------------------------------------------------------

func add_maker(kind: StringName, make: Callable) -> void:
	makers[kind] = make
	if seat != 0:
		retry_waiting()

## Guest: spawns that came before their maker or before the world stood.
func retry_waiting() -> void:
	var list := _waiting
	_waiting = []
	for w in list:
		_make(w)

func spawn(kind: StringName, data: Dictionary, parent: Node) -> Node:
	if seat != 0:
		return null
	var make: Callable = makers.get(kind, Callable())
	if not make.is_valid():
		push_error("NetShare: no maker for %s" % kind)
		return null
	var node := make.call(data) as Node
	if node == null:
		return null
	var id := _next
	_next += 1
	_mark(node, id)
	spawned[id] = {"node": node, "kind": kind, "data": data, "parent": _path(parent)}
	parent.add_child(node)
	node.tree_exited.connect(func() -> void: _spawn_left.call_deferred(id))
	if live:
		_send_spawn(id)
	return node

static func _mark(node: Node, id: int) -> void:
	node.set_meta(&"net_key", StringName("#%d" % id))
	node.set_meta(&"net_id", id)

func _path(parent: Node) -> String:
	var world: Node = net.world
	return str(world.get_path_to(parent)) if world != null and (parent == world or world.is_ancestor_of(parent)) else "."

func _send_spawn(id: int) -> void:
	var s: Dictionary = spawned[id]
	stats["spawns"] += 1
	_put(Wire.Writer.new().u8(Sub.SPAWN).u32(id).text(s["kind"], 60).text(s["parent"], 200).variant(s["data"]))

func _spawn_left(id: int) -> void:
	var s: Dictionary = spawned.get(id, {})
	if s.is_empty() or (is_instance_valid(s["node"]) and (s["node"] as Node).is_inside_tree()):
		return
	spawned.erase(id)
	tracks.erase(id)
	if live:
		_put(Wire.Writer.new().u8(Sub.END).u32(id))

func _make(w: Dictionary) -> void:
	if spawned.has(w["id"]):
		return
	var world: Node = net.world
	if world == null or not makers.has(w["kind"]):
		_waiting.append(w)
		return
	var node := (makers[w["kind"]] as Callable).call(w["data"]) as Node
	if node == null:
		return
	_mark(node, w["id"])
	var parent := world.get_node_or_null(NodePath(w["parent"]))
	spawned[w["id"]] = {"node": node}
	(parent if parent != null else world).add_child(node)

func _end(id: int) -> void:
	_waiting = _waiting.filter(func(w: Dictionary) -> bool: return w["id"] != id)
	var node: Variant = (spawned.get(id, {}) as Dictionary).get("node")
	spawned.erase(id)
	tracks.erase(id)
	if not is_instance_valid(node):
		return
	if node.has_method(&"net_end"):
		node.net_end()
	else:
		node.queue_free()

# --- moving things -----------------------------------------------------------------------------------------------------

func track(node: Node3D) -> void:
	var id: int = node.get_meta(&"net_id", 0)
	if id == 0:
		if not node.has_meta(&"net_hash"):
			push_error("NetShare.track: spawn or sync %s first" % node)
			return
		id = int(node.get_meta(&"net_hash")) | TRACK_KEY
	var t := Track.new()
	t.node = node
	t.last = node.global_transform if node.is_inside_tree() else node.transform
	tracks[id] = t
	if seat != 0 and node is RigidBody3D:
		node.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		node.freeze = true

## Host: places of everything that moves. Unreliable. A resting body repeats its place now and then.
func places(time: float) -> void:
	var w := Wire.Writer.new()
	var n := 0
	var zero := origin()
	var round_no: int = net.tick / NetRules.UNITS_EVERY
	for id: int in tracks.keys():
		var t: Track = tracks[id]
		if not is_instance_valid(t.node):
			tracks.erase(id)
			continue
		if not t.node.is_inside_tree():
			continue
		var at := t.node.global_transform
		if t.last.origin.is_finite() and not at.is_equal_approx(t.last):
			t.moved = true
			t.still = 0
		else:
			t.still += 1
		t.last = at
		if not t.moved or (t.still > TRACK_STILL and (round_no + id) % 40 != 0):
			continue
		var q := at.basis.orthonormalized().get_rotation_quaternion()
		w.u32(id).u8(id >> 32).vec3(at.origin + zero)
		w.i16(roundi(q.x * 32767)).i16(roundi(q.y * 32767)).i16(roundi(q.z * 32767)).i16(roundi(q.w * 32767))
		n += 1
		if w.size() > NetRules.PACKET - 40:
			_send_places(time, n, w)
			w = Wire.Writer.new()
			n = 0
	if n > 0:
		_send_places(time, n, w)

func _send_places(time: float, n: int, w: Wire.Writer) -> void:
	net.send_fast(Wire.Writer.new().u8(Wire.Msg.PLACES).f64(time).u8(n).bytes(w.data()).data())

func receive_places(r: Wire.Reader) -> void:
	var time := r.f64()
	for i in r.u8():
		var id := r.u32()
		id |= r.u8() << 32
		var at := r.vec3()
		var q := Quaternion(r.i16() / 32767.0, r.i16() / 32767.0, r.i16() / 32767.0, r.i16() / 32767.0)
		if r.bad or not at.is_finite() or q.length_squared() < 0.5:
			return
		var t: Track = tracks.get(id)
		if t != null:
			t.stream.push(time, {"pos": at, "vel": Vector3.ZERO, "yaw": 0.0, "pitch": 0.0, "quat": q.normalized()})

func show_places(time: float) -> void:
	var zero := origin()
	for id: int in tracks.keys():
		var t: Track = tracks[id]
		if not is_instance_valid(t.node):
			tracks.erase(id)
			continue
		var s := t.stream.sample(time)
		if not s.is_empty() and t.node.is_inside_tree():
			t.node.global_transform = Transform3D(Basis(s["quat"] as Quaternion).scaled(t.node.global_basis.get_scale()), (s["pos"] as Vector3) - zero)

# --- stream ------------------------------------------------------------------------------------------------------------

func _put(piece: Wire.Writer) -> void:
	if _out.size() > 0 and _out.size() + piece.size() > NetRules.PACKET:
		flush()
	_out.bytes(piece.data())

func flush() -> void:
	if _out.size() == 0:
		return
	var type: int = Wire.Msg.SHARE if seat == 0 else Wire.Msg.ASK
	var packet := Wire.Writer.new().u8(type).bytes(_out.data()).data()
	_out = Wire.Writer.new()
	net.send_sure(packet)

## Host: the guest is ready. Everything that exists goes out once, from now on only changes.
func baseline() -> void:
	live = false
	scan()
	_out = Wire.Writer.new()
	live = true
	_put(Wire.Writer.new().u8(Sub.RESET))
	for id: int in spawned:
		_send_spawn(id)
	for h: int in memory:
		_values(h, memory[h])
	for t: Track in tracks.values():
		t.still = 0
	flush()

func receive(r: Wire.Reader) -> bool:
	while r.left() > 0 and not r.bad:
		var sub := r.u8()
		if seat == 0 and sub != Sub.CALL:
			return false              # a guest may ask, nothing else
		match sub:
			Sub.VALUES:
				var h := r.u32()
				var values: Variant = r.variant()
				if r.bad or not values is Dictionary:
					return false
				if not memory.has(h):
					memory[h] = {}
				(memory[h] as Dictionary).merge(values, true)
				if entries.has(h):
					_apply(entries[h], values)
			Sub.CALL:
				var h := r.u32()
				var index := r.u8()
				var args: Variant = r.variant()
				if r.bad or not args is Array:
					return false
				_call(h, index, args)
			Sub.SPAWN:
				var w := {"id": r.u32(), "kind": StringName(r.text()), "parent": r.text(), "data": r.variant()}
				if r.bad or not w["data"] is Dictionary:
					return false
				_make(w)
			Sub.END:
				var id := r.u32()
				if not r.bad:
					_end(id)
			Sub.RESET:
				for id: int in spawned.keys():
					_end(id)
				_waiting.clear()
				memory.clear()
			_:
				return false
	return not r.bad
