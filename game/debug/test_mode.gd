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
	add_toggle(box, "stats", "Статистика оружия справа", func(on: bool) -> void: set_stats_visible(on))
	box.add_child(HSeparator.new())
	add_action(box, "Зомби перед собой x1", func() -> void: spawn_in_front(1))
	add_action(box, "Зомби перед собой x5", func() -> void: spawn_in_front(SPAWN_ROW))
	add_action(box, "Волна 1", func() -> void: launch(1))
	add_action(box, "Волна 2", func() -> void: launch(2))
	add_action(box, "Волна 3", func() -> void: launch(3))
	add_action(box, "Убрать всех", clear_enemies)
	box.add_child(HSeparator.new())
	add_action(box, "Стрельбище: войти", build_range)
	add_action(box, "Стрельбище: выйти", leave_range)
	add_action(box, "Галерея моделей: войти", enter_gallery)
	add_action(box, "Галерея моделей: выйти", leave_gallery)
	add_action(box, "Мастерская: войти", enter_workshop)
	add_action(box, "Мастерская: выйти", leave_workshop)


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
	set_check("stats", weapon_hud_visible)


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
	update_range(_delta)
	update_weapon_hud()
	update_tuner()
	status.text = "ТЕСТ | зомби: %d" % alive_count()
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


const RANGE_ORIGIN := Vector3(400.0, 0.0, 400.0)
const RANGE_PEN_TARGET: int = 10
const FENCE_LAYER: int = 2
var range_root: Node3D
var range_active: bool = false
var range_timer: float = 0.0
var range_return: Vector3 = Vector3.ZERO


func range_box(at: Vector3, size: Vector3, color: Color, layer: int = 1, solid: bool = true, shown: bool = true) -> void:
	var body := StaticBody3D.new()
	body.position = RANGE_ORIGIN + at
	body.collision_layer = layer
	range_root.add_child(body)
	var mesh_node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_node.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	if color.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh_node.material_override = material
	mesh_node.visible = shown
	body.add_child(mesh_node)
	if solid:
		var shape := BoxShape3D.new()
		shape.size = size
		var collision := CollisionShape3D.new()
		collision.shape = shape
		body.add_child(collision)


func build_range_geometry() -> void:
	var wall := Color(0.38, 0.4, 0.42)
	range_box(Vector3(0.0, -0.25, -36.0), Vector3(30.0, 0.5, 100.0), Color(0.3, 0.32, 0.3))
	range_box(Vector3(-15.25, 2.0, -36.0), Vector3(0.5, 4.0, 100.0), wall)
	range_box(Vector3(15.25, 2.0, -36.0), Vector3(0.5, 4.0, 100.0), wall)
	range_box(Vector3(0.0, 2.0, 14.25), Vector3(30.0, 4.0, 0.5), wall)
	range_box(Vector3(0.0, 2.0, -86.25), Vector3(30.0, 4.0, 0.5), wall)
	range_box(Vector3(0.0, 1.5, -6.0), Vector3(30.0, 3.0, 0.2), Color.WHITE, FENCE_LAYER, true, false)
	for dist in [10, 25, 50, 75]:
		var z: float = 4.0 - float(dist)
		range_box(Vector3(0.0, 0.01, z), Vector3(30.0, 0.02, 0.15), Color(1.0, 0.85, 0.2), 0, false)
		for side in [-1.0, 1.0]:
			var label := Label3D.new()
			label.text = "%d м" % dist
			label.font_size = 64
			label.pixel_size = 0.02
			label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			label.modulate = Color(1.0, 0.85, 0.2)
			label.position = RANGE_ORIGIN + Vector3(side * 13.5, 1.8, z)
			range_root.add_child(label)


func build_range() -> void:
	if player == null or combat == null:
		return
	var fresh: bool = not is_instance_valid(range_root)
	if fresh:
		range_root = Node3D.new()
		range_root.name = "ShootingRange"
		get_parent().add_child(range_root)
		build_range_geometry()
		build_range_lanes()
		build_tuner()
	if not range_active:
		range_return = player.global_position
	range_active = true
	player.global_position = RANGE_ORIGIN + Vector3(0.0, 0.2, 4.0)
	player.velocity = Vector3.ZERO
	player.collision_mask = player.collision_mask | FENCE_LAYER
	if panel.visible:
		toggle_panel()
	if fresh:
		var old: Variant = combat.get("navigation_region")
		if is_instance_valid(old):
			(old as Node).queue_free()
		combat.set("navigation_region", null)
		combat.call_deferred("build_navigation")
		await get_tree().create_timer(2.0).timeout
	fill_pen()


