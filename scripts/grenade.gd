extends RigidBody3D
## Granada física (RigidBody3D) com explosão em área, linha de visão e queda de dano.

var fuse := 3.0
var from_player := true
var radius := 9.0
var max_dmg := 260.0
var _t := 0.0
var _done := false

func _ready() -> void:
	mass = 0.45
	collision_layer = 0
	collision_mask = 1
	continuous_cd = true
	linear_damp = 0.05
	angular_damp = 0.8
	var pm := PhysicsMaterial.new()
	pm.bounce = 0.35
	pm.friction = 0.7
	physics_material_override = pm
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.07
	cs.shape = sh
	add_child(cs)
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.065; sm.height = 0.13; sm.radial_segments = 8; sm.rings = 4
	mi.mesh = sm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.25, 0.3, 0.15) if from_player else Color(0.5, 0.15, 0.1)
	m.roughness = 0.6
	mi.material_override = m
	add_child(mi)

func _physics_process(delta: float) -> void:
	_t += delta
	if _t >= fuse:
		explode()

func _los(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	return space.intersect_ray(q).is_empty()

func explode() -> void:
	if _done: return
	_done = true
	var pos := global_position + Vector3.UP * 0.3
	var space := get_world_3d().direct_space_state
	if from_player:
		for e in get_tree().get_nodes_in_group("enemy"):
			var en = e
			var d: float = en.global_position.distance_to(pos)
			if d > radius or not _los(space, pos, en.global_position + Vector3.UP):
				continue
			var dmg: float = max_dmg * (1.0 - d / radius)
			en.take_hit(dmg, en.global_position + Vector3.UP, (en.global_position - pos).normalized(), true, d, "torso")
	var pd := Game.player_pos.distance_to(pos)
	if pd < radius and Game.player != null and _los(space, pos, Game.player_pos):
		Game.player.take_damage(110.0 * (1.0 - pd / radius), pos)
	Game.shake.emit(clampf(1.0 - pd / 45.0, 0.0, 1.0))
	Game.play_at("boom", pos, 6.0)
	_spawn_fx(pos)
	queue_free()

func _spawn_fx(pos: Vector3) -> void:
	var root := Node3D.new()
	get_parent().add_child(root)
	root.global_position = pos
	var sm := SphereMesh.new()
	sm.radius = 0.3; sm.height = 0.6; sm.radial_segments = 6; sm.rings = 3
	var fire := CPUParticles3D.new()
	var fm := StandardMaterial3D.new()
	fm.vertex_color_use_as_albedo = true
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(1, 0.85, 0.4, 1), Color(0.9, 0.3, 0.05, 0.8), Color(0.12, 0.1, 0.1, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	fire.color_ramp = g
	fire.amount = 36; fire.lifetime = 0.9; fire.one_shot = true; fire.explosiveness = 1.0
	fire.direction = Vector3.UP; fire.spread = 90.0
	fire.initial_velocity_min = 3.0; fire.initial_velocity_max = 9.0
	fire.gravity = Vector3(0, 1.5, 0)
	fire.scale_amount_min = 0.8; fire.scale_amount_max = 2.2
	fire.mesh = sm; fire.material_override = fm
	root.add_child(fire)
	fire.emitting = true
	var smoke := CPUParticles3D.new()
	var sg := Gradient.new()
	sg.colors = PackedColorArray([Color(0.25, 0.24, 0.22, 0.6), Color(0.3, 0.3, 0.3, 0.0)])
	smoke.color_ramp = sg
	smoke.amount = 22; smoke.lifetime = 3.0; smoke.one_shot = true; smoke.explosiveness = 0.9
	smoke.direction = Vector3.UP; smoke.spread = 60.0
	smoke.initial_velocity_min = 1.0; smoke.initial_velocity_max = 4.0
	smoke.gravity = Vector3(0, 0.8, 0)
	smoke.scale_amount_min = 1.5; smoke.scale_amount_max = 3.5
	smoke.mesh = sm; smoke.material_override = fm
	root.add_child(smoke)
	smoke.emitting = true
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.65, 0.3)
	l.light_energy = 8.0
	l.omni_range = 22.0
	l.shadow_enabled = false
	root.add_child(l)
	var tw := root.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.35)
	tw.tween_interval(3.0)
	tw.tween_callback(root.queue_free)
