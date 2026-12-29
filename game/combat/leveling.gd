extends Node

const HudUtil = preload("res://game/ui/hud_util.gd")

var player: CharacterBody3D
var level: int = 1
var experience: int = 0
var required_experience: int = 30
var regeneration: float = 0.0

var experience_label: Label
var menu: ColorRect
var choices: VBoxContainer
var xp_box: Control
var xp_bar: ProgressBar
var xp_text: Label
var xp_tween: Tween
var menu_center: Control

const UPGRADE_NAMES = {
	"speed": "Скорость: +10% к шагу и бегу",
	"health": "Здоровье: +20 к максимуму и текущему запасу",
	"regen": "Регенерация: +0,5 здоровья в секунду",
	"damage": "Урон оружия: +10%",
	"reload": "Перезарядка: время меньше на 10%"
}


func _ready() -> void:
	player = get_parent().get("player") as CharacterBody3D

	var hud := CanvasLayer.new()
	hud.layer = 10
	add_child(hud)

	experience_label = Label.new()
	HudUtil.place(experience_label, "top_center", 0.0, 12.0, 24, Color(1, 1, 1))
	experience_label.add_theme_font_size_override("font_size", 24)
	hud.add_child(experience_label)
	build_xp_bar(hud)

	menu = ColorRect.new()
	menu.color = Color(0.02, 0.03, 0.05, 0.92)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	menu.mouse_filter = Control.MOUSE_FILTER_STOP
	menu.hide()
	hud.add_child(menu)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.add_child(center)

	choices = VBoxContainer.new()
	choices.custom_minimum_size = Vector2(600, 0)
	choices.add_theme_constant_override("separation", 16)
	center.add_child(choices)
	menu_center = center

	update_label()


func _process(delta: float) -> void:
	update_label()
	if not is_instance_valid(player):
		return

	var health := float(player.get_meta("health", 0.0))
	if health <= 0.0:
		return

	if regeneration > 0.0:
		var maximum := float(player.get_meta("max_health", 100.0))
		player.set_meta("health", minf(maximum, health + regeneration * delta))


func award_experience(amount: int) -> void:
	if float(player.get_meta("health", 0.0)) <= 0.0:
		return

	var xp_before := experience
	experience += amount
	show_xp_gain(amount, xp_before)
	update_label()
	check_level()


func check_level() -> void:
	if experience < required_experience:
		return

	experience -= required_experience
	level += 1
	required_experience = int(ceil(float(required_experience) * 1.25))
	update_label()
	await get_tree().create_timer(0.5, false).timeout
	show_choices()


func show_choices() -> void:
	for child in choices.get_children():
		choices.remove_child(child)
		child.queue_free()

	var heading := Label.new()
	heading.text = "УРОВЕНЬ %d — выбери улучшение" % level
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 26)
	choices.add_child(heading)

	var pool: Array = UPGRADE_NAMES.keys()
	pool.shuffle()

	for index in range(3):
		var kind: String = str(pool[index])
		var button := Button.new()
		button.text = str(UPGRADE_NAMES[kind])
		button.custom_minimum_size = Vector2(600, 65)
		button.add_theme_font_size_override("font_size", 22)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(apply_upgrade.bind(kind))
		button.disabled = true
		choices.add_child(button)

	menu.mouse_filter = Control.MOUSE_FILTER_STOP
	menu.modulate.a = 0.0
	menu_center.position.y = get_viewport().get_visible_rect().size.y
	menu.show()
	var slide_in := create_tween()
	slide_in.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	slide_in.set_parallel(true)
	slide_in.tween_property(menu_center, "position:y", 0.0, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	slide_in.tween_property(menu, "modulate:a", 1.0, 0.25)
	start_unlock_delay()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true


func apply_upgrade(kind: String) -> void:
	var weapon := find_weapon()

	match kind:
		"speed":
			player.set("walk_speed", float(player.get("walk_speed")) * 1.1)
			player.set("run_speed", float(player.get("run_speed")) * 1.1)

		"health":
			var maximum := float(player.get_meta("max_health", 100.0)) + 20.0
			var health := float(player.get_meta("health")) + 20.0
			player.set_meta("max_health", maximum)
			player.set_meta("health", minf(health, maximum))

		"regen":
			regeneration += 0.5

		"damage":
			if weapon != null:
				weapon.set("damage_mult", float(weapon.get("damage_mult")) * 1.1)
				weapon.call("apply_weapon_stats")

		"reload":
			if weapon != null:
				weapon.set("reload_mult", float(weapon.get("reload_mult")) * 0.9)
				weapon.call("apply_weapon_stats")

	hide_menu_animated()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	# Если опыта хватило сразу на несколько уровней,
	# следующий выбор показывается отдельно.
	check_level()


func find_weapon() -> Node:
	var camera := player.get("camera") as Camera3D
	for child in camera.get_children():
		if child.has_method("fire"):
			return child
	return null


func update_label() -> void:
	experience_label.text = "Этап %d  |  Уровень %d" % [
		int(get_parent().get("stage_number")), level
	]


func build_xp_bar(hud: CanvasLayer) -> void:
	xp_box = VBoxContainer.new()
	xp_box.custom_minimum_size = Vector2(320.0, 0.0)
	xp_box.modulate.a = 0.0
	xp_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	HudUtil.place(xp_box, "top_center", 0.0, 92.0)
	hud.add_child(xp_box)

	xp_text = Label.new()
	xp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	xp_text.add_theme_font_size_override("font_size", 18)
	xp_text.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	xp_text.add_theme_constant_override("outline_size", 4)
	xp_box.add_child(xp_text)

	xp_bar = ProgressBar.new()
	xp_bar.show_percentage = false
	xp_bar.custom_minimum_size = Vector2(320.0, 12.0)
	xp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	xp_box.add_child(xp_bar)


func show_xp_gain(amount: int, before: int) -> void:
	var target: int = mini(experience, required_experience)
	xp_text.text = "+%d опыта   %d / %d" % [amount, target, required_experience]
	xp_bar.max_value = float(required_experience)
	xp_bar.value = float(before)
	xp_box.modulate.a = 1.0

	if xp_tween != null and xp_tween.is_valid():
		xp_tween.kill()
	xp_tween = create_tween()
	xp_tween.tween_property(xp_bar, "value", float(target), 0.45) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	xp_tween.tween_interval(1.8)
	xp_tween.tween_property(xp_box, "modulate:a", 0.0, 0.6)


func start_unlock_delay() -> void:
	await get_tree().create_timer(1.0, true).timeout
	for child in choices.get_children():
		if child is Button:
			(child as Button).disabled = false


func hide_menu_animated() -> void:
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in choices.get_children():
		if child is Button:
			(child as Button).disabled = true

	var slide_out := create_tween()
	slide_out.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	slide_out.set_parallel(true)
	slide_out.tween_property(menu_center, "position:y", get_viewport().get_visible_rect().size.y, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	slide_out.tween_property(menu, "modulate:a", 0.0, 0.25)
	slide_out.chain().tween_callback(menu.hide)
