class_name NetInputSource
extends InputSource
## Host side of a remote player: a jitter buffer of the commands the client sent. The host executes them strictly in
## sequence (`pop()` returns the next one or null = wait), so the host body follows exactly the commands the client
## predicted with. A missing command is waited for; only after GAP_LIMIT ticks is it replaced by a repeat of the last one
## (counted in `gaps`, and the client then reconciles).

const MAX_AHEAD := 64      ## commands accepted beyond the next expected sequence number
const TARGET_DEPTH := 3    ## contiguous commands wanted before (re)starting execution
const HI_DEPTH := 8        ## above this the host executes two commands per tick to catch up
const GAP_LIMIT := 12      ## ticks to wait for a missing sequence number

enum Push { OK = 0, OLD = 1, FAR = 2 }

var next_seq := 0          ## sequence number executed next
var ack_seq := -1          ## last executed sequence number
var pending := {}          ## seq -> InputCmd
var last := InputCmd.new()
var buffering := true
var starve := 0
var stalls := 0
var gaps := 0
var dups := 0
var executed := 0
var _credit := 0

## Keep the first flight small until an authoritative ack proves the host is simulating.
## Later flights leave room in the receive window even if the host stalls again.
static func can_predict(next: int, ack: int) -> bool:
	var limit := HI_DEPTH if ack < 0 else MAX_AHEAD - Wire.MAX_CMDS_PER_PACKET
	return next - (ack + 1) < limit

## Called once per host physics tick. Catch-up spends missed ticks only. A peer cannot
## bank loading time or move twice as fast by keeping the input queue full.
func begin_tick() -> void:
	_credit = mini(_credit + 1, HI_DEPTH if executed > 0 else 1)

func _init() -> void:
	drives_look = true

func push(c: InputCmd) -> int:
	if c.seq < next_seq or pending.has(c.seq):
		dups += 1
		return Push.OLD
	if c.seq >= next_seq + MAX_AHEAD:
		return Push.FAR
	pending[c.seq] = c
	return Push.OK

func depth() -> int:
	var n := 0
	while pending.has(next_seq + n):
		n += 1
	return n

## Next command to execute, or null when the buffer is (re)filling or a gap is being waited out.
func pop() -> InputCmd:
	if _credit == 0:
		return null
	if buffering:
		if depth() < TARGET_DEPTH and not (pending.has(next_seq) and pending.size() >= TARGET_DEPTH):
			# a hole at the head with newer commands behind it: wait it out like any gap instead of buffering forever
			if not pending.is_empty() and not pending.has(next_seq):
				starve += 1
				if starve >= GAP_LIMIT:
					buffering = false
					return _fill_gap()
			stalls += 1
			return null
		buffering = false
	var c: InputCmd = pending.get(next_seq)
	if c != null:
		pending.erase(next_seq)
	else:
		if pending.is_empty():
			buffering = true
			stalls += 1
			return null
		starve += 1
		if starve < GAP_LIMIT:
			stalls += 1
			return null
		return _fill_gap()
	return _run(c)

func _fill_gap() -> InputCmd:
	gaps += 1
	return _run(last.repeated(next_seq))

func _run(c: InputCmd) -> InputCmd:
	starve = 0
	last = c
	_credit -= 1
	ack_seq = c.seq
	next_seq = c.seq + 1
	executed += 1
	return c

func sample(tick: int) -> InputCmd:
	return last.repeated(tick)
