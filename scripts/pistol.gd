extends Node3D

@export var damage: float = 25.0
@export var reload_duration: float = 1.5
@export var shot_interval: float = 0.2
const HudUtil = preload("res://scripts/hud_util.gd")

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
var slide_node: Node3D
var slide_rest: Vector3 = Vector3.ZERO
var slide_offset: float = 0.0
var slide_time: float = 1.0
var port_marker: Node3D
var casing_scene: PackedScene
var mag_node: Node3D
var mag_rest: Transform3D = Transform3D.IDENTITY
var crosshair_node: Control
var reload_clock: float = 0.0
var reload_offset: Vector3 = Vector3.ZERO
const RELOAD_ROLL_DEGREES: float = -22.0
const RELOAD_YAW_DEGREES: float = 12.0
const AIM_PITCH_DEGREES: float = 0.5
var aim_blend: float = 0.0
const RECOIL_ANGLE_DEGREES: float = 40.0
const RECOIL_HIP_MIN_DEGREES: float = 1.8
const RECOIL_HIP_MAX_DEGREES: float = 3.2
const RECOIL_AIM_MIN_DEGREES: float = 0.5
const RECOIL_AIM_MAX_DEGREES: float = 0.9
const RECOIL_RECOVERY_RATE: float = 5.0
const RECOIL_RECOVERY_SHARE: float = 0.5
var recoil_debt: Vector2 = Vector2.ZERO
var weapon_kick: Vector3 = Vector3.ZERO
var weapon_kick_velocity: Vector3 = Vector3.ZERO
var sprint_blend: float = 0.0
var motion_offset: Vector3 = Vector3.ZERO
var motion_rot: Vector3 = Vector3.ZERO
var muzzle_node: Node3D
var muzzle_light: OmniLight3D
var muzzle_flash: MeshInstance3D
var gas_particles: CPUParticles3D
var flash_tween: Tween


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
	setup_muzzle_effects()

	var hud := CanvasLayer.new()
	add_child(hud)

	ammo_label = Label.new()
	HudUtil.place(ammo_label, "bottom_right", 24.0, 20.0, 20, Color(0.92, 0.92, 0.92))
	ammo_label.add_theme_font_size_override("font_size", 20)
	hud.add_child(ammo_label)

	feedback_label = Label.new()
	HudUtil.place(feedback_label, "bottom_center", 0.0, 6.0, 14, Color(1, 1, 1, 0.75))
	feedback_label.add_theme_font_size_override("font_size", 14)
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
	if bool(player.get("sprinting")):
		aiming = false

	camera.fov = move_toward(camera.fov, 65.0 if aiming else 85.0, 100.0 * delta)
	var gun_position := Vector3(0.0, -0.0593, -0.5) if aiming \
		else Vector3(0.28, -0.25, -0.55)
	update_motion(delta)
	update_wall_pose(delta, gun_position)
	update_slide(delta)
	update_recoil(delta)
	update_reload_pose(delta)

	if shot_requested and sprint_blend > 0.35 and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		feedback_label.text = "На бегу стрелять нельзя"
		feedback_remaining = 0.6
	elif shot_requested and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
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
		ammo_label.text = "Перезарядка %.1f" % reload_remaining
	else:
		ammo_label.text = "%d/8" % ammo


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
	slide_time = 0.0
	eject_casing()
	play_muzzle_effects()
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
	query.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)

	if not hit.is_empty():
		var target := hit["collider"] as Node
		var hit_part := ""
		if target != null and target.has_meta("hit_owner"):
			hit_part = String(target.get_meta("hit_part", ""))
			var owner_ref: Variant = target.get_meta("hit_owner")
			target = (owner_ref as Node) if is_instance_valid(owner_ref) else null
		if target != null and target.has_meta("target_hp"):
			var dealt: float = damage
			if target.has_method("register_hit"):
				dealt = damage * float(target.call("register_hit", hit["position"], damage, hit_part))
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

	apply_recoil()
	weapon_mesh.position.z += 0.05 if aiming else 0.1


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
	target_position += reload_offset + motion_offset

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
	var model := scene.instantiate()
	weapon_mesh.add_child(model)
	mag_node = model.get_node_or_null("Magazine") as Node3D
	if mag_node != null:
		mag_rest = mag_node.transform
	slide_node = model.get_node_or_null("Slide") as Node3D
	if slide_node != null:
		slide_rest = slide_node.position
		port_marker = slide_node.get_node_or_null("EjectionPort") as Node3D
	var casing_path := "res://scenes/models/pistol/casing.tscn"
	if ResourceLoader.exists(casing_path):
		casing_scene = load(casing_path) as PackedScene
	return true


