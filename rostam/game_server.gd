extends Node
# the dedicated game server: waits for two players, starts the arena, and runs it headless
var link: Node = null
var _ready_done := false

func _ready() -> void:
	link = load("res://game_link.gd").new()
	link.name = "GameLink"
	get_tree().root.add_child.call_deferred(link)

func _process(_delta: float) -> void:
	if not _ready_done and link != null and link.is_inside_tree():
		_ready_done = true
		var env_port := OS.get_environment("PORT")
		var port: int = int(env_port) if env_port != "" else 9100
		print("game server port=", port, " err=", link.serve_game(port))
		link.match_ready.connect(_on_match)

func _on_match(h0: String, h1: String, q0: Array, q1: Array) -> void:
	print("match: side0=", h0, " side1=", h1)
	Engine.set_meta("headless_server", true)
	Engine.set_meta("game_link", link)
	Engine.set_meta("player_hero", h0)
	Engine.set_meta("net_remote_hero", h1)
	Engine.set_meta("player_queue", q0)
	Engine.set_meta("net_remote_queue", q1)
	if OS.get_environment("START_NEAR") == "1":
		Engine.set_meta("start_near", true)   # test hook: put the two heroes next to each other
	link.send_start(h0, h1, q0, q1)
	get_tree().change_scene_to_file.call_deferred("res://arena.tscn")
