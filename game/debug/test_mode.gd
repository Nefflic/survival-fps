extends Node

const SPAWN_DISTANCE: float = 8.0
const SPAWN_SPREAD: float = 2.0
const SPAWN_ROW: int = 5
const EnemyScript = preload("res://entities/zombie/enemy.gd")

var player: CharacterBody3D
var combat: Node
var status: Label
var panel: PanelContainer
var count_label: Label
var checks: Dictionary = {}
var hitboxes_on: bool = true
var saved_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_CAPTURED


func _ready() -> void:
	var root := get_parent()
	for child in root.get_children():
		if child is CharacterBody3D:
			player = child as CharacterBody3D
			break
	combat = root.get_node_or_null("Combat")
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	status = Label.new()
	status.position = Vector2(20.0, 640.0)
	status.add_theme_font_size_override("font_size", 16)
	status.modulate = Color(1.0, 0.9, 0.4, 0.9)
	layer.add_child(status)
	build_panel(layer)


func build_panel(layer: CanvasLayer) -> void:
	panel = PanelContainer.new()
	panel.position = Vector2(20.0, 140.0)
	panel.custom_minimum_size = Vector2(340.0, 0.0)
	panel.visible = false
	layer.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	var title := Label.new()
	title.text = "ТЕСТОВАЯ ПАНЕЛЬ  (T - закрыть)"
	box.add_child(title)
	count_label = Label.new()
	box.add_child(count_label)
	add_toggle(box, "fly", "Полёт (Пробел вверх, Ctrl вниз, Shift быстрее)", func(on: bool) -> void: set_fly(on))
	add_toggle(box, "god", "Бессмертие", func(on: bool) -> void: EnemyScript.god_mode = on)
	add_toggle(box, "lod", "LOD зомби", func(on: bool) -> void: EnemyScript.lod_enabled = on)
	add_toggle(box, "sep", "Разделение зомби", func(on: bool) -> void: EnemyScript.separation_enabled = on)
	add_toggle(box, "tick", "Тики по дистанции", func(on: bool) -> void: EnemyScript.tick_lod_enabled = on)
	add_toggle(box, "hit", "Хитбоксы зомби (выкл - пули не попадают)", func(on: bool) -> void: set_hitboxes(on))
	box.add_child(HSeparator.new())
	add_action(box, "Зомби перед собой x1", func() -> void: spawn_in_front(1))
	add_action(box, "Зомби перед собой x5", func() -> void: spawn_in_front(SPAWN_ROW))
	add_action(box, "Волна 1", func() -> void: launch(1))
	add_action(box, "Волна 2", func() -> void: launch(2))
	add_action(box, "Волна 3", func() -> void: launch(3))
	add_action(box, "Убрать всех", clear_enemies)


func add_toggle(box: Container, id: String, text: String, setter: Callable) -> void:
	var check := CheckButton.new()
	check.text = text
	check.focus_mode = Control.FOCUS_NONE
	check.toggled.connect(setter)
	box.add_child(check)
	checks[id] = check


func add_action(box: Container, text: String, action: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	box.add_child(button)


func set_check(id: String, on: bool) -> void:
	var check: CheckButton = checks.get(id)
	if check != null:
		check.set_pressed_no_signal(on)


func sync_checks() -> void:
	set_check("fly", player != null and bool(player.get("fly_mode")))
	set_check("god", EnemyScript.god_mode)
	set_check("lod", EnemyScript.lod_enabled)
	set_check("sep", EnemyScript.separation_enabled)
	set_check("tick", EnemyScript.tick_lod_enabled)
	set_check("hit", hitboxes_on)


func set_fly(on: bool) -> void:
	if player == null:
		return
	if bool(player.get("fly_mode")) != on:
		player.call("toggle_fly")


func set_hitboxes(on: bool) -> void:
	hitboxes_on = on
	for z in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(z) and z.has_method("apply_hitboxes"):
			z.call("apply_hitboxes", on)


func launch(wave: int) -> void:
	if combat != null:
		combat.call("launch_signal", wave)


func toggle_panel() -> void:
	if panel.visible:
		panel.visible = false
		Input.mouse_mode = saved_mouse_mode
		return
	saved_mouse_mode = Input.mouse_mode
	sync_checks()
	panel.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(_delta: float) -> void:
	status.text = "ТЕСТ | T - панель | зомби: %d" % alive_count()
	if panel.visible:
		count_label.text = "Зомби: %d" % alive_count()


func alive_count() -> int:
	if combat == null:
		return 0
	var count: int = 0
	for e in combat.get("enemies"):
		if is_instance_valid(e):
			count += 1
	return count


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.physical_keycode != KEY_T or player == null:
		return
	if not panel.visible and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	toggle_panel()
	get_viewport().set_input_as_handled()


func spawn_in_front(count: int) -> void:
	if player == null or combat == null:
		return
	var forward: Vector3 = -player.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var origin: Vector3 = player.global_position + Vector3(0.0, 1.0, 0.0)
	var dist: float = SPAWN_DISTANCE
	var query := PhysicsRayQueryParameters3D.create(origin, origin + forward * dist)
	query.exclude = [player.get_rid()]
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		dist = maxf(1.5, origin.distance_to(hit["position"]) - 1.0)
	var side: Vector3 = forward.cross(Vector3.UP)
	for i in range(count):
		var offset: float = (float(i) - float(count - 1) * 0.5) * SPAWN_SPREAD
		var at: Vector3 = player.global_position + forward * dist + side * offset
		at.y = 0.1
		var enemy = combat.call("spawn_enemy", at)
		if enemy != null and enemy.has_method("hear_noise"):
			enemy.hear_noise(player.global_position)


func clear_enemies() -> void:
	if combat == null:
		return
	var list: Array = combat.get("enemies")
	for e in list:
		if is_instance_valid(e):
			e.queue_free()
	list.clear()
