extends CanvasLayer
const Weapons = preload("res://scripts/weapons.gd")
const Grenade = preload("res://scripts/grenade.gd")
## HUD desenhado via _draw (poucos nós = pouca memória) + menus de pausa e fim de jogo.

const SCOPE_SHADER := """
shader_type canvas_item;
uniform float aspect = 1.777;
uniform float radius = 0.47;
void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
	float d = length(p);
	float inside = smoothstep(radius, radius - 0.004, d);
	float vig = smoothstep(radius - 0.12, radius, d) * 0.55;
	COLOR = vec4(0.0, 0.0, 0.0, mix(1.0, vig, inside));
}
"""

var player
var canvas: Control
var scope_rect: ColorRect
var scope_mat: ShaderMaterial
var font: Font
var banner := ""
var banner_col := Color.WHITE
var banner_t := 0.0
var feed: Array = []
var hit_t := 0.0
var hit_kill := false
var hit_head := false
var dmg_ind: Array = []
var dmg_flash := 0.0
var white := 0.0
var pause_ui: Control
var pause_panel: Control
var options_ui: Control
var over_ui: Control
var over_label: Label
var game_over := false

func setup(p) -> void:
	player = p
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	font = ThemeDB.fallback_font
	scope_rect = ColorRect.new()
	scope_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	scope_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = SCOPE_SHADER
	scope_mat = ShaderMaterial.new()
	scope_mat.shader = sh
	scope_rect.material = scope_mat
	scope_rect.visible = false
	add_child(scope_rect)
	canvas = Control.new()
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(_draw_hud)
	add_child(canvas)
	_build_pause()
	_build_over()
	Game.message.connect(show_banner)
	Game.enemy_hit.connect(_on_enemy_hit)
	Game.player_damaged.connect(_on_damaged)
	Game.screen_flash.connect(func(a: float) -> void: white = maxf(white, a))

func show_banner(text: String, col: Color) -> void:
	banner = text
	banner_col = col
	banner_t = 2.5

func add_feed(text: String, col: Color) -> void:
	feed.append({"t": text, "c": col, "life": 4.0})
	if feed.size() > 5: feed.pop_front()

func _on_enemy_hit(_pos: Vector3, hs: bool, killed: bool) -> void:
	hit_t = 0.25
	hit_kill = killed
	hit_head = hs
	Game.play_ui("head" if hs else "hit", -4.0)

func _on_damaged(amount: float, from_pos: Vector3) -> void:
	dmg_flash = minf(0.6, dmg_flash + amount / 40.0)
	var local: Vector3 = player.cam.global_transform.basis.inverse() * (from_pos - player.cam.global_position)
	dmg_ind.append({"a": atan2(local.x, -local.z), "t": 1.5})

# ---------------------------------------------------------------- loop
func _process(delta: float) -> void:
	if player == null: return
	hit_t = maxf(0.0, hit_t - delta)
	banner_t = maxf(0.0, banner_t - delta)
	dmg_flash = maxf(0.0, dmg_flash - delta * 0.8)
	white = maxf(0.0, white - delta * 0.45)
	for f in feed: f["life"] -= delta
	while feed.size() > 0 and feed[0]["life"] <= 0.0: feed.pop_front()
	for d in dmg_ind: d["t"] -= delta
	while dmg_ind.size() > 0 and dmg_ind[0]["t"] <= 0.0: dmg_ind.pop_front()
	var sz := canvas.size
	scope_rect.visible = player.scope_overlay_on()
	scope_mat.set_shader_parameter("aspect", sz.x / maxf(sz.y, 1.0))
	canvas.queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if game_over: return
	if event.is_action_pressed("pause"):
		_set_pause(not get_tree().paused)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and not get_tree().paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _set_pause(on: bool) -> void:
	get_tree().paused = on
	pause_ui.visible = on
	pause_panel.visible = true
	options_ui.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED

