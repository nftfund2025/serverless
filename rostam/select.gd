extends Control
# Mode choice (AI or online 1 v 1), then the lobby / hero choice with the 7-item picker.
# AI: the pick goes to arena.tscn as before (Engine meta "player_hero", "player_queue").
# Online: host or join over ENet; both players pick a hero and a queue; the match sync is the next step.

const HEROES := [["rostam", "رستم"], ["esfandiar", "اسفندیار"], ["gordafarid", "گردآفرید"]]
const SLOTS := 7
const RELAY_URL := "wss://shahnameh.onrender.com"
const GAME_URL := "wss://shahnameh.onrender.com"   # the dedicated game server (see game_server.gd)
var game_mode := false

var C := {}                 # constants of arena.gd: ITEMS, QUEUE_ROSTAM, QUEUE_ESF, QUEUE_GORD
var hero := ""              # "" until a hero is tapped
var picked: Array = []
var hero_btns := {}
var picker: VBoxContainer
var screen: VBoxContainer   # the mode / lobby / ready panels
var status: Label
var ip_edit: LineEdit
var port_edit: LineEdit
var online := false         # true after the online choice
var is_host := false
var remote_hero := ""
var remote_queue: Array = []
var local_sent := false
var _going := false
var _search_id := 0


func _ready():
	if OS.has_feature("dedicated_server") or "--server" in OS.get_cmdline_user_args() or "--server" in OS.get_cmdline_args():
		get_tree().change_scene_to_file.call_deferred("res://game_server.tscn")   # the exported server runs the game server
		return
	C = load("res://arena.gd").get_script_constant_map()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.08, 0.07, 0.1)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 28)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.custom_minimum_size = Vector2(1000, 0)
	center.add_child(row)
	screen = VBoxContainer.new()
	screen.add_theme_constant_override("separation", 14)
	screen.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(screen)
	picker = VBoxContainer.new()
	picker.add_theme_constant_override("separation", 10)
	picker.custom_minimum_size = Vector2(470, 0)
	row.add_child(picker)
	show_mode()


func _label(text: String, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color(1.0, 0.92, 0.7))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _style(b: Button) -> void:
	b.add_theme_font_size_override("font_size", 24)
	b.add_theme_color_override("font_color", Color(1.0, 0.92, 0.7))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.13, 0.1, 0.07, 0.95)
	sb.border_color = Color(1.0, 0.82, 0.35)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(14)
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, sb)
	var sel := sb.duplicate()
	sel.bg_color = Color(0.32, 0.22, 0.08, 0.98)
	b.add_theme_stylebox_override("normal", sel if b.get_meta("selected", false) else sb)


func _button(text: String, cb: Callable, w := 360.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, 80)
	_style(b)
	b.pressed.connect(cb)
	return b


func _clear_screen() -> void:
	for c in screen.get_children():
		c.queue_free()


# ---------- mode: AI or online ----------

func show_mode() -> void:
	online = false
	_clear_screen()
	_clear_picker()
	screen.add_child(_label("حالت بازی", 34))
	screen.add_child(_button("بازی با هوش مصنوعی", show_heroes))
	screen.add_child(_button("آنلاین ۱ بر ۱", show_lobby))


func _clear_picker() -> void:
	for c in picker.get_children():
		c.queue_free()


# ---------- AI: hero choice and picker ----------

func show_heroes() -> void:
	_clear_screen()
	screen.add_child(_label("انتخاب قهرمان", 34))
	hero_btns.clear()
	for h in HEROES:
		var b := Button.new()
		b.text = h[1]
		b.custom_minimum_size = Vector2(260, 96)
		b.expand_icon = true
		b.icon = load("res://ui/icons/hero_%s.png" % h[0]) if ResourceLoader.exists("res://ui/icons/hero_%s.png" % h[0]) else null
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_style(b)
		b.pressed.connect(_pick.bind(h[0]))
		screen.add_child(b)
		hero_btns[h[0]] = b
	screen.add_child(_button("بازگشت", show_mode, 260))
	_refresh()


func _pick(id: String) -> void:
	hero = id
	picked = []
	for f in _default_queue(id):
		picked.append(f)
	_refresh()


func _default_queue(id: String) -> Array:
	if id == "esfandiar":
		return C.QUEUE_ESF
	if id == "gordafarid":
		return C.QUEUE_GORD
	return C.QUEUE_ROSTAM


func _item(flag: String) -> Dictionary:
	for it in C.ITEMS:
		if it.flag == flag:
			return it
	return {}


