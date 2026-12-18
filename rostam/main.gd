extends Node3D
# Lane Clash 3D - tilted-camera lane battle with a controllable hero (Godot 4.x)
# Characters: put Mixamo FBX files in res://assets/knight/ (see README.txt there).
# Without them the game uses simple built-in placeholder characters.

const K = 0.02                         # map pixels -> world units
const MAP = Vector2(1620, 1920)
const LANE_X = [270.0, 810.0, 1350.0]
const AGGRO = 210.0
const HERO_REACH = 45.0                  # extra reach of a hero swing (also how close an enemy must be for the hero to turn toward it)
const HERO_ARC_DOT = -0.2              # enemies behind the hero (dot < this) are not hit; -1 = full circle
const ELIXIR_RATE = 0.7
const FACE_OFFSET = 0.0                # set to PI if your Mixamo model faces the wrong way
const C_PLAYER = Color(0.25, 0.55, 1.0)
const C_ENEMY = Color(1.0, 0.35, 0.3)
const S1_CD = 6.0
const S2_CD = 9.0
const TD = preload("res://terrain_data.gd")
# ---- look of the terrain (tweak these) ----
const RELIEF = 0.55                    # 1.0 = original cliffs, smaller = gentler hills around the lanes
const SMOOTH_PASSES = 3                # blur passes on the height grid (softens the cliff walls)
const HILL_NOISE = 0.07                # random bumps on the grass areas (world units)
const LANE_H = 0.09                    # lanes are dead flat at this height (asphalt road)
const CAM_PITCH = 33.0                 # camera angle in degrees (was 50 = looking steeply down; smaller = lower camera)
const CAM_DIST = 6.39                  # distance camera <-> hero (same as the old camera)
const TOWERS_BLOCK = false             # false: nothing blocks troops on the asphalt except other troops (towers are not solid)
const TREE_H = 0.7                     # tree height factor (lower camera: tall trees would hide the troops)
const CHAR_H = 0.62                    # height of a normal troop (world units); hero = x1.3
const FX = 0.4                         # scale of effects
const TOWER_S = 0.5                    # scale of towers

var cards = [
	{"name": "Knight", "cost": 3, "hp": 450.0, "dmg": 45.0, "rng": 10.0, "speed": 65.0, "cd": 1.0, "r": 14.0,
		"bonly": false, "ranged": false, "scale": 1.0, "model": "knight", "atk_dur": 0.8, "hit_at": 0.45, "col": Color(0.55, 0.7, 1.0)},
	{"name": "Archer", "cost": 2, "hp": 160.0, "dmg": 30.0, "rng": 150.0, "speed": 72.0, "cd": 0.9, "r": 11.0,
		"bonly": false, "ranged": true, "scale": 0.85, "model": "archer", "atk_dur": 0.7, "hit_at": 0.5, "col": Color(0.4, 0.9, 0.4)},
	{"name": "Giant", "cost": 5, "hp": 1400.0, "dmg": 80.0, "rng": 8.0, "speed": 42.0, "cd": 1.4, "r": 20.0,
		"bonly": true, "ranged": false, "scale": 1.6, "model": "giant", "atk_dur": 1.0, "hit_at": 0.5, "col": Color(0.95, 0.6, 0.25)},
]
var hero_def = {"name": "Hero", "hp": 1500.0, "dmg": 70.0, "rng": 18.0, "speed": 130.0, "cd": 0.7, "r": 16.0,
	"bonly": false, "ranged": false, "scale": 1.3, "model": "hero", "atk_dur": 0.6, "hit_at": 0.45}

var paths: Array = []
var towers: Array = []
var units: Array = []
var corpses: Array = []
var projs: Array = []
var hero
var cam: Camera3D
var cam_target = Vector3.ZERO
var peek_t = 0.0
var peek_pos = Vector3.ZERO
var shake = 0.0
var tm = 0.0
var map_tex
var map_ui
var glow_tex
var char_cache = {}
var heights: PackedByteArray
var hmap := PackedFloat32Array()       # smoothed height grid actually used for mesh + unit feet
var walkb: PackedByteArray
var astar
var hero_spawn = Vector2(810, 1640)
var n_text = 0

var elixir = 5.0
var enemy_elixir = 5.0
var ai_t = 4.0
var lane_sel = 1
var over = false
var win = false
var over_t = 0.0
var respawn_t = 0.0
var s1_cd = 0.0
var s2_cd = 0.0
var msg = ""
var msg_t = 0.0

var hud: Control
var layout = {}
var touches = {}
var joy_idx = -1
var joy_center = Vector2.ZERO
var joy_vec = Vector2.ZERO
var kb_vec = Vector2.ZERO
var atk_held = false


# ----------------------------------------------------------------- classes
class Hud extends Control:
	var g

	func _init(game):
		g = game
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw():
		g.draw_hud(self)


class Tower extends RefCounted:
	var team := 0
	var pos2 := Vector2.ZERO
	var hp := 1.0
	var maxhp := 1.0
	var dmg := 55.0
	var cd := 0.9
	var timer := 0.0
	var rng := 135.0
	var r := 34.0
	var base := false
	var flash := 0.0
	var dead_fx := false
	var hit_y := 2.2
	var node: Node3D
	var body: Node3D
	var crystal: Node3D
	var halo: MeshInstance3D
	var bar_node: Node3D
	var bar_fill: MeshInstance3D
	var bar_w := 2.0


class Unit extends Node3D:
	var team := 0
	var ci := 0
	var pos2 := Vector2.ZERO
	var hp := 100.0
	var maxhp := 100.0
	var dmg := 10.0
	var rng := 10.0
	var speed := 60.0
	var cd := 1.0
	var timer := 0.0
	var r := 14.0
	var bonly := false
	var ranged := false
	var is_hero := false
	var dead := false
	var path := []
	var idx := 0
	var face := Vector2(0, -1)
	var yaw := 0.0
	var atk := 0.0
	var atk_dur := 0.6
	var hit_at := 0.45
	var pend = null
	var pend_t := 0.0
	var pend_hero := false   # a hero swing is in flight; damage is decided at the moment of impact
	var hurt := 0.0
	var recoil := Vector2.ZERO
	var moving := false
	var flash := 0.0
	var lock := 0.0
	var spin := 0.0
	var dash_t := 0.0
	var dash_dir := Vector2.ZERO
	var dash_hit := []
	var step_t := 0.0
	var hit_y := 1.1
	var walk_ws := 1.0
	var uscale := 1.0
	var ku := 0.02
	var face_off := 0.0
	var rig
	var hgt_fn
	var bar_node: Node3D
	var bar_fill: MeshInstance3D
	var bar_w := 1.0

	func start_attack():
		atk = 1.0
		lock = atk_dur
		rig.play("attack", atk_dur)

	func on_hurt():
		hurt = 1.0
		if lock <= 0.0 and not dead:
			lock = 0.4
			rig.play("hit", 0.4)

	func die():
		dead = true
		rig.play("death", 1.0)

	func tick(delta: float):
		lock = maxf(0.0, lock - delta)
		spin = maxf(0.0, spin - delta)
		flash = maxf(0.0, flash - delta * 8.0)
		hurt = maxf(0.0, hurt - delta * 3.0)
		atk = maxf(0.0, atk - delta / atk_dur)
		recoil = recoil.lerp(Vector2.ZERO, 1.0 - exp(-delta * 12.0))
		if not dead and lock <= 0.0:
			var want = "walk" if moving else "idle"
			if want != rig.cur:
				rig.play(want, 0.0, walk_ws)
			elif want == "walk":
				rig.set_walk_speed(walk_ws)
		var p = pos2 + recoil
		var gy = 0.0
		if hgt_fn != null:
			gy = hgt_fn.call(p)
		position = Vector3(p.x * ku, gy, p.y * ku)
		var ty = atan2(face.x, face.y) + face_off
		yaw = lerp_angle(yaw, ty, 1.0 - exp(-delta * 12.0))
		var sp = 0.0
		if spin > 0.0:
			sp = (1.0 - spin / 0.5) * TAU
		rotation.y = yaw + sp
		if bar_node != null:
			bar_node.visible = (hp < maxhp or is_hero) and not dead
			var fr = clampf(hp / maxhp, 0.0, 1.0)
			bar_fill.scale = Vector3(bar_w * maxf(fr, 0.001), 1.0, 1.0)
			var bm: StandardMaterial3D = bar_fill.material_override
			bm.albedo_color = Color(0.3, 1, 0.3) if fr > 0.4 else Color(1, 0.4, 0.2)


class DummyRig extends Node3D:
	# simple placeholder character, used when no Mixamo files are present
	var cur := ""
	var t := 0.0
	var dur := 0.6
	var ws := 1.0
	var body: Node3D
	var arm: Node3D
	var legl: Node3D
	var legr: Node3D

	func _m(c: Color) -> StandardMaterial3D:
		var m = StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.7
		return m

	func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material):
		var mi = MeshInstance3D.new()
		var b = BoxMesh.new()
		b.size = size
		mi.mesh = b
		mi.material_override = mat
		mi.position = pos
		parent.add_child(mi)

	func build(col: Color, sc: float):
		scale = Vector3.ONE * sc
		body = Node3D.new()
		add_child(body)
		var steel = _m(Color(0.72, 0.74, 0.82))
		var cloth = _m(col)
		legl = Node3D.new()
		legl.position = Vector3(-0.15, 0.5, 0)
		body.add_child(legl)
		_box(legl, Vector3(0.2, 0.5, 0.22), Vector3(0, -0.25, 0), steel)
		legr = Node3D.new()
		legr.position = Vector3(0.15, 0.5, 0)
		body.add_child(legr)
		_box(legr, Vector3(0.2, 0.5, 0.22), Vector3(0, -0.25, 0), steel)
		var torso = MeshInstance3D.new()
		var cm = CapsuleMesh.new()
		cm.radius = 0.28
		cm.height = 1.0
		torso.mesh = cm
		torso.material_override = cloth
		torso.position = Vector3(0, 1.05, 0)
		body.add_child(torso)
		var head = MeshInstance3D.new()
		var sm = SphereMesh.new()
		sm.radius = 0.2
		sm.height = 0.4
		head.mesh = sm
		head.material_override = steel
		head.position = Vector3(0, 1.75, 0)
		body.add_child(head)
		_box(body, Vector3(0.5, 0.9, 0.06), Vector3(0, 1.0, -0.3), cloth)
		_box(body, Vector3(0.08, 0.6, 0.42), Vector3(-0.42, 1.05, 0.05), cloth)
		arm = Node3D.new()
		arm.position = Vector3(0.38, 1.4, 0)
		body.add_child(arm)
		_box(arm, Vector3(0.12, 0.5, 0.12), Vector3(0, -0.25, 0), steel)
		_box(arm, Vector3(0.07, 0.9, 0.14), Vector3(0, -0.85, 0), _m(Color(0.9, 0.92, 1.0)))

	func play(st: String, d: float = 0.0, w: float = 1.0):
		cur = st
		t = 0.0
		dur = maxf(d, 0.01)
		ws = w

	func set_walk_speed(w: float):
		ws = w

	func _process(delta):
		if body == null:
			return
		t += delta
		legl.rotation.x = 0.0
		legr.rotation.x = 0.0
		arm.rotation.x = 0.0
		body.position = Vector3.ZERO
		body.rotation = Vector3.ZERO
		if cur == "walk":
			var ph = t * 8.0 * ws
			legl.rotation.x = sin(ph) * 0.7
			legr.rotation.x = -sin(ph) * 0.7
			arm.rotation.x = -sin(ph) * 0.5
			body.position.y = absf(sin(ph)) * 0.06
			body.rotation.z = sin(ph) * 0.04
		elif cur == "attack":
			var p = clampf(t / dur, 0.0, 1.0)
			var a = 0.0
			if p < 0.4:
				a = lerpf(0.0, 2.6, p / 0.4)
			elif p < 0.65:
				a = lerpf(2.6, -0.9, (p - 0.4) / 0.25)
			else:
				a = lerpf(-0.9, 0.0, (p - 0.65) / 0.35)
			arm.rotation.x = a
			if p > 0.4 and p < 0.7:
				body.rotation.x = 0.25
		elif cur == "hit":
			var p2 = clampf(t / dur, 0.0, 1.0)
			body.rotation.x = -0.4 * (1.0 - p2)
			body.position.z = -0.1 * (1.0 - p2)
		elif cur == "death":
			var p3 = clampf(t / 0.7, 0.0, 1.0)
			body.rotation.z = p3 * 1.5
			body.position.y = -p3 * 0.2
		else:
			body.position.y = sin(t * 2.0) * 0.012


