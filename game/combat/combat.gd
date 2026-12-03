extends Node

const EnemyScript = preload("res://entities/zombie/enemy.gd")
const HudUtil = preload("res://game/ui/hud_util.gd")
const TEST_DURATION: float = 180.0

enum Phase { WAITING, ACTIVE, FINISHED }

var phase: Phase = Phase.WAITING
var remaining: float = TEST_DURATION
var player: CharacterBody3D
var health_label: Label
var message_label: Label
var timer_label: Label
var dead: bool = false
var enemies: Array[CharacterBody3D] = []
var console_position := Vector3(0.0, 0.0, -1.0)
var entrance_gates: Array[StaticBody3D] = []
var navigation_region: NavigationRegion3D
var footstep_timer: float = 0.0
var signal_stage: int = 0
var signal_audio: AudioStreamPlayer
var stage_number: int = 1
var exit_position := Vector3(0.0, 0.0, 3.8)
var exit_marker: Label3D
var survive_time: float = 0.0
var hurt_audio: AudioStreamPlayer
var last_health: float = 100.0


func _ready() -> void:
    var root := get_tree().current_scene

    for child in root.get_children():
        if child is CharacterBody3D:
            player = child as CharacterBody3D
            break

    if player == null:
        push_error("Combat: персонаж не найден.")
        return

    player.set_meta("health", 100.0)
    player.set_meta("max_health", 100.0)
    entrance_gates.assign(root.get("start_gates"))
    setup_signal_audio()
    setup_hurt_audio()
    setup_exit()

    var hud := CanvasLayer.new()
    add_child(hud)

    health_label = make_label(hud, 125, 24)
    message_label = make_label(hud, 165, 22)
    timer_label = make_label(hud, 200, 24)
    HudUtil.place(health_label, "bottom_left", 24.0, 20.0, 30, Color(0.95, 0.15, 0.12))
    HudUtil.place(timer_label, "top_center", 0.0, 52.0, 22, Color(1, 1, 1))
    HudUtil.place(message_label, "bottom_center", 0.0, 110.0, 22, Color(1, 1, 1))

    var console := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = Vector3(0.5, 1.0, 0.4)
    console.mesh = mesh
    console.position = console_position + Vector3(0.0, 0.5, 0.0)

    var material := StandardMaterial3D.new()
    material.albedo_color = Color(0.1, 0.65, 0.9)
    console.material_override = material
    root.add_child(console)

    var leveling := Node.new()
    leveling.name = "Leveling"
    leveling.set_script(preload("res://game/combat/leveling.gd"))
    add_child(leveling)


func make_label(parent: Node, y: float, font_size: int) -> Label:
    var label := Label.new()
    label.position = Vector2(20.0, y)
    label.add_theme_font_size_override("font_size", font_size)
    parent.add_child(label)
    return label


func _process(delta: float) -> void:
    if player == null:
        return

    var health := float(player.get_meta("health"))
    if health < last_health - 0.01:
        hurt_audio.pitch_scale = randf_range(0.92, 1.08)
        hurt_audio.play()
    last_health = health
    health_label.text = "%.0f / %.0f" % [
        health, float(player.get_meta("max_health", 100.0))
    ]
    exit_marker.visible = phase == Phase.FINISHED and health > 0.0

    if health <= 0.0:
        if not dead:
            end_run()
        return

    message_label.modulate.a = 1.0
    message_label.add_theme_font_size_override("font_size", 22)
    message_label.add_theme_color_override("font_color", Color(1, 1, 1))
    match phase:
        Phase.WAITING:
            timer_label.text = "Таймер: %d секунд" % int(TEST_DURATION)
            if near_console():
                message_label.text = "F — запустить таймер"
            else:
                message_label.text = "Подойди к голубому терминалу"

        Phase.ACTIVE:
            remaining = maxf(0.0, remaining - delta)

            if signal_stage == 1 and remaining <= TEST_DURATION * 2.0 / 3.0:
                launch_signal(2)
            if signal_stage == 2 and remaining <= TEST_DURATION / 3.0:
                launch_signal(3)
            timer_label.text = "До окончания: %02d:%02d" % [
                int(ceil(remaining)) / 60,
                int(ceil(remaining)) % 60
            ]
            survive_time += delta
            message_label.text = "Выживай" if survive_time < 2.0 else ""
            var fade := clampf((survive_time - 1.2) / 0.8, 0.0, 1.0)
            message_label.modulate.a = 1.0 - fade
            message_label.add_theme_font_size_override("font_size", 36)
            message_label.add_theme_color_override("font_color", Color(1, 1, 1).lerp(Color(0.75, 0.05, 0.05), fade))
            if remaining <= 0.0:
                finish_phase()

        Phase.FINISHED:
            timer_label.text = "Время вышло"
            if near_exit():
                message_label.text = "F — перейти на следующий этап"
            else:
                message_label.text = "Передышка. Вернись к выходу в магазине"


