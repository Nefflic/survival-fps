extends Node3D

var forced_seed: int = 0

const PlayerScript = preload("res://entities/player/player.gd")
const MapGenerator = preload("res://world/generator/map_generator.gd")
const GridGenerator = preload("res://world/generator/grid_generator.gd")

# Каждый элемент описывает участок, а не отдельную клетку.
# bounds: минимальные X/Z и максимальные X/Z.
var layout: Array[Dictionary] = [
	{
		"id": "shop",
		"role": "start",
		"bounds": Vector4i(-4, -3, 4, 5)
	},
	{
		"id": "left_entrance",
		"role": "connector",
		"bounds": Vector4i(-16, -2, -4, 2)
	},
	{
		"id": "right_entrance",
		"role": "connector",
		"bounds": Vector4i(4, -2, 16, 2)
	},
	{
		"id": "central_entrance",
		"role": "connector",
		"bounds": Vector4i(-2, -14, 2, -3)
	},
	{
		"id": "left_street",
		"role": "route",
		"bounds": Vector4i(-19, -38, -13, 2)
	},
	{
		"id": "right_street",
		"role": "route",
		"bounds": Vector4i(13, -38, 19, 2)
	},
	{
		"id": "square",
		"role": "hub",
		"bounds": Vector4i(-8, -26, 8, -14)
	},
	{
		"id": "left_square_link",
		"role": "connector",
		"bounds": Vector4i(-16, -22, -8, -18)
	},
	{
		"id": "right_square_link",
		"role": "connector",
		"bounds": Vector4i(8, -22, 16, -18)
	},
	{
		"id": "far_central_link",
		"role": "connector",
		"bounds": Vector4i(-2, -38, 2, -26)
	},
	{
		"id": "far_street",
		"role": "route",
		"bounds": Vector4i(-19, -41, 19, -35)
	},
	{
		"id": "left_yard",
		"role": "yard",
		"bounds": Vector4i(-22, -16, -12, -8)
	},
	{
		"id": "right_yard",
		"role": "yard",
		"bounds": Vector4i(12, -30, 23, -20)
	}
]

var floor_cells: Dictionary = {}
var start_gates: Array[StaticBody3D] = []
var points_of_interest: Array = []
var gate_specs: Array = []
var map_debug_nodes: Array[Node3D] = []
var generator: RefCounted
var map_root: Node3D
var marker_nodes: Array[Node] = []
var hint_label: Label
var spawn_groups: Array = [
	[
		Vector3(-16, 0.1, -7),
		Vector3(16, 0.1, -7),
		Vector3(0, 0.1, -10)
	],
	[
		Vector3(-17, 0.1, -21),
		Vector3(17, 0.1, -23),
		Vector3(0, 0.1, -23)
	],
	[
		Vector3(-16, 0.1, -36),
		Vector3(16, 0.1, -36),
		Vector3(0, 0.1, -38)
	]
]


func _ready() -> void:
	if OS.get_cmdline_user_args().has("--test") and not Engine.has_meta("test_mode"):
		Engine.set_meta("test_mode", true)
		Engine.set_meta("skip_menu", true)
	var req_seed: int = int(Engine.get_meta("map_seed", 0))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed=") and (not Engine.has_meta("cmd_seed_used") or OS.get_cmdline_user_args().has("--keep-seed")):
			req_seed = a.substr(7).to_int()
	Engine.set_meta("cmd_seed_used", true)
	forced_seed = req_seed
	build_map(req_seed)
	var minimap := CanvasLayer.new()
	minimap.name = "Minimap"
	minimap.set_script(preload("res://game/ui/minimap.gd"))
	minimap.set("generator", generator)
	add_child(minimap)
	setup_lighting()
	create_player()
	create_hud()
	var perf := CanvasLayer.new()
	perf.name = "PerfHud"
	perf.set_script(preload("res://game/ui/perf_hud.gd"))
	add_child(perf)

	var combat := Node.new()
	combat.name = "Combat"
	combat.set_script(preload("res://game/combat/combat.gd"))
	add_child(combat)

	if bool(Engine.get_meta("test_mode", false)):
		var test_node := Node.new()
		test_node.name = "TestMode"
		test_node.set_script(preload("res://game/debug/test_mode.gd"))
		add_child(test_node)

	var game_menu := CanvasLayer.new()
	game_menu.name = "GameMenu"
	game_menu.set_script(preload("res://game/ui/menu.gd"))
	add_child(game_menu)

	print("Загружен тестовый городской квартал.")


