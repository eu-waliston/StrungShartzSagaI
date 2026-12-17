extends Node3D
const Ballistics = preload("res://scripts/ballistics.gd")
const Player = preload("res://scripts/player.gd")
const Enemy = preload("res://scripts/enemy.gd")
const GameHUD = preload("res://scripts/hud.gd")
## Fase: terreno procedural, ambiente/clima, props (MultiMesh), ondas de inimigos, kill-cam.

const SIZE := 400.0
const RES := 129

const TOD := [
	{"elev": 12.0, "az": 30.0, "col": Color(1.0, 0.62, 0.38), "e": 1.1, "top": Color(0.28, 0.38, 0.62),
	 "hor": Color(0.95, 0.62, 0.45), "gnd": Color(0.3, 0.25, 0.22), "fog": Color(0.85, 0.62, 0.5), "fd": 0.0035, "amb": 0.45},
	{"elev": 52.0, "az": -25.0, "col": Color(1.0, 0.96, 0.88), "e": 1.25, "top": Color(0.22, 0.45, 0.85),
	 "hor": Color(0.7, 0.82, 0.95), "gnd": Color(0.35, 0.34, 0.3), "fog": Color(0.72, 0.8, 0.88), "fd": 0.0022, "amb": 0.5},
	{"elev": 7.0, "az": 125.0, "col": Color(1.0, 0.45, 0.2), "e": 1.2, "top": Color(0.2, 0.2, 0.45),
	 "hor": Color(1.0, 0.45, 0.25), "gnd": Color(0.25, 0.2, 0.2), "fog": Color(0.9, 0.5, 0.35), "fd": 0.004, "amb": 0.4},
]

var noise := FastNoiseLite.new()
var color_noise := FastNoiseLite.new()
var sun: DirectionalLight3D
var env: Environment
var ballistics
var player
var hud
var state := "break"
var timer := 3.0
var to_spawn := 0
var spawn_t := 0.0
var max_alive := 4
var interval := 3.0
var combo := 0
var last_kill_ms := 0
var _kc_active := false
var _kc_next := 0

func _ready() -> void:
	Game.level = self
	randomize()
	noise.seed = randi()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.007
	noise.fractal_octaves = 3
	color_noise.seed = randi()
	color_noise.frequency = 0.05
	_build_environment()
	_build_terrain()
	_build_props()
	ballistics = Ballistics.new()
	add_child(ballistics)
	Game.ballistics = ballistics
	player = Player.new()
	add_child(player)
	player.position = Vector3(0, height_at(0, 0), 0)
	Game.player = player
	Game.player_pos = player.position + Vector3(0, 1.55, 0)
	hud = GameHUD.new()
	add_child(hud)
	hud.setup(player)
	Game.enemy_killed.connect(_on_kill)
	Game.player_died.connect(_on_player_died)
	Game.killcam.connect(_on_killcam)
	Game.settings_changed.connect(_apply_quality)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Game.message.emit("PREPARE-SE", Color(0.9, 0.8, 0.4))

func _exit_tree() -> void:
	Engine.time_scale = 1.0

func height_at(x: float, z: float) -> float:
	var d := Vector2(x, z).length()
	return noise.get_noise_2d(x, z) * 17.0 * smoothstep(22.0, 85.0, d)

# ---------------------------------------------------------------- ambiente
func _build_environment() -> void:
	var p: Dictionary = TOD[int(Game.settings["time"])]
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = p["top"]
	sm.sky_horizon_color = p["hor"]
	sm.ground_horizon_color = (p["hor"] as Color).lerp(p["gnd"], 0.5)
	sm.ground_bottom_color = p["gnd"]
	sm.sun_angle_max = 25.0
	sm.sun_curve = 0.15
	var sky := Sky.new()
	sky.sky_material = sm
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = p["amb"]
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.9
	env.fog_enabled = true
	env.fog_light_color = p["fog"]
	env.fog_density = p["fd"]
	env.fog_sky_affect = 0.4
	env.fog_aerial_perspective = 0.3
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.1
	env.glow_intensity = 0.6
	env.glow_hdr_threshold = 0.9
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-float(p["elev"]), float(p["az"]), 0.0)
	sun.light_color = p["col"]
	sun.light_energy = p["e"]
	add_child(sun)
	_apply_quality()

func _apply_quality() -> void:
	var q: int = Game.settings["quality"]
	env.glow_enabled = q >= 1
	env.ssao_enabled = q >= 2
	env.ssao_radius = 1.5
	env.ssao_intensity = 2.0
	sun.shadow_enabled = q >= 1
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q < 2 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = [60.0, 110.0, 180.0][q]
	var vp := get_viewport()
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][q]
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if q == 0 else Viewport.SCREEN_SPACE_AA_DISABLED

