extends RefCounted
## Adaptador do viewmodel: rig PSX novo com fallback para o addon antigo.
## O modelo PSX traz seu próprio ponto de câmera e animações. Não tentamos
## deduzir empunhadura por AABB nem redimensionar a arma para caber nas palmas.

const PSX_SCENE := "res://assets/first_person/arms_rig.glb"
const PSX_SCALE := 0.36
const PSX_OFFSET := Vector3(0.0, -0.04, -0.50)

const LEGACY_DIR := "res://addons/fps-hands/"
const LEGACY_SCENES := {
	"ak": LEGACY_DIR + "fps-ak/fps-ak.tscn",
	"smg45": LEGACY_DIR + "fps-smg45/fps-smg45.tscn",
	"c19": LEGACY_DIR + "fps-c19/fps-c19.tscn",
	"knife": LEGACY_DIR + "fps-knife/fps-knife.tscn",
}

static var _mat_cache := {}

var root: Node3D
var skel: Skeleton3D
var tree: AnimationTree
var pb: AnimationNodeStateMachinePlayback
var sm: AnimationNodeStateMachine
var animation_player: AnimationPlayer
var group: Node3D
var base: Node3D
var palm_r := -1
var palm_l := -1
var last_ratio := 1.0
var rig_len := 0.5
var mode := "none"
var rig_kind := "ak"
var _return_to_idle := false
var _right_attachment: BoneAttachment3D

func setup(kind: String) -> bool:
	rig_kind = kind
	if ResourceLoader.exists(PSX_SCENE):
		var packed := load(PSX_SCENE) as PackedScene
		if packed != null:
			root = packed.instantiate() as Node3D
			if root != null:
				var skeleton_nodes := root.find_children("*", "Skeleton3D", true, false)
				var animation_nodes := root.find_children("*", "AnimationPlayer", true, false)
				if skeleton_nodes.size() > 0 and animation_nodes.size() > 0:
					skel = skeleton_nodes[0] as Skeleton3D
					animation_player = animation_nodes[0] as AnimationPlayer
					if skel != null and animation_player != null and not _find_animation("finger_gun_idle").is_empty():
						mode = "psx"
						return true
				root.free()
				root = null
				skel = null
				animation_player = null
	return _setup_legacy(kind)

func _setup_legacy(kind: String) -> bool:
	var path: String = LEGACY_SCENES.get(kind, "")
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
	mode = "legacy"
	return true

func uses_psx() -> bool:
	return mode == "psx"

func enter(parent: Node3D) -> bool:
	if root == null or not is_instance_valid(parent):
		return false
	if mode == "psx":
		# "camera" é um osso do Skeleton3D, não um Node3D independente.
		# Usamos sua posição de repouso para remover a altura de autoria do rig,
		# mas ignoramos sua rotação: ela é lateral e colocaria uma mão atrás da câmera FPS.
		var camera_bone := skel.find_bone("camera")
		var anchor := Vector3(0.0, 1.743, 0.0)
		if camera_bone >= 0:
			var skeleton_in_root := _relative_transform(skel)
			anchor = (skeleton_in_root * skel.get_bone_global_rest(camera_bone)).origin
		var view_scale := Basis.IDENTITY.scaled(Vector3.ONE * PSX_SCALE)
		root.transform = Transform3D(view_scale, -anchor * PSX_SCALE + PSX_OFFSET)
		for node in root.find_children("*", "Camera3D", true, false):
			(node as Camera3D).current = false
		parent.add_child(root)
		if not animation_player.animation_finished.is_connected(_on_psx_animation_finished):
			animation_player.animation_finished.connect(_on_psx_animation_finished)
		_play_psx("idle", false)
		skel.force_update_all_bone_transforms()
		return true

	# Preserve o transform importado do addon antigo. Alteramos somente a posição.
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
	if mode == "psx":
		return skel != null and animation_player != null
	return base != null and palm_r >= 0 and pb != null

