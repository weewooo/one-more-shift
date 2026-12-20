class_name GenProf
extends RefCounted

static var on := false
static func t() -> int: return 0
static func mark(_label: String, _t0: int, _min_ms := 1.0) -> void: pass
static func note(_label: String) -> void: pass
static func frame_check(_dt_ms: float, _limit_ms := 16.7) -> void: pass
