extends Node3D
const Weapons = preload("res://scripts/weapons.gd")
const Grenade = preload("res://scripts/grenade.gd")
const GunModels = preload("res://scripts/gun_models.gd")
const AssetsLib = preload("res://scripts/assets_lib.gd")
const Strike = preload("res://scripts/strike.gd")
## Jogador parado: mira, sway, respiração, recuo, recarga, troca de armas, granadas.

const YAW_LIMIT := 105.0

class Hitbox extends StaticBody3D:
	var player
	func take_hit(dmg: float, pos: Vector3, dir: Vector3, _fp: bool, _dist: float) -> void:
		player.take_damage(dmg, pos - dir * 50.0)

var head: Node3D
var cam: Camera3D
var vm: Node3D
var muzzle_light: OmniLight3D
var yaw := 0.0
var pitch := 0.0
var recoil := 0.0
var recoil_yaw := 0.0
var kick := 0.0
var health := 100.0
var max_health := 100.0
var last_damage := 99.0
var cur := 0
var mags: Array[int] = []
var reserve: Array[int] = []
var gren_kinds := ["frag", "m24", "pipe", "flash", "smoke", "molotov", "c4", "claymore", "mine"]
var gren_counts := {"frag": 3, "m24": 1, "pipe": 1, "flash": 2, "smoke": 2, "molotov": 2, "c4": 1, "claymore": 2, "mine": 2}
var gren_i := 0
var ultimate := 0
var cooldown := 0.0
var fire_buffer := 0.0
var reloading := false
var reload_t := 0.0
var switch_t := 0.0
var scoped := false
var zoom_i := 0
var cur_fov := 72.0
var breath := 1.0
var holding_breath := false
var winded := false
var charge := -1.0
var gren_cd := 0.0
var trauma := 0.0
var suppress := 0.0
var range_m := 0.0
var _range_t := 0.0
var alive := true
var drop_marks: Array = []
var _time := randf() * 50.0

func weapon() -> Dictionary:
	return Weapons.list[cur]

func _ready() -> void:
	add_to_group("player_root")
	head = Node3D.new()
	head.position = Vector3(0, 1.55, 0)
	add_child(head)
	cam = Camera3D.new()
	cam.near = 0.05
	cam.far = 900.0
	cam.fov = Game.settings["fov"]
	cur_fov = cam.fov
	head.add_child(cam)
	cam.current = true
	var hb := Hitbox.new()
	hb.player = self
	hb.collision_layer = 4
	hb.collision_mask = 0
	hb.add_to_group("player")
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.9
	cs.shape = cap
	cs.position.y = 0.95
	hb.add_child(cs)
	add_child(hb)
	for w in Weapons.list:
		mags.append(int(w["mag"]))
		reserve.append(int(w["reserve"]))
	Game.shake.connect(func(a: float) -> void: trauma = minf(1.0, trauma + a))
	Game.suppressed.connect(func(a: float) -> void: suppress = minf(1.0, suppress + a))
	_build_viewmodel()
	_calc_marks()

# ---------------------------------------------------------------- viewmodel
var sight_h := 0.07
var flash: MeshInstance3D

