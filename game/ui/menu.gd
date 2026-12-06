extends CanvasLayer

enum State { MAIN, PLAYING, PAUSED }

const SETTINGS_PATH: String = "user://settings.cfg"
const RESOLUTIONS := [
    Vector2i(1280, 720),
    Vector2i(1366, 768),
    Vector2i(1600, 900),
    Vector2i(1920, 1080),
    Vector2i(2560, 1440),
    Vector2i(3840, 2160),
]

var state: State = State.MAIN
var settings_open: bool = false
var setting_mode: int = 0
var setting_resolution: Vector2i = Vector2i.ZERO
var setting_aa: String = "msaa4"

var backdrop: ColorRect
var menu_column: VBoxContainer
var settings_column: VBoxContainer
var title: Label
var resume_button: Button
var restart_button: Button
var menu_button: Button
var test_button: Button
var mode_option: OptionButton
var resolution_option: OptionButton
var aa_option: OptionButton
var bob_label: Label
var bob_slider: HSlider
var resolution_choices: Array[Vector2i] = []
var aa_codes: Array[String] = []
var aa_names: Array[String] = []


func _ready() -> void:
    layer = 30
    process_mode = Node.PROCESS_MODE_ALWAYS
    load_settings()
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

    menu_column = VBoxContainer.new()
    menu_column.custom_minimum_size = Vector2(420.0, 0.0)
    menu_column.add_theme_constant_override("separation", 14)
    center.add_child(menu_column)

    title = Label.new()
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 46)
    menu_column.add_child(title)

    resume_button = make_button(menu_column, on_resume)
    test_button = make_button(menu_column, on_test_mode)
    restart_button = make_button(menu_column, on_restart)
    restart_button.text = "Начать заново"
    menu_button = make_button(menu_column, on_main_menu)
    menu_button.text = "Главное меню"
    var settings_button := make_button(menu_column, open_settings)
    settings_button.text = "Настройки"
    var quit_button := make_button(menu_column, on_quit)
    quit_button.text = "Выход"

    settings_column = VBoxContainer.new()
    settings_column.custom_minimum_size = Vector2(460.0, 0.0)
    settings_column.add_theme_constant_override("separation", 14)
    center.add_child(settings_column)

    var settings_title := Label.new()
    settings_title.text = "НАСТРОЙКИ"
    settings_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    settings_title.add_theme_font_size_override("font_size", 40)
    settings_column.add_child(settings_title)

    build_video_options(settings_column)

    bob_label = Label.new()
    bob_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    bob_label.add_theme_font_size_override("font_size", 18)
    settings_column.add_child(bob_label)

    bob_slider = HSlider.new()
    bob_slider.min_value = 0.0
    bob_slider.max_value = 1.5
    bob_slider.step = 0.05
    bob_slider.focus_mode = Control.FOCUS_NONE
    bob_slider.custom_minimum_size = Vector2(460.0, 24.0)
    bob_slider.value = float(Engine.get_meta("bob_factor", 1.0))
    bob_slider.value_changed.connect(on_bob_changed)
    settings_column.add_child(bob_slider)
    update_bob_label(bob_slider.value)

    var back_button := make_button(settings_column, close_settings)
    back_button.text = "Назад"

    settings_column.hide()


func make_button(parent: Control, callback: Callable) -> Button:
    var button := Button.new()
    button.custom_minimum_size = Vector2(420.0, 56.0)
    button.add_theme_font_size_override("font_size", 22)
    button.focus_mode = Control.FOCUS_NONE
    button.pressed.connect(callback)
    parent.add_child(button)
    return button


func add_option_row(parent: Control, caption: String) -> OptionButton:
    var row := HBoxContainer.new()
    row.custom_minimum_size = Vector2(460.0, 38.0)

    var label := Label.new()
    label.text = caption
    label.custom_minimum_size = Vector2(150.0, 0.0)
    label.add_theme_font_size_override("font_size", 18)
    row.add_child(label)

    var option := OptionButton.new()
    option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    option.focus_mode = Control.FOCUS_NONE
    option.add_theme_font_size_override("font_size", 18)
    row.add_child(option)

    parent.add_child(row)
    return option


func build_video_options(column: Control) -> void:
    mode_option = add_option_row(column, "Режим")
    mode_option.add_item("Окно")
    mode_option.add_item("Полный экран")
    mode_option.select(clampi(setting_mode, 0, 1))
    mode_option.item_selected.connect(on_mode_selected)

    resolution_option = add_option_row(column, "Разрешение")
    var screen := DisplayServer.screen_get_size()
    var current := Vector2i(get_window().size)
    resolution_choices.clear()
    for item in RESOLUTIONS:
        var candidate: Vector2i = item
        if candidate.x <= screen.x and candidate.y <= screen.y:
            resolution_choices.append(candidate)
    var wanted := setting_resolution if setting_resolution != Vector2i.ZERO else current
    if not resolution_choices.has(wanted):
        resolution_choices.append(wanted)
    resolution_choices.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x)
    for choice in resolution_choices:
        resolution_option.add_item("%d × %d" % [choice.x, choice.y])
    resolution_option.select(resolution_choices.find(wanted))
    resolution_option.disabled = setting_mode == 1
    resolution_option.item_selected.connect(on_resolution_selected)

    aa_option = add_option_row(column, "Сглаживание")
    for aa_name in aa_names:
        aa_option.add_item(aa_name)
    aa_option.select(aa_codes.find(setting_aa))
    aa_option.item_selected.connect(on_aa_selected)