func _tex(it: Dictionary) -> Texture2D:
	var path := "res://items/%s.png" % String(it.flag).trim_prefix("has_")
	if ResourceLoader.exists(path):
		return load(path)
	var icon := "res://ui/icons/%s.png" % it.icon
	return load(icon) if ResourceLoader.exists(icon) else null


func _refresh() -> void:
	for k in hero_btns:
		hero_btns[k].set_meta("selected", k == hero)
		_style(hero_btns[k])
	_clear_picker()
	if hero == "":
		picker.add_child(_label("قهرمان را انتخاب کن", 22))
		return
	picker.add_child(_label("%d آیتم خرید خودکار (به ترتیب)" % SLOTS, 22))
	var slots := HBoxContainer.new()
	slots.alignment = BoxContainer.ALIGNMENT_CENTER
	slots.add_theme_constant_override("separation", 6)
	picker.add_child(slots)
	for i in SLOTS:
		var b := Button.new()
		b.custom_minimum_size = Vector2(60, 60)
		b.expand_icon = true
		if i < picked.size():
			var it := _item(picked[i])
			b.icon = _tex(it)
			b.tooltip_text = it.name_fa
			b.pressed.connect(_remove.bind(i))
		else:
			b.text = str(i + 1)
		_style(b)
		slots.add_child(b)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(460, 300)
	picker.add_child(sc)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	sc.add_child(grid)
	for it in C.ITEMS:
		var h: String = it.get("hero", "")
		if h != "" and h != hero:
			continue
		var cell := VBoxContainer.new()
		var b := Button.new()
		b.icon = _tex(it)
		b.expand_icon = true
		b.custom_minimum_size = Vector2(60, 60)
		b.tooltip_text = it.name_fa
		b.disabled = picked.has(it.flag) or picked.size() >= SLOTS
		b.modulate = Color(1, 1, 1, 0.35) if b.disabled else Color(1, 1, 1, 1)
		if not b.disabled:
			b.pressed.connect(_add.bind(it.flag))
		cell.add_child(b)
		var lb := Label.new()
		lb.text = it.name_fa
		lb.add_theme_font_size_override("font_size", 10)
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lb.custom_minimum_size = Vector2(66, 0)
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cell.add_child(lb)
		grid.add_child(cell)
	var start := Button.new()
	start.text = "تأیید" if online else "شروع بازی"
	start.custom_minimum_size = Vector2(220, 54)
	start.disabled = picked.size() != SLOTS or (online and local_sent)
	_style(start)
	start.pressed.connect(_start)
	picker.add_child(start)


func _add(flag: String) -> void:
	if picked.size() < SLOTS and not picked.has(flag):
		picked.append(flag)
	_refresh()


func _remove(i: int) -> void:
	picked.remove_at(i)
	_refresh()


func _start() -> void:
	if hero == "" or picked.size() != SLOTS:
		return
	if game_mode:
		_game_link().send_hello(hero, picked.duplicate())
		_set_status("منتظر حریف...")
		return
	if online:
		_send_choice()
		return
	Engine.set_meta("player_hero", hero)
	Engine.set_meta("player_queue", picked.duplicate())
	get_tree().change_scene_to_file("res://arena.tscn")


# ---------- online: lobby ----------

func show_lobby() -> void:
	_clear_screen()
	_clear_picker()
	screen.add_child(_label("آنلاین ۱ بر ۱", 34))
	ip_edit = LineEdit.new()
	ip_edit.text = RELAY_URL
	ip_edit.placeholder_text = "آدرس سرور (wss://...)"
	ip_edit.custom_minimum_size = Vector2(440, 56)
	screen.add_child(ip_edit)
	screen.add_child(_button("بازی روی سرور بازی", find_game_match, 440))
	screen.add_child(_button("جستجوی حریف (رله‌ی قدیمی)", find_match, 440))
	screen.add_child(_button("بازگشت", show_mode, 260))
	status = _label("", 18)
	screen.add_child(status)


# the game server: connect first; the hero and items are sent when the player presses start
func _game_link() -> Node:
	var g := get_tree().root.get_node_or_null("GameLink")
	if g == null:
		g = load("res://game_link.gd").new()
		g.name = "GameLink"
		get_tree().root.add_child(g)
	return g


