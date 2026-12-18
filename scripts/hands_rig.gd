extends RefCounted
## Controlador único dos rigs originais FPS Hands.
## Preserva o transform importado, controla AnimationTree e encaixa o FBX original
## do jogo nos pontos de empunhadura do esqueleto.

const HANDS_DIR := "res://addons/fps-hands/"
const HAND_SCENES := {
	"ak": HANDS_DIR + "fps-ak/fps-ak.tscn",
	"smg45": HANDS_DIR + "fps-smg45/fps-smg45.tscn",
	"c19": HANDS_DIR + "fps-c19/fps-c19.tscn",
	"knife": HANDS_DIR + "fps-knife/fps-knife.tscn",
}

static var _material_cache: Dictionary = {}

var root: Node3D
var skeleton: Skeleton3D
var animation_tree: AnimationTree
var playback: AnimationNodeStateMachinePlayback
var state_machine: AnimationNodeStateMachine
var weapon_group: Node3D
var weapon_socket: Node3D
var right_arm_bone := -1
var right_elbow_bone := -1
var right_wrist_bone := -1
var left_arm_bone := -1
var left_elbow_bone := -1
var left_wrist_bone := -1
var right_hand_anchor: BoneAttachment3D
var left_hand_anchor: BoneAttachment3D
var right_grip_target: Node3D
var left_grip_target: Node3D
var right_elbow_pole: Node3D
var left_elbow_pole: Node3D
var right_arm_ik: TwoBoneIK3D
var left_arm_ik: TwoBoneIK3D
var _use_support_hand := true
var reference_length := 0.5
var last_fit_ratio := 1.0


func setup(rig_kind: String) -> bool:
	var scene_path: String = HAND_SCENES.get(rig_kind, "")
	if scene_path.is_empty() or not ResourceLoader.exists(scene_path):
		push_error("Rig de mãos não encontrado: %s" % rig_kind)
		return false

	var packed_scene := load(scene_path) as PackedScene
	if packed_scene == null:
		push_error("Não foi possível carregar o rig: %s" % scene_path)
		return false

	root = packed_scene.instantiate() as Node3D
	if root == null:
		push_error("A raiz do rig precisa ser Node3D: %s" % scene_path)
		return false

	skeleton = root.find_child("Skeleton3D", true, false) as Skeleton3D
	animation_tree = root.get_node_or_null("AnimationTree") as AnimationTree
	weapon_socket = root.find_child("base", true, false) as Node3D
	if weapon_socket != null:
		weapon_group = weapon_socket.get_parent() as Node3D
	else:
		weapon_group = root.find_child("knife", true, false) as Node3D

	if skeleton == null or animation_tree == null or weapon_group == null:
		push_error("Rig incompleto: Skeleton3D, AnimationTree ou socket ausente (%s)." % rig_kind)
		root.free()
		root = null
		return false
	return true


func enter(parent: Node3D) -> bool:
	if root == null or not is_instance_valid(parent):
		return false

	# Preserva escala e rotação do addon. Só removemos a translação da cena demo.
	root.position = Vector3.ZERO
	parent.add_child(root)

	for bone_index in range(skeleton.get_bone_count()):
		var bone_name := skeleton.get_bone_name(bone_index)
		if bone_name.begins_with("R_arm"):
			right_arm_bone = bone_index
		elif bone_name.begins_with("R_elbow"):
			right_elbow_bone = bone_index
		elif bone_name.begins_with("R_wrist"):
			right_wrist_bone = bone_index
		elif bone_name.begins_with("L_arm"):
			left_arm_bone = bone_index
		elif bone_name.begins_with("L_elbow"):
			left_elbow_bone = bone_index
		elif bone_name.begins_with("L_wrist"):
			left_wrist_bone = bone_index

	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mesh_instance.extra_cull_margin = 10000.0
		if mesh_instance.get_parent() == skeleton:
			var source_material := mesh_instance.get_active_material(0)
			if source_material is ShaderMaterial:
				mesh_instance.material_override = _standard_material_from(source_material as ShaderMaterial)

	reference_length = _measure_reference_length(weapon_socket if weapon_socket != null else weapon_group)

	# Esconde somente a arma de demonstração embutida no rig.
	for node in weapon_group.find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).visible = false

	animation_tree.active = true
	playback = animation_tree.get("parameters/playback") as AnimationNodeStateMachinePlayback
	state_machine = animation_tree.tree_root as AnimationNodeStateMachine
	if playback != null:
		playback.start("idle", true)
	animation_tree.advance(0.02)
	skeleton.force_update_all_bone_transforms()
	_create_hand_anchors()
	_create_arm_ik()

	return right_wrist_bone >= 0 and playback != null and state_machine != null


