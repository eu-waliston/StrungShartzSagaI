extends RefCounted
## Braços animados do addon "FPS Hands" (Bytez).
## A arma do jogo é encaixada no receptor do rig usando os pontos de empunhadura
## definidos em weapons.gd. O encaixe mantém a mão direita como âncora e, quando
## two_handed=true, alinha também a mão esquerda.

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
var group: Node3D
var base: Node3D
var palm_r := -1
var palm_l := -1
var last_ratio := 1.0
var rig_len := 0.5

## Carrega a cena do addon, ainda fora da árvore.
func setup(kind: String) -> bool:
	var path: String = SCENES.get(kind, "")
	if path.is_empty() or not ResourceLoader.exists(path):
		return false
	var packed := load(path) as PackedScene
	if packed == null:
		return false
	root = packed.instantiate() as Node3D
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

## Insere o rig na árvore, esconde a arma de demonstração e ativa a animação.
func enter(parent: Node3D) -> bool:
	if root == null or not is_instance_valid(parent):
		return false
	# Preserve the scale/rotation authored in the imported addon scene.
	# Resetting the whole transform here discarded its import scale and made
	# both the arms and the attached weapon enormous.
	root.position = Vector3.ZERO
	parent.add_child(root)
	var wrist_r := -1
	var wrist_l := -1
	for i in range(skel.get_bone_count()):
		var bone_name := skel.get_bone_name(i)
		if bone_name.begins_with("R_palm"):
			palm_r = i
		elif bone_name.begins_with("L_palm"):
			palm_l = i
		elif bone_name.begins_with("R_wrist"):
			wrist_r = i
		elif bone_name.begins_with("L_wrist"):
			wrist_l = i
	if palm_r < 0:
		palm_r = wrist_r
	if palm_l < 0:
		palm_l = wrist_l

	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh_instance.extra_cull_margin = 10000.0
		if mesh_instance.get_parent() == skel:
			var source_material := mesh_instance.get_active_material(0)
			if source_material is ShaderMaterial:
				mesh_instance.material_override = _std_from(source_material as ShaderMaterial)

	rig_len = _extent(base if base != null else group)
	for node in group.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).visible = false
	tree.active = true
	pb = tree.get("parameters/playback") as AnimationNodeStateMachinePlayback
	sm = tree.tree_root as AnimationNodeStateMachine
	if pb != null:
		pb.start("idle", true)
	tree.advance(0.02)
	skel.force_update_all_bone_transforms()
	return palm_r >= 0 and pb != null and sm != null

func can_fit() -> bool:
	return base != null and palm_r >= 0 and pb != null

## Encaixa gm no receptor do rig.
## h_r/h_l são pontos no espaço local de gm, calculados em player.gd.
## nudge é um ajuste local do receptor. gscale é um ajuste fino por arma.
## two_handed é explícito: não inferimos o tipo de empunhadura por uma distância fixa.
func fit_gun(
	gm: Node3D,
	gb: AABB,
	h_r: Vector3,
	h_l: Vector3,
	nudge: Vector3 = Vector3.ZERO,
	gscale: float = 1.0,
	two_handed: bool = true
) -> void:
	if not can_fit() or gm == null:
		return

	var right_palm := _bone_in(base, palm_r)
	var left_palm := Vector3.ZERO
	var grip_span := h_l - h_r
	var palm_span := Vector3.ZERO
	var use_left := two_handed and palm_l >= 0 and grip_span.length() > 0.001
	var rotation_basis := Basis(Vector3.UP, PI)
	var reference_scale := _reference_scale(gb)
	var scale_factor := reference_scale

	if use_left:
		left_palm = _bone_in(base, palm_l)
		palm_span = left_palm - right_palm
		if palm_span.length() > 0.001:
			# Alinha o eixo entre as duas empunhaduras com o eixo entre as palmas.
			var grip_in_rig := rotation_basis * grip_span
			if grip_in_rig.length() > 0.001:
				var align := Quaternion(grip_in_rig.normalized(), palm_span.normalized())
				rotation_basis = Basis(align) * rotation_basis

			# Mantém o topo da arma apontado para cima, corrigindo o roll.
			var axis := palm_span.normalized()
			var current_up := rotation_basis * Vector3.UP
			current_up -= axis * current_up.dot(axis)
			var desired_up := Vector3.UP - axis * Vector3.UP.dot(axis)
			if current_up.length() > 0.001 and desired_up.length() > 0.001:
				rotation_basis = Basis(axis, current_up.signed_angle_to(desired_up, axis)) * rotation_basis

			# A distância entre as palmas ajuda no ajuste, mas nunca pode substituir
			# a escala de referência por um valor sem limite.
			var source_distance := grip_span.length()
			if source_distance > 0.001:
				var hand_fit_scale := palm_span.length() / source_distance
				scale_factor = clampf(
					hand_fit_scale,
					reference_scale * 0.8,
					reference_scale * 1.25
				)

	# Ajuste fino por arma. A translação usa a palma direita como âncora fixa.
	scale_factor = maxf(scale_factor * maxf(gscale, 0.01), 0.001)
	last_ratio = scale_factor / maxf(reference_scale, 0.001)
	var scaled_basis := rotation_basis.scaled(Vector3.ONE * scale_factor)
	var translation := right_palm - scaled_basis * h_r + nudge
	gm.transform = Transform3D(scaled_basis, translation)
	if gm.get_parent() != null:
		gm.reparent(base, false)
	else:
		base.add_child(gm)

