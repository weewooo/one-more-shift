class_name SimLink
extends NetTransport
## Wraps a NetTransport and degrades the link it sees: one-way delay (rtt / 2), uniform jitter, loss. Unreliable packets
## can be dropped and reordered; reliable packets are only delayed and stay in order (as ENet / SCTP would deliver them).
## Put it on one end of a connection and the whole path (both directions) behaves like `rtt` +- `jitter` with `loss`.

var inner: NetTransport
var rtt := 0.1            ## seconds
var jitter := 0.0         ## seconds: total RTT varies by +-jitter (each direction +-jitter / 2)
var loss := 0.0           ## 0..1, unreliable only, each direction
var rng := RandomNumberGenerator.new()
var now_fn := Callable()  ## test hook: returns seconds; default is the wall clock
var dropped := 0
var _out: Array = []      ## [due, peer, channel, reliable, data]
var _in: Array = []       ## [due, peer, channel, data]
var _last_out_rel := {}   ## peer -> last due of a reliable packet (keeps reliable ordering)
var _last_in_rel := {}

func _init(wrapped: NetTransport, rtt_s := 0.1, jitter_s := 0.0, loss_frac := 0.0, seed_value := 0) -> void:
	inner = wrapped
	rtt = rtt_s
	jitter = jitter_s
	loss = loss_frac
	if seed_value != 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	needs_hard_exit = wrapped.needs_hard_exit
	inner.peer_connected.connect(func(id: int) -> void:
		local_id = inner.local_id
		peer_connected.emit(id))
	inner.peer_disconnected.connect(func(id: int) -> void: peer_disconnected.emit(id))

## Parses the `--net-sim=rtt_ms,jitter_ms,loss_percent` value.
static func parse(spec: String) -> Dictionary:
	var p := spec.split(",")
	return {
		"rtt": float(p[0]) / 1000.0 if p.size() > 0 else 0.0,
		"jitter": float(p[1]) / 1000.0 if p.size() > 1 else 0.0,
		"loss": float(p[2]) / 100.0 if p.size() > 2 else 0.0,
	}

func _now() -> float:
	return now_fn.call() if now_fn.is_valid() else Time.get_ticks_usec() / 1000000.0

func _delay() -> float:
	return maxf(0.0, rtt * 0.5 + rng.randf_range(-jitter * 0.5, jitter * 0.5))

func open_host(cfg: Dictionary) -> Error:
	var e := inner.open_host(cfg)
	local_id = inner.local_id
	return e

func open_client(cfg: Dictionary) -> Error:
	var e := inner.open_client(cfg)
	local_id = inner.local_id
	return e

func send(peer: int, channel: int, reliable: bool, data: PackedByteArray) -> void:
	tx_bytes += data.size()
	tx_packets += 1
	if not reliable and loss > 0.0 and rng.randf() < loss:
		dropped += 1
		return
	var due := _now() + _delay()
	if reliable:
		due = maxf(due, float(_last_out_rel.get(peer, 0.0)) + 0.000001)
		_last_out_rel[peer] = due
	_out.append([due, peer, channel, reliable, data])

func poll() -> void:
	inner.poll()
	var t := _now()
	for pkt: Array in inner.take_packets():
		var from: int = pkt[0]
		# reliable-vs-unreliable is not visible on receive; the channel decides (CH_UNRELIABLE is the lossy one)
		var rel: bool = pkt[1] != CH_UNRELIABLE
		if not rel and loss > 0.0 and rng.randf() < loss:
			dropped += 1
			continue
		var due := t + _delay()
		if rel:
			due = maxf(due, float(_last_in_rel.get(from, 0.0)) + 0.000001)
			_last_in_rel[from] = due
		_in.append([due, from, pkt[1], pkt[2]])
	var keep: Array = []
	for o: Array in _out:
		if o[0] <= t:
			inner.send(o[1], o[2], o[3], o[4])
		else:
			keep.append(o)
	_out = keep

func take_packets() -> Array:
	var t := _now()
	var ready: Array = []
	var keep: Array = []
	for p: Array in _in:
		if p[0] <= t:
			ready.append(p)
		else:
			keep.append(p)
	_in = keep
	ready.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var out: Array = []
	for p: Array in ready:
		rx_bytes += (p[3] as PackedByteArray).size()
		rx_packets += 1
		out.append([p[1], p[2], p[3]])
	return out

func disconnect_peer(id: int) -> void:
	inner.disconnect_peer(id)

func close() -> void:
	inner.close()
	_out.clear()
	_in.clear()

func is_open() -> bool:
	return inner.is_open()

func status() -> int:
	return inner.status()

func stats() -> Dictionary:
	var s := super.stats()
	s["dropped"] = dropped
	return s