class AnimRig extends Node3D:
	# wraps a Mixamo model; animations come from separate FBX files
	var ap: AnimationPlayer
	var cur := ""
	var ok := false
	var loops = {"idle": true, "walk": true}

	func _find(node: Node, cls: String):
		if node.is_class(cls):
			return node
		for ch in node.get_children():
			var f = _find(ch, cls)
			if f != null:
				return f
		return null

	func _retarget(a: Animation, skel: Skeleton3D, rel: String):
		var i = a.get_track_count() - 1
		while i >= 0:
			var p = str(a.track_get_path(i))
			var c = p.find(":")
			if c < 0:
				a.remove_track(i)
			else:
				var bone = p.substr(c + 1)
				if skel.find_bone(bone) == -1:
					a.remove_track(i)
				else:
					a.track_set_path(i, NodePath(rel + ":" + bone))
					# keep the body in place: drop sideways drift of the hips
					if a.track_get_type(i) == Animation.TYPE_POSITION_3D and bone.ends_with("Hips"):
						var n = a.track_get_key_count(i)
						if n > 0:
							var first: Vector3 = a.track_get_key_value(i, 0)
							for k in n:
								var v: Vector3 = a.track_get_key_value(i, k)
								a.track_set_key_value(i, k, Vector3(first.x, v.y, first.z))
			i -= 1

	func _measure(inst: Node3D) -> AABB:
		var box = AABB()
		var first = true
		var stack = [inst]
		while not stack.is_empty():
			var n = stack.pop_back()
			for ch in n.get_children():
				stack.append(ch)
			if n is MeshInstance3D and n.mesh != null:
				var xf = Transform3D.IDENTITY
				var p = n
				while p != null and p != inst:
					xf = p.transform * xf
					p = p.get_parent()
				var bb: AABB = xf * n.get_aabb()
				if first:
					box = bb
					first = false
				else:
					box = box.merge(bb)
		return box

	func setup(model: PackedScene, anims: Dictionary, sc: float) -> bool:
		var inst = model.instantiate()
		add_child(inst)
		var skel = _find(inst, "Skeleton3D")
		if skel == null:
			return false
		# auto-fit: any FBX unit scale ends up exactly 'sc' units tall with its feet on y = 0
		var bb = _measure(inst)
		var k = 1.0
		if bb.size.y > 0.00001:
			k = clampf(sc / bb.size.y, 0.0001, 100000.0)
		inst.scale = Vector3.ONE * k
		inst.position = Vector3(-(bb.position.x + bb.size.x * 0.5) * k, -bb.position.y * k, -(bb.position.z + bb.size.z * 0.5) * k)
		print("Model height ", bb.size.y, " -> scale ", k)
		ap = _find(inst, "AnimationPlayer")
		if ap == null:
			ap = AnimationPlayer.new()
			inst.add_child(ap)
			ap.root_node = NodePath("..")
		var root = ap.get_node(ap.root_node)
		var rel = str(root.get_path_to(skel))
		var lib = AnimationLibrary.new()
		for st in anims:
			var scn = anims[st].instantiate()
			var ap2 = _find(scn, "AnimationPlayer")
			if ap2 != null:
				var pick = ""
				for nm in ap2.get_animation_list():
					if nm != "RESET":
						pick = nm
						break
				if pick != "":
					var a: Animation = ap2.get_animation(pick).duplicate()
					_retarget(a, skel, rel)
					a.loop_mode = Animation.LOOP_LINEAR if loops.has(st) else Animation.LOOP_NONE
					lib.add_animation(st, a)
			scn.free()
		ap.add_animation_library("g", lib)
		ok = lib.get_animation_list().size() > 0
		print("Animations loaded: ", lib.get_animation_list())
		return ok

	func play(st: String, d: float = 0.0, w: float = 1.0):
		if not ok:
			return
		if not ap.has_animation("g/" + st):
			st = "idle"
			if not ap.has_animation("g/idle"):
				return
		cur = st
		var a = ap.get_animation("g/" + st)
		var sp = w
		if not loops.has(st) and d > 0.0:
			sp = a.length / d
		ap.speed_scale = sp
		ap.play("g/" + st, 0.12)

	func set_walk_speed(w: float):
		if ok and cur == "walk":
			ap.speed_scale = w


# ----------------------------------------------------------------- setup
func team_color(t):
	return C_PLAYER if t == 0 else C_ENEMY


func _w(p: Vector2) -> Vector3:
	return Vector3(p.x * K, _hgt(p), p.y * K)


func _vh(i: int, j: int) -> float:
	return hmap[j * (TD.GW + 1) + i]


# Turns the blocky height bytes into natural ground: lowers the cliff height,
# blurs the steps into slopes and adds soft random hills on the grass.
func _build_hmap():
	var w = TD.GW + 1
	var h = TD.GH + 1
	var lane_lvl = 0.108                       # average height of the walkable lanes in the data
	var a = PackedFloat32Array()
	a.resize(w * h)
	for k in a.size():
		var raw = float(heights[k]) / 255.0 * 1.5 - 0.3
		# river bed (below the lanes) keeps its depth, everything above is flattened by RELIEF
		a[k] = raw if raw < lane_lvl else lane_lvl + (raw - lane_lvl) * RELIEF
	for _p in SMOOTH_PASSES:
		var b = a.duplicate()
		for j in range(1, h - 1):
			for i in range(1, w - 1):
				var k = j * w + i
				b[k] = (a[k] * 4.0 + a[k - 1] * 2.0 + a[k + 1] * 2.0 + a[k - w] * 2.0 + a[k + w] * 2.0
					+ a[k - w - 1] + a[k - w + 1] + a[k + w - 1] + a[k + w + 1]) / 16.0
		a = b
	var nz = FastNoiseLite.new()
	nz.seed = 7
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = 0.045
	nz.fractal_octaves = 3
	for j in h:
		for i in w:
			var k = j * w + i
			var up = clampf((a[k] - lane_lvl) / maxf(0.9 * RELIEF * 0.5, 0.01), 0.0, 1.0)   # 0 on lanes -> 1 on the hills
			a[k] += nz.get_noise_2d(i, j) * HILL_NOISE * up
	# --- lanes: exactly flat. weight 1 on and around walkable cells, soft shoulder outside.
	# (not around the river crossing, where the bridge decks sit at their own height)
	var on = PackedFloat32Array()
	on.resize(w * h)
	for j in h:
		for i in w:
			for dj in [-1, 0]:
				for di in [-1, 0]:
					var ci = i + di
					var cj = j + dj
					if ci >= 0 and cj >= 0 and ci < TD.GW and cj < TD.GH and walkb[cj * TD.GW + ci] == 1:
						on[j * w + i] = 1.0
	var wide = on.duplicate()
	for _d in 2:
		var src = wide.duplicate()
		for j in range(1, h - 1):
			for i in range(1, w - 1):
				var k = j * w + i
				if src[k] > 0.5:
					for o in [-w - 1, -w, -w + 1, -1, 1, w - 1, w, w + 1]:
						wide[k + o] = 1.0
	var soft = wide
	for _p in 2:
		var tmp = soft.duplicate()
		for j in range(1, h - 1):
			for i in range(1, w - 1):
				var k = j * w + i
				tmp[k] = (soft[k] * 4.0 + soft[k - 1] * 2.0 + soft[k + 1] * 2.0 + soft[k - w] * 2.0 + soft[k + w] * 2.0
					+ soft[k - w - 1] + soft[k - w + 1] + soft[k + w - 1] + soft[k + w + 1]) / 16.0
		soft = tmp
	for j in h:
		var keep = clampf((absf(j * TD.CELL - 960.0) - 85.0) / 30.0, 0.0, 1.0)
		for i in w:
			var k = j * w + i
			a[k] = lerpf(a[k], LANE_H, soft[k] * keep)
	hmap = a


func _hgt(p: Vector2) -> float:
	var gx = clampf(p.x / TD.CELL, 0.0, TD.GW - 0.001)
	var gz = clampf(p.y / TD.CELL, 0.0, TD.GH - 0.001)
	var i = int(gx)
	var j = int(gz)
	var fx = gx - i
	var fz = gz - j
	var h0 = lerpf(_vh(i, j), _vh(i + 1, j), fx)
	var h1 = lerpf(_vh(i, j + 1), _vh(i + 1, j + 1), fx)
	return lerpf(h0, h1, fz)


func _walkable(p: Vector2) -> bool:
	var i = int(p.x / TD.CELL)
	var j = int(p.y / TD.CELL)
	if i < 0 or j < 0 or i >= TD.GW or j >= TD.GH:
		return false
	if walkb[j * TD.GW + i] != 1:
		return false
	if TOWERS_BLOCK:
		for t in towers:
			if t.hp > 0.0 and p.distance_to(t.pos2) < t.r * 0.8 + 12.0:
				return false
	return true


# true when a map position (map pixels) lies on the asphalt
func _on_road(p: Vector2) -> bool:
	var i = int(p.x / TD.CELL)
	var j = int(p.y / TD.CELL)
	if i < 0 or j < 0 or i >= TD.GW or j >= TD.GH:
		return false
	return walkb[j * TD.GW + i] == 1