func update_slide(delta: float) -> void:
	if slide_node == null:
		return

	slide_time += delta
	var travel: float = 0.035
	var target: float = 0.0
	var reloading := reload_remaining > 0.0
	var held := (reloading and reload_progress() < 0.85) \
		or (not reloading and ammo <= 0)
	if slide_time < 0.04 or held:
		target = travel

	var speed: float = 1.2 if target > slide_offset else 0.5
	slide_offset = move_toward(slide_offset, target, speed * delta)
	slide_node.position = slide_rest + Vector3(0.0, 0.0, slide_offset)


func eject_casing() -> void:
	if casing_scene == null or port_marker == null:
		return

	var casing := casing_scene.instantiate() as Node3D
	if casing == null:
		return

	get_tree().current_scene.add_child(casing)
	casing.global_position = port_marker.global_position

	var axes := camera.global_basis
	var launch_velocity: Vector3 = axes.x * randf_range(1.6, 2.4) \
		+ axes.y * randf_range(1.2, 1.9) \
		+ axes.z * randf_range(0.1, 0.5)
	if player != null:
		launch_velocity += player.velocity * 0.5

	if casing.has_method("launch"):
		casing.call("launch", launch_velocity)


func reload_progress() -> float:
	if reload_remaining <= 0.0 or reload_duration <= 0.0:
		return 1.0
	return clampf(1.0 - reload_remaining / reload_duration, 0.0, 1.0)


func update_reload_pose(delta: float) -> void:
	if crosshair_node == null:
		crosshair_node = get_tree().get_first_node_in_group("crosshair") as Control
	if crosshair_node != null:
		crosshair_node.visible = not aiming

	var reloading := reload_remaining > 0.0
	var p := reload_progress()
	reload_clock = reload_clock + delta if reloading else 0.0

	var amount: float = 0.0
	if reloading:
		amount = smoothstep(0.0, 0.2, p) * (1.0 - smoothstep(0.75, 0.92, p))
	var wobble: float = amount * (1.0 - smoothstep(0.72, 0.8, p))

	var roll: float = deg_to_rad(RELOAD_ROLL_DEGREES) * amount
	roll += sin(reload_clock * 9.0) * deg_to_rad(4.0) * wobble
	var pitch: float = sin(reload_clock * 6.3 + 1.2) * deg_to_rad(3.5) * wobble
	var yaw: float = deg_to_rad(RELOAD_YAW_DEGREES) * amount
	yaw += sin(reload_clock * 4.7 + 2.1) * deg_to_rad(4.0) * wobble

	var bump: float = 0.0
	if reloading and p >= 0.78 and p < 0.95:
		var t := (p - 0.78) / 0.17
		bump = sin(t * PI) * (1.0 - t * 0.4)
	pitch += deg_to_rad(4.0) * bump
	aim_blend = move_toward(aim_blend, 1.0 if aiming else 0.0, delta * 10.0)
	pitch += deg_to_rad(AIM_PITCH_DEGREES) * aim_blend

	reload_offset = Vector3(
		sin(reload_clock * 5.1) * 0.01 * wobble,
		sin(reload_clock * 7.3 + 0.7) * 0.006 * wobble + 0.018 * bump,
		0.012 * bump
	)

	var blend := minf(1.0, delta * 20.0)
	weapon_mesh.rotation.z = lerpf(weapon_mesh.rotation.z, roll + weapon_kick.z + motion_rot.z, blend)
	weapon_mesh.rotation.y = lerpf(weapon_mesh.rotation.y, yaw + weapon_kick.y + motion_rot.y, blend)
	weapon_mesh.rotation.x += pitch + weapon_kick.x + motion_rot.x

	if mag_node == null:
		return

	var distance: float = 0.0
	var shown: bool = true
	if reloading:
		if p >= 0.10 and p < 0.30:
			distance = 0.16 * smoothstep(0.10, 0.30, p)
		elif p >= 0.30 and p < 0.55:
			shown = false
		elif p >= 0.55 and p < 0.80:
			distance = 0.30 * (1.0 - smoothstep(0.55, 0.80, p))

	mag_node.visible = shown
	mag_node.transform = Transform3D(
		mag_rest.basis,
		mag_rest.origin + mag_rest.basis * Vector3(0.0, -distance, 0.0)
	)


