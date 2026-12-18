extends Node3D
## Ataque definitivo: a bomba nuclear (modelo do kit) cai do céu sobre o alvo.

const AL = preload("res://scripts/assets_lib.gd")
const Grenade = preload("res://scripts/grenade.gd")

var target := Vector3.ZERO
var _t := 0.0
const FALL := 3.4
var _bomb: Node3D

func _ready() -> void:
	if AL.has_gun("Nuclear_Bomb"):
		_bomb = AL.gun("Nuclear_Bomb")
	else:
		_bomb = MeshInstance3D.new()
		var cm := CapsuleMesh.new(); cm.radius = 0.4; cm.height = 3.0
		(_bomb as MeshInstance3D).mesh = cm
	add_child(_bomb)
	_bomb.rotation_degrees = Vector3(-90.0, 0.0, 0.0)     # ponta para baixo
	global_position = target + Vector3(0, 330.0, 0)
	Game.message.emit("ATAQUE AÉREO A CAMINHO!", Color(1.0, 0.4, 0.2))
	Game.play_ui("whiz", 6.0, 0.35)

func _physics_process(delta: float) -> void:
	_t += delta
	var k := clampf(_t / FALL, 0.0, 1.0)
	global_position = target + Vector3(0, 330.0 * (1.0 - k * k), 0)
	if _t >= FALL:
		var root: Node3D = get_parent()
		Grenade.blast(root, target, 85.0, 1800.0, true, false)
		Game.screen_flash.emit(1.0)
		Game.shake.emit(1.0)
		queue_free()
