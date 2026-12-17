extends Node3D
## Gerenciador de balística: todos os projéteis são dados (sem nós), simulados com
## gravidade + arrasto quadrático + vento + penetração. Tracers/partículas em pool.

const G := Vector3(0.0, -9.81, 0.0)
const MASK_PLAYER := 1 | 2   # mundo + inimigos
const MASK_ENEMY := 1 | 4    # mundo + jogador

var wind := Vector3.ZERO
var bullets: Array = []
var _tr_free: Array[MeshInstance3D] = []
var _tr_mesh: BoxMesh
var _mat_p: StandardMaterial3D
var _mat_e: StandardMaterial3D
var _fx: Array[CPUParticles3D] = []
var _fx_i := 0

func _ready() -> void:
	_tr_mesh = BoxMesh.new()
	_mat_p = _glow(Color(1.0, 0.85, 0.5))
	_mat_e = _glow(Color(1.0, 0.3, 0.2))
	var fm := StandardMaterial3D.new()
	fm.vertex_color_use_as_albedo = true
	fm.roughness = 1.0
	var sm := SphereMesh.new()
	sm.radius = 0.03; sm.height = 0.06; sm.radial_segments = 4; sm.rings = 2
	for i in 14:
		var p := CPUParticles3D.new()
		p.emitting = false; p.one_shot = true; p.amount = 10; p.lifetime = 0.55
		p.explosiveness = 0.95; p.spread = 55.0
		p.initial_velocity_min = 2.0; p.initial_velocity_max = 5.5
		p.gravity = Vector3(0, -9.8, 0)
		p.mesh = sm; p.material_override = fm
		add_child(p)
		_fx.append(p)

func _glow(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = 5.0
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m

func fire(origin: Vector3, dir: Vector3, w: Dictionary, shooter: Object, from_player: bool, dmg_mult := 1.0) -> void:
	if bullets.size() > 120:
		return
	var tr: MeshInstance3D
	if _tr_free.size() > 0:
		tr = _tr_free.pop_back()
	else:
		tr = MeshInstance3D.new()
		tr.mesh = _tr_mesh
		tr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(tr)
	tr.material_override = _mat_p if from_player else _mat_e
	tr.visible = false
	var ex: Array[RID] = []
	bullets.append({"pos": origin, "vel": dir.normalized() * float(w["velocity"]), "w": w,
		"dmg": float(w["damage"]) * dmg_mult, "dist": 0.0, "ex": ex, "shooter": shooter,
		"fp": from_player, "tr": tr, "whiz": false, "pierced": 0})

func _physics_process(delta: float) -> void:
	var i := bullets.size() - 1
	while i >= 0:
		var b: Dictionary = bullets[i]
		if _step(b, delta):
			var tr: MeshInstance3D = b["tr"]
			tr.visible = false
			_tr_free.append(tr)
			bullets.remove_at(i)
		i -= 1

func _step(b: Dictionary, delta: float) -> bool:
	var space := get_world_3d().direct_space_state
	var w: Dictionary = b["w"]
	var k: float = w["k"]
	var fp: bool = b["fp"]
	var mask := MASK_PLAYER if fp else MASK_ENEMY
	var sub := 2
	var dt := delta / sub
	for s in sub:
		var pos: Vector3 = b["pos"]
		var vel: Vector3 = b["vel"]
		var vr := vel - wind
		var acc := G - vr * vr.length() * k          # gravidade + arrasto relativo ao vento
		var nvel := vel + acc * dt
		var npos := pos + (vel + nvel) * 0.5 * dt
		var q := PhysicsRayQueryParameters3D.create(pos, npos, mask)
		var ex: Array[RID] = b["ex"]
		q.exclude = ex
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			b["dist"] = float(b["dist"]) + pos.distance_to(hit["position"])
			if _on_hit(b, hit, nvel) == 0:
				return true
			continue
		if not fp and not b["whiz"]:
			var cp := Geometry3D.get_closest_point_to_segment(Game.player_pos, pos, npos)
			if cp.distance_to(Game.player_pos) < 3.0:
				b["whiz"] = true
				Game.play_ui("whiz", -3.0, randf_range(0.9, 1.2))
				Game.suppressed.emit(0.35)
		b["dist"] = float(b["dist"]) + pos.distance_to(npos)
		b["pos"] = npos
		b["vel"] = nvel
		if npos.y < -60.0 or float(b["dist"]) > 1600.0 or nvel.length() < 40.0:
			return true
	_update_tracer(b)
	return false

## 0 = projétil termina, 1 = atravessou (penetração)
func _on_hit(b: Dictionary, hit: Dictionary, nvel: Vector3) -> int:
	var col: Object = hit["collider"]
	var p: Vector3 = hit["position"]
	var n: Vector3 = hit["normal"]
	var dir := nvel.normalized()
	var w: Dictionary = b["w"]
	if col != null and col.has_method("take_hit"):
		col.take_hit(float(b["dmg"]), p, dir, bool(b["fp"]), float(b["dist"]))
		if not (col is Node and (col as Node).is_in_group("player")):
			_impact(p, n, Color(0.65, 0.02, 0.02))
		# rifle anti-material: a bala atravessa o corpo e segue (perde dano)
		if bool(b["fp"]) and int(w.get("pierce", 0)) > int(b["pierced"]):
			var ex2: Array[RID] = b["ex"]
			ex2.append(hit["rid"])
			b["pierced"] = int(b["pierced"]) + 1
			b["pos"] = p + dir * 0.1
			b["vel"] = nvel * 0.8
			b["dmg"] = float(b["dmg"]) * 0.6
			return 1
		return 0
	if col is Node and (col as Node).is_in_group("thin") and int(w["pen"]) > 0 and nvel.length() > 250.0:
		var ex: Array[RID] = b["ex"]
		ex.append(hit["rid"])
		b["pos"] = p + dir * 0.08
		b["vel"] = nvel * 0.65
		b["dmg"] = float(b["dmg"]) * 0.55
		_impact(p, n, Color(0.5, 0.35, 0.2))
		return 1
	_impact(p, n, Color(0.55, 0.5, 0.4))
	return 0

func _update_tracer(b: Dictionary) -> void:
	var tr: MeshInstance3D = b["tr"]
	var d: float = b["dist"]
	if d < 6.0:
		return
	var vel: Vector3 = b["vel"]
	var pos: Vector3 = b["pos"]
	var len := clampf(vel.length() * 0.018, 1.0, 14.0)
	var th := 0.012 + d * 0.0007
	var dir := vel.normalized()
	if absf(dir.y) > 0.99:
		return
	var bs := Basis.looking_at(dir, Vector3.UP) * Basis.from_scale(Vector3(th, th, len))
	tr.global_transform = Transform3D(bs, pos - dir * len * 0.5)
	tr.visible = true

func _impact(p: Vector3, n: Vector3, c: Color) -> void:
	var f := _fx[_fx_i]
	_fx_i = (_fx_i + 1) % _fx.size()
	f.global_position = p
	f.direction = n
	f.color = c
	f.restart()
	f.emitting = true