func _build_viewmodel() -> void:
	if vm: vm.queue_free()
	vm = Node3D.new()
	cam.add_child(vm)
	var w := weapon()
	var gm: Node3D
	var muzzle := Vector3(0, 0.02, -0.7)
	var mname: String = w.get("model", "")
	if mname != "" and AssetsLib.has_gun(mname):          # modelo FBX do kit (PBR)
		var model := AssetsLib.gun(mname)
		for hn in w.get("hide", []):
			var h := model.find_child(hn, true, false)
			if h: (h as Node3D).visible = false
		var sc := float(w.get("model_scale", 1.0))
		model.scale = Vector3.ONE * sc
		if w.has("tint"): AssetsLib.tint(model, mname, w["tint"])
		var ab := AssetsLib.bounds(model)
		var lo := ab.position * sc
		var sz := ab.size * sc
		var extra := clampf(0.75 - sz.z, 0.0, 0.55)      # armas curtas ficam mais à frente da câmera
		var off := Vector3(-(lo.x + sz.x * 0.5), 0.05 - (lo.y + sz.y), 0.28 - extra - (lo.z + sz.z))
		model.position = off
		gm = Node3D.new()
		gm.add_child(model)
		muzzle = Vector3(0, off.y + lo.y + sz.y * 0.75, off.z + lo.z - 0.03)
		sight_h = 0.058
	else:                                                   # reserva: modelo procedural
		gm = GunModels.build(w["id"])
		muzzle = gm.get_meta("muzzle")
		sight_h = gm.get_meta("sight")
	vm.add_child(gm)
	vm.scale = Vector3.ONE * 0.55
	muzzle_light = OmniLight3D.new()
	muzzle_light.light_color = Color(1.0, 0.75, 0.4)
	muzzle_light.omni_range = 10.0
	muzzle_light.light_energy = 0.0
	muzzle_light.shadow_enabled = false
	muzzle_light.position = muzzle
	vm.add_child(muzzle_light)
	flash = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.05; sm.height = 0.1; sm.radial_segments = 6; sm.rings = 3
	flash.mesh = sm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(1.0, 0.8, 0.4)
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash.material_override = fm
	flash.position = muzzle + Vector3(0, 0, -0.05)
	flash.visible = false
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vm.add_child(flash)
	vm.position = Vector3(0.17, -0.17, -0.38)

func _calc_marks() -> void:
	drop_marks.clear()
	var w := weapon()
	if w["scope_overlay"]:
		for r in [100.0, 200.0, 300.0, 400.0]:
			drop_marks.append([r, Weapons.drop_angle(w, r)])

# ---------------------------------------------------------------- input
func _unhandled_input(event: InputEvent) -> void:
	if not alive or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event is InputEventMouseMotion:
		var f: float = cur_fov / float(Game.settings["fov"])
		var s: float = float(Game.settings["sens"]) * f   # graus por pixel
		var rel := (event as InputEventMouseMotion).relative
		yaw = clampf(yaw - rel.x * s, -YAW_LIMIT, YAW_LIMIT)
		var inv := -1.0 if Game.settings["invert"] else 1.0
		pitch = clampf(pitch - rel.y * s * inv, -22.0, 35.0)
	elif scoped and event.is_action_pressed("zoom_in"):
		_zoom_step(1)
	elif scoped and event.is_action_pressed("zoom_out"):
		_zoom_step(-1)

func _zoom_step(d: int) -> void:
	var n := (weapon()["zoom"] as Array).size()
	zoom_i = clampi(zoom_i + d, 0, n - 1)

func _process(delta: float) -> void:
	if not alive: return
	_time += delta
	cooldown = maxf(0.0, cooldown - delta)
	fire_buffer = maxf(0.0, fire_buffer - delta)
	switch_t = maxf(0.0, switch_t - delta)
	gren_cd = maxf(0.0, gren_cd - delta)
	last_damage += delta
	suppress = maxf(0.0, suppress - delta * 0.5)
	trauma = maxf(0.0, trauma - delta * 1.4)
	_handle_input(delta)
	_update_reload(delta)
	_update_breath(delta)
	_update_camera(delta)
	_update_viewmodel(delta)
	if last_damage > 6.0 and health < max_health:
		health = minf(max_health, health + 6.0 * delta)
	_range_t -= delta
	if _range_t <= 0.0:
		_range_t = 0.12
		_rangefind()
	Game.player_pos = cam.global_position

func _handle_input(delta: float) -> void:
	var w := weapon()
	for i in Weapons.list.size():
		if Input.is_action_just_pressed("weapon_%d" % (i + 1)):
			_switch(i)
	if Input.is_action_just_pressed("scope") and switch_t <= 0.0:
		scoped = not scoped
	if Input.is_action_just_pressed("cycle_zoom") and scoped:
		zoom_i = (zoom_i + 1) % (w["zoom"] as Array).size()
	if Input.is_action_just_pressed("reload"):
		_start_reload()
	if Input.is_action_just_pressed("fire"): fire_buffer = 0.25
	var want := Input.is_action_pressed("fire") if w["auto"] else fire_buffer > 0.0
	if want and cooldown <= 0.0 and switch_t <= 0.0 and not reloading:
		fire_buffer = 0.0
		if mags[cur] > 0: _fire()
		else:
			Game.play_ui("click")
			_start_reload()
	# granada: segure G para carregar, solte para arremessar
	if Input.is_action_just_pressed("grenade_next"):
		gren_i = (gren_i + 1) % gren_kinds.size()
		Game.play_ui("click")
	if Input.is_action_just_pressed("detonate"):
		get_tree().call_group("c4", "detonate")
	if Input.is_action_just_pressed("ultimate") and ultimate > 0:
		_ultimate()
	if Input.is_action_just_pressed("grenade") and int(gren_counts[gren_kinds[gren_i]]) > 0 and gren_cd <= 0.0:
		charge = 0.0
	if charge >= 0.0:
		charge = minf(charge + delta, 1.5)
		if Input.is_action_just_released("grenade"):
			_throw(charge)
			charge = -1.0

