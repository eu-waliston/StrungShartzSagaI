extends RefCounted
## Dados de gameplay. Os ajustes visuais ficam em WeaponViewProfile (.tres),
## separados dos atributos de dano, munição, recuo, cadência e balística.

const VIEW_SR44: WeaponViewProfile = preload("res://resources/viewmodels/sr44.tres")
const VIEW_M81: WeaponViewProfile = preload("res://resources/viewmodels/m81.tres")
const VIEW_VK9: WeaponViewProfile = preload("res://resources/viewmodels/vk9.tres")
const VIEW_P9: WeaponViewProfile = preload("res://resources/viewmodels/p9.tres")
const VIEW_S12: WeaponViewProfile = preload("res://resources/viewmodels/s12.tres")
const VIEW_AX50: WeaponViewProfile = preload("res://resources/viewmodels/ax50.tres")
const VIEW_MP7: WeaponViewProfile = preload("res://resources/viewmodels/mp7.tres")
const VIEW_LMG: WeaponViewProfile = preload("res://resources/viewmodels/lmg.tres")
const VIEW_MAG44: WeaponViewProfile = preload("res://resources/viewmodels/mag44.tres")

static var list: Array = [
	{"id": "sr44", "view_profile": VIEW_SR44, "name": "Sniper SR-44", "type": "Rifle de ferrolho", "damage": 170.0, "velocity": 860.0,
	 "mass": 0.0115, "cd": 0.30, "cal": 0.0078, "mag": 5, "reserve": 30, "cycle": 1.25, "reload": 3.0,
	 "auto": false, "pellets": 1, "spread": 0.0, "acc": 0.0002, "hip": 0.035, "zoom": [4.0, 8.0, 12.0],
	 "recoil": 3.0, "sway": 1.0, "pen": 2, "sound": "rifle", "len": 1.1, "scope_overlay": true},
	{"id": "m81", "view_profile": VIEW_M81, "name": "M4A1 Marksman", "type": "Semi-automático DMR", "damage": 85.0, "velocity": 800.0,
	 "mass": 0.0095, "cd": 0.31, "cal": 0.0076, "mag": 10, "reserve": 60, "cycle": 0.30, "reload": 2.4,
	 "auto": false, "pellets": 1, "spread": 0.0, "acc": 0.0006, "hip": 0.03, "zoom": [3.0, 6.0],
	 "recoil": 1.6, "sway": 0.8, "pen": 1, "sound": "rifle", "len": 1.0, "scope_overlay": true},
	{"id": "vk9", "view_profile": VIEW_VK9, "name": "AK-47", "type": "Fuzil automático", "damage": 36.0, "velocity": 720.0,
	 "mass": 0.0040, "cd": 0.30, "cal": 0.0057, "mag": 30, "reserve": 180, "cycle": 0.09, "reload": 2.1,
	 "auto": true, "pellets": 1, "spread": 0.0, "acc": 0.0015, "hip": 0.02, "zoom": [2.0],
	 "recoil": 0.55, "sway": 0.5, "pen": 0, "sound": "smg", "len": 0.8, "scope_overlay": false},
	{"id": "p9", "view_profile": VIEW_P9, "name": "Pistol MK", "type": "Pistola", "damage": 28.0, "velocity": 380.0,
	 "mass": 0.0080, "cd": 0.35, "cal": 0.009, "mag": 15, "reserve": 90, "cycle": 0.16, "reload": 1.6,
	 "auto": false, "pellets": 1, "spread": 0.0, "acc": 0.003, "hip": 0.008, "zoom": [1.4],
	 "recoil": 0.9, "sway": 0.3, "pen": 0, "sound": "pistol", "len": 0.35, "scope_overlay": false},
	{"id": "s12", "view_profile": VIEW_S12, "name": "Shotgun S-12", "type": "Escopeta", "damage": 20.0, "velocity": 420.0,
	 "mass": 0.0035, "cd": 0.45, "cal": 0.0084, "mag": 6, "reserve": 36, "cycle": 0.85, "reload": 3.2,
	 "auto": false, "pellets": 9, "spread": 0.03, "acc": 0.004, "hip": 0.0, "zoom": [1.3],
	 "recoil": 3.2, "sway": 0.6, "pen": 0, "sound": "shotgun", "len": 0.9, "scope_overlay": false},
	{"id": "ax50", "view_profile": VIEW_AX50, "name": "AX-50 Anti-Material", "type": "Rifle .50 (atravessa alvos)", "damage": 420.0, "velocity": 900.0,
	 "mass": 0.042, "cd": 0.32, "cal": 0.0127, "mag": 5, "reserve": 25, "cycle": 1.5, "reload": 3.8,
	 "auto": false, "pellets": 1, "spread": 0.0, "acc": 0.0002, "hip": 0.05, "zoom": [6.0, 10.0, 16.0],
	 "recoil": 6.0, "sway": 1.3, "pen": 4, "pierce": 1, "sound": "magnum", "len": 1.3, "scope_overlay": true},
	{"id": "mp7", "view_profile": VIEW_MP7, "name": "M3 Grease Gun", "type": "Submetralhadora .45", "damage": 32.0, "velocity": 280.0,
	 "mass": 0.015, "cd": 0.4, "cal": 0.0114, "mag": 30, "reserve": 180, "cycle": 0.105, "reload": 2.2,
	 "auto": true, "pellets": 1, "spread": 0.0, "acc": 0.004, "hip": 0.014, "zoom": [1.4],
	 "recoil": 0.6, "sway": 0.35, "pen": 0, "sound": "smg", "len": 0.5, "scope_overlay": false},
	{"id": "lmg", "view_profile": VIEW_LMG, "name": "Suomi KP-31", "type": "Submetralhadora (tambor 71)", "damage": 30.0, "velocity": 400.0,
	 "mass": 0.0056, "cd": 0.35, "cal": 0.0092, "mag": 71, "reserve": 284, "cycle": 0.07, "reload": 3.8,
	 "auto": true, "pellets": 1, "spread": 0.0, "acc": 0.003, "hip": 0.02, "zoom": [1.5],
	 "recoil": 0.55, "sway": 0.6, "pen": 0, "sound": "smg", "len": 0.9, "scope_overlay": false},
	{"id": "mag44", "view_profile": VIEW_MAG44, "name": "Luger P08", "type": "Pistola semi-automática", "damage": 48.0, "velocity": 350.0,
	 "mass": 0.008, "cd": 0.35, "cal": 0.009, "mag": 8, "reserve": 56, "cycle": 0.2, "reload": 2.0,
	 "auto": false, "pellets": 1, "spread": 0.0, "acc": 0.002, "hip": 0.009, "zoom": [1.3],
	 "recoil": 1.6, "sway": 0.3, "pen": 0, "sound": "pistol", "len": 0.3, "scope_overlay": false},
]
static var enemy: Dictionary = {"damage": 1.0, "velocity": 680.0, "mass": 0.0095, "cd": 0.30, "cal": 0.0078, "pen": 0}
static var enemy_sniper: Dictionary = {"damage": 1.0, "velocity": 880.0, "mass": 0.0115, "cd": 0.30, "cal": 0.0078, "pen": 0}
static var _ready_flag := false

static func setup() -> void:
	if _ready_flag:
		return
	for w in list:
		w["k"] = _k(w)
	enemy["k"] = _k(enemy)
	enemy_sniper["k"] = _k(enemy_sniper)
	_ready_flag = true

static func _k(w: Dictionary) -> float:
	var area: float = PI * pow(float(w["cal"]) * 0.5, 2.0)
	return 0.5 * 1.225 * float(w["cd"]) * area / float(w["mass"])

## Ângulo (rad) de queda da bala na distância rng, sem vento (para o reticulo BDC).
static func drop_angle(w: Dictionary, rng: float) -> float:
	var k: float = w["k"]
	var x := 0.0
	var y := 0.0
	var vx: float = w["velocity"]
	var vy := 0.0
	var dt := 0.002
	var t := 0.0
	while x < rng and t < 4.0:
		var sp := sqrt(vx * vx + vy * vy)
		vx += -k * sp * vx * dt
		vy += (-9.81 - k * sp * vy) * dt
		x += vx * dt
		y += vy * dt
		t += dt
	return atan2(-y, x)
