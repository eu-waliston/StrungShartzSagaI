extends Node3D
const Weapons = preload("res://scripts/weapons.gd")
const Grenade = preload("res://scripts/grenade.gd")
const AssetsLib = preload("res://scripts/assets_lib.gd")
const Strike = preload("res://scripts/strike.gd")
const HandsRig = preload("res://scripts/hands_rig.gd")
const WeaponViewProfile = preload("res://scripts/weapon_view_profile.gd")
## Jogador parado: mira, sway, respiração, recuo, recarga, troca de armas, granadas.


## Viewmodel FPS com os rigs de mãos e modelos de arma originais.
## Todos os ajustes visuais por arma estão em resources/viewmodels/*.tres.
const THROW_ANIM := 0.5
const THROW_RIG_SCALE := 0.48
const THROW_RIG_POSITION := Vector3(0.02, -0.30, -0.28)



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
	_build_throw_hand()
	_calc_marks()

# ---------------------------------------------------------------- viewmodel
var flash: MeshInstance3D
var rig
var rig_hip := Vector3.ZERO
var rig_ads := Vector3.ZERO
var current_view_profile: WeaponViewProfile

var thr: Node3D
var thr_rig
var thr_held: Node3D
var throw_t := 0.0


func _hand_point(weapon_bounds: AABB, grip: Vector3) -> Vector3:
	var depth := clampf(grip.x, 0.0, 1.0)
	var height := clampf(grip.y, 0.0, 1.0)
	return Vector3(
		weapon_bounds.get_center().x + grip.z,
		weapon_bounds.position.y + weapon_bounds.size.y * height,
		lerpf(weapon_bounds.end.z, weapon_bounds.position.z, depth)
	)