# ---------------------------------------------------------------- desenho
func _txt(pos: Vector2, s: String, size := 22, col := Color.WHITE, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	canvas.draw_string(font, pos + Vector2(2, 2), s, align, width, size, Color(0, 0, 0, 0.65))
	canvas.draw_string(font, pos, s, align, width, size, col)

func _bar(pos: Vector2, size: Vector2, frac: float, col: Color) -> void:
	canvas.draw_rect(Rect2(pos, size), Color(0, 0, 0, 0.55))
	canvas.draw_rect(Rect2(pos + Vector2(2, 2), Vector2((size.x - 4) * clampf(frac, 0, 1), size.y - 4)), col)

func _draw_hud() -> void:
	var sz := canvas.size
	var c := sz * 0.5
	var w: Dictionary = player.weapon()
	if white > 0.0:
		canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(1, 1, 1, clampf(white * 1.2, 0.0, 1.0)))
	if dmg_flash > 0.0:
		canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.7, 0, 0, dmg_flash * 0.35))
	if player.suppress > 0.05:
		canvas.draw_rect(Rect2(Vector2.ZERO, sz), Color(0, 0, 0, player.suppress * 0.25))
	for d in dmg_ind:
		var a: float = float(d["a"]) - PI * 0.5
		canvas.draw_arc(c, 150.0, a - 0.25, a + 0.25, 12, Color(1, 0.1, 0.1, clampf(float(d["t"]), 0, 1)), 10.0)
	if player.scope_overlay_on():
		_draw_reticle(sz, c, w)
	else:
		var g := 6.0 + (0.0 if player.scoped else 6.0)
		for v in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			canvas.draw_line(c + v * g, c + v * (g + 9.0), Color(1, 1, 1, 0.85), 2.0)
		canvas.draw_circle(c, 1.5, Color(1, 0.3, 0.2))
	if hit_t > 0.0:
		var col := Color(1, 0.15, 0.1) if hit_kill else (Color(1, 0.85, 0.3) if hit_head else Color.WHITE)
		col.a = hit_t * 4.0
		for v in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			canvas.draw_line(c + v * 10.0, c + v * 20.0, col, 3.0)
	if player.scoped and player.range_m > 0.0:
		_txt(c + Vector2(-80, sz.y * 0.36), "%d m" % int(player.range_m), 24, Color(1, 0.9, 0.5), HORIZONTAL_ALIGNMENT_CENTER, 160)
	# topo-esquerda
	_txt(Vector2(24, 40), "ONDA %d" % Game.wave, 28, Color(1, 0.85, 0.35))
	_txt(Vector2(24, 72), "PONTOS  %d" % Game.score, 22)
	_txt(Vector2(24, 98), "ABATES  %d   HEADSHOTS  %d" % [Game.kills, Game.headshots], 16, Color(0.8, 0.8, 0.8))
	_txt(Vector2(24, 120), "RECORDE  %d" % Game.high_score, 16, Color(0.7, 0.7, 0.55))
	_txt(Vector2(24, 142), "DIFICULDADE  %s" % Game.difficulty_name(), 14, Color(0.78, 0.78, 0.68))
	if Game.settings["minimap"]:
		_draw_minimap(Vector2(sz.x - 125, 135), 100.0, sz)
	_draw_wind(Vector2(sz.x - 125, 330))
	# banner
	if banner_t > 0.0:
		var col := banner_col
		col.a = clampf(banner_t, 0.0, 1.0)
		_txt(Vector2(c.x - 400, sz.y * 0.2), banner, 44, col, HORIZONTAL_ALIGNMENT_CENTER, 800)
	var y := sz.y * 0.27
	for f in feed:
		var fc: Color = f["c"]
		fc.a = clampf(float(f["life"]), 0.0, 1.0)
		_txt(Vector2(c.x - 300, y), f["t"], 20, fc, HORIZONTAL_ALIGNMENT_CENTER, 600)
		y += 24.0
	# vida e respiração
	_bar(Vector2(24, sz.y - 54), Vector2(260, 22), player.health / player.max_health, Color(0.75, 0.15, 0.12))
	_txt(Vector2(24, sz.y - 62), "VIDA", 14, Color(0.9, 0.9, 0.9))
	if player.scoped:
		var bc := Color(0.3, 0.7, 0.9) if not player.winded else Color(0.9, 0.5, 0.2)
		_bar(Vector2(24, sz.y - 90), Vector2(160, 12), player.breath, bc)
		_txt(Vector2(24, sz.y - 96), "FÔLEGO (SHIFT)", 13, Color(0.8, 0.8, 0.8))
	var gk: String = player.gren_kinds[player.gren_i]
	_txt(Vector2(24, sz.y - 128), "[T] %s  x%d" % [Grenade.KINDS[gk]["name"], int(player.gren_counts[gk])], 18, Color(0.85, 0.85, 0.6))
	if player.ultimate > 0:
		_txt(Vector2(24, sz.y - 152), "[B] ATAQUE AÉREO x%d" % player.ultimate, 18, Color(1.0, 0.55, 0.25))
	if player.charge >= 0.0:
		_bar(Vector2(c.x - 80, sz.y * 0.7), Vector2(160, 10), player.charge / 1.5, Color(1, 0.7, 0.2))
	# arma / munição
	var rx := sz.x - 30
	_txt(Vector2(rx - 400, sz.y - 104), w["name"], 24, Color(1, 0.85, 0.35), HORIZONTAL_ALIGNMENT_RIGHT, 400)
	_txt(Vector2(rx - 400, sz.y - 82), w["type"], 14, Color(0.75, 0.75, 0.75), HORIZONTAL_ALIGNMENT_RIGHT, 400)
	var amm := "%d / %d" % [player.mags[player.cur], player.reserve[player.cur]]
	_txt(Vector2(rx - 400, sz.y - 36), amm, 38, Color(1, 1, 1) if player.mags[player.cur] > 0 else Color(1, 0.3, 0.3), HORIZONTAL_ALIGNMENT_RIGHT, 400)
	if player.reloading:
		_bar(Vector2(c.x - 80, sz.y * 0.66), Vector2(160, 10), player.reload_t / float(w["reload"]), Color.WHITE)
		_txt(Vector2(c.x - 80, sz.y * 0.66 - 8), "RECARREGANDO", 14, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 160)
	var n := Weapons.list.size()
	for i in n:
		var sel: bool = i == player.cur
		_txt(Vector2(rx - n * 26 + i * 26, sz.y - 128), str(i + 1), 18 if sel else 15,
			Color(1, 0.85, 0.35) if sel else Color(0.6, 0.6, 0.6))

