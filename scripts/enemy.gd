extends CharacterBody3D
const Weapons = preload("res://scripts/weapons.gd")
const Grenade = preload("res://scripts/grenade.gd")
## Inimigo: avança até uma distância de tiro, atira (com telegrafia), tem zonas de dano.

const TYPES := {
	"rifleman": {"name": "Fuzileiro", "hp": 100.0, "speed": 3.4, "color": Color(0.3, 0.36, 0.2), "rate": 2.6,
		"dmg": 11.0, "rmin": 32.0, "rmax": 62.0, "helmet": false, "points": 100, "acc": 0.010, "burst": 1,
		"aim": 0.7, "styles": ["assault", "assault", "assault", "flank", "cover"], "sheets": ["g1", "g3"], "tint": Color(1, 1, 1), "scale": 1.0},
	"runner": {"name": "Corredor", "hp": 55.0, "speed": 6.0, "color": Color(0.5, 0.32, 0.2), "rate": 1.6,
		"dmg": 16.0, "rmin": 2.0, "rmax": 2.0, "helmet": false, "points": 120, "acc": 0.02, "burst": 1,
		"aim": 0.5, "styles": ["charge"], "sheets": ["g2"], "tint": Color(1, 1, 1), "scale": 1.0, "melee": true},
	"heavy": {"name": "Pesado", "hp": 240.0, "speed": 2.1, "color": Color(0.24, 0.25, 0.3), "rate": 1.4,
		"dmg": 15.0, "rmin": 38.0, "rmax": 68.0, "helmet": true, "points": 250, "acc": 0.009, "burst": 3,
		"aim": 0.9, "styles": ["assault", "assault", "cover"], "sheets": ["g1"], "tint": Color(0.7, 0.78, 1.0), "scale": 1.12},
	"grenadier": {"name": "Granadeiro", "hp": 90.0, "speed": 3.0, "color": Color(0.5, 0.2, 0.18), "rate": 3.2,
		"dmg": 10.0, "rmin": 34.0, "rmax": 58.0, "helmet": false, "points": 180, "acc": 0.012, "burst": 1,
		"aim": 0.7, "styles": ["assault", "assault", "cover"], "sheets": ["g3"], "tint": Color(1.0, 0.72, 0.6), "scale": 1.0},
	"sniper": {"name": "Atirador", "hp": 70.0, "speed": 2.6, "color": Color(0.2, 0.26, 0.18), "rate": 5.0,
		"dmg": 42.0, "rmin": 135.0, "rmax": 185.0, "helmet": false, "points": 300, "acc": 0.0015, "burst": 1,
		"aim": 1.5, "styles": ["sniper"], "sheets": ["g3"], "tint": Color(0.62, 0.85, 0.62), "scale": 1.0},
}
static var _cache := {}
static var _tex := {}
const FRAME := 128
const FPS := {"Idle": 8.0, "Walk": 10.0, "Run": 15.0, "Shot": 16.0, "Hurt": 12.0, "Dead": 10.0, "Attack": 12.0, "Attack_1": 12.0, "Attack_2": 12.0, "Attack_3": 12.0, "Recharge": 14.0}

var type := "rifleman"
var cfg: Dictionary = {}
var hp := 100.0
var max_hp := 100.0
var style := "assault"
var state := "advance"
var want_range := 80.0
var fire_t := 2.0
var aim_t := -1.0
var burst_left := 0
var burst_t := 0.0
var burst_done := false
var crouched := false
var anim_t := 0.0
var state_t := 0.0
var strafe := 1.0
var strafe_t := 2.0
var gren_cd := 5.0
var flash_t := 0.0
var dead := false
var base_scale := 1.0
var has_los := false
var los_t := 0.0
var aimed_t := 0.0
var evade_cd := 2.0
var cover: Node3D
var hide_pt := Vector3.ZERO
var peek_pt := Vector3.ZERO
var reloc_pt := Vector3.ZERO
var hide_time := 2.0
var cycles := 0
var peek_shots := 1
var flank_side := 1.0
var retreating := false
var sep := Vector3.ZERO
var sep_t := 0.0
var mv := Vector3.ZERO
var vis: Node3D
var spr: Sprite3D
var sheet := "g1"
var anim := ""
var anim_clock := 0.0
var anim_loop := true
var anim_lock := 0.0
var facing_right := true
var stun_t := 0.0
var panic_t := 0.0
var melee_t := 0.0
var col: CollisionShape3D
var cap: CapsuleShape3D
var glint: MeshInstance3D

