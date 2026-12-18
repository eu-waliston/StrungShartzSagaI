extends Node3D
const Weapons = preload("res://scripts/weapons.gd")
const Grenade = preload("res://scripts/grenade.gd")
const GunModels = preload("res://scripts/gun_models.gd")
const AssetsLib = preload("res://scripts/assets_lib.gd")
const Strike = preload("res://scripts/strike.gd")
const Arms = preload("res://scripts/arms.gd")
const RigHands = preload("res://scripts/rig_hands.gd")
## Jogador parado: mira, sway, respiração, recuo, recarga, troca de armas, granadas.


## ---- Visual em 1ª pessoa (mãos animadas do addon fps-hands) -----------------------------
## Para ajustar o "tamanho" e a "distância" das armas, mexa só nestes valores:
const RIG_ON := true                              # false = volta aos braços antigos feitos em código
const RIG_SCALE := 0.48                           # escala apenas do rig antigo de fallback
const RIG_HIP := Vector3(0.02, -0.30, -0.28)      # posição apenas do rig antigo de fallback
const RIG_CENTER_X := 0.0                         # ajuste horizontal apenas do rig antigo de fallback
const THROW_ANIM := 0.5                           # duração da animação do arremesso (s)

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
var sight_h := 0.07
var flash: MeshInstance3D
var arm_r: Node3D
var arm_l: Node3D
var hand_r := Vector3.ZERO
var hand_l := Vector3.ZERO
var elbow_r := Vector3.ZERO
var elbow_l := Vector3.ZERO
var thr: Node3D
var rig                                   # RigHands (mãos animadas) ou null
var gun_node: Node3D
var rig_hip := Vector3.ZERO
var rig_ads := Vector3.ZERO
var thr_rig                               # RigHands do arremesso (rig da faca) ou null
var thr_arm: Node3D
var thr_held: Node3D
var throw_t := 0.0
var last_charge := 0.0
const HAND_REST := Vector3(0.36, -0.30, -0.78)       # mão do arremesso (espaço local, escala 0.55)

func _hand_point(gb: AABB, data: Array) -> Vector3:
	# Os dois primeiros valores são frações normalizadas da caixa da arma:
	# profundidade ao longo de Z e altura ao longo de Y. O terceiro é um offset X.
	var depth := clampf(float(data[0]), 0.0, 1.0)
	var height := clampf(float(data[1]), 0.0, 1.0)
	var offset_x := float(data[2])
	return Vector3(
		gb.get_center().x + offset_x,
		gb.position.y + gb.size.y * height,
		lerpf(gb.end.z, gb.position.z, depth)
	)