func leave_range() -> void:
	if not range_active or player == null:
		return
	range_active = false
	clear_enemies()
	player.global_position = range_return
	player.velocity = Vector3.ZERO
	player.collision_mask = player.collision_mask & ~FENCE_LAYER
	if panel.visible:
		toggle_panel()


func pen_alive() -> int:
	var count: int = 0
	for e in combat.get("enemies"):
		if is_instance_valid(e) and not e.is_queued_for_deletion() \
				and float(e.get_meta("target_hp", 1.0)) > 0.0 \
				and e.global_position.distance_to(RANGE_ORIGIN) < 130.0:
			count += 1
	return count


func fill_pen() -> void:
	if player == null or combat == null or not range_active:
		return
	var counts: Array = [0, 0, 0, 0, 0]
	for e in combat.get("enemies"):
		if is_instance_valid(e) and not e.is_queued_for_deletion() \
				and float(e.get_meta("target_hp", 1.0)) > 0.0 \
				and e.global_position.distance_to(RANGE_ORIGIN) < 130.0:
			var lane: int = lane_of(e.global_position.x)
			counts[lane] = int(counts[lane]) + 1
	for lane in range(5):
		var missing: int = RANGE_PER_LANE - int(counts[lane])
		for i in range(maxi(0, missing)):
			var z_stop: float = 4.0 - float(RANGE_LANE_DISTANCES[lane])
			var at: Vector3 = RANGE_ORIGIN + Vector3(
				-12.0 + float(lane) * RANGE_LANE_WIDTH + randf_range(-2.0, 2.0),
				0.1,
				maxf(-84.0, z_stop - randf_range(3.0, 8.0)))
			var enemy = combat.call("spawn_enemy", at)
			if enemy != null:
				enemy.collision_mask = enemy.collision_mask | FENCE_LAYER
				var hp0: float = float(enemy.get_meta("target_hp", 0.0))
				if hp0 > 0.0:
					zombie_hp = hp0
				if enemy.has_method("hear_noise"):
					enemy.hear_noise(player.global_position)


func update_range(delta: float) -> void:
	if not range_active:
		return
	range_timer += delta
	if range_timer >= 2.0:
		range_timer = 0.0
		fill_pen()


const RANGE_LANE_DISTANCES := [12.0, 25.0, 40.0, 50.0, 75.0]
const RANGE_LANE_WIDTH: float = 6.0
const RANGE_PER_LANE: int = 2


func lane_of(x: float) -> int:
	return clampi(int(floor((x - RANGE_ORIGIN.x + 15.0) / RANGE_LANE_WIDTH)), 0, 4)


func build_range_lanes() -> void:
	var divider := Color(0.2, 0.22, 0.25)
	for k in range(4):
		var x: float = -9.0 + float(k) * RANGE_LANE_WIDTH
		range_box(Vector3(x, 1.5, -46.0), Vector3(0.12, 3.0, 80.0), divider, FENCE_LAYER)
	for lane in range(5):
		var cx: float = -12.0 + float(lane) * RANGE_LANE_WIDTH
		var z: float = 4.0 - float(RANGE_LANE_DISTANCES[lane])
		range_box(Vector3(cx, 1.5, z), Vector3(5.8, 3.0, 0.1), Color(1.0, 0.2, 0.2, 0.2), FENCE_LAYER)
		var label := Label3D.new()
		label.text = "%d м" % int(RANGE_LANE_DISTANCES[lane])
		label.font_size = 64
		label.pixel_size = 0.02
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.modulate = Color(1.0, 0.3, 0.3)
		label.position = RANGE_ORIGIN + Vector3(cx, 3.4, z)
		range_root.add_child(label)


const Weapons = preload("res://weapons/core/weapons.gd")
var weapon_hud: Label
var zombie_hp: float = 100.0