func _unhandled_input(event: InputEvent) -> void:
    if not (event is InputEventKey):
        return
    if not event.pressed or event.echo:
        return

    if event.physical_keycode == KEY_ENTER:
        if dead:
            Engine.set_meta("skip_menu", true)
            get_tree().reload_current_scene()
            return

    if dead or player == null:
        return
    if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
        return

    if event.physical_keycode == KEY_F:
        if phase == Phase.WAITING and near_console():
            start_phase()
        elif phase == Phase.FINISHED and near_exit():
            enter_next_stage()


func near_console() -> bool:
    var offset := player.global_position - console_position
    offset.y = 0.0
    return offset.length() <= 2.5


func start_phase() -> void:
    for gate in entrance_gates:
        if is_instance_valid(gate):
            gate.queue_free()
    entrance_gates.clear()

    phase = Phase.ACTIVE
    survive_time = 0.0
    remaining = TEST_DURATION
    call_deferred("build_navigation")
    launch_signal(1)


func finish_phase() -> void:
    phase = Phase.FINISHED

    for enemy in enemies:
        if is_instance_valid(enemy):
            enemy.set_physics_process(false)
            enemy.queue_free()
    enemies.clear()


func end_run() -> void:
    dead = true
    player.set_physics_process(false)
    player.set_process_unhandled_input(false)
    player.velocity = Vector3.ZERO

    for child in player.camera.get_children():
        child.set_process_unhandled_input(false)
        child.set_physics_process(false)

    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    timer_label.text = ""
    message_label.text = "КОНЕЦ ЗАБЕГА | Enter — начать заново"
    message_label.add_theme_color_override("font_color", Color(0.75, 0.05, 0.05))
    message_label.modulate.a = 1.0


func build_navigation() -> void:
    # Ждём, чтобы удалённая заглушка прохода исчезла из сцены.
    await get_tree().physics_frame

    var mesh := NavigationMesh.new()
    mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
    mesh.agent_radius = 0.45
    mesh.agent_height = 1.8
    mesh.agent_max_climb = 0.2
    mesh.agent_max_slope = 40.0
    mesh.cell_size = 0.25
    mesh.cell_height = 0.1

    var source := NavigationMeshSourceGeometryData3D.new()
    NavigationServer3D.parse_source_geometry_data(
        mesh, source, get_tree().current_scene
    )
    NavigationServer3D.bake_from_source_geometry_data(mesh, source)

    if mesh.get_polygon_count() == 0:
        push_error("Навигационная сетка пустая.")
        return

    navigation_region = NavigationRegion3D.new()
    navigation_region.navigation_mesh = mesh
    get_tree().current_scene.add_child(navigation_region)

    print("Навигация готова. Полигонов: ", mesh.get_polygon_count())


func emit_noise(at: Vector3, radius: float) -> void:
    if phase != Phase.ACTIVE or dead:
        return

    for enemy in enemies:
        if is_instance_valid(enemy):
            if enemy.global_position.distance_to(at) <= radius:
                enemy.hear_noise(at)


func _physics_process(delta: float) -> void:
    if player == null or dead or phase != Phase.ACTIVE:
        return

    footstep_timer = maxf(0.0, footstep_timer - delta)

    var horizontal_speed := Vector2(
        player.velocity.x, player.velocity.z
    ).length()

    if (
        player.is_on_floor()
        and horizontal_speed > 0.1
        and Input.is_physical_key_pressed(KEY_SHIFT)
        and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
    ):
        if footstep_timer <= 0.0:
            emit_noise(player.global_position, 9.0)
            footstep_timer = 0.4