func _hide_inst(mm: MultiMesh, i: int):
	mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.0001), Vector3(0, -50, 0)))


func _try_move(u, d: Vector2):
	var np: Vector2 = u.pos2 + d
	if _walkable(np):
		u.pos2 = np
	elif _walkable(Vector2(np.x, u.pos2.y)):
		u.pos2 = Vector2(np.x, u.pos2.y)
	elif _walkable(Vector2(u.pos2.x, np.y)):
		u.pos2 = Vector2(u.pos2.x, np.y)


func _ready():
	randomize()
	heights = Marshalls.base64_to_raw(TD.HEIGHTS)
	walkb = Marshalls.base64_to_raw(TD.WALK)
	_build_hmap()
	map_tex = load("res://assets/map_clean.jpg")
	map_ui = load("res://assets/map.jpg")
	var g = Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	glow_tex = GradientTexture2D.new()
	glow_tex.gradient = g
	glow_tex.fill = GradientTexture2D.FILL_RADIAL
	glow_tex.fill_from = Vector2(0.5, 0.5)
	glow_tex.fill_to = Vector2(1.0, 0.5)
	glow_tex.width = 64
	glow_tex.height = 64
	_build_env()
	_build_ground()
	towers.append(_make_tower(0, Vector2(810, 1762), true))
	towers.append(_make_tower(1, Vector2(810, 158), true))
	for i in 3:
		towers.append(_make_tower(0, Vector2(LANE_X[i], 1350.0), false))
		towers.append(_make_tower(1, Vector2(LANE_X[i], 572.0), false))
	_build_nav()
	hero_spawn = _cell_pos(_snap(Vector2(810, 1640)))
	hero = _make_unit(0, hero_def, hero_spawn, -1, true)
	units.append(hero)
	cam_target = _w(hero.pos2)
	var layer = CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	hud = Hud.new(self)
	layer.add_child(hud)
	say("Joystick: move   A: attack   1/2: skills   Cards: send troops from your tower", 6.0)


func _build_env():
	var we = WorldEnvironment.new()
	var env = Environment.new()
	# NIGHT: starry sky with a moon, deep blue-black fog, dim cold ambient light.
	# The roads are lit separately in the ground shader, so fights stay readable.
	var sky_sh = Shader.new()
	sky_sh.code = """
shader_type sky;
float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void sky() {
	vec3 d = normalize(EYEDIR);
	float t = clamp(d.y, 0.0, 1.0);
	vec3 col = mix(vec3(0.055, 0.075, 0.150), vec3(0.008, 0.012, 0.045), pow(t, 0.55));
	if (d.y < 0.0) {
		col = vec3(0.020, 0.030, 0.060);
	}
	// stars
	vec2 sp = vec2(atan(d.x, d.z) * 40.0, d.y * 80.0);
	vec2 cell = floor(sp);
	float r = h21(cell);
	vec2 off = vec2(h21(cell + 3.1), h21(cell + 7.7));
	float dd = length(fract(sp) - off);
	float star = step(0.965, r) * smoothstep(0.22, 0.0, dd) * smoothstep(0.02, 0.25, d.y);
	col += vec3(0.85, 0.9, 1.0) * star * (0.5 + 0.5 * h21(cell + 11.0));
	// moon
	vec3 md = normalize(vec3(-0.45, 0.55, -0.70));
	float m = dot(d, md);
	col += vec3(0.80, 0.88, 1.0) * smoothstep(0.9988, 0.9993, m);
	col += vec3(0.25, 0.32, 0.55) * pow(max(m, 0.0), 90.0) * 0.55;
	COLOR = col;
}
"""
	var sky_mat = ShaderMaterial.new()
	sky_mat.shader = sky_sh
	var sky = Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.30, 0.38, 0.62)
	env.ambient_light_energy = 0.45
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.05
	env.adjustment_contrast = 1.08
	env.fog_enabled = true
	env.fog_light_color = Color(0.035, 0.05, 0.11)
	env.fog_density = 0.035
	we.environment = env
	add_child(we)
	var sun = DirectionalLight3D.new()          # the moon
	sun.rotation_degrees = Vector3(-52, -35, 0)
	sun.light_color = Color(0.55, 0.68, 1.0)
	sun.light_energy = 0.45
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.55
	sun.shadow_blur = 3.0
	sun.directional_shadow_max_distance = 30.0
	add_child(sun)
	cam = Camera3D.new()
	cam.fov = 45.0
	cam.far = 160.0
	cam.near = 0.1
	cam.rotation_degrees = Vector3(-CAM_PITCH, 0, 0)
	add_child(cam)
	cam.make_current()


func _multi(mesh: Mesh, n: int, mat: Material) -> MultiMesh:
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = n
	var mi = MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	add_child(mi)
	return mm


var toon_shader: Shader


# cel-shaded material: colour comes from the (instance) colour, light is cut into soft bands
func _vcol_mat() -> ShaderMaterial:
	if toon_shader == null:
		toon_shader = Shader.new()
		toon_shader.code = """
shader_type spatial;
void fragment() {
	ALBEDO = COLOR.rgb * vec3(0.42, 0.55, 0.80);   // night: forest props are dark and cold
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
void light() {
	float d = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	float band = 0.18 + smoothstep(0.46, 0.54, d) * 0.40 + smoothstep(0.74, 0.82, d) * 0.42;
	DIFFUSE_LIGHT += band * ATTENUATION * LIGHT_COLOR;
}
"""
	var m = ShaderMaterial.new()
	m.shader = toon_shader
	return m


# Soft mask of the walkable lanes: R = road, G = wider glow. Used by the ground shader
# to light the road at night while the forest around it stays dark.
func _build_road_mask() -> ImageTexture:
	var gw = TD.GW
	var gh = TD.GH
	var a = PackedFloat32Array()
	a.resize(gw * gh)
	for k in a.size():
		a[k] = 1.0 if walkb[k] == 1 else 0.0
	var tight = _blur_grid(a, gw, gh, 1)
	var wide = _blur_grid(a, gw, gh, 4)
	var img = Image.create(gw, gh, false, Image.FORMAT_RG8)
	for j in gh:
		for i in gw:
			var k = j * gw + i
			img.set_pixel(i, j, Color(tight[k], clampf(wide[k] * 1.6, 0.0, 1.0), 0.0, 1.0))
	return ImageTexture.create_from_image(img)


func _blur_grid(src: PackedFloat32Array, gw: int, gh: int, passes: int) -> PackedFloat32Array:
	var a = src.duplicate()
	for _p in passes:
		var b = a.duplicate()
		for j in gh:
			for i in gw:
				var acc = 0.0
				var wsum = 0.0
				for dj in [-1, 0, 1]:
					for di in [-1, 0, 1]:
						var ci = i + di
						var cj = j + dj
						if ci < 0 or cj < 0 or ci >= gw or cj >= gh:
							continue
						var wt = 4.0 if (di == 0 and dj == 0) else (2.0 if (di == 0 or dj == 0) else 1.0)
						acc += a[cj * gw + ci] * wt
						wsum += wt
				b[j * gw + i] = acc / wsum
		a = b
	return a


func _build_ground():
	var gw = TD.GW
	var gh = TD.GH
	var cs = TD.CELL * K
	var W = MAP.x * K
	var H = MAP.y * K
	# --- terrain mesh (trails sunk low, jungle plateaus raised, river bed lower)
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in gh + 1:
		for i in gw + 1:
			var hx = _vh(mini(i + 1, gw), j) - _vh(maxi(i - 1, 0), j)
			var hz = _vh(i, mini(j + 1, gh)) - _vh(i, maxi(j - 1, 0))
			st.set_normal(Vector3(-hx, 2.0 * cs, -hz).normalized())
			st.set_uv(Vector2(float(i) / gw, float(j) / gh))
			st.add_vertex(Vector3(i * cs, _vh(i, j), j * cs))
	for j in gh:
		for i in gw:
			var a = j * (gw + 1) + i
			var b = a + 1
			var c = a + gw + 1
			var d = c + 1
			st.add_index(a)
			st.add_index(b)
			st.add_index(d)
			st.add_index(a)
			st.add_index(d)
			st.add_index(c)
	var mi = MeshInstance3D.new()
	mi.mesh = st.commit()
	# the painted map is the base colour; the shader adds fine grain (hides the blurry
	# texture), darkens/greys steep slopes like exposed earth, and mottles the colour
	var sh = Shader.new()
	sh.code = """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D map_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D road_tex : filter_linear;      // R = road (tight), G = soft glow around the road
uniform vec3 road_light = vec3(0.78, 0.86, 1.0); // cold night light on the asphalt
uniform float road_boost = 0.55;                 // how bright the road is
uniform float forest_dark = 0.40;                // brightness of everything off the road
varying vec3 wpos;
varying float up_y;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up_y = clamp(normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz).y, 0.0, 1.0);
}
void fragment() {
	vec3 c = texture(map_tex, UV).rgb;
	float big = vnoise(wpos.xz * 0.35);
	float mid = vnoise(wpos.xz * 2.2);
	float fine = vnoise(wpos.xz * 9.0);
	float n = big * 0.45 + mid * 0.35 + fine * 0.20;
	float grass = clamp((c.g - max(c.r, c.b)) * 6.0, 0.0, 1.0);       // how green this pixel is
	c *= 1.0 + mix(0.08, 0.38, grass) * (n - 0.5) * 2.0;                  // asphalt stays calm, grass is mottled
	c = mix(c, c * vec3(1.05, 1.02, 0.84), grass * big);                  // warm yellow-green patches
	float slope = 1.0 - up_y;
	vec3 earth = vec3(0.34, 0.27, 0.19) * (0.75 + 0.5 * mid);
	c = mix(c, earth, smoothstep(0.10, 0.32, slope) * 0.85);
	vec2 rm = texture(road_tex, UV).rg;
	float road = smoothstep(0.15, 0.9, rm.r);
	float halo = rm.g;
	// off the road (forest / grass): dark, cold and desaturated
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 dark = mix(vec3(lum), c, 0.75) * vec3(0.80, 0.92, 1.12) * forest_dark;
	// on the road: stays bright and picks up the night light
	vec3 lit = c * vec3(1.0, 1.02, 1.04);
	c = mix(dark, lit, clamp(road + halo * 0.25, 0.0, 1.0));
	ALBEDO = c;
	// the road glows softly (night light) and spills a little onto the grass edge
	float pool = 0.80 + 0.20 * vnoise(wpos.xz * 0.9);
	EMISSION = lit * road_light * (road * road_boost * pool + halo * 0.10);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
void light() {
	float d = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	float band = 0.22 + smoothstep(0.42, 0.56, d) * 0.40 + smoothstep(0.70, 0.84, d) * 0.38;
	DIFFUSE_LIGHT += band * ATTENUATION * LIGHT_COLOR;
}
"""
	var m = ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("map_tex", map_tex)
	m.set_shader_parameter("road_tex", _build_road_mask())
	mi.material_override = m
	add_child(mi)
	# --- rim of the world (grassy ground continuing past the map edge)
	var rim = _mat(Color(0.05, 0.09, 0.07), 0.0, 1.0)
	var big = 60.0
	_box(self, Vector3(big, 1.0, H + big * 2.0), Vector3(-big * 0.5, 0.0, H * 0.5), rim)
	_box(self, Vector3(big, 1.0, H + big * 2.0), Vector3(W + big * 0.5, 0.0, H * 0.5), rim)
	_box(self, Vector3(W, 1.0, big), Vector3(W * 0.5, 0.0, -big * 0.5), rim)
	_box(self, Vector3(W, 1.0, big), Vector3(W * 0.5, 0.0, H + big * 0.5), rim)
	# --- river water and bridges
	var wm = _mat(Color(0.16, 0.50, 0.62, 0.42), 0.0, 0.05)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.metallic = 0.3
	wm.metallic_specular = 0.9
	_box(self, Vector3(W, 0.02, 3.1), Vector3(W * 0.5, -0.06, 960.0 * K), wm)
	var wood = _mat(Color(0.36, 0.25, 0.15))
	var wood2 = _mat(Color(0.26, 0.17, 0.1))
	for x in LANE_X:
		var bx = x * K
		_box(self, Vector3(2.4, 0.1, 3.3), Vector3(bx, 0.02, 960.0 * K), wood)
		for k in 8:
			_box(self, Vector3(2.4, 0.115, 0.05), Vector3(bx, 0.025, 960.0 * K - 1.45 + k * 0.41), wood2)
		_box(self, Vector3(0.12, 0.3, 3.3), Vector3(bx - 1.2, 0.2, 960.0 * K), wood2)
		_box(self, Vector3(0.12, 0.3, 3.3), Vector3(bx + 1.2, 0.2, 960.0 * K), wood2)
	_build_forest()
	_build_far_hills()


