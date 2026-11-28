extends CanvasLayer

enum State { MAIN, PLAYING, PAUSED }

var state: State = State.MAIN
var backdrop: ColorRect
var title: Label
var resume_button: Button
var restart_button: Button
var menu_button: Button
var bob_label: Label
var bob_slider: HSlider


func _ready() -> void:
    layer = 30
    process_mode = Node.PROCESS_MODE_ALWAYS
    build_ui()

    if Engine.has_meta("skip_menu"):
        Engine.remove_meta("skip_menu")
        enter_playing()
    else:
        show_main()


func build_ui() -> void:
    backdrop = ColorRect.new()
    backdrop.color = Color(0.02, 0.03, 0.05, 0.9)
    backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
    add_child(backdrop)
    backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    var center := CenterContainer.new()
    backdrop.add_child(center)
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

    var column := VBoxContainer.new()
    column.custom_minimum_size = Vector2(420.0, 0.0)
    column.add_theme_constant_override("separation", 14)
    center.add_child(column)

    title = Label.new()
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 46)
    column.add_child(title)

    resume_button = make_button(column, on_resume)
    restart_button = make_button(column, on_restart)
    restart_button.text = "Начать заново"
    menu_button = make_button(column, on_main_menu)
    menu_button.text = "Главное меню"
    var quit_button := make_button(column, on_quit)
    quit_button.text = "Выход"

    bob_label = Label.new()
    bob_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    bob_label.add_theme_font_size_override("font_size", 18)
    column.add_child(bob_label)

    bob_slider = HSlider.new()
    bob_slider.min_value = 0.0
    bob_slider.max_value = 1.5
    bob_slider.step = 0.05
    bob_slider.focus_mode = Control.FOCUS_NONE
    bob_slider.custom_minimum_size = Vector2(420.0, 24.0)
    bob_slider.value = float(Engine.get_meta("bob_factor", 1.0))
    bob_slider.value_changed.connect(on_bob_changed)
    column.add_child(bob_slider)
    on_bob_changed(bob_slider.value)


func make_button(parent: Control, callback: Callable) -> Button:
    var button := Button.new()
    button.custom_minimum_size = Vector2(420.0, 56.0)
    button.add_theme_font_size_override("font_size", 22)
    button.focus_mode = Control.FOCUS_NONE
    button.pressed.connect(callback)
    parent.add_child(button)
    return button


func show_main() -> void:
    state = State.MAIN
    title.text = "ЗОМБИ-ШУТЕР"
    resume_button.text = "Играть"
    restart_button.visible = false
    menu_button.visible = false
    open_menu()


func show_pause() -> void:
    state = State.PAUSED
    title.text = "ПАУЗА"
    resume_button.text = "Продолжить"
    restart_button.visible = true
    menu_button.visible = true
    open_menu()


func open_menu() -> void:
    backdrop.show()
    get_tree().paused = true
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func enter_playing() -> void:
    state = State.PLAYING
    backdrop.hide()
    get_tree().paused = false
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func on_resume() -> void:
    enter_playing()


func on_restart() -> void:
    Engine.set_meta("skip_menu", true)
    get_tree().paused = false
    get_tree().reload_current_scene()


func on_main_menu() -> void:
    get_tree().paused = false
    get_tree().reload_current_scene()


func on_quit() -> void:
    get_tree().quit()


func on_bob_changed(value: float) -> void:
    Engine.set_meta("bob_factor", value)
    bob_label.text = "Качание камеры: %d%%" % int(round(value * 100.0))


func _unhandled_input(event: InputEvent) -> void:
    if not (event is InputEventKey):
        return
    if not event.pressed or event.echo:
        return
    if event.physical_keycode != KEY_ESCAPE:
        return

    if state == State.PAUSED:
        enter_playing()
        get_viewport().set_input_as_handled()
    elif state == State.PLAYING:
        if get_tree().paused:
            return
        var combat := get_parent().get_node_or_null("Combat")
        if combat != null and bool(combat.get("dead")):
            return
        show_pause()
        get_viewport().set_input_as_handled()