func is_ready_to_fit() -> bool:
	return (
		root != null
		and skeleton != null
		and weapon_socket != null
		and right_wrist_bone >= 0
		and right_hand_anchor != null
		and is_instance_valid(right_hand_anchor)
		and playback != null
	)


func _create_hand_anchors() -> void:
	# Wrist is the root of the whole hand. The palm bone is only a child branch
	# (ring/pinky), so anchoring the weapon to it offsets the entire hand.
	if right_wrist_bone >= 0:
		right_hand_anchor = BoneAttachment3D.new()
		right_hand_anchor.name = "RuntimeRightWristAnchor"
		right_hand_anchor.bone_idx = right_wrist_bone
		skeleton.add_child(right_hand_anchor)
		right_hand_anchor.on_skeleton_update()
		right_hand_anchor.force_update_transform()

	if left_wrist_bone >= 0:
		left_hand_anchor = BoneAttachment3D.new()
		left_hand_anchor.name = "RuntimeLeftWristAnchor"
		left_hand_anchor.bone_idx = left_wrist_bone
		skeleton.add_child(left_hand_anchor)
		left_hand_anchor.on_skeleton_update()
		left_hand_anchor.force_update_transform()

	if right_hand_anchor != null:
		right_hand_anchor.force_update_transform()
	if left_hand_anchor != null:
		left_hand_anchor.force_update_transform()


func _create_arm_ik() -> void:
	right_grip_target = Node3D.new()
	right_grip_target.name = "RightGripTarget"
	skeleton.add_child(right_grip_target)
	right_elbow_pole = Node3D.new()
	right_elbow_pole.name = "RightElbowPole"
	skeleton.add_child(right_elbow_pole)

	if right_arm_bone >= 0 and right_elbow_bone >= 0 and right_wrist_bone >= 0:
		right_arm_ik = _make_arm_ik(
			"RightArmGripIK",
			right_arm_bone,
			right_elbow_bone,
			right_wrist_bone,
			right_grip_target,
			right_elbow_pole
		)

	if left_wrist_bone >= 0:
		left_grip_target = Node3D.new()
		left_grip_target.name = "LeftGripTarget"
		skeleton.add_child(left_grip_target)
		left_elbow_pole = Node3D.new()
		left_elbow_pole.name = "LeftElbowPole"
		skeleton.add_child(left_elbow_pole)

	if left_arm_bone >= 0 and left_elbow_bone >= 0 and left_wrist_bone >= 0:
		left_arm_ik = _make_arm_ik(
			"LeftArmGripIK",
			left_arm_bone,
			left_elbow_bone,
			left_wrist_bone,
			left_grip_target,
			left_elbow_pole
		)

	_update_elbow_pole(right_elbow_pole, right_arm_bone, right_elbow_bone, right_wrist_bone)
	_update_elbow_pole(left_elbow_pole, left_arm_bone, left_elbow_bone, left_wrist_bone)


func _make_arm_ik(
	ik_name: String,
	root_bone: int,
	middle_bone: int,
	end_bone: int,
	target: Node3D,
	pole: Node3D
) -> TwoBoneIK3D:
	var ik := TwoBoneIK3D.new()
	ik.name = ik_name
	skeleton.add_child(ik)
	ik.set_setting_count(1)
	ik.set_root_bone(0, root_bone)
	ik.set_middle_bone(0, middle_bone)
	ik.set_end_bone(0, end_bone)
	ik.set_target_node(0, ik.get_path_to(target))
	ik.set_pole_node(0, ik.get_path_to(pole))
	ik.influence = 0.0
	return ik