func _build_forest():
	var rng = RandomNumberGenerator.new()
	rng.seed = 11
	# pine trees: trunk + three stacked, slightly jittered cones, each tree its own shape/colour
	var trunk = CylinderMesh.new()
	trunk.top_radius = 0.05
	trunk.bottom_radius = 0.09
	trunk.height = 1.0
	trunk.radial_segments = 6
	trunk.rings = 1
	var cone1 = CylinderMesh.new()
	cone1.top_radius = 0.0
	cone1.bottom_radius = 0.62
	cone1.height = 1.0
	cone1.radial_segments = 8
	cone1.rings = 1
	var cone2 = CylinderMesh.new()
	cone2.top_radius = 0.0
	cone2.bottom_radius = 0.47
	cone2.height = 0.9
	cone2.radial_segments = 8
	cone2.rings = 1
	var cone3 = CylinderMesh.new()
	cone3.top_radius = 0.0
	cone3.bottom_radius = 0.30
	cone3.height = 0.75
	cone3.radial_segments = 7
	cone3.rings = 1
	var arr = Marshalls.base64_to_raw(TD.TREES).to_float32_array()
	var n = arr.size() / 4
	var mm_t = _multi(trunk, n, _vcol_mat())
	var mm_a = _multi(cone1, n, _vcol_mat())
	var mm_b = _multi(cone2, n, _vcol_mat())
	var mm_c = _multi(cone3, n, _vcol_mat())
	var greens = [Color(0.12, 0.31, 0.11), Color(0.19, 0.38, 0.12), Color(0.09, 0.26, 0.15), Color(0.26, 0.40, 0.13)]
	for i in n:
		var x = arr[i * 4]
		var y = arr[i * 4 + 1]
		var S = arr[i * 4 + 2] * 0.95
		var kd = int(arr[i * 4 + 3]) % greens.size()
		if _on_road(Vector2(x, y)):
			for mmx in [mm_t, mm_a, mm_b, mm_c]:
				_hide_inst(mmx, i)
			continue
		var gy = _hgt(Vector2(x, y)) - 0.05
		var lean = Basis(Vector3(1, 0, 0), rng.randf_range(-0.07, 0.07)) * Basis(Vector3(0, 0, 1), rng.randf_range(-0.07, 0.07))
		var bs = lean * Basis(Vector3.UP, rng.randf() * TAU)
		var sx = S * rng.randf_range(0.85, 1.15)
		var sy = S * TREE_H * rng.randf_range(0.9, 1.3)
		var pos = Vector3(x * K, gy, y * K)
		var br = rng.randf_range(0.85, 1.15)
		var col = greens[kd] * br
		mm_t.set_instance_transform(i, Transform3D(bs.scaled(Vector3(sx, 0.8 * sy, sx)), pos + Vector3(0, 0.4 * sy, 0)))
		mm_t.set_instance_color(i, Color(0.24, 0.16, 0.10))
		mm_a.set_instance_transform(i, Transform3D(bs.scaled(Vector3(sx, sy, sx)), pos + Vector3(0, 0.95 * sy, 0)))
		mm_a.set_instance_color(i, col * 0.9)
		mm_b.set_instance_transform(i, Transform3D(bs.scaled(Vector3(sx, sy, sx)), pos + Vector3(0, 1.55 * sy, 0)))
		mm_b.set_instance_color(i, col)
		mm_c.set_instance_transform(i, Transform3D(bs.scaled(Vector3(sx, sy, sx)), pos + Vector3(0, 2.1 * sy, 0)))
		mm_c.set_instance_color(i, col * 1.15)
	_build_rocks(rng)
	# bushes (grass clumps along the lanes)
	var bsh = SphereMesh.new()
	bsh.radius = 0.5
	bsh.height = 1.0
	bsh.radial_segments = 8
	bsh.rings = 4
	var barr = Marshalls.base64_to_raw(TD.BUSHES).to_float32_array()
	var bn = barr.size() / 4
	var mm_s = _multi(bsh, bn * 3, _vcol_mat())
	var bcols = [Color(0.22, 0.46, 0.16), Color(0.30, 0.52, 0.18), Color(0.18, 0.40, 0.20)]
	for i in bn:
		var x = barr[i * 4]
		var y = barr[i * 4 + 1]
		var S = barr[i * 4 + 2]
		var kd = int(barr[i * 4 + 3]) % 3
		for k in 3:
			var o = Vector2(randf_range(-14.0, 14.0), randf_range(-14.0, 14.0))
			var q = Vector2(x, y) + o
			if _on_road(q):
				_hide_inst(mm_s, i * 3 + k)
				continue
			var sc = S * randf_range(0.7, 1.1)
			var bs = Basis(Vector3.UP, randf() * TAU)
			mm_s.set_instance_transform(i * 3 + k, Transform3D(bs.scaled(Vector3(0.75 * sc, 0.5 * sc, 0.75 * sc)), Vector3(q.x * K, _hgt(q) + 0.12, q.y * K)))
			mm_s.set_instance_color(i * 3 + k, bcols[kd] * randf_range(0.85, 1.15))


func _build_far_hills():
	# ring of far mountains; the fog turns them into soft violet silhouettes on the horizon
	var rng = RandomNumberGenerator.new()
	rng.seed = 23
	var W = MAP.x * K
	var H = MAP.y * K
	var n = 46
	for i in n:
		var a = TAU * float(i) / n + rng.randf_range(-0.05, 0.05)
		var ring = rng.randf_range(62.0, 82.0)
		var x = W * 0.5 + cos(a) * (W * 0.5 + ring)
		var z = H * 0.5 + sin(a) * (H * 0.5 + ring)
		var h = rng.randf_range(10.0, 24.0)
		var cm = CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = h * rng.randf_range(0.7, 1.1)
		cm.height = h
		cm.radial_segments = 6
		cm.rings = 1
		var c = Color(0.10, 0.12, 0.20).lerp(Color(0.15, 0.18, 0.28), rng.randf())
		var mi = MeshInstance3D.new()
		mi.mesh = cm
		mi.material_override = _mat(c, 0.0, 1.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(x, h * 0.5 - 1.0, z)
		add_child(mi)


func _build_rocks(rng: RandomNumberGenerator):
	# boulders along the edges of the lanes, where the grass hills start
	var spots = []
	var tries = 0
	while spots.size() < 110 and tries < 6000:
		tries += 1
		var p = Vector2(rng.randf_range(20.0, MAP.x - 20.0), rng.randf_range(20.0, MAP.y - 20.0))
		var ci = int(p.x / TD.CELL)
		var cj = int(p.y / TD.CELL)
		if ci < 3 or cj < 3 or ci >= TD.GW - 3 or cj >= TD.GH - 3:
			continue
		if walkb[cj * TD.GW + ci] != 0 or absf(p.y - 960.0) < 90.0:
			continue
		var near_lane = false
		for d in [Vector2i(3, 0), Vector2i(-3, 0), Vector2i(0, 3), Vector2i(0, -3), Vector2i(2, 2), Vector2i(-2, -2)]:
			if walkb[(cj + d.y) * TD.GW + ci + d.x] == 1:
				near_lane = true
				break
		if near_lane:
			spots.append(p)
	var rock = SphereMesh.new()
	rock.radius = 0.5
	rock.height = 1.0
	rock.radial_segments = 6
	rock.rings = 3
	var mm = _multi(rock, spots.size(), _vcol_mat())
	for i in spots.size():
		var p: Vector2 = spots[i]
		var s = rng.randf_range(0.14, 0.36)
		var bs = Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3(1, 0, 0), rng.randf_range(-0.4, 0.4))
		mm.set_instance_transform(i, Transform3D(bs.scaled(Vector3(s * rng.randf_range(0.9, 1.5), s * 0.65, s * rng.randf_range(0.9, 1.4))), Vector3(p.x * K, _hgt(p) + s * 0.15, p.y * K)))
		var g = rng.randf_range(0.42, 0.62)
		mm.set_instance_color(i, Color(g, g * 0.96, g * 0.88))


func _snap(p: Vector2) -> Vector2i:
	var ci = Vector2i(clampi(int(p.x / TD.CELL), 0, TD.GW - 1), clampi(int(p.y / TD.CELL), 0, TD.GH - 1))
	if not astar.is_point_solid(ci):
		return ci
	for r in range(1, 14):
		var best = Vector2i(-1, -1)
		var bd = 1e9
		for dj in range(-r, r + 1):
			for di in range(-r, r + 1):
				var c = ci + Vector2i(di, dj)
				if c.x < 0 or c.y < 0 or c.x >= TD.GW or c.y >= TD.GH:
					continue
				if not astar.is_point_solid(c):
					var d = di * di + dj * dj
					if d < bd:
						bd = d
						best = c
		if best.x >= 0:
			return best
	return ci