func update_weapon_hud() -> void:
	if not weapon_hud_visible:
		if weapon_hud != null:
			weapon_hud.visible = false
		return
	if weapon_hud != null:
		weapon_hud.visible = true
	var weapon: Node = get_tree().get_first_node_in_group("weapons")
	if weapon == null:
		return
	if weapon_hud == null:
		weapon_hud = Label.new()
		weapon_hud.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
		weapon_hud.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		weapon_hud.offset_left = -640.0
		weapon_hud.offset_right = -20.0
		weapon_hud.offset_top = -60.0
		weapon_hud.offset_bottom = 60.0
		weapon_hud.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		weapon_hud.add_theme_font_size_override("font_size", 15)
		weapon_hud.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.9))
		weapon_hud.add_theme_constant_override("outline_size", 4)
		status.get_parent().add_child(weapon_hud)
	var s: Dictionary = weapon.get("weapon_stats")
	var dmg: float = float(weapon.get("damage"))
	var pellets: int = int(s.get("pellets", 1))
	var interval: float = float(s.get("interval", 0.2))
	var mag: int = int(s.get("magazine", 1))
	var reload: float = float(weapon.get("reload_duration"))
	var rounds: float = float(mag) if String(s.get("reload_style", "mag")) == "single" else 1.0
	var per_shot: float = dmg * float(pellets)
	var burst: float = per_shot / interval
	var cycle: float = float(mag) * interval + reload * rounds
	var sustained: float = per_shot * float(mag) / cycle
	var shots: int = int(ceil(zombie_hp / per_shot))
	var tiers: Array = s.get("wear_tiers", [0.0])
	var jams: Array = s.get("jam_chances", [0.0])
	var jam_first: float = float(tiers[0]) / maxf(0.01, float(s.get("wear_per_shot", 1.0)))
	var category: String = String(Weapons.CATEGORY_NAMES.get(String(s.get("category", "")), ""))
	var text: String = "%s  [%s, %s]\n" % [String(s.get("name", "")), category, String(s.get("fire_mode", "semi"))]
	text += "Урон %.0f × %d = %.0f | темп %.1f в/с | DPS %.0f (с перезарядкой %.0f)\n" % [dmg, pellets, per_shot, 1.0 / interval, burst, sustained]
	text += "Магазин %d | перезарядка %.2f с | шум %.0f | разброс %.3f / %.3f\n" % [mag, reload, float(s.get("noise", 0.0)), float(s.get("spread_hip", 0.0)), float(s.get("spread_aim", 0.0))]
	text += "Зомби %.0f HP: %d выстр., %.2f с | заедание с %.0f выстрела (%.0f%%)\n" % [zombie_hp, shots, float(shots - 1) * interval, jam_first, float(jams[0]) * 100.0]
	text += "Прокачка: урон ×%.2f, перезарядка ×%.2f" % [float(weapon.get("damage_mult")), float(weapon.get("reload_mult"))]
	weapon_hud.text = text


const PlateScript = preload("res://game/debug/tuning_plate.gd")
const TUNING_PATH := "res://weapons/core/weapon_tuning.json"
const CSV_PATH := "res://docs/weapons_table.csv"
const TUNER_PARAMS := [
	{"key": "damage", "name": "Урон", "step": 1.0, "big": 5.0, "min": 1.0, "max": 500.0, "int": false, "fmt": "%.0f"},
	{"key": "interval", "name": "Интервал, с", "step": 0.005, "big": 0.025, "min": 0.03, "max": 3.0, "int": false, "fmt": "%.3f"},
	{"key": "magazine", "name": "Магазин", "step": 1.0, "big": 5.0, "min": 1.0, "max": 300.0, "int": true, "fmt": "%d"},
	{"key": "reload", "name": "Перезарядка, с", "step": 0.1, "big": 0.5, "min": 0.1, "max": 10.0, "int": false, "fmt": "%.2f"},
	{"key": "pellets", "name": "Дробин", "step": 1.0, "big": 3.0, "min": 1.0, "max": 30.0, "int": true, "fmt": "%d"},
	{"key": "spread_hip", "name": "Разброс бедро", "step": 0.002, "big": 0.01, "min": 0.0, "max": 0.2, "int": false, "fmt": "%.3f"},
	{"key": "spread_aim", "name": "Разброс прицел", "step": 0.0005, "big": 0.002, "min": 0.0, "max": 0.1, "int": false, "fmt": "%.4f"},
	{"key": "noise", "name": "Шум", "step": 1.0, "big": 5.0, "min": 0.0, "max": 150.0, "int": false, "fmt": "%.0f"},
	{"key": "stopping_power", "name": "Останавл. сила", "step": 0.1, "big": 0.5, "min": 0.0, "max": 15.0, "int": false, "fmt": "%.1f"},
	{"key": "falloff_range", "name": "Спад дальности", "step": 1.0, "big": 5.0, "min": 0.0, "max": 200.0, "int": false, "fmt": "%.0f"},
	{"key": "recoil_scale", "name": "Отдача", "step": 0.1, "big": 0.5, "min": 0.0, "max": 8.0, "int": false, "fmt": "%.1f"},
	{"key": "wear_per_shot", "name": "Износ/выстрел", "step": 0.1, "big": 0.5, "min": 0.0, "max": 10.0, "int": false, "fmt": "%.1f"},
]
var tuner_labels: Dictionary = {}
var tuner_title: Label3D
var tuning_defaults: Dictionary = {}
var tuner_last: float = -10.0


