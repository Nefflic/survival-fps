extends Node

var player: CharacterBody3D
var level: int = 1
var experience: int = 0
var required_experience: int = 30
var regeneration: float = 0.0

var experience_label: Label
var menu: ColorRect
var choices: VBoxContainer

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
	experience_label.position = Vector2(20, 240)
	experience_label.add_theme_font_size_override("font_size", 20)
	hud.add_child(experience_label)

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

	update_label()


func _process(delta: float) -> void:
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

	experience += amount
	update_label()
	check_level()


func check_level() -> void:
	if experience < required_experience:
		return

	experience -= required_experience
	level += 1
	required_experience = int(ceil(float(required_experience) * 1.25))
	update_label()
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
		choices.add_child(button)

	menu.show()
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
				weapon.set("damage", float(weapon.get("damage")) * 1.1)

		"reload":
			if weapon != null:
				weapon.set(
					"reload_duration",
					float(weapon.get("reload_duration")) * 0.9
				)

	menu.hide()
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
	experience_label.text = "Уровень: %d | Опыт: %d / %d" % [
		level, experience, required_experience
	]
