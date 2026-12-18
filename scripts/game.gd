extends Node
const Weapons = preload("res://scripts/weapons.gd")
## Singleton global: configurações, sons procedurais, tema de UI, sinais de jogo.

signal settings_changed
signal enemy_hit(pos: Vector3, headshot: bool, killed: bool)
signal enemy_killed(info: Dictionary)
signal player_damaged(amount: float, from_pos: Vector3)
signal player_died
signal shake(amount: float)
signal suppressed(amount: float)
signal killcam(pos: Vector3, dir: Vector3)
signal message(text: String, color: Color)
signal screen_flash(amount: float)

const SAVE_PATH := "user://strungshartz.cfg"

var settings := {
	"sens": 0.12, "fov": 72.0, "volume": 0.8, "quality": 1, "time": 1, "difficulty": 1,
	"killcam": true, "invert": false, "shake": true, "minimap": true,
}

const DIFFICULTIES := [
	{"name": "FÁCIL", "alive_base": 4, "alive_per_wave": 1.0, "alive_cap": 12,
		"spawn_base": 8, "spawn_per_wave": 3, "spawn_cap": 45, "interval_mult": 1.25,
		"hp_mult": 0.85, "speed_mult": 0.90, "damage_mult": 0.75, "aim_mult": 1.15},
	{"name": "NORMAL", "alive_base": 6, "alive_per_wave": 1.6, "alive_cap": 26,
		"spawn_base": 10, "spawn_per_wave": 5, "spawn_cap": 80, "interval_mult": 1.0,
		"hp_mult": 1.0, "speed_mult": 1.0, "damage_mult": 1.0, "aim_mult": 1.0},
	{"name": "ELITE", "alive_base": 9, "alive_per_wave": 2.0, "alive_cap": 32,
		"spawn_base": 14, "spawn_per_wave": 7, "spawn_cap": 100, "interval_mult": 0.82,
		"hp_mult": 1.15, "speed_mult": 1.08, "damage_mult": 1.15, "aim_mult": 0.88},
	{"name": "MORTAL", "alive_base": 12, "alive_per_wave": 2.4, "alive_cap": 40,
		"spawn_base": 18, "spawn_per_wave": 9, "spawn_cap": 120, "interval_mult": 0.68,
		"hp_mult": 1.30, "speed_mult": 1.15, "damage_mult": 1.30, "aim_mult": 0.72},
]

func difficulty_config() -> Dictionary:
	return DIFFICULTIES[clampi(int(settings.get("difficulty", 1)), 0, DIFFICULTIES.size() - 1)]

func difficulty_name() -> String:
	return str(difficulty_config()["name"])
var high_score := 0
var high_wave := 0
var score := 0
var kills := 0
var headshots := 0
var longest := 0.0
var wave := 0
var smokes: Array = []      # [posição, raio, fim_ms]

var player_pos := Vector3.ZERO
var player
var level: Node3D
var ballistics
var sfx := {}
var theme: Theme
var _ui_players: Array[AudioStreamPlayer] = []
var _ui_i := 0
var _voices := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Weapons.setup()
	_setup_input()
	load_data()
	_make_sounds()
	theme = _make_theme()
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_ui_players.append(p)
	apply_settings()

# ---------------------------------------------------------------- fluxo
func new_run() -> void:
	smokes.clear()
	score = 0; kills = 0; headshots = 0; longest = 0.0; wave = 0

func start_game() -> void:
	new_run()
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().change_scene_to_file("res://scenes/level.tscn")

func go_menu() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

func record_score() -> void:
	if score > high_score: high_score = score
	if wave > high_wave: high_wave = wave
	save_data()

## true se o segmento a-b atravessa alguma nuvem de fumaça ativa.
func in_smoke(a: Vector3, b: Vector3) -> bool:
	var now := Time.get_ticks_msec()
	var i := smokes.size() - 1
	while i >= 0:
		if now > int(smokes[i][2]): smokes.remove_at(i)
		i -= 1
	for sm in smokes:
		if not Geometry3D.segment_intersects_sphere(a, b, sm[0], sm[1]).is_empty(): return true
	return false

# ---------------------------------------------------------------- salvar
func save_data() -> void:
	var c := ConfigFile.new()
	for k in settings: c.set_value("settings", k, settings[k])
	c.set_value("score", "high", high_score)
	c.set_value("score", "wave", high_wave)
	c.save(SAVE_PATH)