func _cell_pos(c: Vector2i) -> Vector2:
	return Vector2((c.x + 0.5) * TD.CELL, (c.y + 0.5) * TD.CELL)


func _build_nav():
	var gw = TD.GW
	var gh = TD.GH
	astar = AStarGrid2D.new()
	astar.set("size", Vector2i(gw, gh))
	astar.set("region", Rect2i(0, 0, gw, gh))
	astar.cell_size = Vector2(1, 1)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_AT_LEAST_ONE_WALKABLE
	astar.update()
	for j in gh:
		for i in gw:
			var solid = walkb[j * gw + i] != 1
			if not solid and TOWERS_BLOCK:
				var cp = _cell_pos(Vector2i(i, j))
				for t in towers:
					if cp.distance_to(t.pos2) < t.r + 18.0:
						solid = true
						break
			if solid:
				astar.set_point_solid(Vector2i(i, j), true)
	for i in 3:
		paths.append(_lane_path(i))


func _lane_path(i: int) -> Array:
	var x = LANE_X[i]
	var pts = [Vector2(810, 1690), Vector2(x, 1500), Vector2(x, 960), Vector2(x, 420), Vector2(810, 230)]
	var out = []
	for k in pts.size() - 1:
		var ids = astar.get_id_path(_snap(pts[k]), _snap(pts[k + 1]))
		for n in ids.size():
			if k > 0 and n == 0:
				continue
			out.append(_cell_pos(ids[n]))
	if out.size() < 2:
		return [pts[0], pts[pts.size() - 1]]
	var slim = []
	for n in out.size():
		if n % 2 == 0 or n == out.size() - 1:
			slim.append(out[n])
	return slim


# ----------------------------------------------------------------- helpers
func _mat(c: Color, em: float = 0.0, rough: float = 0.85) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if em > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = em
	return m


