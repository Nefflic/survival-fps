extends Node

const SPAWN_DISTANCE: float = 8.0
const SPAWN_SPREAD: float = 2.0
const SPAWN_ROW: int = 5
const EnemyScript = preload("res://entities/zombie/enemy.gd")

var player: CharacterBody3D
var combat: Node
var status: Label


func _ready() -> void:
	var root := get_parent()
	for child in root.get_children():
		if child is CharacterBody3D:
			player = child as CharacterBody3D
			break
	combat = root.get_node_or_null("Combat")
	var layer := CanvasLayer.new()
	add_child(layer)
	status = Label.new()
	status.position = Vector2(20.0, 520.0)
	status.add_theme_font_size_override("font_size", 16)
	status.modulate = Color(1.0, 0.9, 0.4, 0.9)
	layer.add_child(status)


func _process(_delta: float) -> void:
	var flying: bool = player != null and bool(player.get("fly_mode"))
	status.text = "ТЕСТ | полёт: %s | зомби: %d\nF3 полёт (Пробел вверх, Ctrl вниз, Shift быстрее)\nF4 зомби перед собой (Shift — пять)\nF5 / F6 / F7 волны 1 / 2 / 3\nF8 убрать всех | L LOD зомби: %s | J разделение: %s | G бессмертие: %s | T тики: %s" % ["вкл" if flying else "выкл", alive_count(), "вкл" if EnemyScript.lod_enabled else "выкл", "вкл" if EnemyScript.separation_enabled else "выкл", "вкл" if EnemyScript.god_mode else "выкл", "вкл" if EnemyScript.tick_lod_enabled else "выкл"]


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
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or player == null or combat == null:
		return
	var key: int = event.physical_keycode
	if key == KEY_F3:
		player.call("toggle_fly")
	elif key == KEY_F4:
		spawn_in_front(SPAWN_ROW if event.shift_pressed else 1)
	elif key == KEY_F5:
		combat.call("launch_signal", 1)
	elif key == KEY_F6:
		combat.call("launch_signal", 2)
	elif key == KEY_F7:
		combat.call("launch_signal", 3)
	elif key == KEY_F8:
		clear_enemies()
	elif key == KEY_L:
		EnemyScript.lod_enabled = not EnemyScript.lod_enabled
	elif key == KEY_T:
		EnemyScript.tick_lod_enabled = not EnemyScript.tick_lod_enabled
	elif key == KEY_G:
		EnemyScript.god_mode = not EnemyScript.god_mode
	elif key == KEY_J:
		EnemyScript.separation_enabled = not EnemyScript.separation_enabled


func spawn_in_front(count: int) -> void:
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
	var list: Array = combat.get("enemies")
	for e in list:
		if is_instance_valid(e):
			e.queue_free()
	list.clear()
