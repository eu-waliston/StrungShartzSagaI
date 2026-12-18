extends RefCounted
## Braços em primeira pessoa (manga + luva), construídos em código.
## A origem do nó do braço é a posição da MÃO; o antebraço segue para +Z local até o cotovelo.

static var _mats := {}

static func mat(key: String) -> StandardMaterial3D:
	if _mats.has(key): return _mats[key]
	var m := StandardMaterial3D.new()
	match key:
		"glove": m.albedo_color = Color(0.09, 0.065, 0.05); m.roughness = 0.65
		"glove2": m.albedo_color = Color(0.14, 0.1, 0.07); m.roughness = 0.7
		"sleeve": m.albedo_color = Color(0.2, 0.24, 0.13); m.roughness = 0.95
		"cuff": m.albedo_color = Color(0.11, 0.11, 0.09); m.roughness = 0.8
	_mats[key] = m
	return m

static func _mi(p: Node3D, mesh: Mesh, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(mi)
	return mi

static func _capsule(r: float, h: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 10
	c.rings = 4
	return c

## axis: "y" = punho em torno de uma empunhadura vertical; "z" = em torno de um guarda-mão horizontal.
static func make_arm(left: bool, axis := "y", fist_scale := 1.0) -> Node3D:
	var arm := Node3D.new()
	var glove := mat("glove")
	var sgn := -1.0 if left else 1.0              # o polegar fica do lado de dentro
	var fist := Node3D.new()
	fist.name = "fist"
	fist.scale = Vector3.ONE * fist_scale
	arm.add_child(fist)
	if axis == "y":
		_mi(fist, _capsule(0.04, 0.13), Vector3(0, 0, 0), glove)                         # palma/dedos empilhados
		for i in 4:                                                                       # nós dos dedos
			_mi(fist, _capsule(0.0115, 0.05), Vector3(-0.03 * sgn, -0.045 + i * 0.03, -0.035), mat("glove2"), Vector3(0, 0, 90))
		_mi(fist, _capsule(0.0165, 0.07), Vector3(0.022 * sgn, 0.06, -0.025), glove, Vector3(70, 0, 0))   # polegar
	else:
		_mi(fist, _capsule(0.04, 0.13), Vector3(0, -0.01, 0), glove, Vector3(90, 0, 0))
		for i in 4:
			_mi(fist, _capsule(0.0115, 0.05), Vector3(-0.045 + i * 0.03, 0.035, -0.03), mat("glove2"), Vector3(0, 0, 0))
		_mi(fist, _capsule(0.0165, 0.07), Vector3(0.03 * sgn, 0.045, -0.06), glove, Vector3(90, 0, 0))   # polegar sobre o cano
	var cuff := CylinderMesh.new()
	cuff.top_radius = 0.043; cuff.bottom_radius = 0.04; cuff.height = 0.05; cuff.radial_segments = 10; cuff.rings = 1
	_mi(arm, cuff, Vector3(0, 0, 0.075), mat("cuff"), Vector3(90, 0, 0))
	var fa := Node3D.new()                           # antebraço (comprimento ajustado em place())
	fa.name = "fa"
	arm.add_child(fa)
	var sl := CylinderMesh.new()
	sl.top_radius = 0.058; sl.bottom_radius = 0.043; sl.height = 1.0; sl.radial_segments = 10; sl.rings = 1
	_mi(fa, sl, Vector3.ZERO, mat("sleeve"), Vector3(90, 0, 0))
	return arm

## Posiciona a mão em `hand` e orienta o antebraço até `elbow` (coordenadas do pai do braço).
static func place(arm: Node3D, hand: Vector3, elbow: Vector3) -> void:
	var d := hand - elbow
	arm.position = hand
	arm.basis = Basis.looking_at(d.normalized(), Vector3.UP)
	var l := maxf(0.1, d.length() - 0.1)
	var fa: Node3D = arm.get_node("fa")
	fa.position = Vector3(0, 0, 0.1 + l * 0.5)
	fa.scale = Vector3(1, 1, l)