func _cyl(parent: Node3D, rt: float, rb: float, h: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var cm = CylinderMesh.new()
	cm.top_radius = rt
	cm.bottom_radius = rb
	cm.height = h
	cm.radial_segments = 20
	cm.rings = 1
	var mi = MeshInstance3D.new()
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var bm = BoxMesh.new()
	bm.size = size
	var mi = MeshInstance3D.new()
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _quad(size: Vector2, col: Color, additive: bool, tex, prio: int, depth_test: bool) -> MeshInstance3D:
	var q = QuadMesh.new()
	q.size = size
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = col
	if tex != null:
		m.albedo_texture = tex
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.no_depth_test = not depth_test
	m.render_priority = prio
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var mi = MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _make_bar(w: float, th: float = 1.0) -> Array:
	var holder = Node3D.new()
	holder.add_child(_quad(Vector2(w + 0.04, 0.17 * th), Color(0, 0, 0, 0.8), false, null, 0, false))
	var fill = _quad(Vector2(1.0, 0.11 * th), Color(0.3, 1, 0.3), false, null, 1, false)
	fill.mesh.center_offset = Vector3(0.5, 0, 0)
	fill.position = Vector3(-w * 0.5, 0, 0)
	fill.scale = Vector3(w, 1, 1)
	holder.add_child(fill)
	return [holder, fill]


func _ring(rad: float, col: Color) -> MeshInstance3D:
	var tmesh = TorusMesh.new()
	tmesh.inner_radius = rad * 0.84
	tmesh.outer_radius = rad
	tmesh.rings = 24
	tmesh.ring_segments = 6
	var mi = MeshInstance3D.new()
	mi.mesh = tmesh
	mi.material_override = _mat(col, 1.6)
	mi.position = Vector3(0, 0.03, 0)
	mi.scale = Vector3(1, 0.25, 1)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


# ----------------------------------------------------------------- effects
func fx_puff(pos: Vector3, col: Color, size: float, life: float, rise: float = 0.0, additive: bool = true, scaled: bool = true):
	var sz = size * (FX if scaled else 1.0)
	var rs = rise * (FX if scaled else 1.0)
	var q = _quad(Vector2(sz, sz), col, additive, glow_tex, 2, true)
	q.position = pos
	add_child(q)
	q.scale = Vector3.ONE * 0.3
	var m: StandardMaterial3D = q.material_override
	var tw = q.create_tween()
	tw.set_parallel(true)
	tw.tween_property(q, "scale", Vector3.ONE, life)
	tw.tween_property(q, "position:y", pos.y + rs, life)
	tw.tween_property(m, "albedo_color:a", 0.0, life)
	tw.chain().tween_callback(q.queue_free)


func fx_text(txt: String, pos: Vector3, col: Color):
	if n_text > 24:
		return
	n_text += 1
	var l = Label3D.new()
	l.text = txt
	l.font_size = 64
	l.pixel_size = 0.0026
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.modulate = col
	l.outline_size = 12
	l.position = pos
	add_child(l)
	var tw = l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", pos.y + 0.5, 0.7)
	tw.tween_property(l, "modulate:a", 0.0, 0.7)
	tw.chain().tween_callback(_text_done.bind(l))


func _text_done(l):
	n_text -= 1
	l.queue_free()


func say(t, dur = 3.0):
	msg = t
	msg_t = dur


# ----------------------------------------------------------------- towers
func _make_tower(team: int, pos: Vector2, is_base: bool):
	var t = Tower.new()
	t.team = team
	t.pos2 = pos
	t.base = is_base
	t.hp = 3200.0 if is_base else 1600.0
	t.maxhp = t.hp
	t.dmg = 70.0 if is_base else 55.0
	t.rng = 260.0 if is_base else 190.0
	t.r = 55.0 if is_base else 34.0
	var s = 1.45 if is_base else 1.0
	var col = team_color(team)
	var holder = Node3D.new()
	holder.position = _w(pos)
	add_child(holder)
	var body = Node3D.new()
	body.scale = Vector3.ONE * s * TOWER_S
	holder.add_child(body)
	var stone = _mat(Color(0.62, 0.6, 0.58))
	var dark = _mat(Color(0.33, 0.31, 0.3))
	_cyl(body, 1.15, 1.25, 0.3, Vector3(0, 0.15, 0), dark)
	_cyl(body, 0.8, 0.95, 2.6, Vector3(0, 1.6, 0), stone)
	_cyl(body, 0.9, 0.9, 0.25, Vector3(0, 1.95, 0), _mat(col, 0.3))
	_cyl(body, 1.1, 0.9, 0.5, Vector3(0, 3.15, 0), stone)
	for i in 8:
		var a = TAU * i / 8.0
		var b = _box(body, Vector3(0.3, 0.35, 0.3), Vector3(cos(a) * 1.0, 3.55, sin(a) * 1.0), stone)
		b.rotation.y = -a
	_cyl(body, 0.0, 0.95, 1.1, Vector3(0, 4.25, 0), _mat(col.darkened(0.45), 0.0, 0.6))
	_box(body, Vector3(0.5, 0.9, 0.15), Vector3(0, 0.75, 0.93), _mat(Color(0.18, 0.11, 0.07)))
	var crystal = Node3D.new()
	crystal.position = Vector3(0, 5.2, 0)
	body.add_child(crystal)
	var cmat = _mat(col, 2.5, 0.2)
	_cyl(crystal, 0.0, 0.32, 0.55, Vector3(0, 0.27, 0), cmat)
	_cyl(crystal, 0.32, 0.0, 0.55, Vector3(0, -0.27, 0), cmat)
	var halo = _quad(Vector2(2.4, 2.4) * s * TOWER_S, Color(col, 0.5), true, glow_tex, 1, true)
	halo.position = Vector3(0, 5.2 * s * TOWER_S, 0)
	holder.add_child(halo)
	var bar = _make_bar(1.3 if is_base else 0.95, 0.8)
	bar[0].position = Vector3(0, 6.9 * s * TOWER_S, 0)
	holder.add_child(bar[0])
	t.node = holder
	t.body = body
	t.crystal = crystal
	t.halo = halo
	t.bar_node = bar[0]
	t.bar_fill = bar[1]
	t.bar_w = 1.3 if is_base else 0.95
	t.hit_y = 3.0 * s * TOWER_S
	return t


func _destroy_tower(t):
	t.dead_fx = true
	t.body.visible = false
	t.halo.visible = false
	t.bar_node.visible = false
	var rub = Node3D.new()
	var stone = _mat(Color(0.4, 0.38, 0.37))
	for i in 10:
		var a = randf() * TAU
		var d = randf_range(0.2, 1.1) * (1.4 if t.base else 1.0)
		var b = _box(rub, Vector3(randf_range(0.3, 0.7), randf_range(0.2, 0.5), randf_range(0.3, 0.7)), Vector3(cos(a) * d, 0.2, sin(a) * d), stone)
		b.rotation = Vector3(randf() * 0.6, randf() * TAU, randf() * 0.6)
	rub.scale = Vector3.ONE * TOWER_S
	t.node.add_child(rub)
	var p = _w(t.pos2)
	for i in 12:
		fx_puff(p + Vector3(randf_range(-1, 1), randf_range(0.5, 3.0), randf_range(-1, 1)) * TOWER_S, Color(0.35, 0.35, 0.38, 0.8), randf_range(2.0, 3.5), randf_range(0.9, 1.6), 1.5, false)
	for i in 6:
		fx_puff(p + Vector3(randf_range(-0.8, 0.8), randf_range(0.3, 2.0), randf_range(-0.8, 0.8)) * TOWER_S, Color(1.0, 0.55, 0.15, 0.9), randf_range(1.2, 2.0), 0.7, 1.0, true)
	shake = maxf(shake, 24.0 if t.base else 14.0)


# ----------------------------------------------------------------- characters
func _find_res(base: String):
	for ext in ["fbx", "glb", "gltf"]:
		var p = base + "." + ext
		if ResourceLoader.exists(p):
			return load(p)
	return null


func _char_data(model: String) -> Dictionary:
	if char_cache.has(model):
		return char_cache[model]
	var out = {}
	var dir = "res://assets/%s/" % model
	var m = _find_res(dir + "model")
	if m != null:
		var anims = {}
		for st in ["idle", "walk", "attack", "hit", "death"]:
			var a = _find_res(dir + st)
			if a != null:
				anims[st] = a
		out = {"model": m, "anims": anims}
	char_cache[model] = out
	return out


func _tint_meshes(node: Node, mat: Material):
	if node is MeshInstance3D:
		node.material_overlay = mat
	for ch in node.get_children():
		_tint_meshes(ch, mat)


func _untextured(node: Node) -> bool:
	if node is MeshInstance3D and node.mesh != null:
		for si in node.mesh.get_surface_count():
			var m = node.get_active_material(si)
			if m == null:
				return true
			if m is BaseMaterial3D and m.albedo_texture == null:
				return true
	for ch in node.get_children():
		if _untextured(ch):
			return true
	return false


func _make_rig(model: String, sc: float, col: Color) -> Node3D:
	for nm in [model, "knight"]:
		var data = _char_data(nm)
		if data.size() > 0:
			var rig = AnimRig.new()
			if rig.setup(data.model, data.anims, CHAR_H * sc):
				var ov = StandardMaterial3D.new()
				ov.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				if _untextured(rig):
					ov.albedo_color = Color(col.lerp(Color(0.8, 0.8, 0.85), 0.35), 0.78)
					ov.roughness = 0.55
					ov.metallic = 0.25
				else:
					ov.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					ov.albedo_color = Color(col, 0.16)
				_tint_meshes(rig, ov)
				return rig
			rig.free()
	var d = DummyRig.new()
	d.build(col, CHAR_H * sc / 1.9)
	return d


func _make_unit(team: int, d: Dictionary, pos2: Vector2, ci: int, hero_flag: bool):
	var u = Unit.new()
	u.team = team
	u.ci = ci
	u.pos2 = pos2
	u.hp = d.hp
	u.maxhp = d.hp
	u.dmg = d.dmg
	u.rng = d.rng
	u.speed = d.speed
	u.cd = d.cd
	u.r = d.r
	u.bonly = d.bonly
	u.ranged = d.ranged
	u.is_hero = hero_flag
	u.atk_dur = d.atk_dur
	u.hit_at = d.hit_at
	u.uscale = d.scale
	u.ku = K
	u.face_off = FACE_OFFSET
	u.hit_y = 0.55 * CHAR_H * d.scale
	u.walk_ws = clampf(d.speed * K / (0.9 * CHAR_H * d.scale), 0.5, 3.4)
	u.hgt_fn = _hgt
	u.face = Vector2(0, -1) if team == 0 else Vector2(0, 1)
	u.yaw = atan2(u.face.x, u.face.y) + FACE_OFFSET
	var col = team_color(team)
	u.rig = _make_rig(d.model, d.scale, col)
	u.add_child(u.rig)
	var uh = CHAR_H * d.scale
	u.add_child(_ring(d.r * K * 1.15, col))
	if hero_flag:
		u.add_child(_ring(d.r * K * 1.6, Color(1, 0.85, 0.3)))
		var lantern = OmniLight3D.new()          # night light that follows the hero
		lantern.light_color = Color(0.75, 0.85, 1.0)
		lantern.light_energy = 1.2
		lantern.omni_range = 3.6
		lantern.position = Vector3(0, 1.1, 0)
		lantern.shadow_enabled = false
		u.add_child(lantern)
	var bw = maxf(0.5, 1.1 * uh)
	var b = _make_bar(bw, 0.55)
	b[0].position = Vector3(0, uh * 1.2, 0)
	u.add_child(b[0])
	u.bar_node = b[0]
	u.bar_fill = b[1]
	u.bar_w = bw
	add_child(u)
	u.position = _w(pos2)
	return u


func _spawn_unit(team: int, ci: int, lane: int):
	var c = cards[ci]
	var p: Array = paths[lane].duplicate()
	if team == 1:
		p.reverse()
	var pos: Vector2 = p[0] + Vector2(randf_range(-12, 12), randf_range(-12, 12))
	var u = _make_unit(team, c, pos, ci, false)
	u.path = p
	u.idx = 1 if p.size() > 1 else 0
	u.scale = Vector3.ONE * 0.2
	var tw = u.create_tween()
	tw.tween_property(u, "scale", Vector3.ONE, 0.3)
	units.append(u)
	fx_puff(_w(pos) + Vector3(0, 0.3, 0), Color(team_color(team), 0.8), 2.2, 0.5, 0.4, true)


func _spawn_card(i: int):
	if over:
		return
	var c = cards[i]
	if elixir < c.cost:
		say("Not enough elixir")
		return
	elixir -= c.cost
	_spawn_unit(0, i, lane_sel)


# ----------------------------------------------------------------- combat
func _hit(target, dmg: float, from_pos: Vector2):
	if target.hp <= 0.0:
		return
	target.hp -= dmg
	target.flash = 0.12
	var recoil_ok = target is Unit
	if recoil_ok:
		target.on_hurt()
		var dv: Vector2 = target.pos2 - from_pos
		if dv.length() > 0.01:
			target.recoil = dv.normalized() * 6.0
	var wp = _w(target.pos2) + Vector3(0, target.hit_y, 0)
	fx_text(str(int(dmg)), wp + Vector3(randf_range(-0.2, 0.2), 0.4, 0), Color(1, 0.5, 0.45) if target.team == 0 else Color(1, 1, 1))
	fx_puff(wp, Color(1, 0.9, 0.55, 0.9), 0.8, 0.25, 0.0, true)
	if target.hp <= 0.0:
		_on_death(target)


func _on_death(t):
	if t is Unit:
		t.die()
		fx_puff(_w(t.pos2) + Vector3(0, 0.6, 0), Color(0.8, 0.75, 0.65, 0.7), 1.8, 0.7, 0.5, false)
		if t.is_hero:
			respawn_t = 6.0
			say("You were slain - respawning...", 3.0)
		else:
			corpses.append({"u": t, "t": 1.4})
	else:
		_destroy_tower(t)


func _fire(from3: Vector3, target, dmg: float, from2: Vector2, kind: String, col: Color):
	var n = MeshInstance3D.new()
	if kind == "arrow":
		var bm = BoxMesh.new()
		bm.size = Vector3(0.025, 0.025, 0.28)
		n.mesh = bm
		n.material_override = _mat(Color(0.9, 0.8, 0.55), 0.6)
	else:
		var sm = SphereMesh.new()
		sm.radius = 0.07
		sm.height = 0.14
		n.mesh = sm
		n.material_override = _mat(col, 2.5)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position = from3
	add_child(n)
	var b = _w(target.pos2) + Vector3(0, target.hit_y, 0)
	if kind == "arrow" and b.distance_to(from3) > 0.1:
		n.look_at(b)
	projs.append({"node": n, "a": from3, "b": b, "t": 0.0, "life": 0.22 if kind == "arrow" else 0.3,
		"arc": 0.0 if kind == "arrow" else 0.35, "target": target, "dmg": dmg, "from": from2, "done": false, "col": col})


func _step_projs(delta):
	for p in projs:
		p.t = p.t + delta
		var fr = clampf(p.t / p.life, 0.0, 1.0)
		if p.target.hp > 0.0:
			p.b = _w(p.target.pos2) + Vector3(0, p.target.hit_y, 0)
		var pos: Vector3 = p.a.lerp(p.b, fr)
		pos.y += sin(fr * PI) * p.arc
		p.node.position = pos
		if fr >= 1.0:
			p["done"] = true
			if p.target.hp > 0.0:
				_hit(p.target, p.dmg, p.from)
			p.node.queue_free()
	projs = projs.filter(func(x): return not x.done)


func _find_target(u):
	var target = null
	var tdist = 1e9
	if not u.bonly:
		for o in units:
			if o.team != u.team and not o.dead:
				var d: float = u.pos2.distance_to(o.pos2)
				if d < tdist and d < AGGRO:
					tdist = d
					target = o
	for t in towers:
		if t.team != u.team and t.hp > 0.0:
			var d2: float = u.pos2.distance_to(t.pos2)
			if d2 < tdist and d2 < AGGRO:
				tdist = d2
				target = t
	return target


func _nearest_enemy(u, extra: float):
	var best = null
	var bd = 1e9
	for o in units:
		if o.team != u.team and not o.dead:
			var d: float = u.pos2.distance_to(o.pos2)
			if d <= u.rng + o.r + u.r + extra and d < bd:
				bd = d
				best = o
	for t in towers:
		if t.team != u.team and t.hp > 0.0:
			var d2: float = u.pos2.distance_to(t.pos2)
			if d2 <= u.rng + t.r + u.r + extra and d2 < bd:
				bd = d2
				best = t
	return best


func _start_swing(u, target):
	u.start_attack()
	u.pend = target
	u.pend_t = u.hit_at * u.atk_dur


func _resolve_swing(u, t):
	if u.ranged:
		_fire(_w(u.pos2) + Vector3(0, 0.7 * CHAR_H * u.uscale, 0), t, u.dmg, u.pos2, "arrow", Color(1, 0.9, 0.6))
	else:
		_hit(t, u.dmg, u.pos2)
		var mid = (_w(u.pos2) + _w(t.pos2)) * 0.5 + Vector3(0, 0.45, 0)
		fx_puff(mid, Color(1, 1, 1, 0.9), 1.6, 0.18, 0.0, true)
		shake = maxf(shake, 4.0 if u.is_hero else 2.0)


func _hero_strike(u):
	# melee impact: every enemy (unit or tower) inside reach and in front of the hero takes damage
	var fwd: Vector2 = u.face.normalized() if u.face.length() > 0.01 else Vector2(0, -1)
	var hits := 0
	var victims: Array = []
	for o in units:
		if o.team != u.team and not o.dead:
			victims.append(o)
	for t in towers:
		if t.team != u.team and t.hp > 0.0:
			victims.append(t)
	for v in victims:
		var dv: Vector2 = v.pos2 - u.pos2
		var dist := dv.length()
		if dist > u.rng + v.r + u.r + HERO_REACH:
			continue
		if dist > v.r + u.r and fwd.dot(dv / dist) < HERO_ARC_DOT:
			continue
		_hit(v, u.dmg, u.pos2)
		hits += 1
	var tip = _w(u.pos2) + Vector3(fwd.x, 0, fwd.y) * 0.7 + Vector3(0, 0.55, 0)
	fx_puff(tip, Color(1, 1, 1, 0.8) if hits > 0 else Color(0.85, 0.9, 1.0, 0.5), 1.8 if hits > 0 else 1.2, 0.16, 0.0, true)
	if hits > 0:
		shake = maxf(shake, 4.0)


func _walk_unit(u, dir: Vector2, delta: float):
	u.face = dir
	u.moving = true
	u.pos2 += dir * u.speed * delta
	u.step_t -= delta
	if u.step_t <= 0.0:
		u.step_t = 0.4
		fx_puff(_w(u.pos2) + Vector3(0, 0.05, 0), Color(0.6, 0.55, 0.45, 0.45), 0.6, 0.4, 0.25, false)


func _hero_step(u, delta: float):
	u.timer = maxf(0.0, u.timer - delta)
	var mv: Vector2 = joy_vec
	if mv.length() < 0.08:
		mv = kb_vec
	if u.dash_t > 0.0:
		u.dash_t -= delta
		_try_move(u, u.dash_dir * 700.0 * delta)
		u.moving = true
		for o in units:
			if o.team != u.team and not o.dead and not u.dash_hit.has(o) and o.pos2.distance_to(u.pos2) < o.r + u.r + 24.0:
				u.dash_hit.append(o)
				_hit(o, 70.0, u.pos2)
		for t in towers:
			if t.team != u.team and t.hp > 0.0 and not u.dash_hit.has(t) and t.pos2.distance_to(u.pos2) < t.r + u.r + 24.0:
				u.dash_hit.append(t)
				_hit(t, 70.0, u.pos2)
	elif mv.length() > 0.08:
		mv = mv.limit_length(1.0)
		u.face = mv.normalized()
		var sp = u.speed * (0.45 if u.atk > 0.0 else 1.0)
		_try_move(u, mv * sp * delta)
		u.moving = true
	u.pos2.x = clampf(u.pos2.x, 40.0, MAP.x - 40.0)
	u.pos2.y = clampf(u.pos2.y, 40.0, MAP.y - 40.0)
	if (atk_held or Input.is_key_pressed(KEY_J) or Input.is_key_pressed(KEY_SPACE)) and u.timer <= 0.0 and u.dash_t <= 0.0:
		# the swing always plays; who gets hurt is decided when the blade lands
		if u.atk <= 0.0 and not u.pend_hero:
			var t = _nearest_enemy(u, HERO_REACH)
			if t != null:
				u.face = t.pos2 - u.pos2
			u.timer = u.cd
			u.start_attack()
			u.pend_hero = true
			u.pend_t = u.hit_at * u.atk_dur
	u.hp = minf(u.maxhp, u.hp + 6.0 * delta)


func _skill1():
	if s1_cd > 0.0 or hero.dead or over:
		return
	s1_cd = S1_CD
	hero.spin = 0.5
	hero.start_attack()
	for o in units:
		if o.team != 0 and not o.dead and o.pos2.distance_to(hero.pos2) < 110.0 + o.r:
			_hit(o, 110.0, hero.pos2)
	for t in towers:
		if t.team != 0 and t.hp > 0.0 and t.pos2.distance_to(hero.pos2) < 110.0 + t.r:
			_hit(t, 110.0, hero.pos2)
	fx_puff(_w(hero.pos2) + Vector3(0, 0.1, 0), Color(1, 0.9, 0.5, 0.9), 4.4, 0.45, 0.0, true, false)
	shake = maxf(shake, 6.0)


func _skill2():
	if s2_cd > 0.0 or hero.dead or over:
		return
	s2_cd = S2_CD
	var d: Vector2 = joy_vec if joy_vec.length() > 0.2 else kb_vec
	if d.length() < 0.2:
		d = hero.face
	hero.dash_dir = d.normalized()
	hero.face = hero.dash_dir
	hero.dash_t = 0.22
	hero.dash_hit = []
	fx_puff(_w(hero.pos2) + Vector3(0, 0.5, 0), Color(0.6, 0.85, 1, 0.9), 3.0, 0.4, 0.0, true)


func _step_units(delta: float):
	for u in units:
		if u.dead:
			continue
		u.moving = false
		if u.pend != null:
			u.pend_t -= delta
			if u.pend_t <= 0.0:
				var pt = u.pend
				u.pend = null
				if pt.hp > 0.0:
					_resolve_swing(u, pt)
		if u.pend_hero:
			u.pend_t -= delta
			if u.pend_t <= 0.0:
				u.pend_hero = false
				_hero_strike(u)
		if u.is_hero:
			_hero_step(u, delta)
			continue
		var target = _find_target(u)
		if target != null:
			var d: float = u.pos2.distance_to(target.pos2)
			if d <= u.rng + target.r + u.r:
				u.face = target.pos2 - u.pos2
				u.timer -= delta
				if u.timer <= 0.0:
					u.timer = u.cd
					_start_swing(u, target)
			else:
				_walk_unit(u, (target.pos2 - u.pos2).normalized(), delta)
		else:
			var wp: Vector2 = u.path[u.idx]
			if u.pos2.distance_to(wp) < 10.0:
				if u.idx < u.path.size() - 1:
					u.idx += 1
			else:
				_walk_unit(u, (wp - u.pos2).normalized(), delta)
	var n = units.size()
	for i in n:
		var a = units[i]
		for j in range(i + 1, n):
			var b = units[j]
			if a.dead or b.dead:
				continue
			var dv: Vector2 = a.pos2 - b.pos2
			var l: float = dv.length()
			var minr: float = a.r + b.r
			if l < minr and l > 0.01:
				var push: Vector2 = dv / l * (minr - l) * 0.5
				if not a.is_hero:
					a.pos2 += push
				if not b.is_hero:
					b.pos2 -= push


func _step_towers(delta: float):
	for t in towers:
		if t.hp <= 0.0:
			continue
		t.timer = maxf(0.0, t.timer - delta)
		if t.timer > 0.0:
			continue
		var best = null
		var bd = 1e9
		for u in units:
			if u.team != t.team and not u.dead:
				var d: float = t.pos2.distance_to(u.pos2)
				if d < bd and d <= t.rng + u.r:
					bd = d
					best = u
		if best != null:
			t.timer = t.cd
			_fire(_w(t.pos2) + Vector3(0, t.hit_y * 1.7, 0), best, t.dmg, t.pos2, "ball", team_color(t.team))


func _enemy_ai(delta: float):
	enemy_elixir = minf(10.0, enemy_elixir + delta * ELIXIR_RATE)
	ai_t -= delta
	if ai_t > 0.0:
		return
	var opts = []
	for i in cards.size():
		if cards[i].cost <= enemy_elixir:
			opts.append(i)
	if opts.is_empty():
		ai_t = 0.5
		return
	var ci = opts[randi() % opts.size()]
	enemy_elixir -= cards[ci].cost
	_spawn_unit(1, ci, randi() % 3)
	ai_t = randf_range(2.5, 4.5)


func _end(w: bool):
	over = true
	win = w
	over_t = 0.0


# ----------------------------------------------------------------- input
func _layout():
	var vs = get_viewport().get_visible_rect().size
	layout.vs = vs
	layout.joy_zone = Rect2(0, vs.y * 0.3, vs.x * 0.38, vs.y * 0.7)
	layout.joy_def = Vector2(150, vs.y - 140)
	layout.atk = Vector2(vs.x - 120, vs.y - 120)
	layout.atk_r = 62.0
	layout.s1 = layout.atk + Vector2(-112, 12)
	layout.s2 = layout.atk + Vector2(-72, -92)
	layout.sk_r = 42.0
	var cw = 112.0
	var ch = 130.0
	var gap = 10.0
	var x0 = vs.x * 0.5 - (cw * 3 + gap * 2) * 0.5
	var cy = vs.y - ch - 8.0
	layout.cards = [Rect2(x0, cy, cw, ch), Rect2(x0 + cw + gap, cy, cw, ch), Rect2(x0 + (cw + gap) * 2, cy, cw, ch)]
	layout.bar = Rect2(x0, cy - 26.0, cw * 3 + gap * 2, 18.0)
	layout.lanes = [Vector2(vs.x * 0.5 - 70, cy - 62.0), Vector2(vs.x * 0.5, cy - 62.0), Vector2(vs.x * 0.5 + 70, cy - 62.0)]
	layout.lane_r = 20.0
	layout.mm = Rect2(10, 10, 150, 178)


func _input(event):
	if event is InputEventScreenTouch:
		if event.pressed:
			_press(event.index, event.position)
		else:
			_release(event.index)
	elif event is InputEventScreenDrag:
		_drag(event.index, event.position)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1: _spawn_card(0)
			KEY_2: _spawn_card(1)
			KEY_3: _spawn_card(2)
			KEY_Z: lane_sel = 0
			KEY_X: lane_sel = 1
			KEY_C: lane_sel = 2
			KEY_U: _skill1()
			KEY_I: _skill2()


func _press(idx: int, p: Vector2):
	if over:
		if over_t > 1.0:
			get_tree().reload_current_scene()
		return
	for i in 3:
		if layout.cards[i].has_point(p):
			_spawn_card(i)
			touches[idx] = "card"
			return
	for i in 3:
		if p.distance_to(layout.lanes[i]) < layout.lane_r + 10.0:
			lane_sel = i
			touches[idx] = "lane"
			return
	if p.distance_to(layout.atk) < layout.atk_r + 10.0:
		atk_held = true
		touches[idx] = "atk"
		return
	if p.distance_to(layout.s1) < layout.sk_r + 8.0:
		_skill1()
		touches[idx] = "s1"
		return
	if p.distance_to(layout.s2) < layout.sk_r + 8.0:
		_skill2()
		touches[idx] = "s2"
		return
	if layout.mm.has_point(p):
		_peek(p)
		touches[idx] = "mm"
		return
	if joy_idx == -1 and layout.joy_zone.has_point(p):
		joy_idx = idx
		joy_center = p
		joy_vec = Vector2.ZERO
		touches[idx] = "joy"


func _release(idx: int):
	var role = touches.get(idx, "")
	if role == "joy":
		joy_idx = -1
		joy_vec = Vector2.ZERO
	elif role == "atk":
		atk_held = false
	touches.erase(idx)


func _drag(idx: int, p: Vector2):
	var role = touches.get(idx, "")
	if role == "joy":
		joy_vec = ((p - joy_center) / 80.0).limit_length(1.0)
	elif role == "mm":
		_peek(p)


func _peek(p: Vector2):
	var mm: Rect2 = layout.mm
	var u = (p - mm.position) / mm.size
	peek_pos = Vector3(clampf(u.x, 0, 1) * MAP.x * K, 0.5, clampf(u.y, 0, 1) * MAP.y * K)
	peek_t = 2.5


# ----------------------------------------------------------------- frame
func _process(delta: float):
	tm += delta
	_layout()
	kb_vec = Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): kb_vec.x -= 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): kb_vec.x += 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): kb_vec.y -= 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): kb_vec.y += 1
	if not over:
		elixir = minf(10.0, elixir + delta * ELIXIR_RATE)
		s1_cd = maxf(0.0, s1_cd - delta)
		s2_cd = maxf(0.0, s2_cd - delta)
		_enemy_ai(delta)
		_step_units(delta)
		_step_towers(delta)
		for t in towers:
			if t.hp <= 0.0 and not t.dead_fx:
				_destroy_tower(t)
		if towers[0].hp <= 0.0:
			_end(false)
		elif towers[1].hp <= 0.0:
			_end(true)
		if hero.dead:
			respawn_t -= delta
			if respawn_t <= 0.0:
				_respawn_hero()
	else:
		over_t += delta
	_step_projs(delta)
	units = units.filter(func(x): return not x.dead)
	for u in units:
		if u != hero:
			u.tick(delta)
	hero.tick(delta)
	for c in corpses:
		c.t = c.t - delta
		c.u.tick(delta)
		if c.t < 0.5 and not c.has("fade"):
			c["fade"] = true
			var tw = c.u.create_tween()
			tw.tween_property(c.u, "scale", Vector3(0.01, 0.01, 0.01), 0.5)
		if c.t <= 0.0:
			c.u.queue_free()
	corpses = corpses.filter(func(x): return x.t > 0.0)
	for t in towers:
		t.flash = maxf(0.0, t.flash - delta * 8.0)
		if t.hp > 0.0:
			t.crystal.rotation.y += delta * 1.2
			t.crystal.position.y = 5.2 + sin(tm * 2.0 + t.pos2.x) * 0.12
			t.crystal.scale = Vector3.ONE * (1.0 + t.flash * 4.0)
			var fr = clampf(t.hp / t.maxhp, 0.0, 1.0)
			t.bar_fill.scale = Vector3(t.bar_w * maxf(fr, 0.001), 1.0, 1.0)
			var tbm: StandardMaterial3D = t.bar_fill.material_override
			tbm.albedo_color = Color(0.3, 1, 0.3) if fr > 0.4 else Color(1, 0.4, 0.2)
			if fr < 0.5 and randf() < delta * 6.0:
				fx_puff(_w(t.pos2) + Vector3(randf_range(-0.5, 0.5), t.hit_y * 1.6, randf_range(-0.5, 0.5)), Color(0.3, 0.3, 0.32, 0.7), 1.6, 1.0, 1.5, false)
	_update_cam(delta)
	if msg_t > 0.0:
		msg_t -= delta
		if msg_t <= 0.0:
			msg = ""
	hud.size = layout.vs
	hud.queue_redraw()