# ---------------------------------------------------------------- terreno
func _terrain_color(x: float, z: float, h: float, n: Vector3) -> Color:
	var v := (color_noise.get_noise_2d(x * 3.0, z * 3.0) + 1.0) * 0.5
	var c := Color(0.22, 0.34, 0.12).lerp(Color(0.38, 0.42, 0.18), v)
	c = c.lerp(Color(0.5, 0.43, 0.25), clampf((h - 6.0) / 10.0, 0.0, 0.7))
	c = c.lerp(Color(0.38, 0.36, 0.33), 1.0 - smoothstep(0.62, 0.80, n.y))
	var d := Vector2(x, z).length()
	c = c.lerp(Color(0.33, 0.26, 0.17), 1.0 - smoothstep(12.0, 26.0, d))
	return c

func _build_terrain() -> void:
	var spacing := SIZE / float(RES - 1)
	var half := SIZE * 0.5
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for zi in RES:
		for xi in RES:
			var x := -half + xi * spacing
			var z := -half + zi * spacing
			var h := height_at(x, z)
			var n := Vector3(height_at(x - 1.0, z) - height_at(x + 1.0, z), 2.0,
				height_at(x, z - 1.0) - height_at(x, z + 1.0)).normalized()
			verts.append(Vector3(x, h, z))
			norms.append(n)
			cols.append(_terrain_color(x, z, h, n))
	for zi in RES - 1:
		for xi in RES - 1:
			var i := zi * RES + xi
			idx.append_array([i, i + 1, i + RES, i + 1, i + RES + 1, i + RES])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	add_child(mi)
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_trimesh_shape()
	body.add_child(cs)
	add_child(body)

# ---------------------------------------------------------------- props
func _multimesh(mesh: Mesh, count: int, shadows: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = count
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mmi

func _build_props() -> void:
	var q: int = Game.settings["quality"]
	var n: int = [110, 220, 360][q]
	var tm := CylinderMesh.new()
	tm.top_radius = 0.12; tm.bottom_radius = 0.2; tm.height = 3.0; tm.radial_segments = 5; tm.rings = 1
	var cm := CylinderMesh.new()
	cm.top_radius = 0.0; cm.bottom_radius = 1.5; cm.height = 4.5; cm.radial_segments = 7; cm.rings = 1
	var trunks := _multimesh(tm, n, q >= 1).multimesh
	var crowns := _multimesh(cm, n, q >= 1).multimesh
	for i in n:
		var a := randf() * TAU
		var r := randf_range(32.0, 190.0)
		var x := cos(a) * r
		var z := sin(a) * r
		var y := height_at(x, z)
		var s := randf_range(0.8, 1.6)
		var b := Basis(Vector3.UP, randf() * TAU).scaled(Vector3.ONE * s)
		trunks.set_instance_transform(i, Transform3D(b, Vector3(x, y + 1.5 * s, z)))
		trunks.set_instance_color(i, Color(0.25, 0.17, 0.1))
		crowns.set_instance_transform(i, Transform3D(b, Vector3(x, y + 3.75 * s, z)))
		crowns.set_instance_color(i, Color(0.1, 0.25, 0.1).lerp(Color(0.2, 0.38, 0.12), randf()))
	var rm := SphereMesh.new()
	rm.radius = 0.5; rm.height = 1.0; rm.radial_segments = 6; rm.rings = 3
	var rocks := _multimesh(rm, 60, q >= 1).multimesh
	for i in 60:
		var a := randf() * TAU
		var r := randf_range(20.0, 180.0)
		var x := cos(a) * r
		var z := sin(a) * r
		var sc := Vector3(randf_range(1.0, 3.0), randf_range(0.6, 1.6), randf_range(1.0, 3.0))
		var b := Basis(Vector3.UP, randf() * TAU).scaled(sc)
		rocks.set_instance_transform(i, Transform3D(b, Vector3(x, height_at(x, z) + 0.1, z)))
		var g := randf_range(0.3, 0.5)
		rocks.set_instance_color(i, Color(g, g * 0.97, g * 0.92))
	var concrete := StandardMaterial3D.new()
	concrete.albedo_color = Color(0.45, 0.44, 0.42)
	concrete.roughness = 0.95
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.38, 0.26, 0.15)
	wood.roughness = 0.9
	for i in 30:
		var a := deg_to_rad(randf_range(-85.0, 85.0))
		var r := randf_range(30.0, 150.0)
		var thin := i % 4 == 0
		var sz := Vector3(randf_range(3.0, 6.0), randf_range(1.4, 2.2), 0.35 if not thin else 0.2)
		_add_cover(Vector2(sin(a) * r, -cos(a) * r), sz, thin, wood if thin else concrete)
	var sand := StandardMaterial3D.new()
	sand.albedo_color = Color(0.36, 0.3, 0.2)
	sand.roughness = 1.0
	var bag := BoxMesh.new()
	bag.size = Vector3(1.0, 0.35, 0.5)
	for layer in 2:
		for i in 12:
			var a := deg_to_rad(95.0 + i * 14.0 + layer * 7.0)
			var mi := MeshInstance3D.new()
			mi.mesh = bag
			mi.material_override = sand
			add_child(mi)
			mi.position = Vector3(cos(a) * 2.6, 0.18 + layer * 0.35, sin(a) * 2.6)
			mi.rotation.y = -a + PI * 0.5

