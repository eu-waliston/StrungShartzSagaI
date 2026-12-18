extends RigidBody3D
## Explosivos do kit (Guns & Explosives): granadas, flash, fumaça, molotov, C4, claymore, mina.

const AL = preload("res://scripts/assets_lib.gd")

const KINDS := {
	"frag": {"model": "FragGrenade", "name": "Granada Frag", "fuse": 3.0, "radius": 9.0, "dmg": 260.0, "scale": 1.6, "speed": 1.0},
	"m24": {"model": "M24_Grenade", "name": "Granada M24", "fuse": 3.5, "radius": 11.0, "dmg": 300.0, "scale": 1.6, "speed": 1.15},
	"pipe": {"model": "Pipe_Bomb", "name": "Bomba Caseira", "fuse": 2.0, "radius": 7.5, "dmg": 230.0, "scale": 1.6, "speed": 1.0},
	"flash": {"model": "Flashbang", "name": "Granada de Luz", "fuse": 1.8, "radius": 40.0, "dmg": 0.0, "scale": 1.6, "speed": 1.0},
	"smoke": {"model": "Smoke_Grenade", "name": "Granada de Fumaça", "fuse": 1.5, "radius": 9.0, "dmg": 0.0, "scale": 1.6, "speed": 1.0},
	"molotov": {"model": "Molotv_Cocktail", "name": "Coquetel Molotov", "fuse": 6.0, "radius": 5.5, "dmg": 0.0, "scale": 1.5, "speed": 1.0},
	"c4": {"model": "C4", "name": "C4  (F detona)", "fuse": -1.0, "radius": 12.0, "dmg": 420.0, "scale": 1.5, "speed": 0.9},
	"claymore": {"model": "Claymore", "name": "Claymore", "fuse": -1.0, "radius": 9.0, "dmg": 300.0, "scale": 1.4, "speed": 0.8, "trigger": 8.0},
	"mine": {"model": "AT_MINE", "name": "Mina Antitanque", "fuse": -1.0, "radius": 6.0, "dmg": 380.0, "scale": 1.3, "speed": 0.8, "trigger": 3.5},
}

var kind := "frag"
var from_player := true
var radius := 9.0
var max_dmg := 260.0
var fuse := 3.0
var _t := 0.0
var _done := false
var _landed := 0.0
var _stuck := false

func setup(k: String) -> void:
	kind = k
	var c: Dictionary = KINDS[k]
	fuse = c["fuse"]
	radius = c["radius"]
	max_dmg = c["dmg"]

func _ready() -> void:
	var c: Dictionary = KINDS[kind]
	mass = 0.45
	collision_layer = 0
	collision_mask = 1
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 2
	linear_damp = 0.05
	angular_damp = 0.8
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.3
	pm.friction = 0.8
	physics_material_override = pm
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.09
	cs.shape = sh
	add_child(cs)
	if AL.has_gun(c["model"]):
		var m := AL.gun(c["model"])
		m.scale = Vector3.ONE * float(c["scale"])
		var ab := AL.bounds(m)
		m.position = -(ab.position + ab.size * 0.5) * float(c["scale"])
		add_child(m)
	else:
		var mi := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.065; sm.height = 0.13; sm.radial_segments = 8; sm.rings = 4
		mi.mesh = sm
		add_child(mi)
	if kind == "c4": add_to_group("c4")
	if kind == "claymore" or kind == "mine": add_to_group("mines")
	body_entered.connect(_on_contact)

func _on_contact(_b: Node) -> void:
	if kind == "molotov":
		explode()
	elif kind == "c4" or kind == "claymore" or kind == "mine":
		if not _stuck:
			_stuck = true
			set_deferred("freeze", true)

func _physics_process(delta: float) -> void:
	_t += delta
	if fuse > 0.0 and _t >= fuse:
		explode()
	elif KINDS[kind].has("trigger") and _stuck:
		_landed += delta
		if _landed > 1.2:
			var trig: float = KINDS[kind]["trigger"]
			for e in get_tree().get_nodes_in_group("enemy"):
				if e.global_position.distance_to(global_position) < trig:
					explode()
					return
	if _t > 150.0:
		queue_free()