func _build_viewmodel() -> void:
	if vm != null:
		vm.queue_free()
	rig = null
	muzzle_light = null
	flash = null
	rig_hip = Vector3.ZERO
	rig_ads = Vector3.ZERO
	current_view_profile = weapon().get("view_profile") as WeaponViewProfile
	if current_view_profile == null:
		push_error("A arma %s não possui perfil visual." % weapon().get("id", "unknown"))
		vm = null
		return

	vm = Node3D.new()
	vm.name = "Viewmodel"
	cam.add_child(vm)

	var weapon_root := Node3D.new()
	weapon_root.name = "WeaponRoot"
	var model_name := current_view_profile.model_id
	if not AssetsLib.has_gun(model_name):
		push_error("Modelo FBX original não encontrado: assets/guns/%s/model.fbx" % model_name)
		return
	var model := AssetsLib.gun(model_name)
	if model == null:
		push_error("Falha ao carregar modelo original: %s" % model_name)
		return

	for hidden_name in current_view_profile.hide_nodes:
		var hidden_node := model.find_child(hidden_name, true, false)
		if hidden_node is Node3D:
			(hidden_node as Node3D).visible = false

	var model_scale := current_view_profile.model_scale
	model.scale = Vector3.ONE * model_scale
	model.rotation_degrees = current_view_profile.model_rotation_degrees
	if current_view_profile.tint_enabled:
		AssetsLib.tint(model, model_name, current_view_profile.tint_color)

	var model_rotation := Basis.from_euler(Vector3(
		deg_to_rad(current_view_profile.model_rotation_degrees.x),
		deg_to_rad(current_view_profile.model_rotation_degrees.y),
		deg_to_rad(current_view_profile.model_rotation_degrees.z)
	))
	var source_bounds: AABB = Transform3D(model_rotation, Vector3.ZERO) * AssetsLib.bounds(model)
	if source_bounds.size.length_squared() <= 0.000001:
		push_error("O modelo %s não possui geometria visível." % model_name)
		return

	var scaled_origin := source_bounds.position * model_scale
	var scaled_size := source_bounds.size * model_scale
	var forward_correction := clampf(0.75 - scaled_size.z, 0.0, 0.55)
	var model_offset := Vector3(
		-(scaled_origin.x + scaled_size.x * 0.5),
		0.05 - (scaled_origin.y + scaled_size.y),
		0.28 - forward_correction - (scaled_origin.z + scaled_size.z)
	)
	model.position = model_offset
	weapon_root.add_child(model)
	vm.add_child(weapon_root)

	var muzzle_position := Vector3(
		0.0,
		model_offset.y + scaled_origin.y + scaled_size.y * 0.75,
		model_offset.z + scaled_origin.z - 0.03
	)
	muzzle_light = OmniLight3D.new()
	muzzle_light.name = "MuzzleLight"
	muzzle_light.light_color = Color(1.0, 0.75, 0.4)
	muzzle_light.omni_range = 10.0
	muzzle_light.light_energy = 0.0
	muzzle_light.shadow_enabled = false
	muzzle_light.position = muzzle_position
	weapon_root.add_child(muzzle_light)

	flash = MeshInstance3D.new()
	flash.name = "MuzzleFlash"
	var flash_mesh := SphereMesh.new()
	flash_mesh.radius = 0.05
	flash_mesh.height = 0.1
	flash_mesh.radial_segments = 6
	flash_mesh.rings = 3
	flash.mesh = flash_mesh
	var flash_material := StandardMaterial3D.new()
	flash_material.albedo_color = Color(1.0, 0.8, 0.4)
	flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash.material_override = flash_material
	flash.position = muzzle_position + Vector3(0.0, 0.0, -0.05)
	flash.visible = false
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	weapon_root.add_child(flash)

	var weapon_bounds := AssetsLib.bounds(weapon_root)
	if weapon_bounds.size.length_squared() <= 0.000001:
		push_error("Não foi possível calcular os limites de %s." % model_name)
		return

	var right_grip := _hand_point(weapon_bounds, current_view_profile.right_grip)
	var left_grip := _hand_point(weapon_bounds, current_view_profile.left_grip)
	var candidate = HandsRig.new()
	if not candidate.setup(current_view_profile.rig_kind):
		push_error("Não foi possível iniciar o rig: %s" % current_view_profile.rig_kind)
		return

	var holder := Node3D.new()
	holder.name = "HandsRigAnchor"
	holder.rotation.y = PI
	vm.add_child(holder)
	if not candidate.enter(holder) or not candidate.is_ready_to_fit():
		push_error("Rig %s não está pronto para encaixar arma." % current_view_profile.rig_kind)
		holder.queue_free()
		return

	if not candidate.fit_weapon(
		weapon_root,
		weapon_bounds,
		right_grip,
		left_grip,
		current_view_profile.grip_offset,
		current_view_profile.grip_scale_multiplier,
		current_view_profile.uses_support_hand()
	):
		push_error("Falha ao encaixar %s no rig %s." % [model_name, current_view_profile.rig_kind])
		return

	rig = candidate
	vm.scale = Vector3.ONE * current_view_profile.viewmodel_scale
	rig_hip = current_view_profile.hip_position * current_view_profile.viewmodel_scale
	var center_in_viewmodel: Vector3 = (
		vm.global_transform.affine_inverse() * weapon_root.to_global(weapon_bounds.get_center())
	)
	rig_hip.x += (
		-center_in_viewmodel.x * current_view_profile.viewmodel_scale
		+ current_view_profile.horizontal_center_offset
	)

	var sight_point := Vector3(
		weapon_bounds.get_center().x,
		weapon_bounds.position.y + weapon_bounds.size.y * current_view_profile.ads_height_ratio,
		weapon_bounds.position.z + weapon_bounds.size.z * current_view_profile.ads_depth_ratio
	)
	var sight_in_viewmodel: Vector3 = (
		vm.global_transform.affine_inverse() * weapon_root.to_global(sight_point)
	)
	rig_ads = Vector3(-sight_in_viewmodel.x, -sight_in_viewmodel.y, rig_hip.z)
	vm.position = rig_hip
	vm.rotation_degrees = current_view_profile.viewmodel_rotation_degrees
	rig.restart("take")

func _build_throw_hand() -> void:
	if thr != null:
		thr.queue_free()
	thr = Node3D.new()
	thr.name = "ThrowViewmodel"
	thr.scale = Vector3.ONE * THROW_RIG_SCALE
	thr.position = THROW_RIG_POSITION * THROW_RIG_SCALE
	cam.add_child(thr)

	var candidate = HandsRig.new()
	if not candidate.setup("knife"):
		push_error("Não foi possível carregar o rig original de mãos da faca.")
		thr.visible = false
		return

	var holder := Node3D.new()
	holder.name = "ThrowHandsAnchor"
	holder.rotation.y = PI
	thr.add_child(holder)
	if candidate.enter(holder):
		thr_rig = candidate
	else:
		push_error("Não foi possível iniciar o rig de mãos do arremesso.")
		holder.queue_free()
	thr.visible = false

func _set_held() -> void:
	if thr_held != null:
		thr_held.queue_free()
	var kind: String = gren_kinds[gren_i]
	var info: Dictionary = Grenade.KINDS[kind]
	thr_held = Node3D.new()

	if AssetsLib.has_gun(info["model"]):
		var model := AssetsLib.gun(info["model"])
		if model != null:
			var model_scale := float(info["scale"]) * 0.8
			model.scale = Vector3.ONE * model_scale
			var bounds := AssetsLib.bounds(model)
			model.position = -(bounds.position + bounds.size * 0.5) * model_scale
			thr_held.add_child(model)

	if thr_rig != null:
		thr_rig.hold(thr_held)
	else:
		thr_held.visible = false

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
		yaw -= rel.x * s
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
		_set_held()
		if thr_rig != null: thr_rig.restart("take")
	if charge >= 0.0:
		charge = minf(charge + delta, 1.5)
		if Input.is_action_just_released("grenade"):
			throw_t = THROW_ANIM if thr_rig else 0.25
			if thr_rig != null: thr_rig.play("fire")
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
	if rig != null: rig.reload(mags[cur] > 0)