func make_plate(at: Vector3, size: Vector2, color: Color, text: String, callback: Callable) -> Label3D:
	var body := StaticBody3D.new()
	body.set_script(PlateScript)
	body.position = RANGE_ORIGIN + at
	body.set("on_hit", callback)
	range_root.add_child(body)
	var mesh_node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(size.x, size.y, 0.1)
	mesh_node.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh_node.material_override = material
	body.add_child(mesh_node)
	var shape := BoxShape3D.new()
	shape.size = Vector3(size.x, size.y, 0.1)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	var label := Label3D.new()
	label.text = text
	label.font_size = 48
	label.pixel_size = 0.006
	label.outline_size = 6
	label.position = Vector3(0.0, 0.0, -0.06)
	label.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	body.add_child(label)
	return label


func build_tuner() -> void:
	tuning_defaults = Weapons.defaults()
	var dark := Color(0.12, 0.14, 0.18)
	var red := Color(0.55, 0.15, 0.15)
	var green := Color(0.15, 0.45, 0.2)
	var blue := Color(0.15, 0.3, 0.55)
	for i in range(TUNER_PARAMS.size()):
		var col: int = floori(float(i) / 6.0)
		var row: int = i % 6
		var cx: float = -8.0 + float(col) * 16.0
		var y: float = 3.3 - float(row) * 0.6
		tuner_labels[i] = make_plate(Vector3(cx, y, 13.9), Vector2(2.8, 0.5), dark, "", Callable())
		make_plate(Vector3(cx - 2.25, y, 13.9), Vector2(0.5, 0.5), red, "--", func() -> void: tune(i, -1.0, true))
		make_plate(Vector3(cx - 1.7, y, 13.9), Vector2(0.5, 0.5), red, "-", func() -> void: tune(i, -1.0, false))
		make_plate(Vector3(cx + 1.7, y, 13.9), Vector2(0.5, 0.5), green, "+", func() -> void: tune(i, 1.0, false))
		make_plate(Vector3(cx + 2.25, y, 13.9), Vector2(0.5, 0.5), green, "++", func() -> void: tune(i, 1.0, true))
	tuner_title = Label3D.new()
	tuner_title.font_size = 64
	tuner_title.pixel_size = 0.008
	tuner_title.outline_size = 8
	tuner_title.position = RANGE_ORIGIN + Vector3(0.0, 3.85, 13.85)
	tuner_title.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	range_root.add_child(tuner_title)
	make_plate(Vector3(-11.0, 3.85, 13.9), Vector2(3.0, 0.5), green, "СОХРАНИТЬ", save_tuning)
	make_plate(Vector3(-6.5, 3.85, 13.9), Vector2(3.4, 0.5), red, "СБРОС СТВОЛА", reset_tuning)
	make_plate(Vector3(6.5, 3.85, 13.9), Vector2(3.4, 0.5), blue, "ЭКСПОРТ CSV", export_csv)


func fmt_param(p: Dictionary, v: float) -> String:
	if bool(p["int"]):
		return "%d" % int(round(v))
	return String(p["fmt"]) % v


func tuner_ready() -> bool:
	var now: float = float(Time.get_ticks_msec()) / 1000.0
	if now - tuner_last < 0.3:
		return false
	tuner_last = now
	return true


func announce(text: String) -> void:
	var weapon: Node = get_tree().get_first_node_in_group("weapons")
	if weapon == null:
		return
	var label: Label = weapon.get("feedback_label")
	if label != null:
		label.text = text
		weapon.set("feedback_remaining", 2.0)


