extends Node
# Online relay over WebSocket (wss on Render). The server pairs two clients and forwards their messages.
# The same script runs on the server (is_server = true) and on the phones.

signal msg(kind: String, args: Array)
signal matched(is_host: bool)
signal gone()
signal failed()
signal connected()

var is_server := false
var rooms := {}            # server: peer id -> partner peer id
var waiting: Array = []    # server: peers waiting for a partner


func serve(port: int) -> int:
	is_server = true
	var peer := WebSocketMultiplayerPeer.new()
	var err := peer.create_server(port)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	return OK


func join(url: String) -> int:
	var peer := WebSocketMultiplayerPeer.new()
	var err := peer.create_client(url)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	if not multiplayer.connection_failed.is_connected(_on_failed):
		multiplayer.connection_failed.connect(_on_failed)
		multiplayer.connected_to_server.connect(func(): connected.emit())
	return OK


func send(kind: String, args: Array) -> void:
	rpc_id(1, "_fwd", kind, args)


func _on_failed() -> void:
	failed.emit()


func _on_peer_connected(id: int) -> void:
	waiting.append(id)
	if waiting.size() >= 2:
		var a: int = waiting.pop_front()
		var b: int = waiting.pop_front()
		rooms[a] = b
		rooms[b] = a
		rpc_id(a, "_matched", true)
		rpc_id(b, "_matched", false)


func _on_peer_disconnected(id: int) -> void:
	waiting.erase(id)
	if rooms.has(id):
		var other: int = rooms[id]
		rooms.erase(id)
		rooms.erase(other)
		rpc_id(other, "_gone")


@rpc("any_peer", "reliable")
func _fwd(kind: String, args: Array) -> void:
	if not is_server:
		return
	var sender := multiplayer.get_remote_sender_id()
	if rooms.has(sender):
		rpc_id(rooms[sender], "_deliver", kind, args)


@rpc("authority", "reliable")
func _deliver(kind: String, args: Array) -> void:
	msg.emit(kind, args)


@rpc("authority", "reliable")
func _matched(is_host: bool) -> void:
	matched.emit(is_host)


@rpc("authority", "reliable")
func _gone() -> void:
	gone.emit()
