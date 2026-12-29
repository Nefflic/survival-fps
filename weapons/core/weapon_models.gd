extends RefCounted

const Blanks = preload("res://weapons/core/weapon_blanks.gd")
const DIR := "res://weapons/models/"
const TOP := 0.075

const MODELS := {
	"m4a1": {"scene": "q-guns50-assaultrifle2-1"},
	"ump": {"scene": "q-guns50-submachinegun-2"},
	"ak74": {"scene": "q-guns50-assaultrifle-2"},
	"awm": {"scene": "q-guns50-sniperrifle-3"},
	"revolver": {"scene": "q-guns50-revolver-1"},
	"uzi": {"scene": "k-weapon-uzilong"},
	"glock": {"scene": "k-weapon-pistol"},
}


static func build(id: String, host: Node3D) -> Node3D:
	if not MODELS.has(id):
		return null
	var info: Dictionary = MODELS[id]
	var path: String = DIR + String(info["scene"]) + ".glb"
	if not ResourceLoader.exists(path):
		push_warning("Нет модели " + path)
		return null
	var scene := load(path) as PackedScene
	if scene == null:
		return null
	var model := scene.instantiate() as Node3D
	if model == null:
		return null
	var root := Node3D.new()
	root.name = "Model_" + id
	root.add_child(model)
	host.add_child(root)

	var inverse: Transform3D = model.global_transform.affine_inverse()
	var points := PackedVector3Array()
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		if mesh_node.mesh == null:
			continue
		var rel: Transform3D = inverse * mesh_node.global_transform
		for s in range(mesh_node.mesh.get_surface_count()):
			var arrays: Array = mesh_node.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			for v in verts:
				points.append(rel * v)
	if points.is_empty():
		root.queue_free()
		return null

	var box := AABB(points[0], Vector3.ZERO)
	for p in points:
		box = box.expand(p)
	var axis: int = 0 if box.size.x >= box.size.z else 2
	var lo: float = box.position[axis]
	var span: float = maxf(0.0001, box.size[axis])
	var low_min: float = 1.0e9
	var low_max: float = -1.0e9
	var high_min: float = 1.0e9
	var high_max: float = -1.0e9
	for p in points:
		var t: float = (p[axis] - lo) / span
		if t < 0.12:
			low_min = minf(low_min, p.y)
			low_max = maxf(low_max, p.y)
		elif t > 0.88:
			high_min = minf(high_min, p.y)
			high_max = maxf(high_max, p.y)
	var muzzle_high: bool = (high_max - high_min) < (low_max - low_min)
	if bool(info.get("flip", false)):
		muzzle_high = not muzzle_high

	var yaw: float
	if axis == 0:
		yaw = PI * 0.5 if muzzle_high else -PI * 0.5
	else:
		yaw = PI if muzzle_high else 0.0
	yaw += deg_to_rad(float(info.get("yaw", 0.0)))

	var spec: Dictionary = Blanks.SPECS.get(id, Blanks.DEFAULT_SPEC)
	var len_front: float = float(spec.get("len", 0.5))
	var total: float = len_front + 0.14 + float(spec.get("stock", 0.2))
	var scale_value: float = total / span * float(info.get("scale_mul", 1.0))
	var basis := Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3.ONE * scale_value)

	var tmin := Vector3(1.0e9, 1.0e9, 1.0e9)
	var tmax := Vector3(-1.0e9, -1.0e9, -1.0e9)
	for i in range(8):
		var corner := box.position + Vector3(box.size.x * float(i & 1), box.size.y * float((i >> 1) & 1), box.size.z * float((i >> 2) & 1))
		var q: Vector3 = basis * corner
		tmin = Vector3(minf(tmin.x, q.x), minf(tmin.y, q.y), minf(tmin.z, q.z))
		tmax = Vector3(maxf(tmax.x, q.x), maxf(tmax.y, q.y), maxf(tmax.z, q.z))
	var origin := Vector3(-(tmin.x + tmax.x) * 0.5, TOP - tmax.y, -len_front - tmin.z)
	model.transform = Transform3D(basis, origin)

	var height: float = tmax.y - tmin.y
	var muzzle := Marker3D.new()
	muzzle.name = "Muzzle"
	muzzle.position = Vector3(0.0, TOP - 0.2 * height, -len_front - 0.01)
	root.add_child(muzzle)
	return root
