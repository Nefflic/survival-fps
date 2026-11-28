extends Node3D

@export var damage: float = 25.0
@export var reload_duration: float = 1.5
@export var shot_interval: float = 0.2

var ammo: int = 8
var reload_remaining: float = 0.0
var cooldown: float = 0.0
var shot_requested: bool = false
var aiming: bool = false
var camera: Camera3D
var player: CharacterBody3D
var weapon_mesh: MeshInstance3D
var ammo_label: Label
var feedback_label: Label
var feedback_remaining: float = 0.0
var wall_amount: float = 0.0
var shot_audio: AudioStreamPlayer
var reload_audio: AudioStreamPlayer
var ready_audio: AudioStreamPlayer
var empty_audio: AudioStreamPlayer


func _ready() -> void:
    camera = get_parent() as Camera3D
    player = camera.get_parent() as CharacterBody3D
    setup_audio()

    weapon_mesh = MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = Vector3(0.12, 0.16, 0.32)
    weapon_mesh.mesh = mesh
    var material := StandardMaterial3D.new()
    material.albedo_color = Color(0.15, 0.17, 0.2)
    weapon_mesh.material_override = material
    add_child(weapon_mesh)
    weapon_mesh.position = Vector3(0.28, -0.25, -0.55)
    build_pistol_model()

    var hud := CanvasLayer.new()
    add_child(hud)

    ammo_label = Label.new()
    ammo_label.position = Vector2(20, 55)
    ammo_label.add_theme_font_size_override("font_size", 22)
    hud.add_child(ammo_label)

    feedback_label = Label.new()
    feedback_label.position = Vector2(20, 90)
    feedback_label.add_theme_font_size_override("font_size", 20)
    hud.add_child(feedback_label)



func _unhandled_input(event: InputEvent) -> void:
    if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
        return

    if event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
            shot_requested = true

    if event is InputEventKey and event.pressed and not event.echo:
        if event.physical_keycode == KEY_R:
            if ammo < 8 and reload_remaining <= 0.0:
                reload_remaining = reload_duration
                reload_audio.play()


func _physics_process(delta: float) -> void:
    cooldown = maxf(0.0, cooldown - delta)
    feedback_remaining = maxf(0.0, feedback_remaining - delta)
    if feedback_remaining <= 0.0:
        feedback_label.text = ""

    if reload_remaining > 0.0:
        reload_remaining = maxf(0.0, reload_remaining - delta)
        if reload_remaining <= 0.0:
            ammo = 8
            ready_audio.play()

    aiming = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) \
        and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED

    camera.fov = move_toward(camera.fov, 65.0 if aiming else 85.0, 100.0 * delta)
    var gun_position := Vector3(0.0, -0.16, -0.5) if aiming \
        else Vector3(0.28, -0.25, -0.55)
    update_wall_pose(delta, gun_position)

    if shot_requested and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
        if cooldown <= 0.0 and reload_remaining <= 0.0:
            if ammo > 0:
                fire()
            else:
                empty_audio.play()
                cooldown = shot_interval
                feedback_label.text = "Пусто — нажми R"
                feedback_remaining = 1.0
    shot_requested = false

    if reload_remaining > 0.0:
        ammo_label.text = "ПМ | Перезарядка: %.1f" % reload_remaining
    else:
        ammo_label.text = "ПМ | %d / 8 | Запас: ∞ | R — перезарядка" % ammo