func apply_recoil() -> void:
	var low: float = RECOIL_AIM_MIN_DEGREES if aiming else RECOIL_HIP_MIN_DEGREES
	var high: float = RECOIL_AIM_MAX_DEGREES if aiming else RECOIL_HIP_MAX_DEGREES
	var strength := deg_to_rad(randf_range(low, high))
	var angle := deg_to_rad(randf_range(-RECOIL_ANGLE_DEGREES, RECOIL_ANGLE_DEGREES))
	var side := sin(angle)
	var kick := Vector2(side, cos(angle)) * strength

	camera.rotation.x = clampf(
		camera.rotation.x + kick.y, deg_to_rad(-89.0), deg_to_rad(89.0)
	)
	player.rotate_y(-kick.x)
	recoil_debt += kick

	var visual_scale: float = 0.3 if aiming else 1.0
	weapon_kick_velocity += Vector3(
		deg_to_rad(randf_range(55.0, 85.0)),
		-side * deg_to_rad(60.0),
		-side * deg_to_rad(90.0)
	) * visual_scale


func update_recoil(delta: float) -> void:
	weapon_kick_velocity += (-weapon_kick * 180.0 - weapon_kick_velocity * 12.0) * delta
	weapon_kick += weapon_kick_velocity * delta

	if recoil_debt.length() < 0.00005:
		recoil_debt = Vector2.ZERO
		return

	var step := recoil_debt * minf(1.0, delta * RECOIL_RECOVERY_RATE)
	recoil_debt -= step
	var back := step * RECOIL_RECOVERY_SHARE
	camera.rotation.x = clampf(
		camera.rotation.x - back.y, deg_to_rad(-89.0), deg_to_rad(89.0)
	)
	player.rotate_y(back.x)


func update_motion(delta: float) -> void:
	var slider: float = float(Engine.get_meta("bob_factor", 1.0))
	var factor: float = slider * 1.5
	var phase: float = float(player.get("bob_phase"))
	var walk_speed_now: float = float(player.get("bob_speed"))
	var breath: float = float(player.get("breath_time"))
	var sprinting_now: bool = bool(player.get("sprinting"))

	sprint_blend = move_toward(sprint_blend, 1.0 if sprinting_now else 0.0, delta * 7.0)

	var moving := clampf(walk_speed_now / 2.0, 0.0, 1.0)
	var idle := 1.0 - moving
	var steady := 1.0 - 0.7 * aim_blend
	var walk := moving * (1.0 - sprint_blend) * steady * factor
	var rest := idle * steady * factor

	var step_bounce := sin(phase * 2.0 + 0.8)
	var breath_y := sin(breath * 1.6 + 0.3)
	var breath_x := sin(breath * 0.9 + 0.5)

	var pos := Vector3(
		sin(phase) * 0.012 * walk + breath_x * 0.002 * rest,
		step_bounce * 0.007 * walk + breath_y * 0.003 * rest,
		0.0
	)
	var rot := Vector3(
		step_bounce * deg_to_rad(0.9) * walk + breath_y * deg_to_rad(0.45) * rest,
		sin(phase) * deg_to_rad(1.2) * walk + breath_x * deg_to_rad(0.35) * rest,
		sin(phase) * deg_to_rad(1.8) * walk + sin(breath * 1.1 + 1.0) * deg_to_rad(0.4) * rest
	)

	pos += Vector3(
		sin(phase) * 0.035 * slider,
		-0.09 + sin(phase * 2.0) * 0.012 * slider,
		0.03
	) * sprint_blend
	rot += Vector3(
		deg_to_rad(-45.0),
		sin(phase) * deg_to_rad(9.0) * slider,
		sin(phase) * deg_to_rad(7.0) * slider
	) * sprint_blend

	motion_offset = pos
	motion_rot = rot