func _build_viewmodel() -> void:
	if vm:
		vm.queue_free()
	rig = null
	rig_hip = Vector3.ZERO
	rig_ads = Vector3.ZERO
	vm = Node3D.new()
	vm.name = "Viewmodel"
	cam.add_child(vm)

	var w := weapon()
	var gm := Node3D.new()
	gm.name = "WeaponRoot"
	var muzzle := Vector3(0.0, 0.02, -0.7)
	var requested_model := str(w.get("model", ""))
	var model_name := requested_model
	if not AssetsLib.has_gun(model_name):
		model_name = str(w.get("legacy_model", ""))
	var is_quaternius := model_name.begins_with("q:")

	if not model_name.is_empty() and AssetsLib.has_gun(model_name):
		var model := AssetsLib.gun(model_name)
		if model != null:
			for hide_name in w.get("hide", []):
				var hidden := model.find_child(str(hide_name), true, false)
				if hidden is Node3D:
					(hidden as Node3D).visible = false

			if is_quaternius:
				# O pack Quaternius usa +X como eixo longitudinal. Girar +90° em Y
				# coloca o cano em -Z, que é a direção frontal da câmera Godot.
				var source_bounds := AssetsLib.bounds(model)
				var source_length := maxf(source_bounds.size.x, 0.001)
				var target_length := float(w.get("view_length", 0.72))
				var model_scale := target_length / source_length
				var model_rotation_degrees: Vector3 = w.get(
					"view_rotation_degrees", Vector3(0.0, 90.0, 0.0)
				)
				var rotation_radians := Vector3(
					deg_to_rad(model_rotation_degrees.x),
					deg_to_rad(model_rotation_degrees.y),
					deg_to_rad(model_rotation_degrees.z)
				)
				var rotation_basis := Basis.from_euler(rotation_radians)
				model.rotation_degrees = model_rotation_degrees
				model.scale = Vector3.ONE * model_scale
				model.position = -(rotation_basis * source_bounds.get_center()) * model_scale
				gm.add_child(model)
				gm.position = w.get("view_position", Vector3(0.02, -0.18, -0.42))
				gm.rotation_degrees = w.get("view_socket_rotation_degrees", Vector3.ZERO)
				var muzzle_source := Vector3(
					source_bounds.end.x if bool(w.get("muzzle_positive_x", true)) else source_bounds.position.x,
					source_bounds.get_center().y,
					source_bounds.get_center().z
				)
				var muzzle_in_root := model.position + model.basis * muzzle_source
				muzzle = muzzle_in_root
				sight_h = float(w.get("sight_height", 0.06))
			else:
				# Compatibilidade com os modelos FBX antigos enquanto o importador
				# de assets ainda não tiver sido executado.
				var legacy_scale := float(w.get("model_scale", 1.0))
				model.scale = Vector3.ONE * legacy_scale
				var model_rotation: Vector3 = w.get("model_rotation", Vector3.ZERO)
				model.rotation = model_rotation
				if w.has("tint"):
					AssetsLib.tint(model, model_name, w["tint"])
				var legacy_bounds := AssetsLib.bounds(model)
				var lo := legacy_bounds.position * legacy_scale
				var size := legacy_bounds.size * legacy_scale
				var extra := clampf(0.75 - size.z, 0.0, 0.55)
				var offset := Vector3(
					-(lo.x + size.x * 0.5),
					0.05 - (lo.y + size.y),
					0.28 - extra - (lo.z + size.z)
				)
				model.position = offset
				gm.add_child(model)
				muzzle = Vector3(0, offset.y + lo.y + size.y * 0.75, offset.z + lo.z - 0.03)
				sight_h = 0.058
		else:
			gm = GunModels.build(w["id"])
			muzzle = gm.get_meta("muzzle")
			sight_h = gm.get_meta("sight")
	else:
		gm = GunModels.build(w["id"])
		muzzle = gm.get_meta("muzzle")
		sight_h = gm.get_meta("sight")

	var gb := AssetsLib.bounds(gm)
	var hands_data: Dictionary = w.get(
		"hands", {"r": [0.35, 0.2, 0.0, "y"], "l": [0.65, 0.3, 0.0, "z"]}
	)
	hand_r = _hand_point(gb, hands_data["r"])
	hand_l = _hand_point(gb, hands_data["l"])

	if RIG_ON:
		var candidate = RigHands.new()
		if candidate.setup(str(w.get("rig", "ak"))):
			var holder := Node3D.new()
			# O rig antigo olha para +Z. O novo asset PSX já é alinhado pela
			# câmera autoral e não pode receber outra rotação de 180°.
			if not candidate.uses_psx():
				holder.rotation.y = PI
			vm.add_child(holder)
			if candidate.enter(holder) and candidate.can_fit():
				rig = candidate
				if rig.uses_psx():
					vm.scale = Vector3.ONE
					vm.add_child(gm)
					rig_hip = Vector3.ZERO
					rig_ads = Vector3(0.0, 0.11, 0.035)
					# Para o fallback antigo usado com o rig PSX, posicionamos o
					# conjunto por perfil, sem calcular escala pelas palmas.
					if not is_quaternius:
						gm.position = Vector3(0.02, -0.18, -0.42)
				else:
					rig.fit_gun(
						gm,
						gb,
						hand_r,
						hand_l,
						w.get("rig_off", Vector3.ZERO),
						float(w.get("gun_scale", 1.0)),
						bool(w.get("two_handed", true))
					)
					vm.scale = Vector3.ONE * RIG_SCALE
					rig_hip = RIG_HIP * RIG_SCALE
					var center_in_vm: Vector3 = vm.global_transform.affine_inverse() * gm.to_global(gb.get_center())
					rig_hip.x = -center_in_vm.x * RIG_SCALE + RIG_CENTER_X
					var ads_y := float(w.get("ads_y", 0.88))
					var ads_z := float(w.get("ads_z", 0.62))
					var sight_point := Vector3(
						gb.get_center().x,
						gb.position.y + gb.size.y * ads_y,
						gb.position.z + gb.size.z * ads_z
					)
					var sight_in_vm: Vector3 = vm.global_transform.affine_inverse() * gm.to_global(sight_point)
					rig_ads = Vector3(-sight_in_vm.x, -sight_in_vm.y, rig_hip.z)
				rig.restart("take")
			else:
				holder.queue_free()
				if candidate.root and not candidate.root.is_inside_tree():
					candidate.root.free()
				rig = null

	if rig == null:
		vm.add_child(gm)
		vm.scale = Vector3.ONE * 0.55
		vm.position = Vector3(0.14, -0.15, -0.42)
	elif rig.uses_psx():
		vm.position = Vector3.ZERO
	else:
		vm.position = rig_hip

	muzzle_light = OmniLight3D.new()
	muzzle_light.light_color = Color(1.0, 0.75, 0.4)
	muzzle_light.omni_range = 10.0
	muzzle_light.light_energy = 0.0
	muzzle_light.shadow_enabled = false
	muzzle_light.position = muzzle
	gm.add_child(muzzle_light)

	flash = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.05
	sphere.height = 0.1
	sphere.radial_segments = 6
	sphere.rings = 3
	flash.mesh = sphere
	var flash_material := StandardMaterial3D.new()
	flash_material.albedo_color = Color(1.0, 0.8, 0.4)
	flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash.material_override = flash_material
	flash.position = muzzle + Vector3(0, 0, -0.05)
	flash.visible = false
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gm.add_child(flash)

	if rig:
		return

	# Fallback visual para instalações sem o rig importado.
	var fist_scale := 0.72 if gb.size.z < 0.4 else 1.0
	arm_r = Arms.make_arm(false, hands_data["r"][3], fist_scale)
	arm_l = Arms.make_arm(true, hands_data["l"][3], fist_scale)
	vm.add_child(arm_r)
	vm.add_child(arm_l)
	elbow_r = hand_r + (Vector3(0.17, -0.32, 0.55) if gb.size.z < 0.4 else Vector3(0.10, -0.32, 0.55))
	elbow_l = hand_l + (Vector3(-0.14, -0.30, 0.52) if gb.size.z < 0.4 else Vector3(-0.22, -0.28, 0.56))
	Arms.place(arm_r, hand_r, elbow_r)
	Arms.place(arm_l, hand_l, elbow_l)