func _update_reload(delta: float) -> void:
	if not reloading: return
	reload_t += delta
	var w := weapon()
	if reload_t >= float(w["reload"]):
		var take := mini(int(w["mag"]) - mags[cur], reserve[cur])
		mags[cur] += take
		reserve[cur] -= take
		reloading = false
		if rig != null:
			rig.set_grip_ik_enabled(true)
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
	if rig != null: rig.play("fire")
	if muzzle_light != null: muzzle_light.light_energy = 3.0
	if flash != null: flash.scale = Vector3.ONE * randf_range(0.7, 1.4)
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
	var target_fov := rad_to_deg(2.0 * atan(tan(deg_to_rad(base) * 0.5) / zoom))
	cur_fov = lerpf(cur_fov, target_fov, 1.0 - exp(-delta * 16.0))
	cam.fov = cur_fov
	recoil = lerpf(recoil, 0.0, 1.0 - exp(-delta * 7.0))
	recoil_yaw = lerpf(recoil_yaw, 0.0, 1.0 - exp(-delta * 7.0))

	var amplitude := 0.22 * float(w["sway"]) * (1.0 if scoped else 0.35)
	var multiplier := 0.06 if holding_breath else (1.9 if winded else 1.0)
	multiplier *= 1.0 + (1.0 - health / max_health) * 0.8 + suppress * 1.5
	var time_value := _time
	var sway_x := (sin(time_value * 0.83) + 0.6 * sin(time_value * 2.11 + 1.3)) * amplitude * multiplier
	var sway_y := (cos(time_value * 0.97) + 0.6 * sin(time_value * 1.73 + 0.4)) * amplitude * multiplier
	sway_y += sin(time_value * 1.25) * 0.12 * float(w["sway"]) * (0.2 if holding_breath else 1.0)

	var shake := trauma * trauma * (3.0 if Game.settings["shake"] else 0.0)
	head.rotation_degrees = Vector3(
		pitch + recoil + sway_y + randf_range(-1.0, 1.0) * shake,
		yaw + recoil_yaw + sway_x + randf_range(-1.0, 1.0) * shake,
		0.0
	)
	cam.rotation_degrees.z = randf_range(-1.0, 1.0) * shake * 0.6
	if muzzle_light != null:
		muzzle_light.light_energy = maxf(0.0, muzzle_light.light_energy - delta * 70.0)
	if flash != null:
		flash.visible = muzzle_light != null and muzzle_light.light_energy > 1.2

func scope_overlay_on() -> bool:
	return scoped and bool(weapon()["scope_overlay"]) and cur_fov < float(Game.settings["fov"]) * 0.6

func _update_viewmodel(delta: float) -> void:
	if vm == null:
		_update_throw_hand(delta)
		return

	var throwing := charge >= 0.0 or throw_t > 0.0
	vm.visible = not scope_overlay_on() and not throwing
	var target := rig_hip
	if scoped:
		target = rig_ads

	# Saque e recarga são controlados pelos clips dos rigs originais.
	var transition := 0.0
	if switch_t > 0.0:
		transition = switch_t / 0.45 * 0.4
	target += Vector3(0.0, -0.12 * transition, 0.05 * transition)
	target.z += kick * 0.06
	target.y += sin(_time * 1.3) * 0.003
	vm.position = vm.position.lerp(target, 1.0 - exp(-delta * 14.0))

	var base_rotation := (
		current_view_profile.viewmodel_rotation_degrees
		if current_view_profile != null
		else Vector3.ZERO
	)
	vm.rotation_degrees = base_rotation + Vector3(
		rad_to_deg(kick * 0.05 - 0.6 * transition),
		0.0,
		rad_to_deg(0.25 * transition)
	)
	kick = lerpf(kick, 0.0, 1.0 - exp(-delta * 12.0))
	_update_throw_hand(delta)


func _update_throw_hand(delta: float) -> void:
	throw_t = maxf(0.0, throw_t - delta)
	var should_show := charge >= 0.0 or throw_t > 0.0
	if thr == null:
		return
	if thr_rig == null:
		thr.visible = false
		return

	if should_show and not thr.visible:
		thr.visible = true
		thr_rig.restart("take")
	elif not should_show and thr.visible:
		thr.visible = false
	if thr.visible and thr_held != null:
		thr_held.visible = charge >= 0.0 or throw_t > THROW_ANIM - 0.16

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
