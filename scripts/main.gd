extends Node3D

const PlayerScript = preload("res://scripts/player.gd")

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
	if load_room_model():
		reset_start_gates()
	else:
		build_layout()
		build_shop()
		build_square()
	setup_lighting()
	create_player()
	create_hud()

	var combat := Node.new()
	combat.name = "Combat"
	combat.set_script(preload("res://scripts/combat.gd"))
	add_child(combat)

	var game_menu := CanvasLayer.new()
	game_menu.name = "GameMenu"
	game_menu.set_script(preload("res://scripts/menu.gd"))
	add_child(game_menu)

	print("Загружен тестовый городской квартал.")


func build_layout() -> void:
	for module in layout:
		var bounds: Vector4i = module["bounds"]
		for x in range(bounds.x, bounds.z):
			for z in range(bounds.y, bounds.w):
				floor_cells[Vector2i(x, z)] = true

	# Объединяем клетки в полосы пола без наложений.
	for z in range(-45, 10):
		var x: int = -26
		while x < 27:
			if not floor_cells.has(Vector2i(x, z)):
				x += 1
				continue

			var first_x: int = x
			while x < 27 and floor_cells.has(Vector2i(x, z)):
				x += 1

			make_box(
				Vector3((float(first_x) + float(x)) * 0.5, -0.25, float(z) + 0.5),
				Vector3(float(x - first_x), 0.5, 1.0),
				Color(0.32, 0.34, 0.36)
			)

	# Наружные границы доступного пространства.
	for key in floor_cells:
		var cell: Vector2i = key
		for direction in [
			Vector2i(1, 0), Vector2i(-1, 0),
			Vector2i(0, 1), Vector2i(0, -1)
		]:
			var neighbour: Vector2i = cell + direction
			if floor_cells.has(neighbour):
				continue

			var at := Vector3(
				float(cell.x) + 0.5 + float(direction.x) * 0.5,
				2.25,
				float(cell.y) + 0.5 + float(direction.y) * 0.5
			)
			var size := Vector3(1.0, 4.5, 0.2)
			if direction.x != 0:
				size = Vector3(0.2, 4.5, 1.0)

			make_box(at, size, Color(0.46, 0.43, 0.39))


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


func setup_lighting() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -30, 0)
	sun.light_energy = 1.1
	add_child(sun)

	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.24, 0.34, 0.45)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.8, 0.85, 0.95)
	world.environment.ambient_light_energy = 0.65
	add_child(world)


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
	add_start_gate(Vector3(-4, 1.6, 0), Vector3(0.3, 3.2, 4.0))
	add_start_gate(Vector3(4, 1.6, 0), Vector3(0.3, 3.2, 4.0))
	add_start_gate(Vector3(0, 1.6, -3), Vector3(4.0, 3.2, 0.3))


func load_room_model() -> bool:
	var path := "res://scenes/models/room.tscn"
	if not ResourceLoader.exists(path):
		return false

	var scene := load(path) as PackedScene
	if scene == null:
		return false

	add_child(scene.instantiate())
	return true


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_F1 and hint_label != null:
			hint_label.visible = not hint_label.visible