func _add_cover(p: Vector2, size: Vector3, thin: bool, mat: Material) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(cs)
	body.add_child(mi)
	body.add_to_group("cover")
	body.set_meta("size", size)
	if thin: body.add_to_group("thin")
	add_child(body)
	body.position = Vector3(p.x, height_at(p.x, p.y) + size.y * 0.5 - 0.15, p.y)
	body.rotation.y = atan2(-p.x, -p.y) + randf_range(-0.6, 0.6)

# ---------------------------------------------------------------- ondas
func alive_count() -> int:
	return get_tree().get_nodes_in_group("enemy").size()

func _process(delta: float) -> void:
	if not player.alive: return
	if state == "break":
		timer -= delta
		if timer <= 0.0: _start_wave()
	elif to_spawn > 0:
		spawn_t -= delta
		if spawn_t <= 0.0 and alive_count() < max_alive:
			_spawn_enemy()
			to_spawn -= 1
			spawn_t = interval * randf_range(0.6, 1.3)
	elif alive_count() == 0:
		_end_wave()

func _start_wave() -> void:
	Game.wave += 1
	var w := Game.wave
	to_spawn = mini(10 + w * 5, 80)
	max_alive = mini(6 + int(w * 1.6), 26)
	interval = maxf(0.6, 2.4 - w * 0.17)
	var a := randf() * TAU
	ballistics.wind = Vector3(cos(a), 0.0, sin(a)) * randf_range(0.5, minf(3.0 + w * 1.1, 11.0))
	if w > 1: player.resupply()
	state = "wave"
	Game.message.emit("ONDA %d" % w, Color(1.0, 0.85, 0.35))

func _end_wave() -> void:
	state = "break"
	timer = 7.0
	var bonus := Game.wave * 250
	Game.score += bonus
	Game.message.emit("ONDA %d CONCLUÍDA  +%d" % [Game.wave, bonus], Color(0.5, 1.0, 0.5))

func _pick_type() -> String:
	var r := randf()
	var w := Game.wave
	if w >= 3 and r < 0.09: return "sniper"
	if w >= 4 and r < 0.21: return "heavy"
	if w >= 3 and r < 0.38: return "grenadier"
	if w >= 2 and r < 0.60: return "runner"
	return "rifleman"

func _spawn_enemy() -> void:
	var t := _pick_type()
	var e := Enemy.new()
	e.setup(t)
	var ang := deg_to_rad(randf_range(-75.0, 75.0))
	if randf() < 0.18:
		ang = deg_to_rad(randf_range(80.0, 105.0) * (1.0 if randf() < 0.5 else -1.0))
	var r := randf_range(70.0, 130.0) if t == "runner" else randf_range(95.0, 175.0)
	if t == "sniper":
		r = randf_range(150.0, 185.0)
		ang = deg_to_rad(randf_range(-60.0, 60.0))
	var x := sin(ang) * r
	var z := -cos(ang) * r
	add_child(e)
	e.global_position = Vector3(x, height_at(x, z) + 1.0, z)

# ---------------------------------------------------------------- eventos
func _on_kill(info: Dictionary) -> void:
	var now := Time.get_ticks_msec()
	combo = mini(combo + 1, 5) if now - last_kill_ms < 4000 else 1
	last_kill_ms = now
	var pts := int(info["points"]) * combo
	Game.score += pts
	Game.kills += 1
	var d: float = info["dist"]
	if info["headshot"]: Game.headshots += 1
	Game.longest = maxf(Game.longest, d)
	hud.add_feed("+%d  %s%s  %d m%s" % [pts, info["name"], "  HEADSHOT" if info["headshot"] else "", int(d),
		("  x%d" % combo) if combo > 1 else ""], Color(1.0, 0.85, 0.4) if info["headshot"] else Color.WHITE)

func _on_player_died() -> void:
	Engine.time_scale = 1.0
	Game.record_score()
	hud.show_game_over()

func _on_killcam(pos: Vector3, dir: Vector3) -> void:
	if not Game.settings["killcam"] or _kc_active or Time.get_ticks_msec() < _kc_next:
		return
	_kc_active = true
	_kc_next = Time.get_ticks_msec() + 8000
	var c := Camera3D.new()
	add_child(c)
	c.global_position = pos - dir * 4.0 + Vector3(0.8, 0.4, 0.0)
	c.look_at(pos)
	c.fov = 45.0
	c.current = true
	Engine.time_scale = 0.18
	Game.message.emit("TIRO NA CABEÇA", Color(1.0, 0.3, 0.2))
	await get_tree().create_timer(1.3, true, false, true).timeout
	Engine.time_scale = 1.0
	if is_instance_valid(c): c.queue_free()
	if is_instance_valid(player): player.cam.make_current()
	_kc_active = false