func tune(index: int, direction: float, coarse: bool) -> void:
	if not tuner_ready():
		return
	var weapon: Node = get_tree().get_first_node_in_group("weapons")
	if weapon == null:
		return
	var p: Dictionary = TUNER_PARAMS[index]
	var key: String = String(p["key"])
	var stats: Dictionary = weapon.get("weapon_stats")
	var step: float = float(p["big"]) if coarse else float(p["step"])
	var value: float = float(stats.get(key, 0.0)) + direction * step
	value = clampf(value, float(p["min"]), float(p["max"]))
	value = snappedf(value, float(p["step"]) * 0.5)
	if bool(p["int"]):
		stats[key] = int(round(value))
	else:
		stats[key] = value
	weapon.call("apply_weapon_stats")
	if key == "magazine":
		weapon.set("ammo", int(stats[key]))
	update_tuner()
	call_deferred("announce", "%s: %s" % [String(p["name"]), fmt_param(p, value)])


func reset_tuning() -> void:
	if not tuner_ready():
		return
	var weapon: Node = get_tree().get_first_node_in_group("weapons")
	if weapon == null:
		return
	var id: String = String(weapon.get("weapon_id"))
	var base: Dictionary = tuning_defaults.get(id, {})
	var stats: Dictionary = weapon.get("weapon_stats")
	for p in TUNER_PARAMS:
		var key: String = String(p["key"])
		if base.has(key):
			stats[key] = base[key]
	weapon.call("apply_weapon_stats")
	update_tuner()
	call_deferred("announce", "Параметры ствола сброшены")


func save_tuning() -> void:
	if not tuner_ready():
		return
	var out: Dictionary = {}
	for id in Weapons.DATA.keys():
		var changed: Dictionary = {}
		var base: Dictionary = tuning_defaults.get(id, {})
		for p in TUNER_PARAMS:
			var key: String = String(p["key"])
			if not base.has(key):
				continue
			var now: float = float(Weapons.DATA[id].get(key, 0.0))
			if not is_equal_approx(now, float(base[key])):
				changed[key] = Weapons.DATA[id][key]
		if not changed.is_empty():
			out[id] = changed
	var file := FileAccess.open(TUNING_PATH, FileAccess.WRITE)
	if file == null:
		call_deferred("announce", "Не удалось сохранить файл")
		return
	file.store_string(JSON.stringify(out, "\t"))
	file.close()
	call_deferred("announce", "Сохранено: изменено стволов %d" % out.size())


func csv_num(v: float) -> String:
	return str(snappedf(v, 0.0001))


func export_csv() -> void:
	if not tuner_ready():
		return
	var head: PackedStringArray = PackedStringArray([
		"id", "Категория", "Название", "Режим", "Перезарядка (стиль)", "Урон", "Дробин", "Интервал", "Магазин", "Перезарядка",
		"Шум", "Разброс бедро", "Разброс прицел", "Останавл. сила", "Спад дальности", "Отдача", "Износ/выстрел",
		"Урон за выстрел", "DPS серия", "DPS с перезарядкой", "Выстрелов до убийства"])
	var lines: PackedStringArray = PackedStringArray([";".join(head)])
	for id in Weapons.DATA.keys():
		var s: Dictionary = Weapons.DATA[id]
		var per_shot: float = float(s.get("damage", 0.0)) * float(s.get("pellets", 1))
		var interval: float = maxf(0.001, float(s.get("interval", 0.2)))
		var mag: int = int(s.get("magazine", 1))
		var rounds: float = float(mag) if String(s.get("reload_style", "mag")) == "single" else 1.0
		var cycle: float = float(mag) * interval + float(s.get("reload", 0.0)) * rounds
		var row: Array = [
			str(id), str(s.get("category", "")), str(s.get("name", "")), str(s.get("fire_mode", "")), str(s.get("reload_style", "mag")),
			csv_num(float(s.get("damage", 0.0))), str(int(s.get("pellets", 1))), csv_num(interval), str(mag), csv_num(float(s.get("reload", 0.0))),
			csv_num(float(s.get("noise", 0.0))), csv_num(float(s.get("spread_hip", 0.0))), csv_num(float(s.get("spread_aim", 0.0))),
			csv_num(float(s.get("stopping_power", 0.0))), csv_num(float(s.get("falloff_range", 0.0))), csv_num(float(s.get("recoil_scale", 0.0))),
			csv_num(float(s.get("wear_per_shot", 0.0))), csv_num(per_shot), csv_num(per_shot / interval),
			csv_num(per_shot * float(mag) / maxf(0.001, cycle)), str(int(ceil(zombie_hp / maxf(0.001, per_shot))))]
		lines.append(";".join(PackedStringArray(row)))
	var file := FileAccess.open(CSV_PATH, FileAccess.WRITE)
	if file == null:
		call_deferred("announce", "Не удалось записать CSV")
		return
	file.store_buffer(PackedByteArray([0xEF, 0xBB, 0xBF]))
	file.store_string("\n".join(lines))
	file.close()
	call_deferred("announce", "Таблица записана: docs/weapons_table.csv")