func _update_elbow_pole(pole: Node3D, root_bone: int, middle_bone: int, end_bone: int) -> void:
	if pole == null or root_bone < 0 or middle_bone < 0 or end_bone < 0:
		return
	var root_position := skeleton.get_bone_global_pose(root_bone).origin
	var elbow_position := skeleton.get_bone_global_pose(middle_bone).origin
	var wrist_position := skeleton.get_bone_global_pose(end_bone).origin
	var axis := wrist_position - root_position
	if axis.length_squared() <= 0.000001:
		return
	axis = axis.normalized()
	var projected_elbow := root_position + axis * (elbow_position - root_position).dot(axis)
	var bend_direction := elbow_position - projected_elbow
	if bend_direction.length_squared() <= 0.000001:
		bend_direction = Vector3.UP
	var chain_length := root_position.distance_to(elbow_position) + elbow_position.distance_to(wrist_position)
	var pole_distance := maxf(chain_length * 0.5, 1.0)
	pole.position = elbow_position + bend_direction.normalized() * pole_distance


func _set_grip_ik_enabled(enabled: bool) -> void:
	if right_arm_ik != null:
		right_arm_ik.influence = 1.0 if enabled else 0.0
	if left_arm_ik != null:
		left_arm_ik.influence = 1.0 if enabled and _use_support_hand else 0.0


func set_grip_ik_enabled(enabled: bool) -> void:
	_set_grip_ik_enabled(enabled)


func _bone_transform_in(space: Node3D, bone_index: int) -> Transform3D:
	var anchor: BoneAttachment3D
	if bone_index == right_wrist_bone:
		anchor = right_hand_anchor
	elif bone_index == left_wrist_bone:
		anchor = left_hand_anchor

	if anchor != null and is_instance_valid(anchor):
		anchor.on_skeleton_update()
		anchor.force_update_transform()
		space.force_update_transform()
		return space.global_transform.affine_inverse() * anchor.global_transform

	# Fallback para um osso sem BoneAttachment3D associado.
	var bone_global := skeleton.global_transform * skeleton.get_bone_global_pose(bone_index)
	return space.global_transform.affine_inverse() * bone_global


func _bone_position_in(space: Node3D, bone_index: int) -> Vector3:
	return _bone_transform_in(space, bone_index).origin


func fit_weapon(
	weapon_root: Node3D,
	weapon_bounds: AABB,
	right_grip: Vector3,
	left_grip: Vector3,
	grip_offset: Vector3 = Vector3.ZERO,
	scale_multiplier: float = 1.0,
	use_support_hand: bool = true
) -> bool:
	if not is_ready_to_fit() or weapon_root == null:
		return false
	if weapon_bounds.size.length_squared() <= 0.000001:
		push_warning("A arma não possui limites válidos para encaixe.")
		return false

	var right_hand := _bone_transform_in(weapon_socket, right_wrist_bone)
	var right_hand_position := right_hand.origin
	var rotation_basis := Basis(Vector3.UP, PI)

	# A arma mantém sua escala normalizada pelo tamanho do modelo de referência
	# do rig. Nunca esticamos o modelo para compensar anchors imprecisos.
	var scale_factor := _reference_scale(weapon_bounds)

	var left_hand_position := Vector3.ZERO
	if use_support_hand and left_wrist_bone >= 0 and left_hand_anchor != null:
		var left_hand := _bone_transform_in(weapon_socket, left_wrist_bone)
		left_hand_position = left_hand.origin
		var grip_span := left_grip - right_grip
		var palm_span := left_hand_position - right_hand_position

		if grip_span.length() > 0.001 and palm_span.length() > 0.001:
			var grip_axis := rotation_basis * grip_span
			var target_axis := palm_span.normalized()
			if grip_axis.length() > 0.001:
				rotation_basis = Basis(
					Quaternion(grip_axis.normalized(), target_axis)
				) * rotation_basis

			# O socket do addon pode ter rotação importada. Convertemos o UP
			# do mundo para o espaço do socket antes de corrigir o roll.
			var socket_basis := weapon_socket.global_basis.orthonormalized()
			var socket_up := (socket_basis.inverse() * Vector3.UP).normalized()
			var axis := target_axis
			var current_up := rotation_basis * Vector3.UP
			current_up -= axis * current_up.dot(axis)
			var desired_up := socket_up - axis * socket_up.dot(axis)

			if desired_up.length() <= 0.001:
				var socket_forward := (socket_basis.inverse() * Vector3.FORWARD).normalized()
				desired_up = socket_forward - axis * socket_forward.dot(axis)

			if current_up.length() > 0.001 and desired_up.length() > 0.001:
				rotation_basis = Basis(
					axis,
					current_up.signed_angle_to(desired_up, axis)
				) * rotation_basis

	scale_factor = maxf(scale_factor * maxf(scale_multiplier, 0.01), 0.001)
	last_fit_ratio = scale_factor / maxf(_reference_scale(weapon_bounds), 0.001)
	var scaled_basis := rotation_basis.scaled(Vector3.ONE * scale_factor)

	# Calcula a translação pelos dois pontos. A média distribui eventual erro
	# residual sem deformar a escala nem privilegiar um anchor arbitrariamente.
	var translation := right_hand_position - scaled_basis * right_grip
	translation += grip_offset

	if weapon_root.get_parent() != weapon_socket:
		if weapon_root.get_parent() != null:
			weapon_root.reparent(weapon_socket, false)
		else:
			weapon_socket.add_child(weapon_root)
	weapon_root.transform = Transform3D(scaled_basis, translation)

	# IK moves the complete arm chain so the animated wrist ends at the actual
	# weapon grip marker. Finger curl remains driven by the original FPS Hands clip.
	_set_target_from_weapon(right_grip_target, weapon_root, right_grip)
	_set_target_from_weapon(left_grip_target, weapon_root, left_grip)
	_use_support_hand = use_support_hand
	_set_grip_ik_enabled(true)
	return true


