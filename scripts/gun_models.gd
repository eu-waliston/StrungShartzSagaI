extends RefCounted
## Modelos de armas "kitbashed" em código (sem arquivos externos).
## Convenção: cano aponta para -Z, origem no centro do ferrolho/empunhadura.
## Cada modelo guarda meta "muzzle" (Vector3) e "sight" (altura da mira, m).
## Para usar um modelo .glb externo, veja assets/weapons/LEIA-ME.txt.

static var _mats := {}

static func mat(key: String) -> StandardMaterial3D:
	if _mats.has(key): return _mats[key]
	var m := StandardMaterial3D.new()
	match key:
		"steel": m.albedo_color = Color(0.13, 0.13, 0.14); m.metallic = 0.85; m.roughness = 0.35
		"black": m.albedo_color = Color(0.045, 0.045, 0.05); m.roughness = 0.6
		"wood": m.albedo_color = Color(0.38, 0.22, 0.1); m.roughness = 0.65
		"dwood": m.albedo_color = Color(0.2, 0.11, 0.06); m.roughness = 0.7
		"tan": m.albedo_color = Color(0.47, 0.4, 0.27); m.roughness = 0.7
		"olive": m.albedo_color = Color(0.2, 0.24, 0.13); m.roughness = 0.75
		"brass": m.albedo_color = Color(0.75, 0.58, 0.2); m.metallic = 0.9; m.roughness = 0.3
		"glass":
			m.albedo_color = Color(0.25, 0.55, 0.95, 0.55)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.metallic = 0.6; m.roughness = 0.05
			m.emission_enabled = true; m.emission = Color(0.1, 0.25, 0.5)
		"dot":
			m.albedo_color = Color(1.0, 0.1, 0.05)
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mats[key] = m
	return m

