extends Node
# Online 1 v 1 sync through the relay. The host simulates both heroes (its own, and the client's as "E").
# The client sends its joystick direction, predicts its own hero, and shows the host's hero from snapshots,
# interpolated INTERP_DELAY seconds back.

const SNAP_HZ := 20.0
const INPUT_HZ := 30.0
const PING_EVERY := 1.0
const INTERP_DELAY := 0.1

var is_host := false
var remote_dir := Vector2.ZERO      # host: the client's joystick direction
var rtt_ms := 0.0                   # client: round-trip time through the relay
var _relay: Node = null
var _clock := 0.0
var _snap_acc := 0.0
var _input_acc := 0.0
var _ping_acc := 0.0
var _buf: Array = []                # client: [time, host_hero_xz] samples
var _auth := Vector2.ZERO           # client: host's authoritative copy of the client's hero
var _has_auth := false
var remote_hp := 0.0                # the other player's hp (from their "hp" messages)
var remote_alive := true
var has_hp := false
var _hp_acc := 0.0
var _auth_time := -100.0           # clock time of the last snapshot received
var _in_time := -100.0             # host: clock time of the last input received

signal event(kind: String, data: Dictionary)   # combat events from the other player (attacks, hits, sheets)


func setup(host: bool, relay: Node) -> void:
	is_host = host
	_relay = relay
	if _relay != null and not _relay.msg.is_connected(_on_msg):
		_relay.msg.connect(_on_msg)


# sends a combat event to the other player ("atk", "hit", "dmg", "sheet")
func send_event(kind: String, data: Dictionary) -> void:
	if _relay != null:
		_relay.send("ev", [kind, data])


# sends our hp and alive state about 10 times a second
func send_state(hp: float, alive: bool, delta: float) -> void:
	if _relay == null:
		return
	_hp_acc += delta
	if _hp_acc >= 0.1:
		_hp_acc = 0.0
		_relay.send("hp", [hp, alive])


# true while snapshots keep arriving; a stale copy must not pull the hero back
func auth_fresh() -> bool:
	return _clock - _auth_time < 0.5


# host: true while the client's input keeps arriving; otherwise its hero stops
func input_fresh() -> bool:
	return _clock - _in_time < 0.5


func has_auth() -> bool:
	return _has_auth


func auth_client() -> Vector2:
	return _auth


func remote_pos() -> Vector2:
	if _buf.is_empty():
		return Vector2.ZERO
	var t := _clock - INTERP_DELAY
	if t <= _buf[0][0]:
		return _buf[0][1]
	for i in range(_buf.size() - 1):
		var a = _buf[i]
		var b = _buf[i + 1]
		if t >= a[0] and t <= b[0]:
			var k: float = (t - a[0]) / maxf(0.0001, b[0] - a[0])
			return a[1].lerp(b[1], k)
	return _buf[_buf.size() - 1][1]


# called every frame by the arena
func tick(delta: float, own_xz: Vector2, other_xz: Vector2, own_dir: Vector2) -> void:
	if _relay == null:
		return
	_clock += delta
	_ping_acc += delta
	if is_host:
		_snap_acc += delta
		if _snap_acc >= 1.0 / SNAP_HZ:
			_snap_acc = 0.0
			_relay.send("snap", [own_xz, other_xz])
	else:
		_input_acc += delta
		if _input_acc >= 1.0 / INPUT_HZ:
			_input_acc = 0.0
			_relay.send("in", [own_dir])
		if _ping_acc >= PING_EVERY:
			_ping_acc = 0.0
			_relay.send("ping", [_clock])
	while _buf.size() > 2 and _clock - _buf[1][0] > 1.0:
		_buf.pop_front()


func _on_msg(kind: String, args: Array) -> void:
	match kind:
		"in":
			if is_host:
				remote_dir = (args[0] as Vector2).limit_length(1.0)
				_in_time = _clock
		"snap":
			if not is_host:
				_buf.append([_clock, args[0] as Vector2])
				_auth = args[1] as Vector2
				_has_auth = true
				_auth_time = _clock
		"ping":
			if is_host:
				_relay.send("pong", [args[0]])
		"pong":
			if not is_host:
				rtt_ms = maxf(0.0, (_clock - float(args[0])) * 1000.0)
		"ev":
			event.emit(String(args[0]), args[1] as Dictionary)
		"hp":
			remote_hp = float(args[0])
			remote_alive = bool(args[1])
			has_hp = true
