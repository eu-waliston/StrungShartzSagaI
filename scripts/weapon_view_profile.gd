extends Resource

const GRIP_ONE_HAND := 0
const GRIP_TWO_HANDS := 1
## Perfil visual individual. Abra o .tres correspondente em resources/viewmodels/
## para ajustar cada arma pelo Inspector sem alterar scripts.

@export_group("Modelo original")
@export var model_id: String = "AK-47"
@export_range(0.01, 4.0, 0.01) var model_scale: float = 1.0
@export var model_rotation_degrees: Vector3 = Vector3.ZERO
@export var hide_nodes: PackedStringArray = PackedStringArray()
@export var tint_enabled: bool = false
@export var tint_color: Color = Color.WHITE

@export_group("Rig das mãos")
@export_enum("ak", "smg45", "c19") var rig_kind: String = "ak"
## Define se a arma usa apenas a mão principal ou também a mão de apoio.
@export_enum("Uma mão:0", "Duas mãos:1") var grip_mode: int = GRIP_TWO_HANDS
## Anchors relativos à caixa visível da arma: X = profundidade (coronha -> cano),
## Y = altura (base -> topo), Z = pequeno ajuste lateral em metros.
@export var right_grip: Vector3 = Vector3(0.35, 0.20, 0.0)
@export var left_grip: Vector3 = Vector3(0.65, 0.30, 0.0)
## Pequeno offset final no espaço local do socket do rig.
@export var grip_offset: Vector3 = Vector3.ZERO
## Ajuste opcional de escala; não muda a distância entre as mãos.
@export_range(0.1, 3.0, 0.01) var grip_scale_multiplier: float = 1.0

@export_group("Posição em primeira pessoa")
@export_range(0.1, 1.5, 0.01) var viewmodel_scale: float = 0.48
@export var hip_position: Vector3 = Vector3(0.02, -0.30, -0.58)
@export var horizontal_center_offset: float = 0.0
@export var viewmodel_rotation_degrees: Vector3 = Vector3.ZERO
@export_range(0.0, 1.0, 0.01) var ads_height_ratio: float = 0.88
@export_range(0.0, 1.0, 0.01) var ads_depth_ratio: float = 0.62
@export var sight_height: float = 0.058


func uses_support_hand() -> bool:
	return grip_mode == GRIP_TWO_HANDS