func setup(t: String) -> void:
	type = t
	cfg = TYPES[t].duplicate(true)
	var diff: Dictionary = Game.difficulty_config()
	cfg["hp"] = float(cfg["hp"]) * float(diff["hp_mult"])
	cfg["speed"] = float(cfg["speed"]) * float(diff["speed_mult"])
	cfg["dmg"] = float(cfg["dmg"]) * float(diff["damage_mult"])
	cfg["aim"] = float(cfg["aim"]) * float(diff["aim_mult"])
	hp = float(cfg["hp"])
	max_hp = hp
	var st: Array = cfg["styles"]
	style = st[randi() % st.size()]
	var sh: Array = cfg["sheets"]
	sheet = sh[randi() % sh.size()]

func _ready() -> void:
	add_to_group("enemy")
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.6
	want_range = randf_range(float(cfg["rmin"]), float(cfg["rmax"]))
	fire_t = randf_range(1.0, float(cfg["rate"]) * 1.5)
	gren_cd = randf_range(4.0, 8.0)
	strafe = 1.0 if randf() < 0.5 else -1.0
	_build()

# ---------------------------------------------------------------- modelo (sprite billboard)
static func _sheet_tex(sh: String, anim_name: String) -> Texture2D:
	var key := sh + "/" + anim_name
	if _tex.has(key): return _tex[key]
	var path := "res://assets/enemies/%s/%s.png" % [sh, anim_name]
	_tex[key] = load(path) if ResourceLoader.exists(path) else null
	return _tex[key]

static func _mat(key: String, c: Color, rough := 0.9, emit := false) -> StandardMaterial3D:
	if _cache.has(key): return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if emit:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = 6.0
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cache[key] = m
	return m

static func _sp(r: float) -> SphereMesh:
	var key := "sp%.2f" % r
	if _cache.has(key): return _cache[key]
	var m := SphereMesh.new()
	m.radius = r; m.height = r * 2.0; m.radial_segments = 8; m.rings = 4
	_cache[key] = m
	return m

func _build() -> void:
	cap = CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	col = CollisionShape3D.new()
	col.shape = cap
	col.position.y = 0.9
	add_child(col)
	vis = Node3D.new()
	add_child(vis)
	base_scale = float(cfg["scale"])
	var ps := 1.8 / 70.0                       # 70 px de altura útil = 1,8 m
	spr = Sprite3D.new()
	spr.pixel_size = ps
	spr.position.y = 64.0 * ps                 # pés na base do quadro
	spr.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	spr.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	spr.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	spr.shaded = true
	spr.double_sided = true
	spr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spr.modulate = cfg["tint"]
	vis.add_child(spr)
	vis.scale = Vector3.ONE * base_scale
	_play("Idle")
	glint = MeshInstance3D.new()
	glint.mesh = _sp(0.05)
	glint.material_override = _mat("glint", Color(1.0, 0.15, 0.1), 0.5, true)
	glint.position = Vector3(0, 1.2, -0.45)
	glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glint.visible = false
	vis.add_child(glint)

## Troca/toca uma animação da folha de sprites (cada quadro 128x128).
func _play(a: String, loop := true, lock := 0.0) -> void:
	if a == anim: return
	var t := _sheet_tex(sheet, a)
	if t == null: return
	anim = a
	anim_loop = loop
	anim_clock = 0.0
	anim_lock = lock
	spr.texture = t
	spr.hframes = maxi(1, t.get_width() / FRAME)
	spr.frame = 0

func _tick_anim(delta: float) -> void:
	anim_clock += delta
	anim_lock = maxf(0.0, anim_lock - delta)
	var n := spr.hframes
	var f := int(anim_clock * float(FPS.get(anim, 10.0)))
	spr.frame = (f % n) if anim_loop else mini(f, n - 1)

func _update_facing() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var right := cam.global_transform.basis.x
	var lat := velocity.dot(right)
	if absf(lat) > 0.4:
		facing_right = lat > 0.0
	else:
		facing_right = (global_position - cam.global_position).dot(right) < 0.0   # de frente para o centro
	spr.flip_h = not facing_right

func _apply_crouch() -> void:
	cap.height = 1.2 if crouched else 1.8
	col.position.y = cap.height * 0.5
	vis.scale = Vector3(base_scale, base_scale * cap.height / 1.8, base_scale)