func _respawn_hero():
	hero.dead = false
	hero.hp = hero.maxhp
	hero.pos2 = hero_spawn
	hero.lock = 0.0
	hero.pend = null
	hero.rig.play("idle")
	units.append(hero)
	fx_puff(_w(hero.pos2) + Vector3(0, 0.5, 0), Color(1, 0.9, 0.5, 0.9), 4.0, 0.6, 0.5, true)


func _update_cam(delta: float):
	var target = _w(hero.pos2) + Vector3(0, 0.5, 0)
	if peek_t > 0.0:
		target = peek_pos
		peek_t -= delta
	target.x = clampf(target.x, 5.0, MAP.x * K - 5.0)
	target.z = clampf(target.z, 2.5, MAP.y * K - 1.5)
	cam_target = cam_target.lerp(target, 1.0 - exp(-delta * 6.0))
	var sh = Vector3.ZERO
	if shake > 0.5:
		sh = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.004
		shake = maxf(0.0, shake - delta * 40.0)
	cam.position = cam_target + Vector3(0, CAM_DIST * sin(deg_to_rad(CAM_PITCH)), CAM_DIST * cos(deg_to_rad(CAM_PITCH))) + sh


# ----------------------------------------------------------------- HUD
func _hud_bar(c, r: Rect2, frac: float, col: Color):
	c.draw_rect(r, Color(0, 0, 0, 0.6))
	c.draw_rect(Rect2(r.position, Vector2(r.size.x * clampf(frac, 0.0, 1.0), r.size.y)), col)
	c.draw_rect(r, Color(1, 1, 1, 0.6), false, 1.5)