func update_tuner() -> void:
	if tuner_title == null or not is_instance_valid(tuner_title):
		return
	var weapon: Node = get_tree().get_first_node_in_group("weapons")
	if weapon == null:
		return
	var stats: Dictionary = weapon.get("weapon_stats")
	var id: String = String(weapon.get("weapon_id"))
	var base: Dictionary = tuning_defaults.get(id, {})
	tuner_title.text = String(stats.get("name", ""))
	for i in range(TUNER_PARAMS.size()):
		var p: Dictionary = TUNER_PARAMS[i]
		var key: String = String(p["key"])
		var v: float = float(stats.get(key, 0.0))
		var text: String = "%s: %s" % [String(p["name"]), fmt_param(p, v)]
		if base.has(key) and not is_equal_approx(v, float(base[key])):
			text += "  (%s)" % fmt_param(p, float(base[key]))
		var label: Label3D = tuner_labels.get(i) as Label3D
		if label != null:
			label.text = text


const GALLERY_ORIGIN := Vector3(800.0, 0.0, 800.0)
const MODELS_DIR := "res://weapons/models"
var gallery_root: Node3D
var gallery_return: Vector3 = Vector3.ZERO
var in_gallery: bool = false


func model_bounds(model: Node3D) -> AABB:
	var box := AABB()
	var first: bool = true
	var inverse: Transform3D = model.global_transform.affine_inverse()
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		var local: AABB = (inverse * mesh_node.global_transform) * mesh_node.get_aabb()
		if first:
			box = local
			first = false
		else:
			box = box.merge(local)
	return box


func build_gallery() -> void:
	var dir := DirAccess.open(MODELS_DIR)
	if dir == null:
		push_warning("Нет папки " + MODELS_DIR)
		return
	var files: Array = []
	for f in dir.get_files():
		if f.ends_with(".glb"):
			files.append(f)
	files.sort()
	gallery_root = Node3D.new()
	gallery_root.name = "ModelGallery"
	get_parent().add_child(gallery_root)
	var cols: int = 8
	var rows: int = int(ceil(float(files.size()) / float(cols)))
	var floor_size := Vector3(float(cols) * 6.0 + 8.0, 0.5, float(rows) * 3.0 + 16.0)
	var floor_body := StaticBody3D.new()
	floor_body.position = GALLERY_ORIGIN + Vector3(21.0, -0.25, -float(rows - 1) * 1.5)
	gallery_root.add_child(floor_body)
	var floor_mesh := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = floor_size
	floor_mesh.mesh = box_mesh
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color(0.3, 0.32, 0.3)
	floor_mesh.material_override = floor_material
	floor_body.add_child(floor_mesh)
	var shape := BoxShape3D.new()
	shape.size = floor_size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	floor_body.add_child(collision)
	for i in range(files.size()):
		var scene := load(MODELS_DIR + "/" + String(files[i])) as PackedScene
		if scene == null:
			continue
		var model := scene.instantiate() as Node3D
		if model == null:
			continue
		var x: float = float(i % cols) * 6.0
		var z: float = -float(floori(float(i) / float(cols))) * 3.0
		model.position = GALLERY_ORIGIN + Vector3(x, 1.3, z)
		gallery_root.add_child(model)
		var b: AABB = model_bounds(model)
		var label := Label3D.new()
		label.text = "%s\n%.2f x %.2f x %.2f" % [String(files[i]).trim_suffix(".glb"), b.size.x, b.size.y, b.size.z]
		label.font_size = 40
		label.pixel_size = 0.005
		label.outline_size = 6
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.position = GALLERY_ORIGIN + Vector3(x, 0.45, z)
		gallery_root.add_child(label)


func enter_gallery() -> void:
	if player == null:
		return
	if not is_instance_valid(gallery_root):
		build_gallery()
	if not is_instance_valid(gallery_root):
		return
	if not in_gallery:
		gallery_return = player.global_position
	in_gallery = true
	player.global_position = GALLERY_ORIGIN + Vector3(21.0, 0.2, 6.0)
	player.velocity = Vector3.ZERO
	if panel.visible:
		toggle_panel()