static func _mi(p: Node3D, mesh: Mesh, pos: Vector3, m: Material, rot: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation_degrees = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(mi)
	return mi

static func box(p: Node3D, size: Vector3, pos: Vector3, m: String, rot := Vector3.ZERO) -> void:
	var b := BoxMesh.new()
	b.size = size
	_mi(p, b, pos, mat(m), rot)

## Cilindro alinhado ao eixo Z (rot padrão). r2 < 0 => mesmo raio nas duas pontas.
static func cyl(p: Node3D, r: float, length: float, pos: Vector3, m: String, rot := Vector3(90, 0, 0), r2 := -1.0) -> void:
	var c := CylinderMesh.new()
	c.top_radius = r if r2 < 0.0 else r2
	c.bottom_radius = r
	c.height = length
	c.radial_segments = 10
	c.rings = 1
	_mi(p, c, pos, mat(m), rot)

static func ball(p: Node3D, r: float, pos: Vector3, m: String) -> void:
	var s := SphereMesh.new()
	s.radius = r; s.height = r * 2.0; s.radial_segments = 8; s.rings = 4
	_mi(p, s, pos, mat(m), Vector3.ZERO)

static func _scope(g: Node3D, y: float, z: float, length: float, r: float, big := false) -> void:
	cyl(g, r, length, Vector3(0, y, z), "black")
	cyl(g, r * 1.55, length * 0.22, Vector3(0, y, z - length * 0.5), "black", Vector3(90, 0, 0), r * 1.1)      # objetiva
	cyl(g, r * 1.35, length * 0.2, Vector3(0, y, z + length * 0.5), "black", Vector3(90, 0, 0), r * 1.05)     # ocular
	cyl(g, r * 1.4, 0.004, Vector3(0, y, z - length * 0.6 - 0.002), "glass")                                    # lente
	cyl(g, r * 0.5, r * 1.6, Vector3(0, y + r * 1.1, z - length * 0.05), "steel", Vector3.ZERO)                  # torre elevação
	cyl(g, r * 0.5, r * 1.6, Vector3(r * 1.1, y, z - length * 0.05), "steel", Vector3(0, 0, 90))                # torre vento
	box(g, Vector3(r * 1.2, y - 0.03, r * 1.4), Vector3(0, y * 0.5 + 0.005, z - length * 0.28), "steel")        # suportes
	box(g, Vector3(r * 1.2, y - 0.03, r * 1.4), Vector3(0, y * 0.5 + 0.005, z + length * 0.28), "steel")

static func _holo(g: Node3D, y: float, z: float) -> void:
	box(g, Vector3(0.04, 0.012, 0.055), Vector3(0, y, z), "black")
	box(g, Vector3(0.004, 0.034, 0.05), Vector3(0.018, y + 0.022, z), "black")
	box(g, Vector3(0.004, 0.034, 0.05), Vector3(-0.018, y + 0.022, z), "black")
	box(g, Vector3(0.032, 0.03, 0.003), Vector3(0, y + 0.024, z - 0.02), "glass")
	ball(g, 0.002, Vector3(0, y + 0.025, z - 0.018), "dot")

static func build(id: String) -> Node3D:
	var g := Node3D.new()
	var muzzle := Vector3(0, 0.02, -0.8)
	var sight := 0.07
	match id:
		"sr44":   # fuzil de ferrolho de madeira com luneta
			box(g, Vector3(0.05, 0.075, 0.3), Vector3(0, 0.005, -0.02), "steel")
			box(g, Vector3(0.048, 0.115, 0.4), Vector3(0, -0.03, 0.32), "wood", Vector3(-5, 0, 0))
			box(g, Vector3(0.04, 0.035, 0.2), Vector3(0, 0.045, 0.3), "dwood")
			box(g, Vector3(0.05, 0.14, 0.022), Vector3(0, -0.04, 0.52), "black", Vector3(-5, 0, 0))
			box(g, Vector3(0.052, 0.058, 0.48), Vector3(0, -0.04, -0.38), "wood")
			cyl(g, 0.012, 0.68, Vector3(0, 0.016, -0.7), "steel")
			cyl(g, 0.019, 0.08, Vector3(0, 0.016, -1.05), "steel")
			box(g, Vector3(0.042, 0.005, 0.02), Vector3(0, 0.032, -1.05), "black")
			cyl(g, 0.006, 0.07, Vector3(0.05, 0.02, 0.07), "steel", Vector3(0, 0, 90))
			ball(g, 0.014, Vector3(0.088, 0.02, 0.07), "steel")
			box(g, Vector3(0.03, 0.04, 0.09), Vector3(0, -0.075, -0.04), "steel")
			box(g, Vector3(0.022, 0.005, 0.07), Vector3(0, -0.06, 0.05), "steel")
			cyl(g, 0.004, 0.16, Vector3(0.026, -0.085, -0.52), "steel", Vector3(75, 0, 8))
			cyl(g, 0.004, 0.16, Vector3(-0.026, -0.085, -0.52), "steel", Vector3(75, 0, -8))
			_scope(g, 0.085, -0.08, 0.3, 0.019)
			muzzle = Vector3(0, 0.016, -1.1); sight = 0.085
		"m81":    # DMR semiautomático em polímero
			box(g, Vector3(0.05, 0.078, 0.32), Vector3(0, 0, -0.05), "black")
			box(g, Vector3(0.03, 0.012, 0.52), Vector3(0, 0.044, -0.13), "steel")
			box(g, Vector3(0.056, 0.062, 0.34), Vector3(0, -0.005, -0.43), "black")
			for i in 5: box(g, Vector3(0.058, 0.01, 0.012), Vector3(0, 0.012, -0.3 - i * 0.065), "steel")
			cyl(g, 0.011, 0.2, Vector3(0, 0.0, -0.7), "steel")
			cyl(g, 0.017, 0.07, Vector3(0, 0.0, -0.82), "black")
			box(g, Vector3(0.046, 0.09, 0.27), Vector3(0, -0.02, 0.3), "black", Vector3(4, 0, 0))
			box(g, Vector3(0.04, 0.03, 0.14), Vector3(0, 0.04, 0.32), "black")
			box(g, Vector3(0.05, 0.1, 0.02), Vector3(0, -0.03, 0.45), "steel")
			box(g, Vector3(0.036, 0.1, 0.046), Vector3(0, -0.09, 0.06), "black", Vector3(-18, 0, 0))
			box(g, Vector3(0.034, 0.13, 0.065), Vector3(0, -0.105, -0.08), "steel", Vector3(8, 0, 0))
			box(g, Vector3(0.012, 0.012, 0.04), Vector3(0.03, 0.02, -0.02), "steel")
			_scope(g, 0.078, -0.1, 0.24, 0.017)
			muzzle = Vector3(0, 0.0, -0.86); sight = 0.078
		"vk9":    # carabina com mira holográfica
			box(g, Vector3(0.05, 0.07, 0.26), Vector3(0, 0, -0.02), "black")
			box(g, Vector3(0.03, 0.01, 0.4), Vector3(0, 0.04, -0.1), "steel")
			box(g, Vector3(0.05, 0.056, 0.22), Vector3(0, -0.004, -0.28), "olive")
			cyl(g, 0.009, 0.14, Vector3(0, 0.005, -0.46), "steel")
			cyl(g, 0.013, 0.05, Vector3(0, 0.005, -0.55), "black")
			box(g, Vector3(0.04, 0.07, 0.18), Vector3(0, -0.012, 0.24), "black")
			cyl(g, 0.006, 0.12, Vector3(0, 0.02, 0.17), "steel")
			box(g, Vector3(0.034, 0.09, 0.044), Vector3(0, -0.075, 0.07), "black", Vector3(-16, 0, 0))
			box(g, Vector3(0.032, 0.1, 0.06), Vector3(0, -0.09, -0.04), "steel", Vector3(8, 0, 0))
			box(g, Vector3(0.032, 0.06, 0.06), Vector3(0, -0.16, -0.025), "steel", Vector3(22, 0, 0))
			box(g, Vector3(0.026, 0.07, 0.03), Vector3(0, -0.065, -0.27), "black")
			_holo(g, 0.048, -0.05)
			muzzle = Vector3(0, 0.005, -0.58); sight = 0.07
		"p9":     # pistola
			box(g, Vector3(0.03, 0.034, 0.2), Vector3(0, 0.022, -0.06), "steel")
			box(g, Vector3(0.028, 0.03, 0.17), Vector3(0, -0.008, -0.045), "black")
			box(g, Vector3(0.03, 0.09, 0.042), Vector3(0, -0.065, 0.045), "black", Vector3(-14, 0, 0))
			box(g, Vector3(0.028, 0.012, 0.05), Vector3(0, -0.115, 0.058), "steel")
			cyl(g, 0.006, 0.02, Vector3(0, 0.022, -0.165), "black")
			box(g, Vector3(0.004, 0.009, 0.005), Vector3(0, 0.044, -0.15), "steel")
			box(g, Vector3(0.016, 0.009, 0.006), Vector3(0, 0.044, 0.03), "steel")
			box(g, Vector3(0.018, 0.004, 0.05), Vector3(0, -0.026, -0.015), "black")
			box(g, Vector3(0.006, 0.02, 0.006), Vector3(0, -0.018, 0.005), "steel")
			muzzle = Vector3(0, 0.022, -0.18); sight = 0.046
		"s12":    # escopeta pump-action
			box(g, Vector3(0.05, 0.07, 0.22), Vector3(0, 0, 0), "steel")
			cyl(g, 0.014, 0.58, Vector3(0, 0.022, -0.45), "steel")
			cyl(g, 0.012, 0.46, Vector3(0, -0.014, -0.4), "steel")
			box(g, Vector3(0.056, 0.05, 0.2), Vector3(0, -0.012, -0.36), "dwood")
			box(g, Vector3(0.045, 0.1, 0.34), Vector3(0, -0.03, 0.29), "wood", Vector3(-5, 0, 0))
			box(g, Vector3(0.048, 0.12, 0.02), Vector3(0, -0.04, 0.47), "black")
			box(g, Vector3(0.01, 0.006, 0.55), Vector3(0, 0.04, -0.45), "steel")
			ball(g, 0.005, Vector3(0, 0.046, -0.72), "brass")
			box(g, Vector3(0.025, 0.012, 0.07), Vector3(0, -0.04, -0.02), "steel")
			box(g, Vector3(0.012, 0.012, 0.05), Vector3(0.03, 0.01, 0.04), "steel")
			muzzle = Vector3(0, 0.022, -0.76); sight = 0.046
		"ax50":   # rifle anti-material .50
			box(g, Vector3(0.062, 0.09, 0.36), Vector3(0, 0, 0), "tan")
			cyl(g, 0.02, 0.78, Vector3(0, 0.012, -0.7), "steel")
			cyl(g, 0.032, 0.13, Vector3(0, 0.012, -1.12), "steel")
			for i in 3:
				box(g, Vector3(0.07, 0.014, 0.014), Vector3(0, 0.012, -1.08 - i * 0.035), "black")
			box(g, Vector3(0.052, 0.125, 0.3), Vector3(0, -0.02, 0.32), "tan", Vector3(-4, 0, 0))
			box(g, Vector3(0.042, 0.035, 0.2), Vector3(0, 0.06, 0.3), "olive")
			box(g, Vector3(0.056, 0.15, 0.03), Vector3(0, -0.03, 0.5), "black")
			box(g, Vector3(0.042, 0.12, 0.13), Vector3(0, -0.1, -0.04), "steel")
			box(g, Vector3(0.038, 0.1, 0.05), Vector3(0, -0.09, 0.12), "black", Vector3(-15, 0, 0))
			box(g, Vector3(0.012, 0.012, 0.09), Vector3(0.06, 0.02, 0.03), "steel")
			cyl(g, 0.007, 0.22, Vector3(0.035, -0.1, -0.62), "steel", Vector3(82, 0, 14))
			cyl(g, 0.007, 0.22, Vector3(-0.035, -0.1, -0.62), "steel", Vector3(82, 0, -14))
			_scope(g, 0.11, -0.1, 0.38, 0.024)
			muzzle = Vector3(0, 0.012, -1.2); sight = 0.11
		"mp7":    # submetralhadora silenciada
			box(g, Vector3(0.046, 0.076, 0.3), Vector3(0, 0, -0.05), "black")
			box(g, Vector3(0.026, 0.01, 0.3), Vector3(0, 0.043, -0.05), "steel")
			cyl(g, 0.009, 0.12, Vector3(0, 0.005, -0.26), "steel")
			cyl(g, 0.018, 0.2, Vector3(0, 0.005, -0.37), "black")
			box(g, Vector3(0.028, 0.16, 0.046), Vector3(0, -0.12, -0.01), "steel")
			box(g, Vector3(0.034, 0.088, 0.044), Vector3(0, -0.078, 0.09), "black", Vector3(-17, 0, 0))
			box(g, Vector3(0.026, 0.06, 0.03), Vector3(0, -0.06, -0.19), "black")
			box(g, Vector3(0.012, 0.05, 0.22), Vector3(0.034, 0.0, 0.2), "steel")
			box(g, Vector3(0.04, 0.05, 0.012), Vector3(0.0, 0.0, 0.31), "black")
			_holo(g, 0.05, -0.08)
			muzzle = Vector3(0, 0.005, -0.48); sight = 0.07
		"lmg":    # metralhadora leve
			box(g, Vector3(0.07, 0.092, 0.4), Vector3(0, 0, -0.05), "black")
			cyl(g, 0.03, 0.46, Vector3(0, 0.008, -0.5), "black")
			for i in 4:
				box(g, Vector3(0.066, 0.012, 0.03), Vector3(0, 0.008, -0.34 - i * 0.09), "steel")
			cyl(g, 0.011, 0.16, Vector3(0, 0.008, -0.81), "steel")
			cyl(g, 0.018, 0.06, Vector3(0, 0.008, -0.9), "black")
			box(g, Vector3(0.016, 0.045, 0.016), Vector3(0, 0.07, -0.18), "steel")
			box(g, Vector3(0.016, 0.045, 0.016), Vector3(0, 0.07, -0.42), "steel")
			cyl(g, 0.009, 0.28, Vector3(0, 0.095, -0.3), "steel")
			box(g, Vector3(0.1, 0.105, 0.1), Vector3(0, -0.1, -0.05), "tan")
			box(g, Vector3(0.022, 0.014, 0.04), Vector3(0.06, -0.04, -0.05), "brass")
			box(g, Vector3(0.05, 0.1, 0.3), Vector3(0, -0.02, 0.3), "black")
			box(g, Vector3(0.036, 0.095, 0.045), Vector3(0, -0.08, 0.1), "black", Vector3(-16, 0, 0))
			cyl(g, 0.006, 0.22, Vector3(0.04, -0.07, -0.5), "steel", Vector3(78, 0, 10))
			cyl(g, 0.006, 0.22, Vector3(-0.04, -0.07, -0.5), "steel", Vector3(78, 0, -10))
			muzzle = Vector3(0, 0.008, -0.94); sight = 0.095
		"mag44":  # revólver magnum
			box(g, Vector3(0.034, 0.058, 0.12), Vector3(0, 0, -0.02), "steel")
			cyl(g, 0.029, 0.07, Vector3(0, 0.004, -0.09), "steel")
			for i in 6:
				var a := TAU * i / 6.0
				cyl(g, 0.0055, 0.004, Vector3(cos(a) * 0.017, 0.004 + sin(a) * 0.017, -0.126), "black")
			cyl(g, 0.012, 0.22, Vector3(0, 0.022, -0.26), "steel")
			box(g, Vector3(0.012, 0.012, 0.22), Vector3(0, -0.004, -0.2), "steel")
			box(g, Vector3(0.008, 0.008, 0.21), Vector3(0, 0.038, -0.26), "steel")
			box(g, Vector3(0.006, 0.014, 0.008), Vector3(0, 0.048, -0.365), "steel")
			box(g, Vector3(0.014, 0.01, 0.01), Vector3(0, 0.04, 0.025), "black")
			box(g, Vector3(0.012, 0.024, 0.018), Vector3(0, 0.038, 0.058), "steel", Vector3(25, 0, 0))
			box(g, Vector3(0.034, 0.105, 0.046), Vector3(0, -0.075, 0.07), "dwood", Vector3(-18, 0, 0))
			box(g, Vector3(0.02, 0.004, 0.06), Vector3(0, -0.038, -0.01), "steel")
			muzzle = Vector3(0, 0.022, -0.375); sight = 0.048
		_:
			box(g, Vector3(0.05, 0.08, 0.5), Vector3.ZERO, "steel")
	g.set_meta("muzzle", muzzle)
	g.set_meta("sight", sight)
	return g
