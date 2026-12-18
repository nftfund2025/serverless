extends RefCounted
# Procedural Rostam model built from primitives, facing +Z, feet at y = 0, about 1.9 m tall.
# Right hand (character's right, which is -X) holds the mace.
# Used when no FBX/GLB model is present in assets/rostam/.

static func build(team: Color) -> Node3D:
	var root := Node3D.new()

	var skin := _mat(Color(0.52, 0.38, 0.28), 0.7)
	var beard := _mat(Color(0.08, 0.06, 0.05), 0.9)
	var steel := _mat(Color(0.5, 0.52, 0.56), 0.35, 0.8)
	var gold := _mat(Color(0.85, 0.65, 0.25), 0.3, 0.9)
	var cloth := _mat(Color(0.5, 0.08, 0.08), 0.8)
	var sash := _mat(team, 0.7)
	var tiger := _mat(Color(0.9, 0.5, 0.15), 0.8)
	var stripe := _mat(Color(0.08, 0.04, 0.02), 0.9)
	var rope := _mat(Color(0.7, 0.55, 0.35), 0.95)
	var leather := _mat(Color(0.2, 0.14, 0.1), 0.85)

	# legs, greaves and boots
	for sx in [-1.0, 1.0]:
		_part(root, _cyl(0.07, 0.07, 0.6), Vector3(sx * 0.14, 0.42, 0), leather)
		_part(root, _cyl(0.085, 0.1, 0.42), Vector3(sx * 0.14, 0.52, 0.01), steel)
		_part(root, _box(Vector3(0.17, 0.12, 0.34)), Vector3(sx * 0.14, 0.08, 0.06), gold)

	# red kilt with fringe
	_part(root, _cyl(0.2, 0.3, 0.42), Vector3(0, 0.76, 0), cloth)
	_part(root, _box(Vector3(0.6, 0.04, 0.02)), Vector3(0, 0.56, 0.3), gold)

	# belt and sash in the team colour, lion medallion on the hip
	_part(root, _box(Vector3(0.46, 0.1, 0.3)), Vector3(0, 0.98, 0), sash)
	_part(root, _sph(0.07), Vector3(0.2, 0.92, 0.14), gold)

	# torso armour with gold centre plate
	_part(root, _box(Vector3(0.4, 0.5, 0.26)), Vector3(0, 1.26, 0), steel)
	_part(root, _box(Vector3(0.1, 0.42, 0.02)), Vector3(0, 1.26, 0.14), gold)

	# neck, head, beard and long hair
	_part(root, _cyl(0.07, 0.08, 0.1), Vector3(0, 1.55, 0), skin)
	_part(root, _sph(0.13), Vector3(0, 1.67, 0.0), skin)
	_part(root, _box(Vector3(0.18, 0.16, 0.08)), Vector3(0, 1.6, 0.1), beard)
	_part(root, _box(Vector3(0.22, 0.3, 0.1)), Vector3(0, 1.6, -0.12), beard)

	# tiger skin over the shoulders, tiger head on top, tail hanging behind
	_part(root, _sph(0.3), Vector3(0, 1.45, -0.1), tiger, Vector3.ZERO, Vector3(1.0, 0.8, 0.5))
	_part(root, _sph(0.15), Vector3(0, 1.8, -0.14), tiger)
	_part(root, _box(Vector3(0.12, 0.08, 0.16)), Vector3(0, 1.77, -0.02), tiger)
	for ex in [-0.09, 0.09]:
		_part(root, _cyl(0.0, 0.05, 0.08), Vector3(ex, 1.93, -0.14), tiger)
	for sx2 in [-0.2, -0.1, 0.1, 0.2]:
		_part(root, _box(Vector3(0.02, 0.25, 0.52)), Vector3(sx2, 1.4, -0.1), stripe)
	_part(root, _cyl(0.03, 0.02, 0.7), Vector3(0.2, 0.9, -0.3), tiger, Vector3(-20, 0, 0))

	# lion-head pauldron on the left shoulder
	_part(root, _sph(0.14), Vector3(0.28, 1.45, 0), gold, Vector3.ZERO, Vector3(1.0, 0.9, 0.9))
	_part(root, _sph(0.06), Vector3(0.28, 1.45, 0.1), gold)

	# arms: left hangs, right bends to the hip and holds the mace
	_part(root, _cyl(0.05, 0.05, 0.5), Vector3(0.3, 1.1, 0), skin, Vector3(0, 0, -5))
	_part(root, _cyl(0.05, 0.05, 0.5), Vector3(-0.3, 1.1, 0.05), skin, Vector3(0, 0, 8))
	_part(root, _sph(0.06), Vector3(-0.3, 0.9, 0.1), skin)

	# mace (gurz) in the right hand: handle, gold head with spikes
	_part(root, _cyl(0.025, 0.025, 0.85), Vector3(-0.32, 1.2, 0.12), leather, Vector3(0, 0, -8))
	_part(root, _sph(0.12), Vector3(-0.35, 1.68, 0.12), gold)
	for i in 6:
		var a: float = float(i) * TAU / 6.0
		_part(root, _sph(0.035), Vector3(-0.35 + cos(a) * 0.14, 1.68, 0.12 + sin(a) * 0.14), gold)

	# kamand rope coiled at the waist
	_part(root, _torus(0.08, 0.16), Vector3(0.0, 0.92, 0.22), rope, Vector3(90, 0, 0))

	return root


static func _mat(col: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m


static func _part(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material, rot := Vector3.ZERO, sc := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot
	mi.scale = sc
	parent.add_child(mi)
	return mi


static func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func _sph(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	return s


static func _cyl(top: float, bottom: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	return c


static func _torus(inner: float, outer: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	return t
