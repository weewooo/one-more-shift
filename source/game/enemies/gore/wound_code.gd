class_name WoundCode
extends RefCounted
## The wounds of one actor as 32 bits: six zones of 3 bits (0 to 3 = stage, 4 = severed), the cut of each limb in 2 bits
## (WoundModel.Cut), 4 bits for the last kind, 2 spare bits that must be zero. State, not events: a lost packet repairs
## itself with the next one.

static func pack(model: WoundModel) -> int:
	var code := 0
	for i in WoundModel.ZONES.size():
		code |= int(model.stages.get(WoundModel.ZONES[i], 0)) << (i * 3)
	for i in 4:
		code |= int(model.cuts.get(WoundModel.ZONES[i + 2], 0)) << (18 + i * 2)
	var last := 0
	for zone in model.kinds:
		last = maxi(last, WoundModel.KINDS.find(model.kinds[zone]))
	return code | (last << 26)

static func valid(code: int) -> bool:
	if code < 0 or code >> 30 != 0 or (code >> 26) & 15 >= WoundModel.KINDS.size() or (code >> 3) & 7 > 3:
		return false
	for i in 6:
		if (code >> (i * 3)) & 7 > WoundModel.SEVERED:
			return false
	for i in 4:
		if (code >> (18 + i * 2)) & 3 > WoundModel.Cut.FOOT:
			return false
	return true

static func stage_in(code: int, index: int) -> int:
	return (code >> (index * 3)) & 7

static func cut_in(code: int, index: int) -> int:
	return (code >> (14 + index * 2)) & 3 if index >= 2 else 0

static func kind_in(code: int) -> StringName:
	return WoundModel.KINDS[(code >> 26) & 15]