func build_map(requested_seed: int) -> void:
	if is_instance_valid(map_root):
		map_root.queue_free()
	for node in marker_nodes:
		if is_instance_valid(node):
			node.queue_free()
	marker_nodes.clear()
	map_debug_nodes.clear()
	map_root = Node3D.new()
	map_root.name = "MapRoot"
	add_child(map_root)
	generator = GridGenerator.new()
	generator.generate(map_root, requested_seed)
	layout.clear()
	spawn_groups = generator.spawn_groups
	points_of_interest = generator.points_of_interest
	gate_specs = generator.gate_specs
	reset_start_gates()
	build_map_markers()
	generator.save_ascii("user://last_map.txt")


func regenerate_map() -> void:
	build_map(forced_seed)
	var minimap_node := get_node_or_null("Minimap")
	if minimap_node != null:
		minimap_node.set("generator", generator)
		minimap_node.set("explored", {})
		minimap_node.set("current_cell", Vector2i(-99, -99))


func build_layout() -> void:
	floor_cells.clear()
	var min_x := 1000000
	var max_x := -1000000
	var min_z := 1000000
	var max_z := -1000000
	for module in layout:
		var bounds: Vector4i = module["bounds"]
		min_x = mini(min_x, bounds.x)
		max_x = maxi(max_x, bounds.z)
		min_z = mini(min_z, bounds.y)
		max_z = maxi(max_z, bounds.w)
		for x in range(bounds.x, bounds.z):
			for z in range(bounds.y, bounds.w):
				floor_cells[Vector2i(x, z)] = true

	for z in range(min_z, max_z):
		var x := min_x
		while x < max_x:
			if not floor_cells.has(Vector2i(x, z)):
				x += 1
				continue
			var first_x := x
			while x < max_x and floor_cells.has(Vector2i(x, z)):
				x += 1
			make_box(
				Vector3((float(first_x) + float(x)) * 0.5, -0.25, float(z) + 0.5),
				Vector3(float(x - first_x), 0.5, 1.0),
				Color(0.32, 0.34, 0.36)
			)

	var wall_color := Color(0.46, 0.43, 0.39)
	for direction in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var runs := {}
		for key in floor_cells:
			var cell: Vector2i = key
			if floor_cells.has(cell + direction):
				continue
			var line_index: int = cell.x if direction.x != 0 else cell.y
			var along: int = cell.y if direction.x != 0 else cell.x
			if not runs.has(line_index):
				runs[line_index] = []
			runs[line_index].append(along)

		for line_key in runs:
			var values: Array = runs[line_key]
			values.sort()
			var start: int = values[0]
			var previous: int = values[0]
			values.append(1000000)
			for i in range(1, values.size()):
				var value: int = values[i]
				if value == previous + 1:
					previous = value
					continue
				var length: int = previous - start + 1
				var center: float = (float(start) + float(previous) + 1.0) * 0.5
				var at: Vector3
				var size: Vector3
				if direction.x != 0:
					at = Vector3(float(line_key) + 0.5 + float(direction.x) * 0.5, 2.25, center)
					size = Vector3(0.2, 4.5, float(length))
				else:
					at = Vector3(center, 2.25, float(line_key) + 0.5 + float(direction.y) * 0.5)
					size = Vector3(float(length), 4.5, 0.2)
				make_box(at, size, wall_color)
				start = value
				previous = value


func build_shop() -> void:
	# Открытые стыки магазина с улицами перекрыты воротами.
	add_start_gate(Vector3(-4, 1.6, 0), Vector3(0.3, 3.2, 4.0))
	add_start_gate(Vector3(4, 1.6, 0), Vector3(0.3, 3.2, 4.0))
	add_start_gate(Vector3(0, 1.6, -3), Vector3(4.0, 3.2, 0.3))

	var wall_color := Color(0.46, 0.43, 0.39)
	make_box(Vector3(-4, 3.6, 0), Vector3(0.3, 0.8, 4.0), wall_color)
	make_box(Vector3(4, 3.6, 0), Vector3(0.3, 0.8, 4.0), wall_color)
	make_box(Vector3(0, 3.6, -3), Vector3(4.0, 0.8, 0.3), wall_color)

	make_box(
		Vector3(0, 4.1, 1),
		Vector3(8.2, 0.2, 8.2),
		Color(0.29, 0.29, 0.31)
	)


func add_start_gate(at: Vector3, size: Vector3) -> void:
	var gate := make_box(at, size, Color(0.65, 0.3, 0.13))
	start_gates.append(gate)