func _draw_reticle(sz: Vector2, c: Vector2, w: Dictionary) -> void:
	var r := minf(sz.x, sz.y) * 0.47
	var blk := Color(0, 0, 0, 0.9)
	canvas.draw_line(c + Vector2(-r, 0), c + Vector2(-r * 0.08, 0), blk, 1.5)
	canvas.draw_line(c + Vector2(r, 0), c + Vector2(r * 0.08, 0), blk, 1.5)
	canvas.draw_line(c + Vector2(0, r), c + Vector2(0, r * 0.08), blk, 1.5)
	canvas.draw_line(c + Vector2(0, -r), c + Vector2(0, -r * 0.08), blk, 1.5)
	canvas.draw_line(c + Vector2(-r, 0), c + Vector2(-r * 0.7, 0), blk, 6.0)
	canvas.draw_line(c + Vector2(r, 0), c + Vector2(r * 0.7, 0), blk, 6.0)
	canvas.draw_line(c + Vector2(0, -r), c + Vector2(0, -r * 0.7), blk, 6.0)
	var ppr := (sz.y * 0.5) / tan(deg_to_rad(player.cur_fov) * 0.5)   # pixels por radiano
	var step := ppr * 0.005                                               # pontos a cada 5 mil
	var k := 1
	while step * k < r * 0.65:
		for s in [-1.0, 1.0]:
			canvas.draw_circle(c + Vector2(s * step * k, 0), 2.2, blk)
			canvas.draw_circle(c + Vector2(0, s * step * k), 2.2, blk)
		k += 1
	for m in player.drop_marks:
		var yy := c.y + float(m[1]) * ppr
		if yy < c.y + r * 0.9:
			canvas.draw_line(Vector2(c.x - 14, yy), Vector2(c.x + 14, yy), blk, 2.0)
			_txt(Vector2(c.x + 20, yy + 5), "%d" % int(float(m[0]) / 100.0), 14, Color(0.1, 0.1, 0.1))
	canvas.draw_circle(c, 2.0, Color(1, 0.1, 0.05))
	canvas.draw_arc(c, r, 0, TAU, 128, Color(0, 0, 0, 1), 3.0, true)
	_txt(c + Vector2(r * 0.55, r * 0.8), "x%.1f" % (float(player.weapon()["zoom"][player.zoom_i])), 18, Color(0.8, 0.8, 0.8))