func _switch(i: int) -> void:
	if i == cur or switch_t > 0.0: return
	cur = i
	reloading = false
	scoped = false
	zoom_i = 0
	switch_t = 0.45
	_build_viewmodel()
	_calc_marks()
	Game.play_ui("click")

func _start_reload() -> void:
	var w := weapon()
	if reloading or mags[cur] >= int(w["mag"]) or reserve[cur] <= 0 or switch_t > 0.0: return
	reloading = true
	reload_t = 0.0
	Game.play_ui("reload")

func _update_reload(delta: float) -> void:
	if not reloading: return
	reload_t += delta
	var w := weapon()
	if reload_t >= float(w["reload"]):
		var take := mini(int(w["mag"]) - mags[cur], reserve[cur])
		mags[cur] += take
		reserve[cur] -= take
		reloading = false
		Game.play_ui("bolt")

func _fire() -> void:
	var w := weapon()
	cooldown = float(w["cycle"])
	mags[cur] -= 1
	var fwd := -cam.global_transform.basis.z
	var cone: float = float(w["spread"]) + float(w["acc"])
	if not scoped: cone += float(w["hip"])
	if holding_breath: cone *= 0.5
	var right := fwd.cross(Vector3.UP).normalized()
	var up2 := right.cross(fwd)
	for i in int(w["pellets"]):
		var a := randf() * TAU
		var d := (fwd + (right * cos(a) + up2 * sin(a)) * tan(randf() * cone)).normalized()
		Game.ballistics.fire(cam.global_position + fwd * 0.3, d, w, self, true)
	recoil += float(w["recoil"]) * (0.6 if scoped else 1.0)
	recoil_yaw += randf_range(-1.0, 1.0) * float(w["recoil"]) * 0.25
	kick = 1.0
	muzzle_light.light_energy = 3.0
	flash.scale = Vector3.ONE * randf_range(0.7, 1.4)
	Game.play_ui(w["sound"], 0.0, randf_range(0.97, 1.03))
	Game.shake.emit(0.05 * float(w["recoil"]))
	if w["id"] == "sr44":
		get_tree().create_timer(0.55).timeout.connect(func() -> void: Game.play_ui("bolt"))

func _ultimate() -> void:
	ultimate -= 1
	var fwd := -cam.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var d := clampf(range_m if range_m > 0.0 else 140.0, 115.0, 250.0)     # nunca perto de você
	var t := global_position + fwd * d
	t.y = Game.level.height_at(t.x, t.z)
	var s := Strike.new()
	s.target = t
	get_parent().add_child(s)

func _throw(c: float) -> void:
	var kind: String = gren_kinds[gren_i]
	gren_counts[kind] = int(gren_counts[kind]) - 1
	gren_cd = 1.2
	var g := Grenade.new()
	g.setup(kind)
	g.from_player = true
	get_parent().add_child(g)
	var fwd := -cam.global_transform.basis.z
	g.global_position = cam.global_position + fwd * 0.6 + Vector3.DOWN * 0.15
	g.linear_velocity = (fwd + Vector3.UP * 0.2).normalized() * (8.0 + 18.0 * c / 1.5) * float(Grenade.KINDS[kind]["speed"])
	Game.play_ui("throw")

# ---------------------------------------------------------------- estados
func _update_breath(delta: float) -> void:
	holding_breath = Input.is_action_pressed("hold_breath") and scoped and not winded and breath > 0.0
	if holding_breath:
		breath = maxf(0.0, breath - delta / 4.0)
		if breath <= 0.0: winded = true
	else:
		breath = minf(1.0, breath + delta / (6.0 if not winded else 4.0))
		if winded and breath > 0.35: winded = false

