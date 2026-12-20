class_name NetClock
extends RefCounted
## Client-side timing against the host: round trip time (EWMA over ping / pong), jitter, and the offset between the
## host's simulation time and the local clock. The offset keeps the smallest delay seen in a window (the packet that
## was least delayed), so a remote entity can be shown a fixed interpolation delay behind the host without depending
## on the RTT estimate. All inputs take `now` in seconds so tests can drive it with a fake clock.

const PING_INTERVAL := 0.5
const OFFSET_WINDOW := 3.0   ## seconds the minimum filter looks back
const RTT_GAIN := 0.125

var rtt := 0.0               ## smoothed round trip, seconds
var jitter := 0.0            ## smoothed |sample - rtt|
var has_rtt := false
var _next_ping := 0.0
var _offsets: Array = []     ## [local_time, host_time - local_time]
var host_time_at_last_snap := 0.0
var local_time_at_last_snap := 0.0

func should_ping(now: float) -> bool:
	if now >= _next_ping:
		_next_ping = now + PING_INTERVAL
		return true
	return false

func on_pong(sent: float, now: float) -> void:
	var sample := maxf(now - sent, 0.0)
	if not has_rtt:
		rtt = sample
		has_rtt = true
	else:
		jitter += (absf(sample - rtt) - jitter) * RTT_GAIN
		rtt += (sample - rtt) * RTT_GAIN

## A snapshot stamped `host_time` (seconds of host simulation) arrived at local time `now`.
func on_snapshot(host_time: float, now: float) -> void:
	host_time_at_last_snap = host_time
	local_time_at_last_snap = now
	_offsets.append([now, host_time - now])
	while _offsets.size() > 1 and now - float((_offsets[0] as Array)[0]) > OFFSET_WINDOW:
		_offsets.pop_front()

## host time - local time for the least delayed packet of the window (a negative number: the host is "behind" by the
## one-way delay). 0 before the first snapshot.
func offset() -> float:
	if _offsets.is_empty():
		return 0.0
	var m := INF
	for o: Array in _offsets:
		m = minf(m, float(o[1]))
	return m

## The host time to render remote entities at: `delay` behind the freshest data, as seen by the least delayed packet.
func render_time(now: float, delay: float) -> float:
	return now + offset() - delay

## Estimated host simulation time right now (adds half the RTT to the least delayed packet's time).
func host_time_now(now: float) -> float:
	return now + offset() + rtt * 0.5

## Ticks a command should lead the host by to arrive in time: half RTT + jitter + one tick. Informational for now.
func lead_ticks() -> int:
	return int(ceil((rtt * 0.5 + jitter) * Wire.TICK_RATE)) + 1