func _hud_text(c, txt: String, pos: Vector2, w: float, size: int, col: Color):
	var font = ThemeDB.fallback_font
	c.draw_string_outline(font, pos, txt, HORIZONTAL_ALIGNMENT_CENTER, w, size, 5, Color(0, 0, 0, 0.9))
	c.draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_CENTER, w, size, col)


func _hud_button(c, pos: Vector2, rad: float, col: Color, label: String, cd: float, cd_max: float):
	c.draw_circle(pos, rad, Color(0.05, 0.07, 0.12, 0.7))
	c.draw_arc(pos, rad, 0, TAU, 40, col, 4.0)
	_hud_text(c, label, pos + Vector2(-rad, 9), rad * 2.0, 26, Color.WHITE)
	if cd > 0.0:
		c.draw_circle(pos, rad - 2.0, Color(0, 0, 0, 0.6))
		c.draw_arc(pos, rad - 6.0, -PI * 0.5, -PI * 0.5 + TAU * (cd / cd_max), 32, Color(1, 1, 1, 0.8), 5.0)
		_hud_text(c, str(ceili(cd)), pos + Vector2(-rad, 9), rad * 2.0, 26, Color.WHITE)


func _card_icon(c, i: int, ctr: Vector2):
	if i == 0:
		c.draw_colored_polygon(PackedVector2Array([ctr + Vector2(-18, -22), ctr + Vector2(18, -22), ctr + Vector2(18, 6), ctr + Vector2(0, 28), ctr + Vector2(-18, 6)]), Color(0.3, 0.5, 1.0))
		c.draw_line(ctr + Vector2(-26, 22), ctr + Vector2(26, -26), Color(0.9, 0.92, 1.0), 5.0)
	elif i == 1:
		c.draw_arc(ctr + Vector2(-8, 0), 26.0, -1.2, 1.2, 14, Color(0.6, 0.4, 0.2), 5.0)
		c.draw_line(ctr + Vector2(8, -22), ctr + Vector2(8, 22), Color(0.9, 0.9, 0.9), 2.0)
		c.draw_line(ctr + Vector2(-20, 0), ctr + Vector2(26, 0), Color(0.9, 0.8, 0.5), 3.0)
	else:
		c.draw_circle(ctr + Vector2(0, -6), 20.0, Color(0.85, 0.6, 0.4))
		c.draw_circle(ctr + Vector2(-28, 12), 11.0, Color(0.85, 0.6, 0.4))
		c.draw_circle(ctr + Vector2(28, 12), 11.0, Color(0.85, 0.6, 0.4))
		c.draw_rect(Rect2(ctr + Vector2(-20, 6), Vector2(40, 10)), Color(0.95, 0.6, 0.25))


func draw_hud(c):
	if layout.is_empty():
		return
	var vs: Vector2 = layout.vs
	var font = ThemeDB.fallback_font
	# minimap
	var mm: Rect2 = layout.mm
	if map_ui != null:
		c.draw_texture_rect(map_ui, mm, false)
	var sx = mm.size.x / MAP.x
	for t in towers:
		if t.hp > 0.0:
			c.draw_rect(Rect2(mm.position + t.pos2 * sx - Vector2(3, 3), Vector2(6, 6)), team_color(t.team))
	for u in units:
		var rr = 4.0 if u.is_hero else 2.0
		c.draw_circle(mm.position + u.pos2 * sx, rr, Color.WHITE if u.is_hero else team_color(u.team))
	c.draw_rect(mm, Color(1, 1, 1, 0.7), false, 2.0)
	# base health
	var bw = 200.0
	_hud_bar(c, Rect2(vs.x * 0.5 - bw - 10, 12, bw, 14), towers[0].hp / towers[0].maxhp, C_PLAYER)
	_hud_bar(c, Rect2(vs.x * 0.5 + 10, 12, bw, 14), towers[1].hp / towers[1].maxhp, C_ENEMY)
	if msg != "":
		_hud_text(c, msg, Vector2(0, 58), vs.x, 20, Color.WHITE)
	# elixir
	var br: Rect2 = layout.bar
	c.draw_rect(br, Color(0.1, 0.05, 0.15, 0.85))
	c.draw_rect(Rect2(br.position, Vector2(br.size.x * elixir / 10.0, br.size.y)), Color(0.85, 0.25, 0.95))
	c.draw_rect(br, Color(1, 1, 1, 0.5), false, 2.0)
	_hud_text(c, "Elixir %.1f" % elixir, br.position + Vector2(0, 15), br.size.x, 15, Color.WHITE)
	# lane chips
	var names = ["L", "M", "R"]
	for i in 3:
		var lp: Vector2 = layout.lanes[i]
		var on = i == lane_sel
		c.draw_circle(lp, layout.lane_r, Color(0.9, 0.8, 0.2, 0.9) if on else Color(0.1, 0.12, 0.2, 0.8))
		c.draw_arc(lp, layout.lane_r, 0, TAU, 24, Color(1, 1, 1, 0.8), 2.0)
		_hud_text(c, names[i], lp + Vector2(-20, 7), 40, 20, Color.BLACK if on else Color.WHITE)
	# cards
	for i in 3:
		var r: Rect2 = layout.cards[i]
		var cd = cards[i]
		var okc = elixir >= cd.cost
		c.draw_rect(r, Color(0.1, 0.12, 0.2, 0.92))
		_card_icon(c, i, r.position + Vector2(r.size.x * 0.5, 54))
		_hud_text(c, cd.name, r.position + Vector2(0, r.size.y - 10), r.size.x, 18, Color.WHITE)
		c.draw_circle(r.position + Vector2(18, 18), 14.0, Color(0.75, 0.2, 0.9))
		_hud_text(c, str(cd.cost), r.position + Vector2(4, 25), 28, 18, Color.WHITE)
		if not okc:
			c.draw_rect(r, Color(0, 0, 0, 0.5))
		c.draw_rect(r, cd.col if okc else Color(0.4, 0.4, 0.45), false, 3.0)
	# joystick
	var jb: Vector2 = joy_center if joy_idx != -1 else layout.joy_def
	c.draw_circle(jb, 80.0, Color(1, 1, 1, 0.10))
	c.draw_arc(jb, 80.0, 0, TAU, 40, Color(1, 1, 1, 0.35), 3.0)
	c.draw_circle(jb + joy_vec * 80.0, 36.0, Color(1, 1, 1, 0.35))
	# attack and skills
	var ap: Vector2 = layout.atk
	c.draw_circle(ap, layout.atk_r, Color(0.35, 0.08, 0.08, 0.75) if not atk_held else Color(0.7, 0.15, 0.15, 0.85))
	c.draw_arc(ap, layout.atk_r, 0, TAU, 40, Color(1, 0.5, 0.4), 4.0)
	_hud_text(c, "ATK", ap + Vector2(-layout.atk_r, 10), layout.atk_r * 2.0, 28, Color.WHITE)
	_hud_button(c, layout.s1, layout.sk_r, Color(1, 0.85, 0.3), "1", s1_cd, S1_CD)
	_hud_button(c, layout.s2, layout.sk_r, Color(0.5, 0.85, 1.0), "2", s2_cd, S2_CD)
	if hero.dead:
		_hud_text(c, "Respawn in %d" % ceili(respawn_t), Vector2(0, vs.y * 0.35), vs.x, 32, Color(1, 0.8, 0.5))
	if over:
		c.draw_rect(Rect2(Vector2.ZERO, vs), Color(0, 0, 0, 0.45))
		_hud_text(c, "VICTORY!" if win else "DEFEAT", Vector2(0, vs.y * 0.45), vs.x, 72, Color(1, 0.9, 0.4) if win else Color(1, 0.5, 0.5))
		if over_t > 1.0:
			_hud_text(c, "Tap to restart", Vector2(0, vs.y * 0.45 + 60), vs.x, 28, Color.WHITE)
