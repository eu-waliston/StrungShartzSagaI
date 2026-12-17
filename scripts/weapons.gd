extends RefCounted
## Dados das armas. Balística: k = 0.5*rho*Cd*A/m (arrasto quadrático).

static var list: Array = [
	{"id": "sr44", "name": "SR-44 Ceifador", "type": "Rifle de ferrolho", "damage": 170.0, "velocity": 860.0,
	 "mass": 0.0115, "cd": 0.30, "cal": 0.0078, "mag": 5, "reserve": 30, "cycle": 1.25, "reload": 3.0,
	 "auto": false, "pellets": 1, "spread": 0.0, "acc": 0.0002, "hip": 0.035, "zoom": [4.0, 8.0, 12.0],
	 "recoil": 3.0, "sway": 1.0, "pen": 2, "sound": "rifle", "len": 1.1, "scope_overlay": true},
	{"id": "m81", "name": "M-81 Marksman", "type": "Semi-automático DMR", "damage": 85.0, "velocity": 800.0,
	 "mass": 0.0095, "cd": 0.31, "cal": 0.0076, "mag": 10, "reserve": 60, "cycle": 0.30, "reload": 2.4,
	 "auto": false, "pellets": 1, "spread": 0.0, "acc": 0.0006, "hip": 0.03, "zoom": [3.0, 6.0],
	 "recoil": 1.6, "sway": 0.8, "pen": 1, "sound": "rifle", "len": 1.0, "scope_overlay": true},
	{"id": "vk9", "name": "VK-9 Carabina", "type": "Fuzil automático", "damage": 36.0, "velocity": 720.0,
	 "mass": 0.0040, "cd": 0.30, "cal": 0.0057, "mag": 30, "reserve": 180, "cycle": 0.09, "reload": 2.1,
	 "auto": true, "pellets": 1, "spread": 0.0, "acc": 0.0015, "hip": 0.02, "zoom": [2.0],
	 "recoil": 0.55, "sway": 0.5, "pen": 0, "sound": "smg", "len": 0.8, "scope_overlay": false},
	{"id": "p9", "name": "P-9 Pistola", "type": "Pistola", "damage": 28.0, "velocity": 380.0,
	 "mass": 0.0080, "cd": 0.35, "cal": 0.009, "mag": 15, "reserve": 90, "cycle": 0.16, "reload": 1.6,
	 "auto": false, "pellets": 1, "spread": 0.0, "acc": 0.003, "hip": 0.008, "zoom": [1.4],
	 "recoil": 0.9, "sway": 0.3, "pen": 0, "sound": "pistol", "len": 0.35, "scope_overlay": false},
	{"id": "s12", "name": "S-12 Escopeta", "type": "Escopeta", "damage": 20.0, "velocity": 420.0,
	 "mass": 0.0035, "cd": 0.45, "cal": 0.0084, "mag": 6, "reserve": 36, "cycle": 0.85, "reload": 3.2,
	 "auto": false, "pellets": 9, "spread": 0.03, "acc": 0.004, "hip": 0.0, "zoom": [1.3],
	 "recoil": 3.2, "sway": 0.6, "pen": 0, "sound": "shotgun", "len": 0.9, "scope_overlay": false},
	{"id": "ax50", "name": "AX-50 Anti-Material", "type": "Rifle .50 (atravessa alvos)", "damage": 420.0, "velocity": 900.0,
	 "mass": 0.042, "cd": 0.32, "cal": 0.0127, "mag": 5, "reserve": 25, "cycle": 1.5, "reload": 3.8,
	 "auto": false, "pellets": 1, "spread": 0.0, "acc": 0.0002, "hip": 0.05, "zoom": [6.0, 10.0, 16.0],
	 "recoil": 6.0, "sway": 1.3, "pen": 4, "pierce": 1, "sound": "magnum", "len": 1.3, "scope_overlay": true},
	{"id": "mp7", "name": "MP-7 Silenciada", "type": "Submetralhadora", "damage": 24.0, "velocity": 420.0,
	 "mass": 0.0055, "cd": 0.35, "cal": 0.0092, "mag": 40, "reserve": 200, "cycle": 0.07, "reload": 1.9,
	 "auto": true, "pellets": 1, "spread": 0.0, "acc": 0.0035, "hip": 0.014, "zoom": [1.5],
	 "recoil": 0.45, "sway": 0.35, "pen": 0, "sound": "supp", "len": 0.5, "scope_overlay": false},
	{"id": "lmg", "name": "KR-100 Metralhadora", "type": "Metralhadora leve", "damage": 42.0, "velocity": 780.0,
	 "mass": 0.0095, "cd": 0.31, "cal": 0.0076, "mag": 100, "reserve": 300, "cycle": 0.085, "reload": 5.0,
	 "auto": true, "pellets": 1, "spread": 0.0, "acc": 0.0022, "hip": 0.025, "zoom": [2.0],
	 "recoil": 0.8, "sway": 0.9, "pen": 1, "sound": "rifle", "len": 1.1, "scope_overlay": false},
	{"id": "mag44", "name": "Magnum .44", "type": "Revólver", "damage": 125.0, "velocity": 440.0,
	 "mass": 0.016, "cd": 0.33, "cal": 0.0109, "mag": 6, "reserve": 42, "cycle": 0.5, "reload": 3.0,
	 "auto": false, "pellets": 1, "spread": 0.0, "acc": 0.0015, "hip": 0.01, "zoom": [1.3],
	 "recoil": 4.0, "sway": 0.3, "pen": 1, "sound": "magnum", "len": 0.3, "scope_overlay": false},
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
