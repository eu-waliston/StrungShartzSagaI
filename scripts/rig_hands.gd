extends RefCounted
## Braços animados do addon "FPS Hands" (Bytez), usados como as mãos do jogador.
## Cada "rig" é uma cena do addon (braços com luvas + arma de exemplo, com animações
## take / idle / fire / reload). As malhas da arma de exemplo são escondidas e o MODELO DE
## ARMA DO PRÓPRIO JOGO é encaixado no receptor ("base") do rig, então ele acompanha o
## recuo e a recarga animados. O encaixe é automático: a palma da mão direita do rig vai
## para o ponto de empunhadura que já estava calibrado em weapons.gd ("hands").
##
## Uso (player.gd):  var r = RigHands.new();  if r.setup("ak"): r.enter(holder); r.fit_gun(...)

const DIR := "res://addons/fps-hands/"
const SCENES := {
	"ak": DIR + "fps-ak/fps-ak.tscn",
	"smg45": DIR + "fps-smg45/fps-smg45.tscn",
	"c19": DIR + "fps-c19/fps-c19.tscn",
	"knife": DIR + "fps-knife/fps-knife.tscn",
}

static var _mat_cache := {}

var root: Node3D
var skel: Skeleton3D
var tree: AnimationTree
var pb: AnimationNodeStateMachinePlayback
var sm: AnimationNodeStateMachine
var group: Node3D          # nó da arma de exemplo (ak, smg45, BPpistol, knife)
var base: Node3D           # receptor da arma de exemplo (null no rig da faca)
var palm_r := -1
var palm_l := -1
var rig_len := 0.5         # comprimento da arma de exemplo (unidades locais do rig)

## Carrega e instancia a cena do addon (ainda fora da árvore).
func setup(kind: String) -> bool:
	var path: String = SCENES.get(kind, "")
	if path == "" or not ResourceLoader.exists(path):
		return false
	var ps := load(path) as PackedScene
	if ps == null:
		return false
	root = ps.instantiate() as Node3D
	if root == null:
		return false
	skel = root.find_child("Skeleton3D", true, false) as Skeleton3D
	tree = root.get_node_or_null("AnimationTree") as AnimationTree
	base = root.find_child("base", true, false) as Node3D
	if base != null:
		group = base.get_parent() as Node3D
	else:
		group = root.find_child("knife", true, false) as Node3D
	if skel == null or tree == null or group == null:
		root.free()
		root = null
		return false
	return true

## Coloca o rig na árvore, troca o material, esconde a arma de exemplo e liga a animação.
func enter(parent: Node3D) -> bool:
	if root == null:
		return false
	root.position = Vector3.ZERO           # posição/escala final ficam por conta do player.gd
	parent.add_child(root)
	var wr := -1
	var wl := -1
	for i in skel.get_bone_count():
		var n := skel.get_bone_name(i)
		if n.begins_with("R_palm"): palm_r = i
		elif n.begins_with("L_palm"): palm_l = i
		elif n.begins_with("R_wrist"): wr = i
		elif n.begins_with("L_wrist"): wl = i
	if palm_r < 0: palm_r = wr
	if palm_l < 0: palm_l = wl
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 10000.0     # malha com esqueleto: nunca some da tela
		if mi.get_parent() == skel:
			var src := mi.get_active_material(0)
			if src is ShaderMaterial:
				mi.material_override = _std_from(src as ShaderMaterial)
	rig_len = _extent(base if base != null else group)
	for n in group.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).visible = false          # esconde a arma de exemplo
	tree.active = true
	pb = tree.get("parameters/playback") as AnimationNodeStateMachinePlayback
	sm = tree.tree_root as AnimationNodeStateMachine
	if pb != null:
		pb.start("idle", true)
	tree.advance(0.02)                     # aplica a pose de "idle" já para medir as mãos
	return palm_r >= 0 and pb != null and sm != null

func can_fit() -> bool:
	return base != null and palm_r >= 0 and pb != null

