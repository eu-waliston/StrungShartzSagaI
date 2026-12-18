extends Control
## Menu principal: título, jogar, como jogar, opções, sair. Fundo animado com luneta.

var _t := 0.0
var _deco: Control
var main_box: VBoxContainer
var options: Control
var help: Control

func _ready() -> void:
	theme = Game.theme
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var bg := TextureRect.new()
	var tex: Texture2D = null
	if ResourceLoader.exists("res://assets/ui/main_menu_bg.png"):
		tex = load("res://assets/ui/main_menu_bg.png") as Texture2D
	if tex != null:                                      # arte de capa (já traz o logo STRUNGSHARTZ SAGA I)
		bg.texture = tex
		bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	else:                                                # reserva: fundo em degradê
		var gt := GradientTexture2D.new()
		var g := Gradient.new()
		g.colors = PackedColorArray([Color(0.1, 0.12, 0.08), Color(0.02, 0.02, 0.02)])
		gt.gradient = g
		gt.fill_from = Vector2(0.3, 0.0)
		gt.fill_to = Vector2(0.7, 1.0)
		gt.width = 128; gt.height = 128
		bg.texture = gt
		bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", 40)
	m.add_theme_constant_override("margin_bottom", 36)
	m.add_theme_constant_override("margin_top", 0)
	add_child(m)
	var pc := PanelContainer.new()                       # painel escuro translúcido atrás dos botões
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.02, 0.03, 0.02, 0.62)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(14)
	pc.add_theme_stylebox_override("panel", sb)
	pc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	pc.size_flags_vertical = Control.SIZE_SHRINK_END
	m.add_child(pc)
	main_box = VBoxContainer.new()
	main_box.add_theme_constant_override("separation", 10)
	main_box.custom_minimum_size.x = 220
	pc.add_child(main_box)
	_btn("Jogar", func() -> void: Game.start_game())
	_btn("Como jogar", func() -> void: _show(help))
	_btn("Opções", func() -> void: _show(options))
	_btn("Sair", func() -> void: get_tree().quit())
	var hs := Label.new()
	hs.text = "Recorde: %d pontos\nMelhor onda: %d" % [Game.high_score, Game.high_wave]
	hs.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	main_box.add_child(hs)
	options = Game.build_options(func() -> void: _show(null))
	options.set_anchors_preset(Control.PRESET_CENTER)
	options.visible = false
	add_child(options)
	help = _build_help()
	help.visible = false
	add_child(help)

func _btn(text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	main_box.add_child(b)

func _show(panel: Control) -> void:
	main_box.get_parent().visible = panel == null
	options.visible = panel == options
	help.visible = panel == help
	if panel:
		panel.set_anchors_preset(Control.PRESET_CENTER)
		panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
		panel.grow_vertical = Control.GROW_DIRECTION_BOTH

func _build_help() -> Control:
	var pc := PanelContainer.new()
	pc.theme = Game.theme
	var mg := MarginContainer.new()
	for s in ["left", "right", "top", "bottom"]: mg.add_theme_constant_override("margin_" + s, 26)
	pc.add_child(mg)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	mg.add_child(vb)
	var l := Label.new()
	l.text = "COMO JOGAR\n\nVocê está imóvel na sua posição. Elimine as ondas de inimigos antes que eles acabem com você.\n\n" \
		+ "Mouse – mirar     Botão esquerdo – atirar     Botão direito – luneta/mira\n" \
		+ "Roda do mouse / Z – trocar zoom     SHIFT – segurar a respiração (mira firme)\n" \
		+ "R – recarregar     1-9 – trocar de arma     G – segurar e soltar: arremessar explosivo\n" \
		+ "T – trocar explosivo (frag, M24, bomba, luz, fumaça, molotov, C4, claymore, mina)\n" \
		+ "F – detonar C4     B – ataque aéreo (1 a cada 5 ondas)\n" \
		+ "ESC – pausa\n\n" \
		+ "DIFICULDADE: escolha Fácil, Normal, Elite ou Mortal nas Opções. A quantidade de inimigos ativos e a agressividade aumentam a cada nível.\n\n" \
		+ "BALÍSTICA: a bala cai com a distância, sofre arrasto e é desviada pelo vento.\n" \
		+ "Use as marcas 1-2-3-4 da luneta (100/200/300/400 m) e o indicador de vento.\n" \
		+ "Cabeça = dano x3.5 (capacete reduz). Tábuas finas podem ser atravessadas por rifles.\n" \
		+ "Um brilho vermelho na arma do inimigo avisa que ele vai atirar. Cuidado com granadeiros e atiradores!\n" \
		+ "Inimigos usam coberturas, flanqueiam, fogem quando feridos e se esquivam quando você mira neles.\n" \
		+ "Fumaça bloqueia a visão deles; luz os atordoa; molotov os faz correr em pânico; minas pegam corredores.\n" \
		+ "O MINIMAPA mostra os inimigos ao redor (o cone branco é o seu campo de visão)."
	vb.add_child(l)
	var b := Button.new()
	b.text = "Voltar"
	b.pressed.connect(func() -> void: _show(null))
	vb.add_child(b)
	return pc

func _process(delta: float) -> void:
	_t += delta
	if _deco: _deco.queue_redraw()

func _draw_deco(d: Control) -> void:
	var sz := d.size
	var c := Vector2(sz.x * 0.72, sz.y * 0.5) + Vector2(sin(_t * 0.6) * 14.0, cos(_t * 0.8) * 10.0)
	var r := minf(sz.x, sz.y) * 0.34
	var a := Color(0.86, 0.68, 0.25, 0.35)
	d.draw_arc(c, r, 0, TAU, 96, a, 4.0, true)
	d.draw_arc(c, r * 0.97, 0, TAU, 96, Color(a, 0.12), 2.0, true)
	d.draw_line(c + Vector2(-r, 0), c + Vector2(r, 0), a, 1.5)
	d.draw_line(c + Vector2(0, -r), c + Vector2(0, r), a, 1.5)
	for i in range(1, 8):
		d.draw_circle(c + Vector2(i * r / 8.0, 0), 2.5, a)
		d.draw_circle(c - Vector2(i * r / 8.0, 0), 2.5, a)
		d.draw_circle(c + Vector2(0, i * r / 8.0), 2.5, a)
		d.draw_circle(c - Vector2(0, i * r / 8.0), 2.5, a)
	d.draw_circle(c, 3.0, Color(0.9, 0.15, 0.1, 0.8))
