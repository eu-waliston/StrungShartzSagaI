extends RefCounted
## Carregamento dos kits de assets (armas FBX com PBR, natureza glTF).
## Tudo é carregado sob demanda e cacheado (baixo uso de memória).

static var _mat_cache := {}
static var _scene_cache := {}

static func _tex(path: String) -> Texture2D:
	return load(path) if ResourceLoader.exists(path) else null

## Material PBR de uma pasta assets/guns/<name>/ (albedo/metallic/roughness/normal).
static func gun_material(name: String) -> StandardMaterial3D:
	if _mat_cache.has(name): return _mat_cache[name]
	var base := "res://assets/guns/%s/" % name
	var m := StandardMaterial3D.new()
	var alb := _tex(base + "albedo.jpg")
	if alb == null: alb = _tex(base + "albedo.png")
	m.albedo_texture = alb
	var mt := _tex(base + "metallic.png")
	if mt:
		m.metallic = 1.0
		m.metallic_texture = mt
		m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	var rt := _tex(base + "roughness.png")
	if rt:
		m.roughness = 1.0
		m.roughness_texture = rt
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	var nt := _tex(base + "normal.png")
	if nt:
		m.normal_enabled = true
		m.normal_texture = nt
	_mat_cache[name] = m
	return m

static func _gun_path(name: String) -> String:
	if name.begins_with("q:"):
		return "res://assets/weapons/quaternius/%s.fbx" % name.trim_prefix("q:")
	return "res://assets/guns/%s/model.fbx" % name

static func has_gun(name: String) -> bool:
	return ResourceLoader.exists(_gun_path(name))

## Instancia armas Quaternius sem sobrescrever os materiais importados.
## Modelos antigos continuam recebendo as texturas PBR de assets/guns.
static func gun(name: String) -> Node3D:
	var path := _gun_path(name)
	var cache_key := name
	if not _scene_cache.has(cache_key):
		_scene_cache[cache_key] = load(path) as PackedScene
	var packed := _scene_cache[cache_key] as PackedScene
	if packed == null:
		push_warning("Não foi possível carregar o modelo de arma: %s" % path)
		return null
	var n := packed.instantiate() as Node3D
	if n == null:
		push_warning("A cena da arma não possui raiz Node3D: %s" % path)
		return null
	if name.begins_with("q:"):
		for node in n.find_children("*", "MeshInstance3D", true, false):
			(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return n
	var material := gun_material(name)
	for node in n.find_children("*", "MeshInstance3D", true, false):
		var instance := node as MeshInstance3D
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for surface in instance.mesh.get_surface_count():
			instance.set_surface_override_material(surface, material)
	return n

static func nature(name: String) -> PackedScene:
	var path := "res://assets/nature/%s.gltf" % name
	if not _scene_cache.has(path):
		_scene_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _scene_cache[path]

## Primeiro Mesh de um modelo de natureza (para uso em MultiMesh) e sua transformação local.
static func nature_mesh(name: String) -> Mesh:
	var ps := nature(name)
	if ps == null: return null
	var n := ps.instantiate()
	var mi := n.find_children("*", "MeshInstance3D", true, false)
	var mesh: Mesh = null
	if mi.size() > 0: mesh = (mi[0] as MeshInstance3D).mesh
	n.free()
	return mesh

## AABB do modelo no espaço local de `root` (ignora partes ocultas).
static func bounds(root: Node3D) -> AABB:
	var ab := AABB()
	var first := true
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if not mi.visible: continue
		var t := Transform3D.IDENTITY
		var n: Node = mi
		while n != root and n != null:
			if n is Node3D: t = (n as Node3D).transform * t
			n = n.get_parent()
		var a: AABB = t * mi.get_aabb()
		ab = a if first else ab.merge(a)
		first = false
	return ab

static func tint(root: Node3D, name: String, c: Color) -> void:
	var m := gun_material(name).duplicate() as StandardMaterial3D
	m.albedo_color = c
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var inst := mi as MeshInstance3D
		for s in inst.mesh.get_surface_count():
			inst.set_surface_override_material(s, m)

## Todas as malhas de um modelo glTF com a transformação relativa à raiz: [{mesh, xform}]
static func nature_parts(name: String) -> Array:
	var ps := nature(name)
	var out: Array = []
	if ps == null: return out
	var root := ps.instantiate() as Node3D
	for m in root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var t := Transform3D.IDENTITY
		var n: Node = mi
		while n != root and n != null:
			if n is Node3D: t = (n as Node3D).transform * t
			n = n.get_parent()
		out.append({"mesh": mi.mesh, "xform": t})
	root.free()
	return out