func detonate() -> void:
	if kind == "c4": explode()

func explode() -> void:
	if _done: return
	_done = true
	var pos := global_position + Vector3.UP * 0.25
	var root: Node3D = get_parent()
	match kind:
		"flash": _flash(pos)
		"smoke": _smoke(pos, root)
		"molotov": _molotov(pos, root)
		_: blast(root, pos, radius, max_dmg, from_player, true)
	queue_free()

# ---------------------------------------------------------------- efeitos especiais
func _flash(pos: Vector3) -> void:
	Game.play_at("boom", pos, -4.0, 0.0, 1.8)
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for e in get_tree().get_nodes_in_group("enemy"):
		var d: float = e.global_position.distance_to(pos)
		if d < radius and _los(space, pos, e.global_position + Vector3.UP):
			e.stun(5.0 - 2.5 * d / radius)
	var pd := Game.player_pos.distance_to(pos)
	if pd < 35.0:
		Game.screen_flash.emit(clampf(1.3 - pd / 35.0, 0.3, 1.0))
	_light(get_parent(), pos, Color(1, 1, 1), 14.0, 40.0, 0.4)

func _smoke(pos: Vector3, root: Node) -> void:
	Game.smokes.append([pos, 9.0, Time.get_ticks_msec() + 16000])
	Game.play_at("throw", pos, 0.0, 0.0, 0.5)
	var fx := Node3D.new()
	root.add_child(fx)
	fx.global_position = pos
	var p := CPUParticles3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.8; sm.height = 1.6; sm.radial_segments = 6; sm.rings = 3
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.8, 0.8, 0.8, 0.0), Color(0.78, 0.78, 0.78, 0.55), Color(0.7, 0.7, 0.7, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	p.color_ramp = g
	p.amount = 40; p.lifetime = 6.0; p.explosiveness = 0.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; p.emission_sphere_radius = 3.0
	p.direction = Vector3.UP; p.spread = 70.0
	p.initial_velocity_min = 0.3; p.initial_velocity_max = 1.4
	p.gravity = Vector3(0, 0.2, 0)
	p.scale_amount_min = 2.0; p.scale_amount_max = 4.5
	p.mesh = sm; p.material_override = mat
	fx.add_child(p)
	p.emitting = true
	var tw := fx.create_tween()
	tw.tween_interval(14.0)
	tw.tween_callback(func() -> void: p.emitting = false)
	tw.tween_interval(6.5)
	tw.tween_callback(fx.queue_free)

func _molotov(pos: Vector3, root: Node) -> void:
	Game.play_at("boom", pos, -6.0, 0.0, 1.4)
	var fz := FireZone.new()
	fz.radius = radius
	root.add_child(fz)
	fz.global_position = pos

class FireZone extends Node3D:
	var radius := 5.5
	var life := 9.0
	var _tick := 0.0
	var _light: OmniLight3D
	func _ready() -> void:
		var p := CPUParticles3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.25; sm.height = 0.5; sm.radial_segments = 6; sm.rings = 3
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(1, 0.9, 0.3, 0.9), Color(1, 0.4, 0.05, 0.7), Color(0.15, 0.1, 0.1, 0.0)])
		g.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
		p.color_ramp = g
		p.amount = 60; p.lifetime = 0.9
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE; p.emission_sphere_radius = radius * 0.8
		p.direction = Vector3.UP; p.spread = 20.0
		p.initial_velocity_min = 1.0; p.initial_velocity_max = 3.0
		p.gravity = Vector3(0, 2.0, 0)
		p.scale_amount_min = 0.8; p.scale_amount_max = 2.0
		p.mesh = sm; p.material_override = mat
		add_child(p)
		p.emitting = true
		_light = OmniLight3D.new()
		_light.light_color = Color(1.0, 0.5, 0.15)
		_light.omni_range = radius * 3.0
		add_child(_light)
	func _physics_process(delta: float) -> void:
		life -= delta
		_light.light_energy = 2.5 + sin(life * 30.0) * 0.8
		_tick -= delta
		if _tick <= 0.0:
			_tick = 0.5
			for e in get_tree().get_nodes_in_group("enemy"):
				var d: float = e.global_position.distance_to(global_position)
				if d < radius:
					e.take_hit(16.0, e.global_position + Vector3.UP, Vector3.UP, true, d, "torso")
					if is_instance_valid(e) and not e.dead: e.ignite(2.5)
		if life <= 0.0: queue_free()

