extends Node
# network link between the game server and the players (direct WebSocket, not the pairing relay)

signal input_in(side: int, dir: Vector2, atk: bool, seq: int)
signal cmd_in(side: int, name: String)
signal match_ready(hero0: String, hero1: String, q0: Array, q1: Array)
signal start_client(side: int, hero0: String, hero1: String, q0: Array, q1: Array)
signal snap_in(data: Dictionary)
signal connected_to_game
signal connect_failed

var is_server := false
var peer_side := {}          # server: peer id -> side (0 or 1)
var side_hello := {}         # server: side -> {hero, queue}
var match_started := false
var my_side := -1            # client: our side
var my_hello := {"hero": "rostam", "queue": []}
var last_snap := {}
var last_snap_time := -1.0


func serve_game(port: int) -> int:
	is_server = true
	var peer := WebSocketMultiplayerPeer.new()
	var err := peer.create_server(port)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	return OK


func connect_game(url: String) -> int:
	var peer := WebSocketMultiplayerPeer.new()
	var err := peer.create_client(url)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	if not multiplayer.connected_to_server.is_connected(_on_connected):
		multiplayer.connected_to_server.connect(_on_connected)
		multiplayer.connection_failed.connect(func(): connect_failed.emit())
	return OK


# client: our hero and item order, sent once the player has chosen them
func send_hello(hero: String, queue: Array) -> void:
	my_hello = {"hero": hero, "queue": queue}
	rpc_id(1, "_c2s", "hello", [hero, queue])


func _on_peer_connected(id: int) -> void:
	for s in [0, 1]:
		if not peer_side.values().has(s):
			peer_side[id] = s
			rpc_id(id, "_s2c", "side", [s])
			return
	# the room is full: a third player is not seated


func _on_peer_disconnected(id: int) -> void:
	peer_side.erase(id)


func _on_connected() -> void:
	connected_to_game.emit()


# server: start the match once both heroes are known
func send_start(hero0: String, hero1: String, q0: Array, q1: Array) -> void:
	for id in peer_side.keys():
		rpc_id(id, "_s2c", "start", [peer_side[id], hero0, hero1, q0, q1])


# server: the state of both heroes, to both players
func send_snap(data: Dictionary) -> void:
	for id in peer_side.keys():
		rpc_id(id, "_snap", data)


# client: our input for this tick
func send_input(dir: Vector2, atk: bool, seq: int) -> void:
	rpc_id(1, "_in", dir, atk, seq)


# client: a one-shot ability or attack
func send_cmd(name: String) -> void:
	rpc_id(1, "_c2s", "cmd", [name])


@rpc("any_peer", "reliable")
func _c2s(kind: String, args: Array) -> void:
	if not is_server:
		return
	var id := multiplayer.get_remote_sender_id()
	if not peer_side.has(id):
		return
	var side: int = peer_side[id]
	match kind:
		"hello":
			side_hello[side] = {"hero": String(args[0]), "queue": args[1] as Array}
			if side_hello.size() == 2 and not match_started:
				match_started = true
				match_ready.emit(side_hello[0].hero, side_hello[1].hero, side_hello[0].queue, side_hello[1].queue)
		"cmd":
			if match_started:
				cmd_in.emit(side, String(args[0]))


@rpc("any_peer", "unreliable")
func _in(dir: Vector2, atk: bool, seq: int) -> void:
	if not is_server:
		return
	var id := multiplayer.get_remote_sender_id()
	if peer_side.has(id) and match_started:
		input_in.emit(peer_side[id], dir, atk, seq)


@rpc("authority", "reliable")
func _s2c(kind: String, args: Array) -> void:
	match kind:
		"side":
			my_side = int(args[0])
		"start":
			start_client.emit(int(args[0]), String(args[1]), String(args[2]), args[3] as Array, args[4] as Array)


@rpc("authority", "unreliable")
func _snap(data: Dictionary) -> void:
	last_snap = data
	last_snap_time = Time.get_ticks_msec() / 1000.0
	snap_in.emit(data)