# ---------------------------------------------------------------- IA
func _physics_process(delta: float) -> void:
	if dead:
		_tick_anim(delta)
		return
	anim_t += delta
	state_t += delta
	evade_cd -= delta
	if stun_t > 0.0:                         # atordoado (granada de luz): sem tiro, sem movimento
		stun_t -= delta
		mv = Vector3.ZERO
		aim_t = -1.0
		burst_left = 0
		glint.visible = false
		_play("Hurt", true)
		_move(delta)
		return
	var pp: Vector3 = Game.player_pos
	var to_p := pp - global_position
	var flat := Vector3(to_p.x, 0.0, to_p.z)
	var dist := flat.length()
	var dir := flat / maxf(dist, 0.01)
	var side := Vector3(-dir.z, 0.0, dir.x)
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 8.0 * delta)
	_update_los(delta, pp)
	_update_aware(delta, pp, dist)
	_update_sep(delta)
	mv = Vector3.ZERO
	var spd: float = cfg["speed"]
	if panic_t > 0.0:                        # em chamas: corre sem rumo
		panic_t -= delta
		mv = Vector3(sin(anim_t * 5.0 + float(get_instance_id() % 7)), 0.0, cos(anim_t * 4.0)) * spd * 1.5
		aim_t = -1.0
		burst_left = 0
		glint.visible = false
		_move(delta)
		return
	match state:
		"charge": _st_charge(dir, side, dist, spd)
		"melee": _st_melee(delta, dist)
		"advance": _st_advance(dir, side, dist, spd)
		"flank": _st_flank(dir, side, dist, spd)
		"to_cover": _st_to_cover(spd)
		"hide": _st_hide()
		"peek": _st_peek(delta, dist, spd)
		"back": _st_back(spd)
		"fire": _st_fire(delta, dist, dir, side, spd)
		"evade": _st_evade(side, spd)
		"reposition": _st_reposition(spd)
	if crouched: mv *= 0.5
	_move(delta)

func _move(delta: float) -> void:
	var m := mv + sep
	velocity.x = lerpf(velocity.x, m.x, 10.0 * delta)
	velocity.z = lerpf(velocity.z, m.z, 10.0 * delta)
	velocity.y -= 25.0 * delta
	move_and_slide()
	if is_on_wall():
		strafe = -strafe
		velocity += get_wall_normal().cross(Vector3.UP) * strafe * 2.0
	var sp := Vector2(velocity.x, velocity.z).length()
	_update_facing()
	if anim_lock <= 0.0:
		if state == "melee": pass
		elif sp > 4.2 or state == "evade": _play("Run")
		elif sp > 0.6: _play("Walk")
		elif state == "hide": _play("Recharge" if sheet != "g2" else "Idle")
		else: _play("Idle")
	_tick_anim(delta)
	if flash_t > 0.0:
		flash_t -= delta
		glint.visible = flash_t > 0.0 or aim_t >= 0.0

func _goto(p: Vector3, speed: float) -> bool:
	var d := Vector3(p.x - global_position.x, 0.0, p.z - global_position.z)
	if d.length() < 0.9: return true
	mv = d.normalized() * speed
	return false

func _set_state(s: String) -> void:
	state = s
	state_t = 0.0

func _crouch(c: bool) -> void:
	crouched = c
	_apply_crouch()

# --- percepção
func _update_los(delta: float, pp: Vector3) -> void:
	los_t -= delta
	if los_t > 0.0: return
	los_t = 0.3
	var head := global_position + Vector3.UP * (1.0 if crouched else 1.6)
	var q := PhysicsRayQueryParameters3D.create(head, pp, 1)
	has_los = get_world_3d().direct_space_state.intersect_ray(q).is_empty() and not Game.in_smoke(head, pp)

## Detecta que o jogador está mirando nele (luneta) -> reage (esquiva/cobertura).
func _update_aware(delta: float, pp: Vector3, dist: float) -> void:
	var pl = Game.player
	if pl != null and pl.scoped and dist > 15.0:
		var fwd: Vector3 = -pl.cam.global_transform.basis.z
		var to_e := (global_position + Vector3.UP * 1.2 - pp).normalized()
		var ang := acos(clampf(fwd.dot(to_e), -1.0, 1.0))
		if ang < maxf(0.03, 1.5 / dist): aimed_t += delta
		else: aimed_t = maxf(0.0, aimed_t - delta * 0.5)
	else:
		aimed_t = maxf(0.0, aimed_t - delta)
	if aimed_t > 0.7 and evade_cd <= 0.0 and type != "heavy" \
			and state in ["advance", "flank", "fire", "peek", "reposition"]:
		_start_evade()