func _update_camera(delta: float) -> void:
	var w := weapon()
	var zooms: Array = w["zoom"]
	var zoom: float = zooms[zoom_i] if scoped else 1.0
	var base: float = Game.settings["fov"]
	var tfov := rad_to_deg(2.0 * atan(tan(deg_to_rad(base) * 0.5) / zoom))
	cur_fov = lerpf(cur_fov, tfov, 1.0 - exp(-delta * 16.0))
	cam.fov = cur_fov
	recoil = lerpf(recoil, 0.0, 1.0 - exp(-delta * 7.0))
	recoil_yaw = lerpf(recoil_yaw, 0.0, 1.0 - exp(-delta * 7.0))
	var amp := 0.22 * float(w["sway"]) * (1.0 if scoped else 0.35)
	var mult := 0.06 if holding_breath else (1.9 if winded else 1.0)
	mult *= 1.0 + (1.0 - health / max_health) * 0.8 + suppress * 1.5
	var t := _time
	var sx := (sin(t * 0.83) + 0.6 * sin(t * 2.11 + 1.3)) * amp * mult
	var sy := (cos(t * 0.97) + 0.6 * sin(t * 1.73 + 0.4)) * amp * mult
	sy += sin(t * 1.25) * 0.12 * float(w["sway"]) * (0.2 if holding_breath else 1.0)
	var sh := trauma * trauma * (3.0 if Game.settings["shake"] else 0.0)
	head.rotation_degrees = Vector3(pitch + recoil + sy + randf_range(-1, 1) * sh,
		yaw + recoil_yaw + sx + randf_range(-1, 1) * sh, 0.0)
	cam.rotation_degrees.z = randf_range(-1.0, 1.0) * sh * 0.6
	muzzle_light.light_energy = maxf(0.0, muzzle_light.light_energy - delta * 70.0)
	flash.visible = muzzle_light.light_energy > 1.2

func scope_overlay_on() -> bool:
	return scoped and bool(weapon()["scope_overlay"]) and cur_fov < float(Game.settings["fov"]) * 0.6

func _update_viewmodel(delta: float) -> void:
	var w := weapon()
	vm.visible = not scope_overlay_on()
	var target := Vector3(0.17, -0.17, -0.38)
	if scoped: target = Vector3(0.0, -sight_h * 0.6, -0.32)
	var rl := 0.0
	if reloading: rl = sin(reload_t / float(w["reload"]) * PI)
	if switch_t > 0.0: rl = maxf(rl, switch_t / 0.45)
	target += Vector3(0, -0.14 * rl, 0.06 * rl)
	target.z += kick * 0.06
	target.y += sin(_time * 1.3) * 0.003
	vm.position = vm.position.lerp(target, 1.0 - exp(-delta * 14.0))
	vm.rotation = Vector3(kick * 0.08 - 0.7 * rl, 0, 0.3 * rl)
	kick = lerpf(kick, 0.0, 1.0 - exp(-delta * 12.0))

func _rangefind() -> void:
	var space := get_world_3d().direct_space_state
	var fwd := -cam.global_transform.basis.z
	var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + fwd * 700.0, 3)
	var h := space.intersect_ray(q)
	range_m = cam.global_position.distance_to(h["position"]) if not h.is_empty() else 0.0

# ---------------------------------------------------------------- dano / suprimentos
func take_damage(amount: float, from_pos: Vector3) -> void:
	if not alive: return
	health -= amount
	last_damage = 0.0
	trauma = minf(1.0, trauma + 0.35)
	Game.player_damaged.emit(amount, from_pos)
	Game.play_ui("hurt")
	if health <= 0.0:
		alive = false
		Game.player_died.emit()

func resupply() -> void:
	for i in Weapons.list.size():
		mags[i] = int(Weapons.list[i]["mag"])
		reserve[i] = int(Weapons.list[i]["reserve"])
	for k in gren_kinds:
		gren_counts[k] = mini(int(gren_counts[k]) + (2 if k == "frag" else 1), 6 if k == "frag" else 4)
	health = minf(max_health, health + 40.0)
