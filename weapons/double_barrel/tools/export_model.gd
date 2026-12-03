extends SceneTree

const OUT_PATH := "res://weapons/double_barrel/double_barrel_model.tscn"
const HINGE := Vector3(0.0, 0.016, -0.035)


func _initialize() -> void:
	var root := build_model()
	claim(root, root)
	var packed := PackedScene.new()
	var pack_error: int = packed.pack(root)
	if pack_error != OK:
		push_error("Не удалось упаковать сцену: %d" % pack_error)
		quit(1)
		return
	var save_error: int = ResourceSaver.save(packed, OUT_PATH)
	if save_error != OK:
		push_error("Не удалось сохранить сцену: %d" % save_error)
		quit(1)
		return
	print("Сохранено: ", ProjectSettings.globalize_path(OUT_PATH))
	quit(0)


func claim(node: Node, owner_node: Node) -> void:
	for child in node.get_children():
		child.owner = owner_node
		claim(child, owner_node)


func mat(color: Color, metallic: float = 0.0, roughness: float = 0.7, double_sided: bool = false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	if double_sided:
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


func box(parent: Node3D, part_name: String, size: Vector3, at: Vector3, material: Material, tilt_degrees: float = 0.0) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = part_name
	var mesh := BoxMesh.new()
	mesh.size = size
	part.mesh = mesh
	part.position = at
	part.rotation_degrees.x = tilt_degrees
	part.material_override = material
	parent.add_child(part)
	return part


func cyl(parent: Node3D, part_name: String, radius: float, length: float, at: Vector3, material: Material, axis: int = 2, sides: int = 14) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = part_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = sides
	mesh.rings = 1
	part.mesh = mesh
	part.position = at
	if axis == 2:
		part.rotation_degrees.x = 90.0
	elif axis == 0:
		part.rotation_degrees.z = 90.0
	part.material_override = material
	parent.add_child(part)
	return part


func prism_point(p: Vector2, t: float, side_mode: bool, depth: float) -> Vector3:
	if side_mode:
		return Vector3(t - depth * 0.5, p.y, p.x)
	return Vector3(p.x, p.y, -t)


func prism(poly: PackedVector2Array, side_mode: bool, depth: float) -> ArrayMesh:
	var tris: PackedInt32Array = Geometry2D.triangulate_polygon(poly)
	if tris.is_empty():
		push_error("Не удалось триангулировать профиль")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i in range(0, tris.size(), 3):
		var a: Vector2 = poly[tris[i]]
		var b: Vector2 = poly[tris[i + 1]]
		var c: Vector2 = poly[tris[i + 2]]
		for p in [a, b, c]:
			st.add_vertex(prism_point(p, 0.0, side_mode, depth))
		for p in [a, c, b]:
			st.add_vertex(prism_point(p, depth, side_mode, depth))
	var n: int = poly.size()
	for i in range(n):
		var p0: Vector2 = poly[i]
		var p1: Vector2 = poly[(i + 1) % n]
		var v0 := prism_point(p0, 0.0, side_mode, depth)
		var v1 := prism_point(p1, 0.0, side_mode, depth)
		var v2 := prism_point(p1, depth, side_mode, depth)
		var v3 := prism_point(p0, depth, side_mode, depth)
		for v in [v0, v1, v2, v0, v2, v3]:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()


func prism_node(parent: Node3D, part_name: String, poly: Array, side_mode: bool, depth: float, at: Vector3, material: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = part_name
	part.mesh = prism(PackedVector2Array(poly), side_mode, depth)
	part.position = at
	part.material_override = material
	parent.add_child(part)
	return part


func make_shell(shell_name: String, spent: bool) -> Node3D:
	var shell := Node3D.new()
	shell.name = shell_name
	var hull_color := Color(0.78, 0.07, 0.05) if not spent else Color(0.42, 0.05, 0.04)
	var hull := mat(hull_color, 0.0, 0.45)
	var crimp := mat(hull_color.darkened(0.3), 0.0, 0.6)
	var cap := mat(Color(0.93, 0.93, 0.9), 0.3, 0.4)
	var rim := mat(Color(0.7, 0.7, 0.68), 0.3, 0.3)
	var primer := mat(Color(0.5, 0.5, 0.5), 0.3, 0.4)
	cyl(shell, "Hull", 0.0092, 0.048, Vector3(0.0, -0.038, 0.0), hull, 1, 14)
	cyl(shell, "Crimp", 0.0075, 0.003, Vector3(0.0, -0.0635, 0.0), crimp, 1, 12)
	cyl(shell, "Cap", 0.0102, 0.014, Vector3(0.0, -0.007, 0.0), cap, 1, 14)
	cyl(shell, "Rim", 0.0113, 0.0022, Vector3(0.0, -0.0011, 0.0), rim, 1, 14)
	cyl(shell, "Primer", 0.0035, 0.0012, Vector3(0.0, 0.0006, 0.0), primer, 1, 8)
	shell.rotation_degrees.x = 90.0
	shell.visible = false
	return shell


func build_model() -> Node3D:
	var root := Node3D.new()
	root.name = "ShotgunModel"

	var blued := mat(Color(0.17, 0.18, 0.22), 0.35, 0.4)
	var steel := mat(Color(0.52, 0.54, 0.58), 0.35, 0.35)
	var plate := mat(Color(0.66, 0.68, 0.72), 0.35, 0.3)
	var brass := mat(Color(0.85, 0.65, 0.22), 0.4, 0.35)
	var wood := mat(Color(0.42, 0.24, 0.1), 0.0, 0.5, true)
	var wood_dark := mat(Color(0.30, 0.16, 0.07), 0.0, 0.55, true)
	var rubber := mat(Color(0.08, 0.08, 0.08), 0.0, 0.9)
	var black := mat(Color(0.0, 0.0, 0.0), 0.0, 1.0)
	var bead := mat(Color(0.95, 0.95, 0.88), 0.0, 0.4)

	var receiver := Node3D.new()
	receiver.name = "Receiver"
	root.add_child(receiver)
	box(receiver, "Body", Vector3(0.058, 0.044, 0.09), Vector3(0.0, 0.028, 0.075), steel)
	box(receiver, "ActionBar", Vector3(0.050, 0.022, 0.075), Vector3(0.0, 0.011, -0.0075), steel)
	box(receiver, "SidePlates", Vector3(0.0605, 0.034, 0.07), Vector3(0.0, 0.027, 0.085), plate)
	box(receiver, "TopStrap", Vector3(0.0615, 0.003, 0.07), Vector3(0.0, 0.0505, 0.085), steel)
	cyl(receiver, "HingePin", 0.0055, 0.062, HINGE, brass, 0)
	box(receiver, "TopLever", Vector3(0.006, 0.003, 0.034), Vector3(0.0, 0.0535, 0.105), brass)
	box(receiver, "Safety", Vector3(0.008, 0.003, 0.012), Vector3(0.0, 0.0535, 0.128), steel)
	for side in [-1.0, 1.0]:
		var sx: float = float(side) * 0.0312
		cyl(receiver, "Screw", 0.0045, 0.002, Vector3(sx, 0.027, 0.065), brass, 0, 12)
		cyl(receiver, "Screw", 0.0045, 0.002, Vector3(sx, 0.027, 0.105), brass, 0, 12)
	box(receiver, "GuardBottom", Vector3(0.006, 0.004, 0.062), Vector3(0.0, -0.016, 0.082), steel)
	box(receiver, "GuardFront", Vector3(0.006, 0.026, 0.004), Vector3(0.0, -0.002, 0.051), steel)
	box(receiver, "GuardRear", Vector3(0.006, 0.026, 0.004), Vector3(0.0, -0.002, 0.113), steel)
	box(receiver, "Trigger1", Vector3(0.004, 0.018, 0.006), Vector3(0.0, -0.001, 0.070), brass)
	box(receiver, "Trigger2", Vector3(0.004, 0.018, 0.006), Vector3(0.0, -0.001, 0.090), brass)

	var stock := Node3D.new()
	stock.name = "Stock"
	root.add_child(stock)
	var stock_profile: Array = [
		Vector2(0.12, 0.064), Vector2(0.19, 0.050), Vector2(0.27, 0.030),
		Vector2(0.357, 0.012), Vector2(0.340, -0.088), Vector2(0.27, -0.066),
		Vector2(0.20, -0.030), Vector2(0.165, -0.020), Vector2(0.12, 0.004),
	]
	prism_node(stock, "StockWood", stock_profile, true, 0.040, Vector3.ZERO, wood)
	box(stock, "WristBand", Vector3(0.0415, 0.018, 0.05), Vector3(0.0, 0.032, 0.165), wood_dark)
	box(stock, "ButtPad", Vector3(0.042, 0.108, 0.010), Vector3(0.0, -0.038, 0.3485), rubber, 9.6)

	var barrels := Node3D.new()
	barrels.name = "Barrels"
	barrels.position = HINGE
	root.add_child(barrels)
	for side in [-1.0, 1.0]:
		var bx: float = float(side) * 0.0126
		cyl(barrels, "Tube", 0.0125, 0.46, Vector3(bx, 0.0205, -0.165), blued, 2, 20)
		cyl(barrels, "Choke", 0.0136, 0.014, Vector3(bx, 0.0205, -0.388), blued, 2, 20)
		cyl(barrels, "MuzzleBore", 0.0104, 0.0016, Vector3(bx, 0.0205, -0.3962), black, 2, 16)
		cyl(barrels, "BreechBore", 0.0108, 0.0016, Vector3(bx, 0.0205, 0.0662), black, 2, 16)
	box(barrels, "BreechBlock", Vector3(0.054, 0.030, 0.06), Vector3(0.0, 0.0205, 0.035), blued)
	box(barrels, "Rib", Vector3(0.011, 0.0035, 0.43), Vector3(0.0, 0.0345, -0.15), steel)
	box(barrels, "Bead", Vector3(0.005, 0.006, 0.005), Vector3(0.0, 0.0395, -0.37), bead)
	var forend_section: Array = [
		Vector2(-0.022, 0.012), Vector2(-0.023, 0.000), Vector2(-0.017, -0.012),
		Vector2(-0.008, -0.017), Vector2(0.008, -0.017), Vector2(0.017, -0.012),
		Vector2(0.023, 0.000), Vector2(0.022, 0.012),
	]
	prism_node(barrels, "Forend", forend_section, false, 0.17, Vector3(0.0, 0.0, -0.05), wood_dark)
	box(barrels, "ForendCap", Vector3(0.040, 0.020, 0.012), Vector3(0.0, -0.002, -0.226), steel)
	barrels.add_child(make_shell("FreshShell0", false))
	barrels.add_child(make_shell("FreshShell1", false))

	root.add_child(make_shell("SpentShell0", true))
	root.add_child(make_shell("SpentShell1", true))

	var muzzle := Marker3D.new()
	muzzle.name = "Muzzle"
	muzzle.position = Vector3(0.0, 0.0365, -0.43)
	root.add_child(muzzle)
	return root