func _build_throw_hand() -> void:
	thr = Node3D.new()
	cam.add_child(thr)
	if RIG_ON:
		var holder := Node3D.new()
		var candidate = RigHands.new()
		if candidate.setup("knife"):
			if not candidate.uses_psx():
				holder.rotation.y = PI
			thr.add_child(holder)
			if candidate.enter(holder):
				thr_rig = candidate
				if thr_rig.uses_psx():
					thr.scale = Vector3.ONE
					thr.position = Vector3(0.0, -0.08, -0.05)
				else:
					thr.scale = Vector3.ONE * RIG_SCALE
					thr.position = RIG_HIP * RIG_SCALE
			else:
				holder.queue_free()
				if candidate.root and not candidate.root.is_inside_tree():
					candidate.root.free()
		else:
			holder.queue_free()
	if thr_rig == null:
		thr.scale = Vector3.ONE * 0.55
		thr_arm = Arms.make_arm(false, "y")
		thr.add_child(thr_arm)
	thr.visible = false

func _set_held() -> void:
	if thr_held: thr_held.queue_free()
	var k: String = gren_kinds[gren_i]
	var info: Dictionary = Grenade.KINDS[k]
	thr_held = Node3D.new()
	var sc_mul := 0.8 if thr_rig else 0.7
	if AssetsLib.has_gun(info["model"]):
		var m := AssetsLib.gun(info["model"])
		var sc := float(info["scale"]) * sc_mul
		m.scale = Vector3.ONE * sc
		var ab := AssetsLib.bounds(m)
		m.position = -(ab.position + ab.size * 0.5) * sc
		thr_held.add_child(m)
	if thr_rig:
		thr_rig.hold(thr_held)                      # na palma da mão direita do rig
	else:
		thr_arm.add_child(thr_held)
		thr_held.position = Vector3(0.0, 0.07, -0.02)
		thr_held.rotation_degrees = Vector3(0, 0, 0)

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
		if thr_rig: thr_rig.restart("take")
	if charge >= 0.0:
		charge = minf(charge + delta, 1.5)
		if Input.is_action_just_released("grenade"):
			throw_t = THROW_ANIM if thr_rig else 0.25
			last_charge = charge
			if thr_rig: thr_rig.play("fire")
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
	if rig: rig.reload(mags[cur] > 0)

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
	if rig: rig.play("fire")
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
	var throwing := charge >= 0.0 or throw_t > 0.0
	vm.visible = not scope_overlay_on() and not throwing
	var target := Vector3(0.14, -0.15, -0.42)
	if rig: target = rig_hip
	if scoped: target = rig_ads if rig else Vector3(0.0, -sight_h * 0.55, -0.34)
	var rl := 0.0
	if reloading and rig == null: rl = sin(reload_t / float(w["reload"]) * PI)   # com mãos novas a recarga já é animada
	if switch_t > 0.0: rl = maxf(rl, switch_t / 0.45 * (0.4 if rig else 1.0))
	target += Vector3(0, -0.12 * rl, 0.05 * rl)
	target.z += kick * 0.06
	target.y += sin(_time * 1.3) * 0.003
	vm.position = vm.position.lerp(target, 1.0 - exp(-delta * 14.0))
	vm.rotation = Vector3(kick * (0.05 if rig else 0.08) - 0.6 * rl, 0, 0.25 * rl)
	kick = lerpf(kick, 0.0, 1.0 - exp(-delta * 12.0))
	if rig == null and arm_r != null:
		# ---- animação das mãos (braços feitos em código)
		var hr := hand_r
		var hl := hand_l
		hl += Vector3(0.0, -0.17 * rl, 0.14 * rl)                   # recarga: mão esquerda busca o carregador
		var cyc := float(w["cycle"])
		if cooldown > 0.0 and cyc > 0.7:                            # ferrolho / ação de bomba
			var p := 1.0 - cooldown / cyc
			var k := sin(clampf((p - 0.12) / 0.7, 0.0, 1.0) * PI)
			if w["id"] == "s12":
				hl += Vector3(0.0, 0.0, 0.16 * k)
			else:
				hr += Vector3(0.015, 0.04 * k, 0.11 * k)
		Arms.place(arm_r, hr, elbow_r + (hr - hand_r) * 0.6)
		Arms.place(arm_l, hl, elbow_l + (hl - hand_l) * 0.6)
	_update_throw_hand(delta)