func _set_target_from_weapon(target: Node3D, weapon_root: Node3D, grip_point: Vector3) -> void:
	if target == null or weapon_root == null:
		return
	var grip_in_skeleton := skeleton.global_transform.affine_inverse() * weapon_root.to_global(grip_point)
	target.position = grip_in_skeleton

func hold(item: Node3D) -> void:
	if item == null or root == null or weapon_group == null or right_wrist_bone < 0:
		return
	var reference := root.get_parent() as Node3D
	if reference == null:
		return

	var group_scale := (
		reference.global_transform.affine_inverse() * weapon_group.global_transform
	).basis.get_scale().x
	if item.get_parent() != weapon_group:
		if item.get_parent() != null:
			item.reparent(weapon_group, false)
		else:
			weapon_group.add_child(item)

	item.scale = Vector3.ONE / maxf(absf(group_scale), 0.0001)
	item.position = _bone_position_in(weapon_group, right_wrist_bone)
	item.rotation = Vector3.ZERO


func play(state: String) -> void:
	if playback == null or state_machine == null or not state_machine.has_node(state):
		return
	if playback.get_current_node() == StringName(state):
		playback.start(state, true)
	else:
		playback.travel(state)


func restart(state: String) -> void:
	if playback != null and state_machine != null and state_machine.has_node(state):
		playback.start(state, true)


func reload(has_rounds: bool) -> void:
	_set_grip_ik_enabled(false)
	if has_rounds and state_machine != null and state_machine.has_node("reload_full"):
		play("reload_full")
	else:
		play("reload")




func _measure_reference_length(space: Node3D) -> float:
	var inverse := space.global_transform.affine_inverse()
	var bounds := AABB()
	var has_bounds := false
	for node in weapon_group.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		var mesh_bounds: AABB = (inverse * mesh_instance.global_transform) * mesh_instance.get_aabb()
		if has_bounds:
			bounds = bounds.merge(mesh_bounds)
		else:
			bounds = mesh_bounds
			has_bounds = true
	if not has_bounds:
		return 0.5
	return maxf(bounds.size.x, maxf(bounds.size.y, bounds.size.z))


func _reference_scale(weapon_bounds: AABB) -> float:
	return reference_length / maxf(weapon_bounds.size.z, 0.05)


static func _standard_material_from(source: ShaderMaterial) -> StandardMaterial3D:
	var albedo: Variant = source.get_shader_parameter("texture_albedo")
	var cache_key := ""
	if albedo is Texture2D:
		cache_key = (albedo as Texture2D).resource_path
	if not cache_key.is_empty() and _material_cache.has(cache_key):
		return _material_cache[cache_key]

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
	if not cache_key.is_empty():
		_material_cache[cache_key] = material
	return material