const MM_RANGE := 220.0
const MM_COL := {"rifleman": Color(1, 0.25, 0.2), "runner": Color(1, 0.55, 0.15), "heavy": Color(0.75, 0.3, 1.0),
	"grenadier": Color(1, 0.9, 0.2), "sniper": Color(0.3, 0.9, 1.0)}

## Radar: o "para cima" é para onde você olha. Cone branco = campo de visão.
func _draw_minimap(c0: Vector2, r: float, sz: Vector2) -> void:
	canvas.draw_circle(c0, r, Color(0.02, 0.05, 0.02, 0.55))
	canvas.draw_arc(c0, r * 0.33, 0, TAU, 40, Color(1, 1, 1, 0.1), 1.0)
	canvas.draw_arc(c0, r * 0.66, 0, TAU, 48, Color(1, 1, 1, 0.1), 1.0)
	canvas.draw_line(c0 + Vector2(-r, 0), c0 + Vector2(r, 0), Color(1, 1, 1, 0.08), 1.0)
	canvas.draw_line(c0 + Vector2(0, -r), c0 + Vector2(0, r), Color(1, 1, 1, 0.08), 1.0)
	var half: float = atan(tan(deg_to_rad(player.cur_fov) * 0.5) * sz.x / maxf(sz.y, 1.0))
	canvas.draw_colored_polygon(PackedVector2Array([c0,
		c0 + Vector2(sin(-half), -cos(half)) * r, c0 + Vector2(sin(half), -cos(half)) * r]), Color(1, 1, 1, 0.1))
	var basis_inv: Basis = player.head.global_transform.basis.inverse()
	var north: Vector3 = basis_inv * Vector3(0, 0, -1)
	var nv := Vector2(north.x, north.z).normalized()
	_txt(c0 + nv * (r - 10) - Vector2(6, -6), "N", 14, Color(0.9, 0.8, 0.4))
	var ppos: Vector3 = player.head.global_position
	var count := 0
	for e in get_tree().get_nodes_in_group("enemy"):
		count += 1
		var lc: Vector3 = basis_inv * (e.global_position - ppos)
		var v := Vector2(lc.x, lc.z) / MM_RANGE * r
		var out := v.length() > r - 4.0
		if out: v = v.normalized() * (r - 4.0)
		var col: Color = MM_COL.get(e.type, Color.RED)
		if out: col.a = 0.55
		var rad := 3.0 if out else 4.0
		if e.type == "sniper": rad += 1.5
		canvas.draw_circle(c0 + v, rad, col)
		if e.aim_t >= 0.0 or e.burst_left > 0:       # inimigo mirando em você: anel pulsante
			canvas.draw_arc(c0 + v, rad + 3.0 + sin(Time.get_ticks_msec() * 0.02) * 1.5, 0, TAU, 12, Color(1, 0.2, 0.1), 1.5)
	canvas.draw_colored_polygon(PackedVector2Array([c0 + Vector2(0, -6), c0 + Vector2(-4, 4), c0 + Vector2(4, 4)]), Color.WHITE)
	canvas.draw_arc(c0, r, 0, TAU, 64, Color(0.86, 0.68, 0.25, 0.85), 2.0, true)
	_txt(c0 + Vector2(-r, r + 20), "RADAR  %d inimigos" % count, 14, Color(0.9, 0.9, 0.8), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0)