## Encaixa o modelo `gm` (cano para -Z, topo +Y, em metros) no receptor do rig.
## h_r / h_l: pontos de empunhadura (mão direita / esquerda) no espaço de `gm`.
## nudge: ajuste fino em unidades do rig (weapons.gd: "rig_off").
func fit_gun(gm: Node3D, gb: AABB, h_r: Vector3, h_l: Vector3, nudge := Vector3.ZERO) -> void:
	var pr := _bone_in(base, palm_r)
	var k := rig_len / maxf(gb.size.z, 0.05)               # escala inicial baseada no comprimento do rig
	var dg := h_r.distance_to(h_l)
	var two := dg > 0.18 and palm_l >= 0                   # arma de duas mãos
	var rot := Basis(Vector3.UP, PI)                       # cano do rig aponta para +Z
	var pl := Vector3.ZERO
	if two:
		pl = _bone_in(base, palm_l)
		# Ajusta a escala pela distância real entre os dois pontos de empunhadura.
		# O limite antigo deixava uma das mãos fora do lugar em armas com proporções diferentes.
		k = pr.distance_to(pl) / maxf(dg, 0.001)
		# Sempre alinha os dois eixos; ignorar rotações maiores deixava a arma atravessada nas mãos.
		var vg := rot * (h_l - h_r)
		var vr := pl - pr
		if vg.length() > 0.001 and vr.length() > 0.001:
			rot = Basis(Quaternion(vg.normalized(), vr.normalized())) * rot
	var bs := rot * k
	var t := pr - bs * h_r
	if two:
		t = ((pr - bs * h_r) + (pl - bs * h_l)) * 0.5       # meio-termo entre as duas mãos
	gm.transform = Transform3D(bs, t + nudge)
	base.add_child(gm)

## Prende um objeto (granada) na mão direita; `item` é medido em metros.
func hold(item: Node3D) -> void:
	var ref := root.get_parent() as Node3D
	var hs := (ref.global_transform.affine_inverse() * group.global_transform).basis.get_scale().x
	item.scale = Vector3.ONE / maxf(hs, 0.0001)
	item.position = _bone_in(group, palm_r)
	group.add_child(item)

func play(st: String) -> void:
	if pb == null or sm == null or not sm.has_node(st):
		return
	if pb.get_current_node() == StringName(st):
		pb.start(st, true)                 # repete (tiro automático)
	else:
		pb.travel(st)

func restart(st: String) -> void:
	if pb != null and sm != null and sm.has_node(st):
		pb.start(st, true)

func reload(has_rounds: bool) -> void:
	if has_rounds and sm != null and sm.has_node("reload_full"):
		play("reload_full")
	else:
		play("reload")

# ------------------------------------------------------------------ auxiliares
func _bone_in(space: Node3D, bone: int) -> Vector3:
	var g := skel.global_transform * skel.get_bone_global_pose(bone)
	return space.global_transform.affine_inverse() * g.origin

func _extent(space: Node3D) -> float:
	var inv := space.global_transform.affine_inverse()
	var ab := AABB()
	var first := true
	for n in group.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		var a: AABB = (inv * mi.global_transform) * mi.get_aabb()
		ab = a if first else ab.merge(a)
		first = false
	return maxf(ab.size.x, maxf(ab.size.y, ab.size.z))

## O addon usa um shader próprio (FOV fixo). Troco por um material comum com as mesmas
## texturas, para as mãos acompanharem a câmera/zoom do jogo junto com a arma.
static func _std_from(src: ShaderMaterial) -> StandardMaterial3D:
	var alb: Variant = src.get_shader_parameter("texture_albedo")
	var key := ""
	if alb is Texture2D:
		key = (alb as Texture2D).resource_path
	if key != "" and _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	if alb is Texture2D:
		m.albedo_texture = alb as Texture2D
	m.metallic = 0.0
	m.roughness = 1.0
	var rt: Variant = src.get_shader_parameter("texture_roughness")
	if rt is Texture2D:
		m.roughness_texture = rt as Texture2D
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	var nt: Variant = src.get_shader_parameter("texture_normal")
	if nt is Texture2D:
		m.normal_enabled = true
		m.normal_texture = nt as Texture2D
	if key != "":
		_mat_cache[key] = m
	return m