func _start_evade() -> void:
	evade_cd = randf_range(3.5, 6.0)
	aimed_t = 0.0
	if randf() < 0.65 and _find_cover():
		_set_state("to_cover")
	else:
		strafe = -strafe
		_crouch(false)
		_set_state("evade")

func _update_sep(delta: float) -> void:
	sep_t -= delta
	if sep_t > 0.0: return
	sep_t = 0.2
	sep = Vector3.ZERO
	for e in get_tree().get_nodes_in_group("enemy"):
		if e == self: continue
		var d: Vector3 = global_position - e.global_position
		d.y = 0.0
		var l := d.length()
		if l < 2.2 and l > 0.01:
			sep += d / l * (2.2 - l) * 1.5

# --- cobertura
func _release_cover() -> void:
	if cover != null and is_instance_valid(cover) and cover.has_meta("occ") and cover.get_meta("occ") == self:
		cover.remove_meta("occ")
	cover = null

func _find_cover() -> bool:
	var pp: Vector3 = Game.player_pos
	var dme := Vector2(global_position.x - pp.x, global_position.z - pp.z).length()
	var best: Node3D = null
	var best_s := 1e9
	for c in get_tree().get_nodes_in_group("cover"):
		if c.is_in_group("thin"): continue
		var cp: Vector3 = c.global_position
		var de := cp.distance_to(global_position)
		var dpl := Vector2(cp.x - pp.x, cp.z - pp.z).length()
		var size: Vector3 = c.get_meta("size")
		if de > 70.0 or de < 2.0 or dpl > dme + 6.0 or dpl < 20.0 or size.y < 1.2: continue
		if c.has_meta("occ"):
			var occ = c.get_meta("occ")
			if occ != null and is_instance_valid(occ) and occ != self and not occ.dead: continue
		var sc := de + randf() * 12.0
		if sc < best_s:
			best_s = sc
			best = c
	if best == null: return false
	_release_cover()
	cover = best
	cover.set_meta("occ", self)
	var cp2: Vector3 = best.global_position
	var size2: Vector3 = best.get_meta("size")
	var nrm: Vector3 = best.global_transform.basis.z
	nrm.y = 0.0
	nrm = nrm.normalized()
	var behind := -nrm if nrm.dot(Vector3(pp.x - cp2.x, 0, pp.z - cp2.z)) > 0.0 else nrm
	var sgn := 1.0 if randf() < 0.5 else -1.0
	hide_pt = cp2 + behind * (size2.z * 0.5 + 0.7)
	peek_pt = cp2 + best.global_transform.basis.x * sgn * (size2.x * 0.5 + 0.8) + behind * (size2.z * 0.5 + 0.4)
	return true

# --- corpo a corpo (corredor)
func _st_charge(dir: Vector3, side: Vector3, dist: float, spd: float) -> void:
	mv = (dir + side * sin(anim_t * 2.0) * 0.25).normalized() * spd
	if dist < 2.4:
		_set_state("melee")
		melee_t = 0.3

func _st_melee(delta: float, dist: float) -> void:
	if dist > 3.2:
		_set_state("charge")
		return
	melee_t -= delta
	if melee_t <= 0.0:
		melee_t = 1.1
		var an := "Attack_%d" % (1 + randi() % 3)
		anim = ""
		_play(an, false, 0.55)
		var scale_w := clampf(0.5 + 0.07 * Game.wave, 0.5, 1.2)
		Game.player.take_damage(float(cfg["dmg"]) * scale_w, global_position)
		Game.play_ui("hit", 2.0, 0.7)

func stun(t: float) -> void:
	stun_t = maxf(stun_t, t)

func ignite(t: float) -> void:
	panic_t = maxf(panic_t, t)

# --- estados
func _choose_tactic(dist: float) -> void:
	match style:
		"charge":
			_set_state("charge")
		"cover":
			if _find_cover(): _set_state("to_cover")
			else: _enter_fire()
		"flank":
			flank_side = 1.0 if randf() < 0.5 else -1.0
			_set_state("flank")
		_:
			_enter_fire()

func _enter_fire() -> void:
	_crouch(randf() < 0.4 and type != "runner" and type != "sniper")
	_set_state("fire")