# ---------------------------------------------------------------- explosão genérica (compartilhada)
static func _los(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	return space.intersect_ray(q).is_empty()

static func _light(root: Node, pos: Vector3, col: Color, energy: float, rng: float, secs: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	root.add_child(l)
	l.global_position = pos
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, secs)
	tw.tween_callback(l.queue_free)

static func blast(root: Node3D, pos: Vector3, radius: float, max_dmg: float, from_player: bool, use_los := true) -> void:
	var space: PhysicsDirectSpaceState3D = root.get_world_3d().direct_space_state
	if from_player:
		for e in root.get_tree().get_nodes_in_group("enemy"):
			var d: float = e.global_position.distance_to(pos)
			if d > radius: continue
			if use_los and not _los(space, pos, e.global_position + Vector3.UP): continue
			e.take_hit(max_dmg * (1.0 - d / radius), e.global_position + Vector3.UP,
				(e.global_position - pos).normalized(), true, d, "torso")
	var pd := Game.player_pos.distance_to(pos)
	if pd < radius and Game.player != null and (not use_los or _los(space, pos, Game.player_pos)):
		Game.player.take_damage(110.0 * (1.0 - pd / radius), pos)
	Game.shake.emit(clampf(1.0 - pd / (radius * 5.0), 0.0, 1.0))
	Game.play_at("boom", pos, 6.0 + radius * 0.2, 0.0, clampf(9.0 / radius, 0.5, 1.2))
	_fx(root, pos, radius)

static func _fx(root: Node, pos: Vector3, radius: float) -> void:
	var k := radius / 9.0
	var fx := Node3D.new()
	root.add_child(fx)
	fx.global_position = pos
	var sm := SphereMesh.new()
	sm.radius = 0.3; sm.height = 0.6; sm.radial_segments = 6; sm.rings = 3
	var fm := StandardMaterial3D.new()
	fm.vertex_color_use_as_albedo = true
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var fire := CPUParticles3D.new()
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 0.85, 0.4, 1), Color(0.9, 0.3, 0.05, 0.8), Color(0.12, 0.1, 0.1, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	fire.color_ramp = g
	fire.amount = int(clampf(36.0 * k, 36.0, 140.0)); fire.lifetime = 0.9 + k * 0.2; fire.one_shot = true; fire.explosiveness = 1.0
	fire.direction = Vector3.UP; fire.spread = 90.0
	fire.initial_velocity_min = 3.0 * k; fire.initial_velocity_max = 9.0 * k
	fire.gravity = Vector3(0, 1.5, 0)
	fire.scale_amount_min = 0.8 * k; fire.scale_amount_max = 2.2 * k
	fire.mesh = sm; fire.material_override = fm
	fx.add_child(fire)
	fire.emitting = true
	var smoke := CPUParticles3D.new()
	var sg := Gradient.new()
	sg.colors = PackedColorArray([Color(0.25, 0.24, 0.22, 0.6), Color(0.3, 0.3, 0.3, 0.0)])
	smoke.color_ramp = sg
	smoke.amount = int(clampf(22.0 * k, 22.0, 90.0)); smoke.lifetime = 3.0 + k; smoke.one_shot = true; smoke.explosiveness = 0.9
	smoke.direction = Vector3.UP; smoke.spread = 60.0
	smoke.initial_velocity_min = 1.0 * k; smoke.initial_velocity_max = 4.0 * k
	smoke.gravity = Vector3(0, 0.8, 0)
	smoke.scale_amount_min = 1.5 * k; smoke.scale_amount_max = 3.5 * k
	smoke.mesh = sm; smoke.material_override = fm
	fx.add_child(smoke)
	smoke.emitting = true
	_light(fx, pos, Color(1.0, 0.65, 0.3), 8.0 * k, 22.0 * k, 0.35)
	var tw := fx.create_tween()
	tw.tween_interval(4.0 + k)
	tw.tween_callback(fx.queue_free)