func leave_gallery() -> void:
	if not in_gallery or player == null:
		return
	in_gallery = false
	player.global_position = gallery_return
	player.velocity = Vector3.ZERO
	if panel.visible:
		toggle_panel()


const WorkshopModels = preload("res://weapons/core/weapon_models.gd")
const WorkshopBlanks = preload("res://weapons/core/weapon_blanks.gd")
const WS_ORIGIN := Vector3(1200.0, 0.0, 1200.0)
const WS_MODEL_AT := Vector3(0.0, 2.2, -4.0)
var ws_root: Node3D
var ws_holder: Node3D
var ws_id: String = ""
var ws_scale: float = 6.0
var ws_yaw: float = -90.0
var ws_return: Vector3 = Vector3.ZERO
var in_workshop: bool = false
var ws_scale_label: Label3D
var ws_yaw_label: Label3D
var ws_title: Label3D


func ws_box(at: Vector3, size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.position = WS_ORIGIN + at
	ws_root.add_child(body)
	var mesh_node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_node.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh_node.material_override = material
	body.add_child(mesh_node)
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)


func ws_plate(at: Vector3, size: Vector2, color: Color, text: String, callback: Callable) -> Label3D:
	var body := StaticBody3D.new()
	body.set_script(PlateScript)
	body.position = WS_ORIGIN + at
	body.set("on_hit", callback)
	ws_root.add_child(body)
	var mesh_node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(size.x, size.y, 0.1)
	mesh_node.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh_node.material_override = material
	body.add_child(mesh_node)
	var shape := BoxShape3D.new()
	shape.size = Vector3(size.x, size.y, 0.1)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	var label := Label3D.new()
	label.text = text
	label.font_size = 48
	label.pixel_size = 0.006
	label.outline_size = 6
	label.position = Vector3(0.0, 0.0, 0.06)
	body.add_child(label)
	return label


func build_workshop() -> void:
	ws_root = Node3D.new()
	ws_root.name = "Workshop"
	get_parent().add_child(ws_root)
	ws_box(Vector3(0.0, -0.25, 0.0), Vector3(40.0, 0.5, 40.0), Color(0.3, 0.32, 0.3))
	ws_box(Vector3(-8.0, 2.4, -4.3), Vector3(5.0, 3.6, 0.2), Color(0.2, 0.22, 0.25))
	ws_box(Vector3(8.0, 2.4, -4.3), Vector3(5.0, 3.6, 0.2), Color(0.2, 0.22, 0.25))
	var dark := Color(0.12, 0.14, 0.18)
	var red := Color(0.55, 0.15, 0.15)
	var green := Color(0.15, 0.45, 0.2)
	var blue := Color(0.15, 0.3, 0.55)
	ws_plate(Vector3(-8.0, 2.7, -4.15), Vector2(2.4, 2.4), red, "МИШЕНЬ\nвыстрели из\nствола", func() -> void: workshop_spawn_current())
	ws_plate(Vector3(-8.0, 1.1, -4.15), Vector2(2.4, 0.5), dark, "ОЧИСТИТЬ", func() -> void: workshop_clear())
	ws_plate(Vector3(6.2, 3.6, -4.15), Vector2(0.5, 0.5), red, "-", func() -> void: workshop_scale(0.8))
	ws_scale_label = ws_plate(Vector3(8.0, 3.6, -4.15), Vector2(2.4, 0.5), dark, "", Callable())
	ws_plate(Vector3(9.8, 3.6, -4.15), Vector2(0.5, 0.5), green, "+", func() -> void: workshop_scale(1.25))
	ws_plate(Vector3(6.2, 2.8, -4.15), Vector2(0.5, 0.5), blue, "<", func() -> void: workshop_turn(-45.0))
	ws_yaw_label = ws_plate(Vector3(8.0, 2.8, -4.15), Vector2(2.4, 0.5), dark, "", Callable())
	ws_plate(Vector3(9.8, 2.8, -4.15), Vector2(0.5, 0.5), blue, ">", func() -> void: workshop_turn(45.0))
	ws_plate(Vector3(6.7, 2.0, -4.15), Vector2(1.5, 0.5), dark, "БОК", func() -> void: workshop_view(-90.0))
	ws_plate(Vector3(8.3, 2.0, -4.15), Vector2(1.5, 0.5), dark, "ЗАДИ", func() -> void: workshop_view(0.0))
	ws_plate(Vector3(9.9, 2.0, -4.15), Vector2(1.5, 0.5), dark, "ПЕРЕД", func() -> void: workshop_view(180.0))
	ws_title = Label3D.new()
	ws_title.font_size = 64
	ws_title.pixel_size = 0.01
	ws_title.outline_size = 8
	ws_title.position = WS_ORIGIN + Vector3(0.0, 6.0, -4.0)
	ws_root.add_child(ws_title)
	update_ws_labels()