func _st_advance(dir: Vector3, side: Vector3, dist: float, spd: float) -> void:
	mv = (dir + side * sin(anim_t * 1.3) * 0.35).normalized() * spd
	if dist <= want_range + 8.0:
		_choose_tactic(dist)

func _st_flank(dir: Vector3, side: Vector3, dist: float, spd: float) -> void:
	var radial := (dir * (dist - want_range) * 0.15).limit_length(1.0)
	mv = (side * flank_side + radial).normalized() * spd * 1.15
	if state_t > 3.5:
		style = "assault"
		_enter_fire()

func _st_to_cover(spd: float) -> void:
	if cover == null or not is_instance_valid(cover):
		_enter_fire()
		return
	if _goto(hide_pt, spd * (1.3 if retreating else 1.1)) or state_t > 9.0:
		_crouch(true)
		hide_time = randf_range(1.2, 2.8) * (2.0 if retreating else 1.0)
		retreating = false
		_set_state("hide")

func _st_hide() -> void:
	if state_t > hide_time:
		_crouch(false)
		peek_shots = 1 if type == "grenadier" else randi_range(1, 2)
		burst_done = false
		fire_t = minf(fire_t, 0.3)
		_set_state("peek")

func _st_peek(delta: float, dist: float, spd: float) -> void:
	var arrived := _goto(peek_pt, spd * 1.2)
	if arrived and has_los:
		_fire_logic(delta, dist)
		if burst_done:
			burst_done = false
			peek_shots -= 1
			if peek_shots <= 0: _set_state("back")
	if state_t > 5.0 or (arrived and not has_los and state_t > 2.0):
		_set_state("back")

func _st_back(spd: float) -> void:
	if _goto(hide_pt, spd * 1.3) or state_t > 5.0:
		cycles += 1
		_crouch(true)
		hide_time = randf_range(1.0, 2.2)
		_set_state("hide")
		if cycles >= 4:        # mudou o jogo: troca de cobertura ou parte pra cima
			cycles = 0
			if randf() < 0.6 and _find_cover():
				_set_state("to_cover")
			else:
				_release_cover()
				style = "assault"
				want_range *= 0.7
				_enter_fire()

func _st_fire(delta: float, dist: float, dir: Vector3, side: Vector3, spd: float) -> void:
	if not has_los:                     # sem linha de visão: aproxima até enxergar
		mv = (dir + side * strafe * 0.4).normalized() * spd
		return
	# Mantém pressão sobre a posição do jogador antes de assumir uma linha de tiro.
	if dist > want_range + 10.0:
		mv = (dir + side * strafe * 0.12).normalized() * spd
		return
	strafe_t -= delta
	if strafe_t <= 0.0:
		strafe = -strafe
		strafe_t = randf_range(1.5, 3.5)
	if not crouched and type != "sniper":
		mv = side * strafe * (0.6 if type == "heavy" else 1.5)
	_fire_logic(delta, dist)
	if burst_done:
		burst_done = false
		if type == "sniper" and randf() < 0.6:       # atirador troca de posição após atirar
			reloc_pt = global_position + side * strafe * randf_range(12.0, 25.0)
			_crouch(false)
			_set_state("reposition")

func _st_evade(side: Vector3, spd: float) -> void:
	mv = side * strafe * spd * 1.6
	if state_t > 1.2: _enter_fire()

func _st_reposition(spd: float) -> void:
	if _goto(reloc_pt, spd * 1.2) or state_t > 5.0:
		_enter_fire()

# --- tiro
func _fire_logic(delta: float, dist: float) -> void:
	if aim_t >= 0.0:
		aim_t -= delta
		glint.visible = true
		var full: float = cfg["aim"]
		var s := (1.0 + (full - aim_t) * 2.0) * (1.8 if type == "sniper" else 1.0)
		glint.scale = Vector3.ONE * s
		if aim_t <= 0.0:
			aim_t = -1.0
			burst_left = int(cfg["burst"])
			burst_t = 0.0
			glint.visible = false
	elif burst_left > 0:
		burst_t -= delta
		if burst_t <= 0.0:
			_shoot(dist)
			burst_left -= 1
			burst_t = 0.11
			if burst_left == 0:
				fire_t = float(cfg["rate"]) * randf_range(0.8, 1.4)
				burst_done = true
	else:
		fire_t -= delta
		if fire_t <= 0.0:
			aim_t = float(cfg["aim"])
	if type == "grenadier":
		gren_cd -= delta
		if gren_cd <= 0.0 and dist < 85.0:
			_throw_grenade(dist)
			gren_cd = randf_range(6.0, 9.0)