## Escala de referência pelo comprimento no eixo Z, como no ajuste original do rig.
func _reference_scale(gb: AABB) -> float:
	# The weapon grip metadata and the original addon fitting both use Z as length axis.
	return rig_len / maxf(gb.size.z, 0.05)

## Prende um objeto (granada) na mão direita; item é medido em metros.
func hold(item: Node3D) -> void:
	if item == null or root == null or group == null or palm_r < 0:
		return
	var reference := root.get_parent() as Node3D
	if reference == null:
		return
	var group_scale := (reference.global_transform.affine_inverse() * group.global_transform).basis.get_scale().x
	item.scale = Vector3.ONE / maxf(absf(group_scale), 0.0001)
	item.position = _bone_in(group, palm_r)
	group.add_child(item)

func play(state: String) -> void:
	if pb == null or sm == null or not sm.has_node(state):
		return
	if pb.get_current_node() == StringName(state):
		pb.start(state, true)
	else:
		pb.travel(state)

func restart(state: String) -> void:
	if pb != null and sm != null and sm.has_node(state):
		pb.start(state, true)

func reload(has_rounds: bool) -> void:
	if has_rounds and sm != null and sm.has_node("reload_full"):
		play("reload_full")
	else:
		play("reload")

# ------------------------------------------------------------------ auxiliares
func _bone_in(space: Node3D, bone: int) -> Vector3:
	var bone_global := skel.global_transform * skel.get_bone_global_pose(bone)
	return space.global_transform.affine_inverse() * bone_global.origin

func _extent(space: Node3D) -> float:
	var inverse := space.global_transform.affine_inverse()
	var bounds := AABB()
	var first := true
	for node in group.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		var mesh_bounds: AABB = (inverse * mesh_instance.global_transform) * mesh_instance.get_aabb()
		bounds = mesh_bounds if first else bounds.merge(mesh_bounds)
		first = false
	return maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))

## Converte o shader do addon para material padrão, preservando as texturas.
static func _std_from(source: ShaderMaterial) -> StandardMaterial3D:
	var albedo: Variant = source.get_shader_parameter("texture_albedo")
	var key := ""
	if albedo is Texture2D:
		key = (albedo as Texture2D).resource_path
	if not key.is_empty() and _mat_cache.has(key):
		return _mat_cache[key]
	var material := StandardMaterial3D.new()
	if albedo is Texture2D:
		material.albedo_texture = albedo as Texture2D
	material.metallic = 0.0
	material.roughness = 1.0
	var roughness_texture: Variant = source.get_shader_parameter("texture_roughness")
	if roughness_texture is Texture2D:
		material.roughness_texture = roughness_texture as Texture2D
		material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	var normal_texture: Variant = source.get_shader_parameter("texture_normal")
	if normal_texture is Texture2D:
		material.normal_enabled = true
		material.normal_texture = normal_texture as Texture2D
	if not key.is_empty():
		_mat_cache[key] = material
	return material