func setup_muzzle_effects() -> void:
	muzzle_node = weapon_mesh.find_child("Muzzle", true, false) as Node3D
	if muzzle_node == null:
		var marker := Marker3D.new()
		marker.position = Vector3(0.0, 0.04, -0.2)
		weapon_mesh.add_child(marker)
		muzzle_node = marker

	var soft_gradient := Gradient.new()
	soft_gradient.set_color(0, Color(1, 1, 1, 1))
	soft_gradient.set_color(1, Color(1, 1, 1, 0))
	var soft := GradientTexture2D.new()
	soft.gradient = soft_gradient
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	soft.width = 64
	soft.height = 64

	muzzle_light = OmniLight3D.new()
	muzzle_light.light_color = Color(1.0, 0.72, 0.4)
	muzzle_light.omni_range = 6.0
	muzzle_light.light_energy = 0.0
	muzzle_light.shadow_enabled = false
	muzzle_light.position = Vector3(0.0, 0.0, -0.1)
	muzzle_light.visible = false
	muzzle_node.add_child(muzzle_light)

	var flash_material := StandardMaterial3D.new()
	flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flash_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	flash_material.albedo_texture = soft
	flash_material.albedo_color = Color(1.0, 0.8, 0.45)
	flash_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var flash_quad := QuadMesh.new()
	flash_quad.size = Vector2(0.16, 0.16)
	muzzle_flash = MeshInstance3D.new()
	muzzle_flash.mesh = flash_quad
	muzzle_flash.material_override = flash_material
	muzzle_flash.position = Vector3(0.0, 0.0, -0.03)
	muzzle_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	muzzle_flash.visible = false
	muzzle_node.add_child(muzzle_flash)

	var gas_material := StandardMaterial3D.new()
	gas_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gas_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gas_material.vertex_color_use_as_albedo = true
	gas_material.albedo_texture = soft
	gas_material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	gas_material.billboard_keep_scale = true
	var gas_quad := QuadMesh.new()
	gas_quad.size = Vector2(0.1, 0.1)
	gas_quad.material = gas_material

	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.35))
	grow.add_point(Vector2(1.0, 1.6))
	var fade := Gradient.new()
	fade.set_color(0, Color(0.85, 0.85, 0.85, 0.35))
	fade.set_color(1, Color(0.7, 0.7, 0.7, 0.0))

	gas_particles = CPUParticles3D.new()
	gas_particles.mesh = gas_quad
	gas_particles.emitting = false
	gas_particles.one_shot = true
	gas_particles.amount = 12
	gas_particles.lifetime = 0.7
	gas_particles.explosiveness = 0.85
	gas_particles.local_coords = false
	gas_particles.direction = Vector3(0.0, 0.0, -1.0)
	gas_particles.spread = 22.0
	gas_particles.initial_velocity_min = 0.5
	gas_particles.initial_velocity_max = 1.4
	gas_particles.gravity = Vector3(0.0, 0.35, 0.0)
	gas_particles.damping_min = 2.0
	gas_particles.damping_max = 3.5
	gas_particles.scale_amount_min = 0.6
	gas_particles.scale_amount_max = 1.2
	gas_particles.scale_amount_curve = grow
	gas_particles.color_ramp = fade
	muzzle_node.add_child(gas_particles)


func play_muzzle_effects() -> void:
	if muzzle_light == null or muzzle_flash == null or gas_particles == null:
		return

	var size_scale: float = 0.6 if aiming else 1.0
	muzzle_flash.scale = Vector3.ONE * size_scale * randf_range(0.8, 1.25)
	muzzle_flash.visible = true
	muzzle_light.visible = true
	muzzle_light.light_energy = randf_range(2.2, 3.2)

	if flash_tween != null and flash_tween.is_valid():
		flash_tween.kill()
	flash_tween = create_tween()
	flash_tween.tween_interval(0.03)
	flash_tween.tween_callback(muzzle_flash.hide)
	flash_tween.tween_property(muzzle_light, "light_energy", 0.0, 0.05)
	flash_tween.tween_callback(muzzle_light.hide)

	gas_particles.restart()
	gas_particles.emitting = true