func _update_throw_hand(delta: float) -> void:
	throw_t = maxf(0.0, throw_t - delta)
	var want := charge >= 0.0 or throw_t > 0.0
	if thr_rig:
		# mãos novas: a animação "take" levanta o braço; "fire" faz o arremesso
		if want and not thr.visible:
			thr.visible = true
			thr_rig.restart("take")
		elif not want and thr.visible:
			thr.visible = false
		if thr.visible and thr_held:
			thr_held.visible = charge >= 0.0 or throw_t > THROW_ANIM - 0.16   # a granada sai da mão no arremesso
		return
	thr.visible = want
	if not thr.visible: return
	var hp := HAND_REST
	if charge >= 0.0:
		var k := clampf(charge / 1.5, 0.0, 1.0)
		hp = HAND_REST + Vector3(0.10 * k, 0.16 * k, 0.28 * k)       # arma o braço para trás
		last_charge = charge
	else:
		var u := 1.0 - throw_t / 0.25                                # arremesso: braço vai para frente
		var wind := HAND_REST + Vector3(0.10, 0.16, 0.28) * clampf(last_charge / 1.5, 0.0, 1.0)
		hp = wind.lerp(HAND_REST + Vector3(-0.14, 0.04, -0.46), u)
		if thr_held: thr_held.visible = u < 0.35
	if charge >= 0.0 and thr_held: thr_held.visible = true
	Arms.place(thr_arm, hp, hp + Vector3(0.22, -0.55, 0.5))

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