func load_data() -> void:
	var c := ConfigFile.new()
	if c.load(SAVE_PATH) != OK: return
	for k in settings:
		settings[k] = c.get_value("settings", k, settings[k])
	high_score = c.get_value("score", "high", 0)
	high_wave = c.get_value("score", "wave", 0)

func apply_settings() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(0.001, float(settings["volume"]))))
	settings_changed.emit()

# ---------------------------------------------------------------- input
func _key(action: String, code: Key) -> void:
	if not InputMap.has_action(action): InputMap.add_action(action)
	var e := InputEventKey.new()
	e.physical_keycode = code
	InputMap.action_add_event(action, e)

func _mouse(action: String, btn: MouseButton) -> void:
	if not InputMap.has_action(action): InputMap.add_action(action)
	var e := InputEventMouseButton.new()
	e.button_index = btn
	InputMap.action_add_event(action, e)

func _setup_input() -> void:
	_mouse("fire", MOUSE_BUTTON_LEFT)
	_mouse("scope", MOUSE_BUTTON_RIGHT)
	_mouse("zoom_in", MOUSE_BUTTON_WHEEL_UP)
	_mouse("zoom_out", MOUSE_BUTTON_WHEEL_DOWN)
	_key("reload", KEY_R)
	_key("grenade", KEY_G)
	_key("hold_breath", KEY_SHIFT)
	_key("cycle_zoom", KEY_Z)
	_key("pause", KEY_ESCAPE)
	_key("grenade_next", KEY_T)
	_key("detonate", KEY_F)
	_key("ultimate", KEY_B)
	var nums := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9]
	for i in nums.size():
		_key("weapon_%d" % (i + 1), nums[i])

# ---------------------------------------------------------------- áudio
func _noise(dur: float, decay: float, lp: float, freq := 0.0) -> AudioStreamWAV:
	var rate := 22050
	var n := int(dur * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	var prev := 0.0
	for i in n:
		var t := float(i) / rate
		var env := exp(-t * decay)
		prev = lerpf(prev, randf_range(-1.0, 1.0), lp)
		var v := prev * env
		if freq > 0.0:
			v += sin(TAU * freq * t) * env * 0.8
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w

func _make_sounds() -> void:
	sfx["rifle"] = _noise(0.55, 9.0, 0.35, 70.0)
	sfx["smg"] = _noise(0.25, 16.0, 0.5, 90.0)
	sfx["pistol"] = _noise(0.28, 18.0, 0.6, 120.0)
	sfx["shotgun"] = _noise(0.6, 8.0, 0.25, 55.0)
	sfx["enemy"] = _noise(0.4, 11.0, 0.3, 80.0)
	sfx["boom"] = _noise(1.6, 3.0, 0.06, 45.0)
	sfx["hit"] = _noise(0.08, 40.0, 0.9)
	sfx["head"] = _noise(0.14, 28.0, 0.9, 900.0)
	sfx["click"] = _noise(0.05, 60.0, 0.8)
	sfx["bolt"] = _noise(0.12, 25.0, 0.7, 300.0)
	sfx["reload"] = _noise(0.15, 20.0, 0.6, 200.0)
	sfx["whiz"] = _noise(0.25, 12.0, 0.9, 1500.0)
	sfx["hurt"] = _noise(0.25, 14.0, 0.2, 110.0)
	sfx["throw"] = _noise(0.2, 15.0, 0.3)
	sfx["supp"] = _noise(0.16, 28.0, 0.7, 150.0)
	sfx["magnum"] = _noise(0.7, 7.0, 0.3, 60.0)

func play_ui(snd: String, vol := 0.0, pitch := 1.0) -> void:
	if not sfx.has(snd): return
	var p := _ui_players[_ui_i]
	_ui_i = (_ui_i + 1) % _ui_players.size()
	p.stream = sfx[snd]
	p.volume_db = vol
	p.pitch_scale = pitch
	p.play()

func play_at(snd: String, pos: Vector3, vol := 0.0, delay := 0.0, pitch := 1.0) -> void:
	var root := get_tree().current_scene
	if root == null or not sfx.has(snd): return
	var go := func() -> void:
		if not is_instance_valid(root) or _voices > 24: return
		var p := AudioStreamPlayer3D.new()
		p.stream = sfx[snd]
		p.unit_size = 25.0
		p.max_distance = 600.0
		p.volume_db = vol
		p.pitch_scale = pitch * randf_range(0.94, 1.06)
		_voices += 1
		p.finished.connect(func() -> void:
			_voices -= 1
			p.queue_free())
		root.add_child(p)
		p.global_position = pos
		p.play()
	if delay > 0.01:
		get_tree().create_timer(delay).timeout.connect(go)
	else:
		go.call()

# ---------------------------------------------------------------- UI
func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 20
	var amber := Color(0.86, 0.68, 0.25)
	var states := {"normal": Color(0.07, 0.08, 0.06, 0.88), "hover": Color(0.16, 0.15, 0.08, 0.95),
		"pressed": Color(0.3, 0.24, 0.08, 1.0), "disabled": Color(0.05, 0.05, 0.05, 0.6), "focus": Color(0, 0, 0, 0)}
	for s in states:
		var sb := StyleBoxFlat.new()
		sb.bg_color = states[s]
		sb.border_color = amber if s != "normal" else Color(0.45, 0.38, 0.16)
		sb.border_width_left = 4
		sb.border_width_bottom = 1
		sb.content_margin_left = 18
		sb.content_margin_right = 18
		sb.content_margin_top = 10
		sb.content_margin_bottom = 10
		t.set_stylebox(s, "Button", sb)
	t.set_color("font_color", "Button", Color(0.92, 0.9, 0.82))
	t.set_color("font_hover_color", "Button", amber)
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.05, 0.06, 0.05, 0.93)
	panel.border_color = amber
	panel.set_border_width_all(2)
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_color("font_color", "Label", Color(0.9, 0.88, 0.8))
	return t