func instance_scene(path: String) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var scene := load(path) as PackedScene
	if scene == null:
		return null
	return scene.instantiate() as Node3D


func drop_holder() -> void:
	if is_instance_valid(ws_holder):
		if ws_holder.get_parent() != null:
			ws_holder.get_parent().remove_child(ws_holder)
		ws_holder.queue_free()
	ws_holder = null


func workshop_spawn(id: String) -> void:
	if not is_instance_valid(ws_root):
		return
	drop_holder()
	ws_id = id
	ws_holder = Node3D.new()
	ws_root.add_child(ws_holder)
	var kind: String = String(Weapons.DATA.get(id, {}).get("model", id))
	var model: Node3D = null
	if kind == "pistol":
		model = instance_scene("res://weapons/pm/pm_model.tscn")
	elif kind == "shotgun":
		model = instance_scene("res://weapons/double_barrel/double_barrel_model.tscn")
	if model != null:
		ws_holder.add_child(model)
	else:
		model = WorkshopModels.build(id, ws_holder)
		if model == null:
			model = WorkshopBlanks.build(id)
			ws_holder.add_child(model)
	workshop_apply()


func workshop_spawn_current() -> void:
	if not tuner_ready():
		return
	var weapon: Node = get_tree().get_first_node_in_group("weapons")
	if weapon != null:
		workshop_spawn(String(weapon.get("weapon_id")))


func workshop_clear() -> void:
	if not tuner_ready():
		return
	drop_holder()
	ws_id = ""
	update_ws_labels()


func workshop_scale(factor: float) -> void:
	if not tuner_ready():
		return
	ws_scale = clampf(ws_scale * factor, 1.0, 30.0)
	workshop_apply()


func workshop_turn(delta_deg: float) -> void:
	if not tuner_ready():
		return
	ws_yaw = wrapf(ws_yaw + delta_deg, -180.0, 180.0)
	workshop_apply()


func workshop_view(yaw_deg: float) -> void:
	if not tuner_ready():
		return
	ws_yaw = yaw_deg
	workshop_apply()


func workshop_apply() -> void:
	if is_instance_valid(ws_holder):
		ws_holder.position = WS_ORIGIN + WS_MODEL_AT
		ws_holder.scale = Vector3.ONE * ws_scale
		ws_holder.rotation_degrees = Vector3(0.0, ws_yaw, 0.0)
		ws_holder.name = "WS_%s_x%s_yaw%d" % [ws_id, ("%.2f" % ws_scale).replace(".", "_"), int(round(ws_yaw))]
	update_ws_labels()


func update_ws_labels() -> void:
	if ws_scale_label != null:
		ws_scale_label.text = "Масштаб x%.2f" % ws_scale
	if ws_yaw_label != null:
		ws_yaw_label.text = "Поворот %d" % int(round(ws_yaw))
	if ws_title != null:
		var data: Dictionary = Weapons.DATA.get(ws_id, {})
		if ws_id != "":
			ws_title.text = "%s (%s)" % [String(data.get("name", "")), ws_id]
		else:
			ws_title.text = "Выстрели в мишень"


func enter_workshop() -> void:
	if player == null:
		return
	if not is_instance_valid(ws_root):
		build_workshop()
	if not in_workshop:
		ws_return = player.global_position
	in_workshop = true
	player.global_position = WS_ORIGIN + Vector3(0.0, 0.2, 10.0)
	player.rotation.y = 0.0
	var cam: Camera3D = player.get("camera")
	if cam != null:
		cam.rotation.x = 0.0
	player.velocity = Vector3.ZERO
	if panel.visible:
		toggle_panel()
	if not is_instance_valid(ws_holder):
		workshop_spawn_current()


func leave_workshop() -> void:
	if not in_workshop or player == null:
		return
	in_workshop = false
	player.global_position = ws_return
	player.velocity = Vector3.ZERO
	if panel.visible:
		toggle_panel()


var weapon_hud_visible: bool = true


func set_stats_visible(on: bool) -> void:
	weapon_hud_visible = on
