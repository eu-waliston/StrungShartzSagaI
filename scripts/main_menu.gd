
extends Control
## Menu principal: fundo cinematográfico, jogar, como jogar, opções e sair.

var main_box: VBoxContainer
var options: Control
var help: Control

func _ready() -> void:
	theme = Game.theme
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	# ==========================================
	# FUNDO CINEMATOGRÁFICO
	# ==========================================
	var bg := TextureRect.new()
	bg.texture = load("res://assets/images/main_menu_bg.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	# ==========================================
	# CONTAINER PRINCIPAL
	# ==========================================
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", 80)
	m.add_theme_constant_override("margin_top", 70)
	m.add_theme_constant_override("margin_right", 40)
	m.add_theme_constant_override("margin_bottom", 40)
	add_child(m)

	main_box = VBoxContainer.new()
	main_box.add_theme_constant_override("separation", 12)
	main_box.custom_minimum_size.x = 340
	main_box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	m.add_child(main_box)

	# Espaçamento para preservar a área do título na imagem
	var sp := Control.new()
	sp.custom_minimum_size.y = 340
	main_box.add_child(sp)

	# ==========================================
	# BOTÕES DO MENU
	# ==========================================
	_btn("Jogar", func() -> void:
		Game.start_game()
	)

	_btn("Como jogar", func() -> void:
		_show(help)
	)

	_btn("Opções", func() -> void:
		_show(options)
	)

	_btn("Sair", func() -> void:
		get_tree().quit()
	)

	# ==========================================
	# RECORDES
	# ==========================================
	var hs := Label.new()
	hs.text = "\nRecorde: %d pontos   |   Melhor onda: %d" % [
		Game.high_score,
		Game.high_wave
	]
	main_box.add_child(hs)

	# ==========================================
	# PAINEL DE OPÇÕES
	# ==========================================
	options = Game.build_options(func() -> void:
		_show(null)
	)
	options.set_anchors_preset(Control.PRESET_CENTER)
	options.visible = false
	add_child(options)

	# ==========================================
	# PAINEL COMO JOGAR
	# ==========================================
	help = _build_help()
	help.visible = false
	add_child(help)


# ==========================================
# CRIAÇÃO DOS BOTÕES
# ==========================================
func _btn(text: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	main_box.add_child(b)


# ==========================================
# NAVEGAÇÃO ENTRE PAINÉIS
# ==========================================
func _show(panel: Control) -> void:
	main_box.visible = panel == null
	options.visible = panel == options
	help.visible = panel == help

	if panel:
		panel.set_anchors_preset(Control.PRESET_CENTER)
		panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
		panel.grow_vertical = Control.GROW_DIRECTION_BOTH


# ==========================================
# TELA COMO JOGAR
# ==========================================
func _build_help() -> Control:
	var pc := PanelContainer.new()
	pc.theme = Game.theme

	var mg := MarginContainer.new()

	for s in ["left", "right", "top", "bottom"]:
		mg.add_theme_constant_override("margin_" + s, 26)

	pc.add_child(mg)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	mg.add_child(vb)

	var l := Label.new()

	l.text = "COMO JOGAR\n\nVocê está imóvel na sua posição. Elimine as ondas de inimigos antes que eles acabem com você.\n\n" \
		+ "Mouse – mirar     Botão esquerdo – atirar     Botão direito – luneta/mira\n" \
		+ "Roda do mouse / Z – trocar zoom     SHIFT – segurar a respiração (mira firme)\n" \
		+ "R – recarregar     1-9 – trocar de arma     G – segurar e soltar: granada\n" \
		+ "ESC – pausa\n\n" \
		+ "BALÍSTICA: a bala cai com a distância, sofre arrasto e é desviada pelo vento.\n" \
		+ "Use as marcas 1-2-3-4 da luneta (100/200/300/400 m) e o indicador de vento.\n" \
		+ "Cabeça = dano x3.5 (capacete reduz). Tábuas finas podem ser atravessadas por rifles.\n" \
		+ "Um brilho vermelho na arma do inimigo avisa que ele vai atirar. Cuidado com granadeiros e atiradores!\n" \
		+ "Inimigos usam coberturas, flanqueiam, fogem quando feridos e se esquivam quando você mira neles.\n" \
		+ "O MINIMAPA mostra os inimigos ao redor (o cone branco é o seu campo de visão)."

	vb.add_child(l)

	var b := Button.new()
	b.text = "Voltar"
	b.pressed.connect(func() -> void:
		_show(null)
	)
	vb.add_child(b)

	return pc