func fire() -> void:
    if wall_amount > 0.6:
        feedback_label.text = "Оружие поднято — отойди от препятствия"
        feedback_remaining = 0.4
        return

    shot_audio.pitch_scale = randf_range(0.96, 1.04)
    shot_audio.play()
    var combat := get_tree().current_scene.get_node_or_null("Combat")
    if combat != null:
        combat.emit_noise(player.global_position, 22.0)
    ammo -= 1
    cooldown = shot_interval

    var spread: float = 0.003 if aiming else 0.018
    var local_direction := Vector3(
        randf_range(-spread, spread),
        randf_range(-spread, spread),
        -1.0
    ).normalized()
    var direction := camera.global_basis * local_direction
    var origin := camera.global_position

    var query := PhysicsRayQueryParameters3D.create(
        origin, origin + direction * 100.0
    )
    query.exclude = [player.get_rid()]
    var hit := get_world_3d().direct_space_state.intersect_ray(query)

    if not hit.is_empty():
        var target := hit["collider"] as Node
        if target != null and target.has_meta("target_hp"):
            var dealt: float = damage
            if target.has_method("register_hit"):
                dealt = damage * float(target.call("register_hit", hit["position"], damage))
            var hp: float = float(target.get_meta("target_hp")) - dealt
            target.set_meta("target_hp", hp)
            feedback_label.text = "Попадание | Осталось HP: %.0f" % maxf(0.0, hp)
            if hp <= 0.0:
                if (
                    target is CharacterBody3D
                    and not target.is_queued_for_deletion()
                    and combat != null
                ):
                    combat.register_kill()
                target.queue_free()
                feedback_label.text = "Мишень уничтожена"
            feedback_remaining = 0.8

    camera.rotation.x = clampf(
        camera.rotation.x + deg_to_rad(0.6 if aiming else 1.2),
        deg_to_rad(-89.0),
        deg_to_rad(89.0)
    )
    weapon_mesh.position.z += 0.06


func make_target(at: Vector3) -> void:
    var target := StaticBody3D.new()
    target.position = at
    target.set_meta("target_hp", 100.0)
    get_tree().current_scene.add_child(target)

    var shape := BoxShape3D.new()
    shape.size = Vector3(0.8, 2.0, 0.5)
    var collider := CollisionShape3D.new()
    collider.shape = shape
    target.add_child(collider)

    var mesh := MeshInstance3D.new()
    var box := BoxMesh.new()
    box.size = shape.size
    mesh.mesh = box
    var material := StandardMaterial3D.new()
    material.albedo_color = Color(0.85, 0.2, 0.12)
    mesh.material_override = material
    target.add_child(mesh)


func update_wall_pose(delta: float, normal_position: Vector3) -> void:
    var closest: float = 0.9
    var basis_world := camera.global_basis
    var space := get_world_3d().direct_space_state

    # Несколько лучей охватывают область перед оружием.
    for local_offset: Vector3 in [
        Vector3.ZERO,
        Vector3(0.2, -0.15, 0.0),
        Vector3(-0.15, -0.15, 0.0),
        Vector3(0.15, 0.15, 0.0)
    ]:
        var origin: Vector3 = camera.global_position + basis_world * local_offset
        var finish: Vector3 = origin - basis_world.z * 0.9
        var query := PhysicsRayQueryParameters3D.create(origin, finish)
        query.exclude = [player.get_rid()]
        query.hit_from_inside = true
        var hit := space.intersect_ray(query)

        if not hit.is_empty():
            var point: Vector3 = hit["position"]
            closest = minf(closest, origin.distance_to(point))

    var target_amount := clampf((0.9 - closest) / 0.55, 0.0, 1.0)
    wall_amount = move_toward(wall_amount, target_amount, delta * 8.0)

    var raised_position := Vector3(0.14, -0.18, -0.14)
    var target_position := normal_position.lerp(raised_position, wall_amount)

    weapon_mesh.position = weapon_mesh.position.lerp(
        target_position, minf(1.0, delta * 18.0)
    )
    weapon_mesh.rotation.x = lerpf(0.0, deg_to_rad(75.0), wall_amount)


func setup_audio() -> void:
    shot_audio = make_audio(make_sound(0), -12.0)
    reload_audio = make_audio(make_sound(1), -15.0)
    ready_audio = make_audio(make_sound(2), -15.0)
    empty_audio = make_audio(make_sound(3), -17.0)


func make_audio(stream: AudioStreamWAV, volume: float) -> AudioStreamPlayer:
    var audio := AudioStreamPlayer.new()
    audio.stream = stream
    audio.volume_db = volume
    add_child(audio)
    return audio


