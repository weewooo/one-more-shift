class_name WoundSync
extends RefCounted
## Wounds of a co-op crowd inside the host's snapshot. Every living body sends its state (4 bytes). A body that died stays
## in a short list for a moment, so the other client still learns that the head burst or which limb came off.
const GRAVES := 8
const KEEP_TICKS := 60        ## half a second at 120 ticks: survives lost packets
var _graves: Array[Dictionary] = []

## Host: remember the last state of a body that leaves the snapshot.
func bury(id: int, trauma: EnemyTrauma, tick: int) -> void:
	_graves.append({"id": id, "code": WoundCode.pack(trauma.model), "until": tick + KEEP_TICKS})
	if _graves.size() > GRAVES:
		_graves.pop_front()

## Host: call after the unit list was written, with the same units in the same order.
func write(w: Wire.Writer, units: Array, tick: int) -> void:
	for unit in units:
		w.u32(WoundCode.pack(unit.trauma.model))
	_graves = _graves.filter(func(g: Dictionary) -> bool: return g.until > tick)
	w.u8(_graves.size())
	for g in _graves:
		w.u16(g.id).u32(g.code)

## Client: {alive: codes in unit order, dead: id -> code}. Sets `r.bad` and returns {} on anything unexpected.
static func read(r: Wire.Reader, count: int) -> Dictionary:
	var alive := PackedInt64Array()
	for i in count:
		alive.append(r.u32())
	var graves := r.u8()
	var dead := {}
	if graves > GRAVES:
		r.bad = true
	for i in graves if not r.bad else 0:
		var id := r.u16()
		dead[id] = r.u32()
	for code: int in Array(alive) + dead.values():
		if not WoundCode.valid(code):
			r.bad = true
	return {} if r.bad else {"alive": alive, "dead": dead}