func build_square() -> void:
	var parapet_color := Color(0.56, 0.57, 0.58)

	make_box(
		Vector3(-5.5, 0.35, -20),
		Vector3(0.5, 0.7, 5.0),
		parapet_color
	)
	make_box(
		Vector3(5.5, 0.35, -20),
		Vector3(0.5, 0.7, 5.0),
		parapet_color
	)

	# Ориентир в середине площади.
	make_box(
		Vector3(0, 0.5, -20),
		Vector3(2.5, 1.0, 2.5),
		Color(0.48, 0.5, 0.53)
	)
	make_box(
		Vector3(0, 2.0, -20),
		Vector3(0.65, 2.0, 0.65),
		Color(0.62, 0.61, 0.56)
	)


var cobble_mat: ShaderMaterial


func setup_lighting() -> void:
	add_child(preload("res://game/debug/finger.gd").new())
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, -35, 0)
	sun.light_color = Color(1.0, 0.82, 0.62)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)

	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.10, 0.17, 0.34)
	sky_mat.sky_horizon_color = Color(0.82, 0.56, 0.42)
	sky_mat.ground_horizon_color = Color(0.55, 0.42, 0.36)
	sky_mat.ground_bottom_color = Color(0.12, 0.11, 0.12)
	sky_mat.sky_curve = 0.18
	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.62, 0.5, 0.45)
	env.fog_density = 0.006
	env.ssao_enabled = true
	env.glow_enabled = true

	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)

	cobble_mat = ShaderMaterial.new()
	cobble_mat.shader = load("res://world/materials/cobble.gdshader")
	if not get_tree().node_added.is_connected(on_node_added):
		get_tree().node_added.connect(on_node_added)
	apply_cobble(self)


func on_node_added(node: Node) -> void:
	if node is MeshInstance3D:
		try_cobble(node)


func apply_cobble(node: Node) -> void:
	for child in node.get_children():
		if child is MeshInstance3D:
			try_cobble(child)
		apply_cobble(child)


func try_cobble(mi: MeshInstance3D) -> void:
	var p: Node = mi.get_parent()
	while p != null:
		var nm := String(p.name)
		if nm == "Floor" or nm.begins_with("Floor_"):
			mi.material_override = cobble_mat
			return
		p = p.get_parent()


func create_player() -> void:
	var player := CharacterBody3D.new()
	player.set_script(PlayerScript)
	player.position = Vector3(0, 0.1, 1)
	add_child(player)


func create_hud() -> void:
	var hud := CanvasLayer.new()
	add_child(hud)

	var hint := Label.new()
	hint.text = "WASD — движение\nShift — бег\nПробел — прыжок\nQ / E — наклон\nЛКМ — выстрел, ПКМ — прицел\nR — перезарядка\nF — терминал и переход\nEsc — пауза\nF1 — скрыть подсказки"
	hint.visible = false
	var hint_box := StyleBoxFlat.new()
	hint_box.bg_color = Color(0, 0, 0, 0.6)
	hint_box.set_corner_radius_all(6)
	hint_box.content_margin_left = 12.0
	hint_box.content_margin_right = 12.0
	hint_box.content_margin_top = 8.0
	hint_box.content_margin_bottom = 8.0
	hint.add_theme_stylebox_override("normal", hint_box)
	if not hint.text.contains("K / Л"):
		hint.text += "\nK / Л — статистика"
	if not hint.text.contains("F2"):
		hint.text += "\nF2 — отладка карты"
	if Engine.has_meta("test_mode"):
		hint.text += "\nT — панель теста"
	hint_label = hint
	hint.position = Vector2(20, 20)
	hint.add_theme_font_size_override("font_size", 18)
	hud.add_child(hint)

	var tag := Label.new()
	tag.text = "F1 — управление"
	tag.position = Vector2(20, 20)
	tag.add_theme_font_size_override("font_size", 16)
	tag.modulate = Color(1, 1, 1, 0.7)
	hud.add_child(tag)
	var tag_tween := tag.create_tween()
	tag_tween.tween_interval(6.0)
	tag_tween.tween_property(tag, "modulate:a", 0.0, 1.0)

	var crosshair := Label.new()
	crosshair.add_to_group("crosshair")
	crosshair.text = "+"
	crosshair.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crosshair.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	crosshair.offset_left = -10
	crosshair.offset_top = -15
	crosshair.offset_right = 10
	crosshair.offset_bottom = 15
	crosshair.add_theme_font_size_override("font_size", 24)
	hud.add_child(crosshair)