## Encaixe legado, mantido apenas para projetos que ainda não importaram o rig PSX.
func fit_gun(
	gm: Node3D,
	gb: AABB,
	h_r: Vector3,
	h_l: Vector3,
	nudge: Vector3 = Vector3.ZERO,
	gscale: float = 1.0,
	two_handed: bool = true
) -> void:
	if mode != "legacy" or not can_fit() or gm == null:
		return
	var right_palm := _bone_in(base, palm_r)
	var left_palm := Vector3.ZERO
	var grip_span := h_l - h_r
	var palm_span := Vector3.ZERO
	var use_left := two_handed and palm_l >= 0 and grip_span.length() > 0.001
	var rotation_basis := Basis(Vector3.UP, PI)
	var reference_scale := rig_len / maxf(gb.size.z, 0.05)
	var scale_factor := reference_scale
	if use_left:
		left_palm = _bone_in(base, palm_l)
		palm_span = left_palm - right_palm
		if palm_span.length() > 0.001 and grip_span.length() > 0.001:
			var grip_in_rig := rotation_basis * grip_span
			var align := Quaternion(grip_in_rig.normalized(), palm_span.normalized())
			rotation_basis = Basis(align) * rotation_basis
			var axis := palm_span.normalized()
			var current_up := rotation_basis * Vector3.UP
			current_up -= axis * current_up.dot(axis)
			var desired_up := Vector3.UP - axis * Vector3.UP.dot(axis)
			if current_up.length() > 0.001 and desired_up.length() > 0.001:
				rotation_basis = Basis(axis, current_up.signed_angle_to(desired_up, axis)) * rotation_basis
			var hand_fit_scale := palm_span.length() / grip_span.length()
			scale_factor = clampf(hand_fit_scale, reference_scale * 0.8, reference_scale * 1.25)
	scale_factor = maxf(scale_factor * maxf(gscale, 0.01), 0.001)
	last_ratio = scale_factor / maxf(reference_scale, 0.001)
	var scaled_basis := rotation_basis.scaled(Vector3.ONE * scale_factor)
	var translation := right_palm - scaled_basis * h_r + nudge
	gm.transform = Transform3D(scaled_basis, translation)
	if gm.get_parent() != null:
		gm.reparent(base, false)
	else:
		base.add_child(gm)

func hold(item: Node3D) -> void:
	if item == null or root == null:
		return
	if mode == "psx":
		if skel == null:
			return
		if _right_attachment == null:
			var bone := skel.find_bone("hand.R")
			if bone < 0:
				return
			_right_attachment = BoneAttachment3D.new()
			_right_attachment.name = "HeldItemAttachment"
			_right_attachment.bone_name = skel.get_bone_name(bone)
			skel.add_child(_right_attachment)
		if item.get_parent() != null:
			item.reparent(_right_attachment, false)
		else:
			_right_attachment.add_child(item)
		item.position = Vector3.ZERO
		item.rotation = Vector3.ZERO
		return
	if group == null or palm_r < 0:
		return
	var reference := root.get_parent() as Node3D
	if reference == null:
		return
	var group_scale := (reference.global_transform.affine_inverse() * group.global_transform).basis.get_scale().x
	item.scale = Vector3.ONE / maxf(absf(group_scale), 0.0001)
	item.position = _bone_in(group, palm_r)
	group.add_child(item)

func play(state: String) -> void:
	if mode == "psx":
		_play_psx(state, true)
		return
	if pb == null or sm == null or not sm.has_node(state):
		return
	if pb.get_current_node() == StringName(state):
		pb.start(state, true)
	else:
		pb.travel(state)

func restart(state: String) -> void:
	if mode == "psx":
		_play_psx(state, true)
		return
	if pb != null and sm != null and sm.has_node(state):
		pb.start(state, true)

func reload(has_rounds: bool) -> void:
	if mode == "psx":
		_play_psx("reload", true)
	elif has_rounds and sm != null and sm.has_node("reload_full"):
		play("reload_full")
	else:
		play("reload")

func _play_psx(state: String, return_to_idle: bool) -> void:
	if animation_player == null:
		return
	var animation_key := ""
	if rig_kind == "knife":
		match state:
			"idle": animation_key = "knife_idle"
			"take": animation_key = "knife_draw"
			"fire": animation_key = "knife_hit_01"
			"reload", "reload_full": animation_key = "knife_hit_02"
			"hide": animation_key = "relax"
			_: animation_key = "knife_idle"
	else:
		match state:
			"idle": animation_key = "finger_gun_idle"
			"fire": animation_key = "finger_gun_fire"
			"reload", "reload_full": animation_key = "finger_gun_fix"
			"take": animation_key = "guard_draw"
			"hide": animation_key = "relax"
			_: animation_key = "finger_gun_idle"
	var resolved := _find_animation(animation_key)
	if resolved.is_empty():
		return
	_return_to_idle = return_to_idle and state != "idle"
	animation_player.play(resolved)

func _on_psx_animation_finished(_animation_name: StringName) -> void:
	if _return_to_idle:
		_return_to_idle = false
		_play_psx("idle", false)

func _find_animation(wanted: String) -> StringName:
	if animation_player == null:
		return StringName()
	for animation_name in animation_player.get_animation_list():
		var value := String(animation_name)
		var leaf := value.get_slice("/", value.get_slice_count("/") - 1)
		if leaf == wanted or value == wanted:
			return StringName(value)
	return StringName()

func _relative_transform(node: Node3D) -> Transform3D:
	var result := Transform3D.IDENTITY
	var current: Node = node
	while current != null and current != root:
		if current is Node3D:
			result = (current as Node3D).transform * result
		current = current.get_parent()
	return result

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