func make_sound(kind: int) -> AudioStreamWAV:
    var sample_rate: int = 22050
    var duration: float = 0.18 if kind == 0 else 0.16
    var count := int(duration * sample_rate)
    var bytes := PackedByteArray()
    bytes.resize(count * 2)

    var rng := RandomNumberGenerator.new()
    rng.seed = 140 + kind

    for i in range(count):
        var t: float = float(i) / float(sample_rate)
        var noise: float = rng.randf_range(-1.0, 1.0)
        var sample: float = 0.0

        match kind:
            0:
                sample = noise * exp(-t * 55.0) * 0.65
                sample += sin(TAU * 105.0 * t) * exp(-t * 30.0) * 0.35
            1:
                sample = noise * exp(-t * 90.0) * 0.55
                if t > 0.07:
                    sample += noise * exp(-(t - 0.07) * 85.0) * 0.45
            2:
                sample = noise * exp(-t * 100.0) * 0.6
                sample += sin(TAU * 1400.0 * t) * exp(-t * 65.0) * 0.3
            3:
                sample = noise * exp(-t * 170.0) * 0.4
                sample += sin(TAU * 1800.0 * t) * exp(-t * 140.0) * 0.2

        # Короткое нарастание смягчает начало сигнала.
        sample *= minf(1.0, t / 0.001)
        var value := int(clampf(sample, -1.0, 1.0) * 32767.0)
        bytes.encode_s16(i * 2, value)

    var stream := AudioStreamWAV.new()
    stream.format = AudioStreamWAV.FORMAT_16_BITS
    stream.mix_rate = sample_rate
    stream.stereo = false
    stream.data = bytes
    return stream


func build_pistol_model() -> void:
    if load_pistol_scene():
        return
    weapon_mesh.mesh = null

    add_gun_part(Vector3(0.05, 0.06, 0.28), Vector3(0.0, 0.04, 0.0), Color(0.18, 0.19, 0.21))
    add_gun_part(Vector3(0.045, 0.035, 0.2), Vector3(0.0, -0.005, 0.03), Color(0.1, 0.1, 0.11))
    add_gun_part(Vector3(0.045, 0.13, 0.06), Vector3(0.0, -0.075, 0.1), Color(0.25, 0.17, 0.1), -12.0)
    add_gun_part(Vector3(0.008, 0.025, 0.06), Vector3(0.0, -0.03, 0.0), Color(0.1, 0.1, 0.11))
    add_gun_part(Vector3(0.01, 0.014, 0.012), Vector3(0.0, 0.077, -0.12), Color(0.9, 0.9, 0.9))
    add_gun_part(Vector3(0.03, 0.014, 0.012), Vector3(0.0, 0.077, 0.12), Color(0.1, 0.1, 0.11))

    var barrel := MeshInstance3D.new()
    var cylinder := CylinderMesh.new()
    cylinder.top_radius = 0.014
    cylinder.bottom_radius = 0.014
    cylinder.height = 0.06
    cylinder.radial_segments = 6
    cylinder.rings = 1
    barrel.mesh = cylinder
    barrel.rotation_degrees.x = 90.0
    barrel.position = Vector3(0.0, 0.04, -0.16)

    var material := StandardMaterial3D.new()
    material.albedo_color = Color(0.08, 0.08, 0.09)
    barrel.material_override = material
    weapon_mesh.add_child(barrel)


func add_gun_part(size: Vector3, at: Vector3, color: Color, tilt_degrees: float = 0.0) -> void:
    var part := MeshInstance3D.new()
    var box := BoxMesh.new()
    box.size = size
    part.mesh = box
    part.position = at
    part.rotation_degrees.x = tilt_degrees

    var material := StandardMaterial3D.new()
    material.albedo_color = color
    part.material_override = material
    weapon_mesh.add_child(part)


func load_pistol_scene() -> bool:
    var path := "res://scenes/models/pistol_model.tscn"
    if not ResourceLoader.exists(path):
        return false

    var scene := load(path) as PackedScene
    if scene == null:
        return false

    weapon_mesh.mesh = null
    weapon_mesh.add_child(scene.instantiate())
    return true