func make_box(at: Vector3, size: Vector3, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = at
	add_child(body)

	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	visual.mesh = mesh

	var material := StandardMaterial3D.new()
	material.albedo_color = color
	visual.material_override = material
	body.add_child(visual)

	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	return body


func reset_start_gates() -> void:
	start_gates.clear()
	for spec in gate_specs:
		add_start_gate(spec["pos"], spec["size"])


func load_room_model() -> bool:
	var path := "res://world/prefabs/room.tscn"
	if not ResourceLoader.exists(path):
		return false

	var scene := load(path) as PackedScene
	if scene == null:
		return false

	add_child(scene.instantiate())
	return true


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_F9:
		debug_probe()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_F2:
			toggle_map_debug()
		if event.physical_keycode == KEY_F1 and hint_label != null:
			hint_label.visible = not hint_label.visible


func build_map_markers() -> void:
	var colors := {
		"loot": Color(1.0, 0.8, 0.2),
		"terminal": Color(0.2, 0.85, 1.0),
		"cover": Color(0.62, 0.62, 0.68),
	}
	for poi in points_of_interest:
		var marker := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.4, 0.4, 0.4)
		marker.mesh = box
		var material := StandardMaterial3D.new()
		material.albedo_color = colors.get(String(poi["type"]), Color.WHITE)
		marker.material_override = material
		marker.position = Vector3(poi["pos"]) + Vector3(0.0, 0.3, 0.0)
		add_child(marker)
		marker_nodes.append(marker)

	for module in layout:
		if String(module["role"]) != "plaza":
			continue
		var bounds: Vector4i = module["bounds"]
		var center := Vector3(float(bounds.x + bounds.z) * 0.5, 0.0, float(bounds.y + bounds.w) * 0.5)
		make_box(center + Vector3(0.0, 0.5, 0.0), Vector3(2.5, 1.0, 2.5), Color(0.48, 0.5, 0.53))
		make_box(center + Vector3(0.0, 2.0, 0.0), Vector3(0.65, 2.0, 0.65), Color(0.62, 0.61, 0.56))

	for group in spawn_groups:
		for point in group:
			var pillar := MeshInstance3D.new()
			var cylinder := CylinderMesh.new()
			cylinder.top_radius = 0.12
			cylinder.bottom_radius = 0.12
			cylinder.height = 3.0
			pillar.mesh = cylinder
			var pillar_material := StandardMaterial3D.new()
			pillar_material.albedo_color = Color(0.9, 0.1, 0.1)
			pillar_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			pillar.material_override = pillar_material
			pillar.position = Vector3(point) + Vector3(0.0, 1.5, 0.0)
			pillar.visible = false
			add_child(pillar)
			map_debug_nodes.append(pillar)
			marker_nodes.append(pillar)


func toggle_map_debug() -> void:
	for node in map_debug_nodes:
		node.visible = not node.visible


func debug_probe() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var from: Vector3 = cam.global_position
	var to: Vector3 = from - cam.global_transform.basis.z * 30.0
	var q := PhysicsRayQueryParameters3D.create(from, to)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	print("PROBE ---- t=", Time.get_ticks_msec())
	print("PROBE from=", from, " dir=", -cam.global_transform.basis.z)
	if hit.is_empty():
		print("PROBE: коллизии на луче нет")
		return
	var pt: Vector3 = hit["position"]
	print("PROBE collider=", (hit["collider"] as Node).get_path(), " point=", pt, " normal=", hit["normal"])
	probe_meshes(get_tree().root, pt)


func probe_meshes(node: Node, pt: Vector3) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node
		if mi.is_visible_in_tree() and mi.mesh != null:
			var bb: AABB = mi.global_transform * mi.mesh.get_aabb()
			if bb.grow(0.06).has_point(pt):
				print("PROBE MESH ", mi.get_path(), " cls=", mi.mesh.get_class(), " aabb=", bb)
	if node is MultiMeshInstance3D:
		var mm: MultiMeshInstance3D = node
		if mm.is_visible_in_tree() and mm.multimesh != null and mm.multimesh.mesh != null:
			var mab: AABB = mm.multimesh.mesh.get_aabb()
			var found := 0
			for i in range(mm.multimesh.instance_count):
				var xf: Transform3D = mm.global_transform * mm.multimesh.get_instance_transform(i)
				var ib: AABB = xf * mab
				if ib.grow(0.06).has_point(pt):
					found += 1
					if found <= 6:
						var ic: Variant = "-"
						if mm.multimesh.use_colors:
							ic = mm.multimesh.get_instance_color(i)
						print("PROBE MULTI ", mm.get_path(), " #", i, " aabb=", ib, " col=", ic)
	for ch in node.get_children():
		probe_meshes(ch, pt)