func find_game_match() -> void:
	var g := _game_link()
	game_mode = true
	if not g.start_client.is_connected(_on_game_start):
		g.start_client.connect(_on_game_start)
		g.connected_to_game.connect(func(): _set_status("به سرور بازی وصل شد. هیرو و آیتم‌ها را انتخاب کنید و شروع را بزنید"))
		g.connect_failed.connect(func(): _set_status("اتصال به سرور بازی برقرار نشد. آدرس را بررسی کنید و دوباره امتحان کنید"))
	var url: String = GAME_URL
	_set_status("در حال اتصال به سرور بازی...")
	var err: int = g.connect_game(url)
	if err != OK:
		_set_status("آدرس نامعتبر است (کد %d)" % err)
		return
	show_heroes()


# the server has seated both players and the match starts
func _on_game_start(side: int, h0: String, h1: String, q0: Array, q1: Array) -> void:
	var g := _game_link()
	var other: String = h1 if side == 0 else h0
	var other_q: Array = q1 if side == 0 else q0
	Engine.set_meta("game_client", true)
	Engine.set_meta("game_link", g)
	Engine.set_meta("game_side", side)
	Engine.set_meta("player_hero", hero)
	Engine.set_meta("player_queue", picked.duplicate())
	Engine.set_meta("net_remote_hero", other)
	Engine.set_meta("net_remote_queue", other_q.duplicate())
	get_tree().change_scene_to_file.call_deferred("res://arena.tscn")


func _set_status(text: String) -> void:
	if status != null:
		status.text = text


func _relay() -> Node:
	var r := get_tree().root.get_node_or_null("NetRelay")
	if r == null:
		r = load("res://net_relay.gd").new()
		r.name = "NetRelay"
		get_tree().root.add_child(r)
	return r


# connects to the relay; the server pairs two players and tells each one whether it hosts the match
func find_match() -> void:
	var relay := _relay()
	if not relay.matched.is_connected(_on_matched):
		relay.matched.connect(_on_matched)
		relay.gone.connect(func(): _set_status("حریف از نبرد خارج شد"))
		relay.failed.connect(func(): _set_status("اتصال به سرور برقرار نشد. آدرس را بررسی کنید و دوباره امتحان کنید"))
		relay.connected.connect(func(): _set_status("به سرور وصل شد؛ منتظر حریف..."))
	var err: int = relay.join(ip_edit.text.strip_edges())
	if err != OK:
		_set_status("آدرس نامعتبر است (کد %d)" % err)
		return
	_search_id += 1
	var my_id := _search_id
	_set_status("در حال اتصال به سرور...")
	# a free server may be asleep: after a while, say so instead of waiting forever
	get_tree().create_timer(60.0).timeout.connect(func():
		if my_id == _search_id and not online:
			_set_status("پاسخی از سرور نیامد. سرور رایگان ممکن است در حال بیدار شدن باشد؛ چند دقیقه بعد دوباره امتحان کنید"))


func _on_matched(is_host_role: bool) -> void:
	is_host = is_host_role
	_enter_online()


func _enter_online() -> void:
	local_sent = false
	remote_hero = ""
	remote_queue = []
	show_heroes()
	online = true
	_refresh()
	screen.add_child(_label("آنلاین: حریف متصل است", 18))


# each side sends its hero and queue; when both have them the lobby shows the ready state
func _send_choice() -> void:
	local_sent = true
	rpc("_net_choice", hero, picked.duplicate())
	_refresh()
	_check_ready()


@rpc("any_peer", "reliable")
func _net_choice(h: String, q: Array) -> void:
	remote_hero = h
	remote_queue = q
	_check_ready()


func _check_ready() -> void:
	if not (local_sent and remote_hero != ""):
		return
	_clear_screen()
	_clear_picker()
	screen.add_child(_label("آماده‌ی نبرد", 34))
	screen.add_child(_label("شما: %s" % _hero_name(hero), 22))
	screen.add_child(_label("حریف: %s" % _hero_name(remote_hero), 22))
	screen.add_child(_label("نبرد آنلاین تا چند لحظه‌ی دیگر شروع می‌شود...", 16))
	get_tree().create_timer(1.0).timeout.connect(_go_online)


func _hero_name(id: String) -> String:
	for h in HEROES:
		if h[0] == id:
			return h[1]
	return id


# both players are ready: the match starts with the online sync (arena.gd reads these metas)
func _go_online() -> void:
	if _going:
		return
	_going = true
	Engine.set_meta("net_role", "host" if is_host else "client")
	Engine.set_meta("net_remote_hero", remote_hero)
	Engine.set_meta("net_remote_queue", remote_queue.duplicate())
	Engine.set_meta("player_hero", hero)
	Engine.set_meta("player_queue", picked.duplicate())
	get_tree().change_scene_to_file("res://arena.tscn")