func launch_signal(stage: int) -> void:
    signal_stage = stage
    var root := get_tree().current_scene
    var groups: Array = root.get("spawn_groups")
    var positions: Array[Vector3] = []
    positions.assign(groups[stage - 1])
    var hearing_radius: float = 12.0

    for at in positions:
        var enemy := CharacterBody3D.new()
        enemy.set_script(EnemyScript)
        enemy.set("player", player)
        enemy.position = at
        root.add_child(enemy)
        enemies.append(enemy)
        hearing_radius = maxf(
            hearing_radius, at.distance_to(console_position) + 2.0
        )

    emit_noise(console_position, hearing_radius)
    signal_audio.pitch_scale = 0.9 + float(stage) * 0.1
    signal_audio.play()
    print("Сигнал: ", stage, " | Новых врагов: ", positions.size())


func setup_signal_audio() -> void:
    var sample_rate: int = 22050
    var duration: float = 0.3
    var count := int(float(sample_rate) * duration)
    var bytes := PackedByteArray()
    bytes.resize(count * 2)

    for i in range(count):
        var t: float = float(i) / float(sample_rate)
        var envelope := minf(1.0, t / 0.015)
        envelope *= minf(1.0, (duration - t) / 0.04)
        var sample := sin(TAU * 660.0 * t) * 0.35 * envelope
        bytes.encode_s16(i * 2, int(sample * 32767.0))

    var stream := AudioStreamWAV.new()
    stream.format = AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate = sample_rate
    stream.stereo = false
    stream.data = bytes

    signal_audio = AudioStreamPlayer.new()
    signal_audio.stream = stream
    signal_audio.volume_db = -14.0
    add_child(signal_audio)


func setup_exit() -> void:
    var root := get_tree().current_scene

    var panel := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = Vector3(1.5, 2.8, 0.15)
    panel.mesh = mesh
    panel.position = Vector3(0.0, 1.4, 4.8)

    var material := StandardMaterial3D.new()
    material.albedo_color = Color(0.22, 0.35, 0.65)
    panel.material_override = material
    root.add_child(panel)

    exit_marker = Label3D.new()
    exit_marker.text = "ВЫХОД"
    exit_marker.position = Vector3(0.0, 2.7, 4.3)
    exit_marker.font_size = 64
    exit_marker.pixel_size = 0.008
    exit_marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    exit_marker.no_depth_test = true
    exit_marker.modulate = Color(0.35, 1.0, 0.55)
    exit_marker.visible = false
    root.add_child(exit_marker)


func near_exit() -> bool:
    var offset := player.global_position - exit_position
    offset.y = 0.0
    return offset.length() <= 1.8


func enter_next_stage() -> void:
    stage_number += 1
    get_tree().call_group("impact_fx", "queue_free")

    # Персонажа не пересоздаём: здоровье и оружие сохраняются.
    player.global_position = Vector3(0.0, 0.1, 1.0)
    player.velocity = Vector3.ZERO

    var root := get_tree().current_scene
    root.call("regenerate_map")
    entrance_gates.assign(root.get("start_gates"))

    # На следующем запуске таймера сетка будет построена заново.
    if is_instance_valid(navigation_region):
        navigation_region.queue_free()
        navigation_region = null

    phase = Phase.WAITING
    remaining = TEST_DURATION
    signal_stage = 0
    footstep_timer = 0.0
    exit_marker.visible = false

    print(
        "Переход на этап ", stage_number,
        " | Сохранённое здоровье: ", player.get_meta("health")
    )


func register_kill() -> void:
    if dead:
        return
    var leveling := get_node_or_null("Leveling")
    if leveling != null:
        leveling.award_experience(10)


func setup_hurt_audio() -> void:
    var sample_rate: int = 22050
    var duration: float = 0.3
    var count := int(float(sample_rate) * duration)
    var bytes := PackedByteArray()
    bytes.resize(count * 2)

    var rng := RandomNumberGenerator.new()
    rng.seed = 321
    var phase: float = 0.0

    for i in range(count):
        var t: float = float(i) / float(sample_rate)
        var pitch: float = 190.0 - 80.0 * (t / duration)
        phase += TAU * pitch / float(sample_rate)

        var voice: float = 0.0
        for harmonic in range(1, 7):
            voice += sin(phase * float(harmonic)) / float(harmonic)

        var envelope: float = minf(1.0, t / 0.01) * exp(-t * 6.0)
        var sample: float = (voice * 0.28 + rng.randf_range(-1.0, 1.0) * 0.04) * envelope
        bytes.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))

    var stream := AudioStreamWAV.new()
    stream.format = AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate = sample_rate
    stream.stereo = false
    stream.data = bytes

    hurt_audio = AudioStreamPlayer.new()
    hurt_audio.stream = stream
    hurt_audio.volume_db = -4.0
    add_child(hurt_audio)