func _draw_wind(p: Vector2) -> void:
	var wind: Vector3 = Game.ballistics.wind if Game.ballistics else Vector3.ZERO
	canvas.draw_arc(p, 38.0, 0, TAU, 32, Color(1, 1, 1, 0.5), 2.0)
	var lc: Vector3 = player.head.global_transform.basis.inverse() * wind
	var v := Vector2(lc.x, lc.z)
	var sp: float = wind.length()
	if sp > 0.05:
		var dir := v.normalized()
		var len := clampf(sp / 12.0, 0.25, 1.0) * 34.0
		var tip := p + dir * len
		canvas.draw_line(p - dir * len, tip, Color(0.5, 0.9, 1.0), 3.0)
		var n := Vector2(-dir.y, dir.x)
		canvas.draw_line(tip, tip - dir * 10 + n * 6, Color(0.5, 0.9, 1.0), 3.0)
		canvas.draw_line(tip, tip - dir * 10 - n * 6, Color(0.5, 0.9, 1.0), 3.0)
	_txt(p + Vector2(-40, 62), "VENTO %.1f m/s" % sp, 14, Color(0.8, 0.95, 1.0), HORIZONTAL_ALIGNMENT_CENTER, 80)

# ---------------------------------------------------------------- menus
func _overlay(title: String) -> Array:
	var root := ColorRect.new()
	root.color = Color(0, 0, 0, 0.65)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.visible = false
	add_child(root)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(cc)
	var pc := PanelContainer.new()
	pc.theme = Game.theme
	cc.add_child(pc)
	var mg := MarginContainer.new()
	for s in ["left", "right", "top", "bottom"]: mg.add_theme_constant_override("margin_" + s, 28)
	pc.add_child(mg)
	var vb := VBoxContainer.new()
	vb.custom_minimum_size.x = 340
	vb.add_theme_constant_override("separation", 10)
	mg.add_child(vb)
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 34)
	t.add_theme_color_override("font_color", Color(0.86, 0.68, 0.25))
	vb.add_child(t)
	return [root, cc, pc, vb]

func _btn(parent: Control, text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	parent.add_child(b)

func _build_pause() -> void:
	var o := _overlay("PAUSADO")
	pause_ui = o[0]
	pause_panel = o[2]
	_btn(o[3], "Retomar", func() -> void: _set_pause(false))
	_btn(o[3], "Opções", func() -> void:
		pause_panel.visible = false
		options_ui.visible = true)
	_btn(o[3], "Menu principal", func() -> void: Game.go_menu())
	options_ui = Game.build_options(func() -> void:
		options_ui.visible = false
		pause_panel.visible = true)
	options_ui.visible = false
	(o[1] as Control).add_child(options_ui)

func _build_over() -> void:
	var o := _overlay("FIM DE JOGO")
	over_ui = o[0]
	over_label = Label.new()
	(o[3] as Control).add_child(over_label)
	_btn(o[3], "Jogar novamente", func() -> void: Game.start_game())
	_btn(o[3], "Menu principal", func() -> void: Game.go_menu())

func show_game_over() -> void:
	game_over = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	over_label.text = "Onda alcançada: %d\nPontuação: %d  (recorde %d)\nAbates: %d   Headshots: %d\nMaior distância: %d m" % [
		Game.wave, Game.score, Game.high_score, Game.kills, Game.headshots, int(Game.longest)]
	over_ui.visible = true
