class_name NetClock
extends RefCounted
## The clock of the other PC, learned from the time stamps of its packets. Every packet says "sent at T"; the one that
## travelled fastest within the last seconds tells the difference best. Also round trip time and jitter from ping and pong.

const WINDOW := 4.0          ## s a fast packet is believed
const GAIN := 0.125
const SLEW := 0.08           ## s the difference may drift per second, so that nothing jumps on the screen
const SNAP := 0.4            ## s of error that is corrected at once

var rtt := 0.0
var jitter := 0.0
var has_rtt := false
var _seen: Array[Vector2] = []      ## (local time, difference), differences falling
var _shown := 0.0
var _shown_at := -1.0

## Answers that waited while a PC was loading say nothing about the line.
func forget_rtt() -> void:
	has_rtt = false
	rtt = 0.0
	jitter = 0.0

func on_pong(sent: float, now: float) -> void:
	var sample := maxf(now - sent, 0.0)
	if not has_rtt:
		rtt = sample
		has_rtt = true
		return
	jitter += (absf(sample - rtt) - jitter) * GAIN
	rtt += (sample - rtt) * GAIN

func on_packet(sent_there: float, now: float) -> void:
	var diff := sent_there - now
	while not _seen.is_empty() and _seen[-1].y <= diff:
		_seen.pop_back()
	_seen.append(Vector2(now, diff))
	while now - _seen[0].x > WINDOW:
		_seen.pop_front()

func ready() -> bool:
	return not _seen.is_empty()

## Time there minus time here, minus the shortest way.
func offset() -> float:
	return _seen[0].y if not _seen.is_empty() else 0.0

func render_time(now: float, delay: float) -> float:
	var want := offset()
	if _shown_at < 0.0 or absf(want - _shown) > SNAP:
		_shown = want
	else:
		_shown = move_toward(_shown, want, SLEW * maxf(0.0, now - _shown_at))
	_shown_at = now
	return now + _shown - delay