func _shoot(dist: float) -> void:
	var h := (1.45 if not crouched else 0.95) * base_scale
	var origin := global_position + Vector3.UP * h - global_transform.basis.z * 0.9
	var d := (Game.player_pos - origin).normalized()
	var spread := float(cfg["acc"]) * (1.0 + dist / 70.0)
	var ang := randf() * TAU
	var right := d.cross(Vector3.UP).normalized()
	var up2 := right.cross(d)
	d = (d + (right * cos(ang) + up2 * sin(ang)) * tan(randf() * spread)).normalized()
	var wd: Dictionary = Weapons.enemy_sniper if type == "sniper" else Weapons.enemy
	var scale_w := clampf(0.5 + 0.07 * Game.wave, 0.5, 1.2)     # onda 1 mais branda
	Game.ballistics.fire(origin, d, wd, self, false, float(cfg["dmg"]) * scale_w)
	Game.play_at("enemy", origin, 4.0 if type == "sniper" else 0.0, minf(dist / 343.0, 0.7))
	flash_t = 0.07
	anim = ""
	_play("Shot", false, 0.3)

func _throw_grenade(dist: float) -> void:
	var g := Grenade.new()
	g.setup("frag")
	g.from_player = false
	g.radius = 8.0
	anim = ""
	_play("Attack" if sheet == "g3" else "Attack_1", false, 0.5)
	var tof := clampf(dist / 18.0, 1.3, 3.5)
	var origin := global_position + Vector3.UP * 1.6
	var off := Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * randf_range(3.5, 7.0)
	var target: Vector3 = Game.player_pos + off + Vector3.DOWN * 1.5
	g.fuse = tof + 0.9
	get_parent().add_child(g)
	g.global_position = origin
	g.linear_velocity = (target - origin + Vector3(0, 4.905 * tof * tof, 0)) / tof
	Game.message.emit("GRANADA!", Color(1.0, 0.5, 0.3))
	Game.play_ui("throw")

# ---------------------------------------------------------------- dano
func take_hit(dmg: float, pos: Vector3, dir: Vector3, from_player: bool, dist: float, zone_override := "") -> void:
	if dead: return
	var ly := pos.y - global_position.y
	var zone := zone_override
	if zone == "":
		if ly > cap.height - 0.3: zone = "head"
		elif ly < cap.height * 0.42: zone = "legs"
		else: zone = "torso"
	var mult := 1.0
	if zone == "head":
		mult = 3.5
		if cfg["helmet"] and dmg < 120.0: mult = 1.2
	elif zone == "legs":
		mult = 0.7
	hp -= dmg * mult
	var hs := zone == "head"
	var killed := hp <= 0.0
	Game.enemy_hit.emit(pos, hs, killed)
	if killed:
		_die(dir, hs, dist, from_player)
	else:
		anim = ""
		_play("Hurt", false, 0.35)
		velocity += dir * 1.5
		_alert_nearby()
		if hp < max_hp * 0.35 and type != "heavy" and not retreating and not (state in ["to_cover", "hide", "back"]):
			retreating = true                 # ferido: foge para a cobertura
			if _find_cover(): _set_state("to_cover")
			else: _crouch(true)
		elif state == "advance" and randf() < 0.5:
			_choose_tactic(0.0)

func _alert_nearby() -> void:
	for e in get_tree().get_nodes_in_group("enemy"):
		if e != self and e.global_position.distance_to(global_position) < 45.0 and randf() < 0.5:
			e.aimed_t = maxf(e.aimed_t, 0.8)

func _die(dir: Vector3, hs: bool, dist: float, from_player: bool) -> void:
	dead = true
	remove_from_group("enemy")
	add_to_group("corpse")
	_release_cover()
	col.set_deferred("disabled", true)
	glint.visible = false
	var pts := int(cfg["points"])
	if hs: pts += 100
	pts += int(dist * 0.5)
	Game.enemy_killed.emit({"points": pts, "headshot": hs, "dist": dist, "name": cfg["name"], "fp": from_player})
	if hs and from_player and dist > 60.0:
		Game.killcam.emit(global_position + Vector3.UP * 1.6, dir)
	anim = ""
	_play("Dead", false, 99.0)
	var tw := create_tween()
	tw.tween_interval(6.0)
	tw.tween_property(spr, "modulate:a", 0.0, 1.5)
	tw.tween_callback(queue_free)