func build_aa_list() -> void:
    aa_codes.clear()
    aa_names.clear()
    var entries: Array = [
        ["off", "Выкл"],
        ["msaa2", "MSAA 2× (чёткое)"],
        ["msaa4", "MSAA 4× (чёткое)"],
        ["msaa8", "MSAA 8× (чёткое)"],
        ["ssaa15", "SSAA 1,5× (тяжёлое)"],
        ["ssaa20", "SSAA 2× (очень тяжёлое)"],
    ]
    var method := RenderingServer.get_current_rendering_method()
    if method != "gl_compatibility":
        entries.append(["fxaa", "FXAA (мягкое)"])
    if method == "forward_plus":
        entries.append(["taa", "TAA (мягкое)"])
    for entry in entries:
        aa_codes.append(entry[0])
        aa_names.append(entry[1])


func load_settings() -> void:
    build_aa_list()

    var config := ConfigFile.new()
    if config.load(SETTINGS_PATH) == OK:
        setting_mode = int(config.get_value("video", "mode", 0))
        setting_resolution = Vector2i(config.get_value("video", "resolution", Vector2i.ZERO))
        setting_aa = String(config.get_value("video", "aa", "msaa4"))
        Engine.set_meta("bob_factor", float(config.get_value("game", "bob_factor", 1.0)))

    if not aa_codes.has(setting_aa):
        setting_aa = "msaa4"

    if not Engine.has_meta("video_applied"):
        Engine.set_meta("video_applied", true)
        apply_video()


func save_settings() -> void:
    var config := ConfigFile.new()
    config.set_value("video", "mode", setting_mode)
    config.set_value("video", "resolution", setting_resolution)
    config.set_value("video", "aa", setting_aa)
    config.set_value("game", "bob_factor", float(Engine.get_meta("bob_factor", 1.0)))
    config.save(SETTINGS_PATH)


func apply_video() -> void:
    var window := get_window()
    if setting_mode == 1:
        window.mode = Window.MODE_EXCLUSIVE_FULLSCREEN
    else:
        window.mode = Window.MODE_WINDOWED
        if setting_resolution != Vector2i.ZERO:
            await get_tree().process_frame
            window.size = setting_resolution
            window.move_to_center()
    apply_aa()


func apply_aa() -> void:
    var viewport := get_viewport()
    viewport.msaa_3d = Viewport.MSAA_DISABLED
    viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
    viewport.use_taa = false
    viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
    viewport.scaling_3d_scale = 1.0

    match setting_aa:
        "msaa2":
            viewport.msaa_3d = Viewport.MSAA_2X
        "msaa4":
            viewport.msaa_3d = Viewport.MSAA_4X
        "msaa8":
            viewport.msaa_3d = Viewport.MSAA_8X
        "ssaa15":
            viewport.scaling_3d_scale = 1.5
        "ssaa20":
            viewport.scaling_3d_scale = 2.0
        "fxaa":
            viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
        "taa":
            viewport.use_taa = true


func show_main() -> void:
    state = State.MAIN
    title.text = "ЗОМБИ-ШУТЕР"
    resume_button.text = "Играть"
    restart_button.visible = false
    menu_button.visible = false
    show_menu_page()
    open_menu()


func show_pause() -> void:
    state = State.PAUSED
    title.text = "ПАУЗА"
    resume_button.text = "Продолжить"
    restart_button.visible = true
    menu_button.visible = true
    show_menu_page()
    open_menu()


func show_menu_page() -> void:
    settings_open = false
    refresh_test_button()
    menu_column.show()
    settings_column.hide()


func open_settings() -> void:
    settings_open = true
    menu_column.hide()
    settings_column.show()


func close_settings() -> void:
    show_menu_page()


func open_menu() -> void:
    backdrop.show()
    get_tree().paused = true
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func enter_playing() -> void:
    state = State.PLAYING
    settings_open = false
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
    Engine.set_meta("test_mode", false)
    get_tree().paused = false
    get_tree().reload_current_scene()


func refresh_test_button() -> void:
    if bool(Engine.get_meta("test_mode", false)):
        test_button.text = "Обычная игра (выйти из теста)"
    else:
        test_button.text = "Тестовый режим (разработка)"


func on_test_mode() -> void:
    Engine.set_meta("test_mode", not bool(Engine.get_meta("test_mode", false)))
    Engine.set_meta("skip_menu", true)
    get_tree().paused = false
    get_tree().reload_current_scene()


func on_quit() -> void:
    get_tree().quit()


func on_mode_selected(index: int) -> void:
    setting_mode = index
    resolution_option.disabled = index == 1
    apply_video()
    save_settings()


func on_resolution_selected(index: int) -> void:
    setting_resolution = resolution_choices[index]
    apply_video()
    save_settings()


func on_aa_selected(index: int) -> void:
    setting_aa = aa_codes[index]
    apply_aa()
    save_settings()


func on_bob_changed(value: float) -> void:
    Engine.set_meta("bob_factor", value)
    update_bob_label(value)
    save_settings()


func update_bob_label(value: float) -> void:
    bob_label.text = "Качание камеры: %d%%" % int(round(value * 100.0))


func _unhandled_input(event: InputEvent) -> void:
    var key := event as InputEventKey
    if key == null or not key.pressed or key.echo:
        return
    if key.physical_keycode != KEY_ESCAPE:
        return

    if settings_open:
        close_settings()
        get_viewport().set_input_as_handled()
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