func build_options(on_back: Callable) -> Control:
	var panel := PanelContainer.new()
	panel.theme = theme
	var m := MarginContainer.new()
	for s in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 26)
	panel.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	m.add_child(v)
	var title := Label.new()
	title.text = "OPÇÕES"
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(0.86, 0.68, 0.25))
	v.add_child(title)
	_add_slider(v, "Sensibilidade", 0.02, 0.5, 0.01, "sens")
	_add_slider(v, "Campo de visão (FOV)", 55.0, 100.0, 1.0, "fov")
	_add_slider(v, "Volume geral", 0.0, 1.0, 0.05, "volume")
	_add_choice(v, "Dificuldade", ["Fácil", "Normal", "Elite", "Mortal"], "difficulty")
	_add_choice(v, "Qualidade gráfica", ["Baixa", "Média", "Alta"], "quality")
	_add_choice(v, "Hora do dia (próx. partida)", ["Amanhecer", "Meio-dia", "Entardecer"], "time")
	_add_check(v, "Minimapa (radar de inimigos)", "minimap")
	_add_check(v, "Câmera de abate (slow-motion)", "killcam")
	_add_check(v, "Inverter eixo Y", "invert")
	_add_check(v, "Tremor de câmera", "shake")
	var back := Button.new()
	back.text = "Voltar"
	back.pressed.connect(on_back)
	v.add_child(back)
	return panel

func _row(parent: Control, text: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = text
	l.custom_minimum_size.x = 290
	h.add_child(l)
	parent.add_child(h)
	return h

func _add_slider(parent: Control, text: String, mn: float, mx: float, step: float, key: String) -> void:
	var h := _row(parent, text)
	var s := HSlider.new()
	s.min_value = mn; s.max_value = mx; s.step = step
	s.value = float(settings[key])
	s.custom_minimum_size = Vector2(240, 24)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var val := Label.new()
	val.text = str(snappedf(s.value, step))
	val.custom_minimum_size.x = 56
	s.value_changed.connect(_on_slider.bind(key, val, step))
	h.add_child(s)
	h.add_child(val)

func _on_slider(v: float, key: String, val: Label, step: float) -> void:
	settings[key] = v
	val.text = str(snappedf(v, step))
	apply_settings(); save_data()

func _add_choice(parent: Control, text: String, items: Array, key: String) -> void:
	var h := _row(parent, text)
	var o := OptionButton.new()
	for it in items: o.add_item(it)
	o.selected = int(settings[key])
	o.item_selected.connect(_on_choice.bind(key))
	h.add_child(o)

func _on_choice(i: int, key: String) -> void:
	settings[key] = i
	apply_settings(); save_data()

func _add_check(parent: Control, text: String, key: String) -> void:
	var c := CheckBox.new()
	c.text = text
	c.button_pressed = bool(settings[key])
	c.toggled.connect(_on_check.bind(key))
	parent.add_child(c)

func _on_check(on: bool, key: String) -> void:
	settings[key] = on
	apply_settings(); save_data()
