extends Node3D

@export var damage: float = 25.0
@export var reload_duration: float = 1.5
@export var shot_interval: float = 0.2
const HudUtil = preload("res://game/ui/hud_util.gd")
const Weapons = preload("res://weapons/core/weapons.gd")
const CasingScript = preload("res://weapons/pm/casing.gd")

var ammo: int = 8
var weapon_stats: Dictionary = Weapons.DATA["pistol"]
var weapon_id: String = "pistol"
var magazine: int = 8
var ammo_store: Dictionary = {}
var unlocked_weapons: Array = ["pistol", "shotgun"]
var wear_store: Dictionary = {}
var last_fired: Dictionary = {}
var shots_fresh: Dictionary = {}
var since_jam: Dictionary = {}
var jam_state: Dictionary = {}
var wear_label: Label
var last_stage_seen: int = 1
const WEAR_REST_DELAY: float = 4.0
const WEAR_CAP: float = 200.0
const STAGE_RECOVERY: float = 0.3
const JAM_COOLDOWN_SHOTS: int = 6
const JAM_SAFE_DISTANCE: float = 1.5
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
var unsteady_blend: float = 0.0
var unsteady_clock: float = 0.0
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
const BARREL_ZERO_DISTANCE: float = 15.0
var aim_dot: Control


func _ready() -> void:
	camera = get_parent() as Camera3D
	player = camera.get_parent() as CharacterBody3D
	setup_audio()
	apply_weapon_stats()
	init_wear_state()
	add_to_group("weapons")
	if bool(Engine.get_meta("test_mode", false)):
		unlocked_weapons = Weapons.DATA.keys()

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
	build_shotgun_model()
	build_blank_models()
	setup_aim_dot()
	setup_focus_blur()
	setup_impacts()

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

	wear_label = Label.new()
	HudUtil.place(wear_label, "bottom_right", 24.0, 48.0, 14, Color(0.62, 0.85, 0.62))
	wear_label.add_theme_font_size_override("font_size", 14)
	hud.add_child(wear_label)



func _unhandled_input(event: InputEvent) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return

	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			shot_requested = true

	if event is InputEventKey and event.pressed and not event.echo:
		var slot: int = int(event.physical_keycode) - int(KEY_1)
		if slot >= 0 and slot < Weapons.CATEGORIES.size():
			select_category(slot)
		if event.physical_keycode == KEY_R:
			if (ammo < magazine or is_jammed()) and reload_remaining <= 0.0 and not bool(player.get("sprinting")):
				begin_reload()
				reload_audio.play()


func _physics_process(delta: float) -> void:
	cooldown = maxf(0.0, cooldown - delta)
	update_wear(delta)
	feedback_remaining = maxf(0.0, feedback_remaining - delta)
	if feedback_remaining <= 0.0:
		feedback_label.text = ""

	if reload_remaining > 0.0 and bool(player.get("sprinting")):
		reload_remaining = 0.0
		reload_audio.stop()
		feedback_label.text = "Оружие разряжено — продолжи (R)" if bool(unloaded_store.get(weapon_id, false)) else "Перезарядка прервана бегом"
		feedback_remaining = 1.0
	if reload_remaining > 0.0:
		reload_remaining = maxf(0.0, reload_remaining - delta)
		if reload_remaining <= 0.0:
			ammo = magazine
			clear_jam_after_reload()
			ready_audio.play()
			unloaded_store[weapon_id] = false
			reload_start_p = 0.0

	update_reload_flags()
	aiming = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) \
		and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if bool(player.get("sprinting")) or weapon_unsteady():
		aiming = false

	camera.fov = move_toward(camera.fov, 65.0 if aiming else 85.0, 100.0 * delta)
	var gun_position: Vector3 = weapon_stats.get("aim_position", Vector3(0.0, -0.0593, -0.5)) if aiming \
		else weapon_stats.get("hip_position", Vector3(0.28, -0.25, -0.55))
	if reload_remaining > 0.0 and weapon_stats.has("reload_position"):
		gun_position = weapon_stats["reload_position"]
	update_motion(delta)
	update_wall_pose(delta, gun_position)
	update_slide(delta)
	update_recoil(delta)
	update_reload_pose(delta)
	update_shotgun_pose(delta)
	update_aim_dot()
	update_focus_blur()

	if String(weapon_stats.get("fire_mode", "semi")) == "auto" and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and ammo > 0 and reload_remaining <= 0.0 and not is_jammed():
		shot_requested = true
	if shot_requested and weapon_unsteady() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		feedback_label.text = "Оружие болтается — стрелять нельзя"
		feedback_remaining = 0.6
	elif shot_requested and sprint_blend > 0.35 and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		feedback_label.text = "На бегу стрелять нельзя"
		feedback_remaining = 0.6
	elif shot_requested and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if cooldown <= 0.0 and reload_remaining <= 0.0:
			if ammo > 0:
				fire()
			else:
				empty_audio.play()
				cooldown = shot_interval
				feedback_label.text = "Магазин вынут — нажми R" if bool(unloaded_store.get(weapon_id, false)) else "Пусто — нажми R"
				feedback_remaining = 1.0
	shot_requested = false

	if reload_remaining > 0.0:
		ammo_label.text = "Перезарядка %.1f" % reload_remaining
	else:
		ammo_label.text = "%d/%d" % [ammo, magazine]


func fire() -> void:
	if wall_amount > 0.6:
		feedback_label.text = "Оружие поднято — отойди от препятствия"
		feedback_remaining = 0.4
		return

	if is_jammed():
		empty_audio.play()
		cooldown = shot_interval
		feedback_label.text = "ЗАКЛИНИЛО — перезарядка (R)"
		feedback_remaining = 1.0
		return
	if roll_jam():
		return

	if int(weapon_stats["pellets"]) > 1:
		fire_spread()
		return

	shot_audio.pitch_scale = randf_range(0.96, 1.04)
	shot_audio.play()
	var combat := get_tree().current_scene.get_node_or_null("Combat")
	if combat != null:
		combat.emit_noise(player.global_position, float(weapon_stats["noise"]))
	ammo -= 1
	add_wear()
	slide_time = 0.0
	eject_casing()
	play_muzzle_effects()
	cooldown = shot_interval

	var spread: float = float(weapon_stats["spread_aim"]) if aiming else float(weapon_stats["spread_hip"])
	var local_direction := Vector3(
		randf_range(-spread, spread),
		randf_range(-spread, spread),
		-1.0
	).normalized()
	var hip := 1.0 - aim_blend
	var muzzle_transform := muzzle_node.global_transform if muzzle_node != null else camera.global_transform
	var barrel_forward := -muzzle_transform.basis.z
	var camera_forward := -camera.global_basis.z
	var shot_forward := camera_forward.slerp(barrel_forward, hip).normalized()
	var shot_basis := Basis.looking_at(shot_forward, camera.global_basis.y)
	var direction := shot_basis * local_direction
	var origin := camera.global_position.lerp(muzzle_transform.origin, hip)

	var query := PhysicsRayQueryParameters3D.create(
		origin, origin + direction * 100.0
	)
	query.exclude = [player.get_rid()]
	query.collide_with_areas = true
	query.collision_mask = query.collision_mask & ~2
	var hit := cast_hit_ray(query)

	if not hit.is_empty():
		var target := hit["collider"] as Node
		var hit_part := ""
		if target != null and target.has_meta("hit_owner"):
			hit_part = String(hit.get("hit_part", target.get_meta("hit_part", "")))
			var owner_ref: Variant = target.get_meta("hit_owner")
			target = (owner_ref as Node) if is_instance_valid(owner_ref) else null
		if target != null and target.has_meta("target_hp"):
			var dealt: float = damage
			if target.has_method("register_hit"):
				var shot_power: float = shot_stopping_power(origin.distance_to(hit["position"]))
				dealt = damage * float(target.call("register_hit", hit["position"], damage, hit_part, direction, shot_power))
			var hp: float = float(target.get_meta("target_hp")) - dealt
			target.set_meta("target_hp", hp)
			feedback_label.text = "Мимо: увернулся" if dealt <= 0.0 else "Попадание | Осталось HP: %.0f" % maxf(0.0, hp)
			if hp <= 0.0:
				if (
					target is CharacterBody3D
					and not target.is_queued_for_deletion()
					and combat != null
				):
					combat.register_kill()
				if target.has_method("die"):
					target.call("die", direction)
				else:
					target.queue_free()
				feedback_label.text = "Мишень уничтожена"
			feedback_remaining = 0.8

	if not hit.is_empty():
		spawn_impact(hit, direction)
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
	var reach: float = float(weapon_stats.get("wall_reach", 0.9))
	var closest: float = reach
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
		var finish: Vector3 = origin - basis_world.z * reach
		var query := PhysicsRayQueryParameters3D.create(origin, finish)
		query.exclude = [player.get_rid()]
		query.hit_from_inside = true
		var hit := space.intersect_ray(query)

		if not hit.is_empty():
			var point: Vector3 = hit["position"]
			closest = minf(closest, origin.distance_to(point))

	var target_amount := clampf((reach - closest) / 0.55, 0.0, 1.0)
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
	load_pistol_scene()


func load_pistol_scene() -> bool:
	var path := "res://weapons/pm/pm_model.tscn"
	if not ResourceLoader.exists(path):
		return false

	var scene := load(path) as PackedScene
	if scene == null:
		return false

	weapon_mesh.mesh = null
	var model := scene.instantiate()
	for old_model in weapon_mesh.get_children():
		if old_model.scene_file_path == path:
			weapon_mesh.remove_child(old_model)
			old_model.queue_free()
	weapon_mesh.add_child(model)
	mag_node = model.get_node_or_null("Magazine") as Node3D
	if mag_node != null:
		mag_rest = mag_node.transform
	slide_node = model.get_node_or_null("Slide") as Node3D
	if slide_node != null:
		slide_rest = slide_node.position
		port_marker = slide_node.get_node_or_null("EjectionPort") as Node3D
	var casing_path := "res://weapons/pm/parts/casing.tscn"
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
		or (not reloading and (ammo <= 0 or is_jammed()))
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
	if reload_remaining <= 0.0:
		return 1.0
	return reload_start_p + (1.0 - reload_start_p) * reload_raw()


func update_reload_pose(delta: float) -> void:
	if crosshair_node == null:
		crosshair_node = get_tree().get_first_node_in_group("crosshair") as Control
	if crosshair_node != null:
		crosshair_node.visible = false

	var reloading := reload_remaining > 0.0
	var p := reload_progress()
	reload_clock = reload_clock + delta if reloading else 0.0

	var amount: float = 0.0
	if reloading:
		amount = smoothstep(0.0, 0.2, reload_raw()) * (1.0 - smoothstep(0.75, 0.92, p))
	var wobble: float = amount * (1.0 - smoothstep(0.72, 0.8, p))
	unsteady_blend = move_toward(unsteady_blend, 1.0 if weapon_unsteady() else 0.0, delta * 8.0)
	if not reloading and unsteady_blend > 0.0:
		unsteady_clock += delta
		reload_clock = unsteady_clock
		amount = maxf(amount, unsteady_blend)
		wobble = maxf(wobble, unsteady_blend)
	elif not reloading:
		unsteady_clock = 0.0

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

	if not reloading and model_kind() == "pistol" and bool(unloaded_store.get(weapon_id, false)):
		shown = false
	mag_node.visible = shown
	mag_node.transform = Transform3D(
		mag_rest.basis,
		mag_rest.origin + mag_rest.basis * Vector3(0.0, -distance, 0.0)
	)


func apply_recoil() -> void:
	var low: float = RECOIL_AIM_MIN_DEGREES if aiming else RECOIL_HIP_MIN_DEGREES
	var high: float = RECOIL_AIM_MAX_DEGREES if aiming else RECOIL_HIP_MAX_DEGREES
	var strength := deg_to_rad(randf_range(low, high)) * float(weapon_stats["recoil_scale"])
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
	var factor: float = slider * 2.25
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
	pos += Vector3(weapon_stats.get("sprint_offset", Vector3.ZERO)) * sprint_blend
	var sp_pitch: float = float(weapon_stats.get("sprint_pitch", -45.0))
	var sp_yaw_base: float = float(weapon_stats.get("sprint_yaw", 0.0))
	var sp_pitch_swing: float = float(weapon_stats.get("sprint_pitch_swing", 0.0))
	var sp_yaw: float = float(weapon_stats.get("sprint_yaw_swing", 9.0))
	var sp_roll: float = float(weapon_stats.get("sprint_roll_swing", 7.0))
	rot += Vector3(
		deg_to_rad(sp_pitch) + sin(phase) * deg_to_rad(sp_pitch_swing) * slider,
		deg_to_rad(sp_yaw_base) + sin(phase) * deg_to_rad(sp_yaw) * slider,
		sin(phase) * deg_to_rad(sp_roll) * slider
	) * sprint_blend

	motion_offset = pos
	rot += Vector3(
		atan2(0.22, BARREL_ZERO_DISTANCE),
		atan2(0.28, BARREL_ZERO_DISTANCE),
		0.0
	) * (1.0 - aim_blend)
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


func setup_aim_dot() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)

	aim_dot = Control.new()
	aim_dot.size = Vector2(12.0, 12.0)
	aim_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aim_dot.visible = false
	layer.add_child(aim_dot)

	var bars := [
		[Vector2(0.0, 4.0), Vector2(12.0, 4.0), Color(0.0, 0.0, 0.0, 0.55)],
		[Vector2(4.0, 0.0), Vector2(4.0, 12.0), Color(0.0, 0.0, 0.0, 0.55)],
		[Vector2(1.0, 5.0), Vector2(10.0, 2.0), Color(1.0, 1.0, 1.0, 0.95)],
		[Vector2(5.0, 1.0), Vector2(2.0, 10.0), Color(1.0, 1.0, 1.0, 0.95)],
	]
	for bar in bars:
		var rect := ColorRect.new()
		rect.position = bar[0]
		rect.size = bar[1]
		rect.color = bar[2]
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		aim_dot.add_child(rect)


func update_aim_dot() -> void:
	if aim_dot == null or muzzle_node == null:
		return

	var wanted := bool(Engine.get_meta("aim_dot", true)) \
		and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED \
		and aim_blend < 0.4 and wall_amount < 0.6 and sprint_blend < 0.35
	aim_dot.visible = wanted
	if not wanted:
		return

	var origin := muzzle_node.global_position
	var target := origin - muzzle_node.global_basis.z * 60.0
	var query := PhysicsRayQueryParameters3D.create(origin, target)
	query.exclude = [player.get_rid()]
	query.collide_with_areas = true
	query.collision_mask = query.collision_mask & ~2
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		target = hit["position"]

	if camera.is_position_behind(target):
		aim_dot.visible = false
		return
	aim_dot.position = camera.unproject_position(target) - aim_dot.size * 0.5


var impact_streams: Dictionary = {}
var impact_holes: Array[Node3D] = []
var impact_soft: Texture2D
var impact_hole_material: StandardMaterial3D
var impact_hole_mesh: QuadMesh
var impact_dust_mesh: QuadMesh
var impact_blood_mesh: QuadMesh
var impact_spark_mesh: BoxMesh


func setup_impacts() -> void:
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
	impact_soft = soft

	impact_dust_mesh = make_particle_quad(0.14, soft)
	impact_blood_mesh = make_particle_quad(0.07, soft)

	var spark_material := StandardMaterial3D.new()
	spark_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_material.vertex_color_use_as_albedo = true
	impact_spark_mesh = BoxMesh.new()
	impact_spark_mesh.size = Vector3(0.012, 0.012, 0.04)
	impact_spark_mesh.material = spark_material

	var hole_gradient := Gradient.new()
	hole_gradient.offsets = PackedFloat32Array([0.0, 0.5, 0.85, 1.0])
	hole_gradient.colors = PackedColorArray([
		Color(0.02, 0.02, 0.02, 1.0),
		Color(0.05, 0.05, 0.05, 0.95),
		Color(0.15, 0.14, 0.13, 0.35),
		Color(0.15, 0.14, 0.13, 0.0),
	])
	var hole_texture := GradientTexture2D.new()
	hole_texture.gradient = hole_gradient
	hole_texture.fill = GradientTexture2D.FILL_RADIAL
	hole_texture.fill_from = Vector2(0.5, 0.5)
	hole_texture.fill_to = Vector2(1.0, 0.5)
	hole_texture.width = 64
	hole_texture.height = 64

	impact_hole_material = StandardMaterial3D.new()
	impact_hole_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	impact_hole_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	impact_hole_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	impact_hole_material.albedo_texture = hole_texture
	impact_hole_mesh = QuadMesh.new()
	impact_hole_mesh.size = Vector2(0.09, 0.09)

	impact_streams["wall"] = make_impact_stream(0)
	impact_streams["flesh"] = make_impact_stream(1)


func make_particle_quad(size: float, texture: Texture2D) -> QuadMesh:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = texture
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = material
	return quad


func make_impact_stream(kind: int) -> AudioStreamWAV:
	var sample_rate: int = 22050
	var duration: float = 0.14 if kind == 0 else 0.18
	var count := int(duration * float(sample_rate))
	var bytes := PackedByteArray()
	bytes.resize(count * 2)

	var rng := RandomNumberGenerator.new()
	rng.seed = 700 + kind

	for i in range(count):
		var t: float = float(i) / float(sample_rate)
		var noise: float = rng.randf_range(-1.0, 1.0)
		var sample: float = 0.0
		if kind == 0:
			sample = noise * exp(-t * 70.0) * 0.5
			sample += sin(TAU * 2400.0 * t) * exp(-t * 90.0) * 0.12
		else:
			sample = noise * exp(-t * 45.0) * 0.25
			sample += sin(TAU * 85.0 * t) * exp(-t * 20.0) * 0.55
		sample *= minf(1.0, t / 0.001)
		bytes.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = bytes
	return stream


func make_burst(
	mesh: Mesh, amount: int, lifetime: float, direction: Vector3, spread: float,
	speed_min: float, speed_max: float, gravity_vector: Vector3,
	start_color: Color, end_color: Color, scale_min: float, scale_max: float, grow: float
) -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	particles.emitting = false
	particles.one_shot = true
	particles.amount = amount
	particles.lifetime = lifetime
	particles.explosiveness = 0.95
	particles.local_coords = false
	particles.direction = direction
	particles.spread = spread
	particles.initial_velocity_min = speed_min
	particles.initial_velocity_max = speed_max
	particles.gravity = gravity_vector
	particles.scale_amount_min = scale_min
	particles.scale_amount_max = scale_max

	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(1.0, grow))
	particles.scale_amount_curve = curve

	var ramp := Gradient.new()
	ramp.set_color(0, start_color)
	ramp.set_color(1, end_color)
	particles.color_ramp = ramp
	particles.mesh = mesh
	return particles


func cast_hit_ray(query: PhysicsRayQueryParameters3D) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var from: Vector3 = query.from
	var to: Vector3 = query.to
	var shot_dir: Vector3 = (to - from).normalized()
	var excluded: Array[RID] = []
	excluded.assign(query.exclude)
	for _attempt in range(12):
		query.exclude = excluded
		var hit := space.intersect_ray(query)
		if hit.is_empty():
			return hit
		var collider := hit["collider"] as Node
		if collider == null or not collider.has_meta("hit_bounds"):
			return hit
		var owner_ref: Variant = collider.get_meta("hit_owner")
		var refined: Dictionary = {}
		if is_instance_valid(owner_ref) and (owner_ref as Node).has_method("refine_hit"):
			refined = (owner_ref as Node).call("refine_hit", from, to)
		if not refined.is_empty():
			var limb_pos: Vector3 = refined["position"]
			var check := PhysicsRayQueryParameters3D.create(from, limb_pos - shot_dir * 0.03)
			check.exclude = excluded
			check.collision_mask = query.collision_mask
			var blocker := space.intersect_ray(check)
			if not blocker.is_empty():
				return blocker
			hit["position"] = limb_pos
			hit["hit_part"] = refined["part"]
			return hit
		excluded.append(hit["rid"])
	return {}


func emit_burst(particles: CPUParticles3D, at: Vector3, life: float) -> void:
	get_tree().current_scene.add_child(particles)
	particles.add_to_group("impact_fx")
	particles.global_position = at
	particles.restart()
	particles.emitting = true
	get_tree().create_timer(life).timeout.connect(particles.queue_free)


func spawn_impact(hit: Dictionary, direction: Vector3) -> void:
	if impact_soft == null:
		return

	var point: Vector3 = hit["position"]
	var normal: Vector3 = hit["normal"]
	var collider := hit["collider"] as Node

	if collider is Node3D and collider.has_meta("fx_inset"):
		var inset_axis: Vector3 = ((collider as Node3D).global_transform.basis * (collider.get_meta("fx_axis") as Vector3)).normalized()
		if absf(normal.dot(inset_axis)) > 0.9:
			point += normal * float(collider.get_meta("fx_inset"))
	var zombie: Node = null
	if collider != null and collider.has_meta("hit_owner"):
		var owner_ref: Variant = collider.get_meta("hit_owner")
		if is_instance_valid(owner_ref):
			zombie = owner_ref as Node
	elif collider != null and collider.has_meta("target_hp"):
		zombie = collider

	if zombie != null:
		if int(zombie.get_meta("last_dodge", -1)) == Engine.get_physics_frames():
			return
		var head_hit := false
		if zombie is Node3D:
			head_hit = (zombie as Node3D).to_local(point).y >= 1.45
		var amount := 14
		if zombie.is_queued_for_deletion() or bool(zombie.get_meta("dying", false)):
			amount = 30
		elif head_hit:
			amount = 22
		spawn_blood(point, normal, direction, amount)
		play_impact_sound("flesh", point)
	else:
		spawn_dust(point, normal)
		spawn_hole(point, normal, collider)
		play_impact_sound("wall", point)


func spawn_blood(point: Vector3, normal: Vector3, direction: Vector3, amount: int) -> void:
	var spray := (normal - direction.normalized() * 0.5).normalized()
	var blood := make_burst(
		impact_blood_mesh, amount, 0.55, spray, 38.0, 1.2, 3.8, Vector3(0.0, -9.0, 0.0),
		Color(0.6, 0.03, 0.03, 0.95), Color(0.35, 0.0, 0.0, 0.0), 0.5, 1.1, 0.6
	)
	emit_burst(blood, point + normal * 0.02, 1.2)


func spawn_dust(point: Vector3, normal: Vector3) -> void:
	var dust := make_burst(
		impact_dust_mesh, 8, 0.5, normal, 55.0, 0.6, 1.8, Vector3(0.0, -1.5, 0.0),
		Color(0.78, 0.75, 0.7, 0.55), Color(0.7, 0.68, 0.64, 0.0), 0.6, 1.0, 2.2
	)
	emit_burst(dust, point + normal * 0.02, 1.2)

	var sparks := make_burst(
		impact_spark_mesh, 5, 0.25, normal, 35.0, 2.5, 5.5, Vector3(0.0, -9.8, 0.0),
		Color(1.0, 0.85, 0.5, 1.0), Color(1.0, 0.4, 0.1, 0.0), 0.7, 1.2, 0.2
	)
	emit_burst(sparks, point + normal * 0.02, 0.8)


func spawn_hole(point: Vector3, normal: Vector3, collider: Node = null) -> void:
	var hole := MeshInstance3D.new()
	hole.mesh = impact_hole_mesh
	hole.material_override = impact_hole_material
	hole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var host: Node = get_tree().current_scene
	host.add_child(hole)
	hole.add_to_group("impact_fx")

	var up := Vector3.UP if absf(normal.y) < 0.99 else Vector3.RIGHT
	hole.global_position = point + normal * 0.01
	hole.look_at(point + normal, up)
	if host is Node3D:
		var host_scale: Vector3 = (host as Node3D).global_transform.basis.get_scale()
		if host_scale.x > 0.001 and host_scale.y > 0.001 and host_scale.z > 0.001:
			hole.scale = Vector3.ONE / host_scale
	hole.rotate_object_local(Vector3(0.0, 0.0, 1.0), randf() * TAU)

	for index in range(impact_holes.size() - 1, -1, -1):
		if not is_instance_valid(impact_holes[index]):
			impact_holes.remove_at(index)
	impact_holes.append(hole)
	if impact_holes.size() > 90:
		var oldest: Node3D = impact_holes.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()


func play_impact_sound(kind: String, point: Vector3) -> void:
	var sound := AudioStreamPlayer3D.new()
	sound.stream = impact_streams[kind]
	var listener_distance: float = point.distance_to(camera.global_position)
	var close_factor: float = 1.0 - clampf(listener_distance / 10.0, 0.0, 1.0)
	sound.volume_db = -6.0 - 16.0 * close_factor
	sound.pitch_scale = randf_range(0.9, 1.1)
	sound.unit_size = 6.0
	sound.max_distance = 40.0
	get_tree().current_scene.add_child(sound)
	sound.add_to_group("impact_fx")
	sound.global_position = point
	sound.finished.connect(sound.queue_free)
	play_delayed(sound, listener_distance / 343.0)


func weapon_unsteady() -> bool:
	return bool(player.get("unsteady")) or float(player.get("land_lock")) > 0.0


const FOCUS_BLUR_SHADER := """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform float inner_radius = 0.25;
uniform float outer_radius = 0.75;
uniform float max_lod = 3.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 p = (uv - vec2(0.5)) * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	float t = smoothstep(inner_radius, outer_radius, length(p)) * amount;
	float lod = t * max_lod;
	vec2 px = SCREEN_PIXEL_SIZE * lod * 2.0;
	vec3 c = textureLod(screen_tex, uv, lod).rgb * 0.4;
	c += textureLod(screen_tex, uv + vec2(px.x, 0.0), lod).rgb * 0.15;
	c += textureLod(screen_tex, uv - vec2(px.x, 0.0), lod).rgb * 0.15;
	c += textureLod(screen_tex, uv + vec2(0.0, px.y), lod).rgb * 0.15;
	c += textureLod(screen_tex, uv - vec2(0.0, px.y), lod).rgb * 0.15;
	COLOR = vec4(c, 1.0);
}
"""

const FOCUS_DELAY: float = 1.0
const FOCUS_FADE: float = 0.5
var focus_hold: float = 0.0
var focus_amount: float = 0.0
var focus_blur_rect: ColorRect
var focus_blur_material: ShaderMaterial


func setup_focus_blur() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	var shader := Shader.new()
	shader.code = FOCUS_BLUR_SHADER
	focus_blur_material = ShaderMaterial.new()
	focus_blur_material.shader = shader
	focus_blur_rect = ColorRect.new()
	focus_blur_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	focus_blur_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_blur_rect.material = focus_blur_material
	focus_blur_rect.visible = false
	layer.add_child(focus_blur_rect)


func update_focus_blur() -> void:
	if focus_blur_rect == null:
		return
	var delta: float = get_physics_process_delta_time()
	if aiming and aim_blend > 0.9:
		focus_hold += delta
	else:
		focus_hold = 0.0
	var target: float = clampf((focus_hold - FOCUS_DELAY) / FOCUS_FADE, 0.0, 1.0)
	if target > focus_amount:
		focus_amount = target
	else:
		focus_amount = move_toward(focus_amount, target, delta * 6.0)
	var active: bool = focus_amount > 0.02 and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	focus_blur_rect.visible = active
	if active:
		focus_blur_material.set_shader_parameter("amount", focus_amount)


func play_delayed(sound: AudioStreamPlayer3D, delay: float) -> void:
	if delay > 0.02:
		await get_tree().create_timer(delay).timeout
	if is_instance_valid(sound):
		sound.play()


func shot_stopping_power(distance: float) -> float:
	var power: float = float(weapon_stats["stopping_power"])
	var falloff: float = float(weapon_stats["falloff_range"])
	if falloff > 0.0:
		power *= clampf(1.0 - distance / falloff, 0.25, 1.0)
	return power


func apply_weapon_stats() -> void:
	weapon_stats = Weapons.DATA[weapon_id]
	damage = float(weapon_stats["damage"]) * damage_mult
	shot_interval = float(weapon_stats["interval"])
	reload_duration = float(weapon_stats["reload"]) * reload_mult
	magazine = int(weapon_stats["magazine"])
	if weapon_mesh != null:
		weapon_mesh.scale = Vector3(1.0, 1.0, float(weapon_stats["model_length"]))


func select_weapon(id: String) -> void:
	if id == weapon_id or not Weapons.DATA.has(id) or not unlocked_weapons.has(id):
		return
	ammo_store[weapon_id] = ammo
	weapon_id = id
	apply_weapon_stats()
	update_weapon_model()
	ammo = int(ammo_store.get(id, magazine))
	reload_remaining = 0.0
	cooldown = 0.3
	feedback_label.text = String(weapon_stats["name"])
	feedback_remaining = 1.0


func fire_spread() -> void:
	shot_audio.pitch_scale = randf_range(0.55, 0.65)
	shot_audio.play()
	var combat := get_tree().current_scene.get_node_or_null("Combat")
	if combat != null:
		combat.emit_noise(player.global_position, float(weapon_stats["noise"]))
	ammo -= 1
	add_wear()
	slide_time = 0.0
	play_muzzle_effects()
	cooldown = shot_interval

	var pellets: int = int(weapon_stats["pellets"])
	var spread: float = float(weapon_stats["spread_aim"]) if aiming else float(weapon_stats["spread_hip"])
	var hip := 1.0 - aim_blend
	var muzzle_transform := muzzle_node.global_transform if muzzle_node != null else camera.global_transform
	var barrel_forward := -muzzle_transform.basis.z
	var camera_forward := -camera.global_basis.z
	var shot_forward := camera_forward.slerp(barrel_forward, hip).normalized()
	var shot_basis := Basis.looking_at(shot_forward, camera.global_basis.y)
	var origin := camera.global_position.lerp(muzzle_transform.origin, hip)
	var space := get_world_3d().direct_space_state
	var barrel_query := PhysicsRayQueryParameters3D.create(camera.global_position, origin)
	barrel_query.exclude = [player.get_rid()]
	if not space.intersect_ray(barrel_query).is_empty():
		origin = camera.global_position

	var volley: Dictionary = {}
	var impacts: int = 0
	for i in range(pellets):
		var local_direction := Vector3(randf_range(-spread, spread), randf_range(-spread, spread), -1.0).normalized()
		var direction := shot_basis * local_direction
		var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 100.0)
		query.exclude = [player.get_rid()]
		query.collide_with_areas = true
		query.collision_mask = query.collision_mask & ~2
		var hit := cast_hit_ray(query)
		if hit.is_empty():
			continue
		if impacts == 0:
			spawn_impact(hit, direction)
		else:
			spawn_pellet_mark(hit)
		impacts += 1
		var target := hit["collider"] as Node
		var hit_part := ""
		if target != null and target.has_meta("hit_owner"):
			hit_part = String(hit.get("hit_part", target.get_meta("hit_part", "")))
			var owner_ref: Variant = target.get_meta("hit_owner")
			target = (owner_ref as Node) if is_instance_valid(owner_ref) else null
		if target == null or not target.has_meta("target_hp"):
			continue
		var key: int = target.get_instance_id()
		if not volley.has(key):
			volley[key] = {"target": target, "pellets": []}
		volley[key]["pellets"].append({
			"pos": hit["position"],
			"part": hit_part,
			"dir": direction,
			"dist": origin.distance_to(hit["position"]),
		})

	var total_hits: int = 0
	for key in volley:
		var entry: Dictionary = volley[key]
		var target_node: Node = entry["target"]
		if not is_instance_valid(target_node):
			continue
		var list: Array = entry["pellets"]
		var total_power: float = 0.0
		var primary: int = -1
		for index in range(list.size()):
			total_power += shot_stopping_power(float(list[index]["dist"])) / float(pellets)
			if primary < 0 and String(list[index]["part"]) == "":
				primary = index
		if primary < 0:
			primary = 0
		apply_pellet(target_node, list[primary], total_power, combat, total_power)
		for index in range(list.size()):
			if index != primary:
				apply_pellet(target_node, list[index], -1.0, combat, total_power)
		total_hits += list.size()

	feedback_label.text = "Дробь: попаданий %d из %d" % [total_hits, pellets]
	feedback_remaining = 0.8
	apply_recoil()
	weapon_mesh.position.z += 0.05 if aiming else 0.12


func apply_pellet(target: Node, pellet: Dictionary, power: float, combat: Node, volley_power: float = 0.0) -> void:
	if not is_instance_valid(target) or float(target.get_meta("target_hp", 0.0)) <= 0.0:
		return
	var shot_direction: Vector3 = pellet["dir"]
	var dealt: float = damage
	if target.has_method("register_hit"):
		dealt = damage * float(target.call("register_hit", pellet["pos"], damage, String(pellet["part"]), shot_direction, power))
	var hp: float = float(target.get_meta("target_hp")) - dealt
	target.set_meta("target_hp", hp)
	if hp <= 0.0:
		if target is CharacterBody3D and not target.is_queued_for_deletion() and combat != null:
			combat.register_kill()
		if target.has_method("die"):
			target.call("die", shot_direction)
		else:
			target.queue_free()
		if target.has_method("launch_corpse"):
			target.call("launch_corpse", shot_direction, volley_power)


func spawn_pellet_mark(hit: Dictionary) -> void:
	var collider := hit["collider"] as Node
	if collider != null and (collider.has_meta("hit_owner") or collider.has_meta("target_hp")):
		return
	spawn_hole(hit["position"], hit["normal"], collider)


var shotgun_node: Node3D
var shotgun_muzzle: Marker3D
var pistol_muzzle: Node3D


func shotgun_part(size: Vector3, at: Vector3, color: Color, tilt_degrees: float = 0.0) -> void:
	var part := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	part.mesh = box
	part.position = at
	part.rotation_degrees.x = tilt_degrees
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	part.material_override = material
	shotgun_node.add_child(part)


const SHOTGUN_HINGE := Vector3(0.0, 0.016, -0.035)
const CHAMBER_LOCAL: Array = [Vector3(-0.0126, 0.0205, 0.0655), Vector3(0.0126, 0.0205, 0.0655)]
const SHOTGUN_OPEN_DEGREES: float = 28.0
var barrels_node: Node3D
var fresh_shells: Array = []
var spent_shells: Array = []
var shell_clicked: Array = [false, false]


func make_material(color: Color, metallic: float = 0.0, roughness: float = 0.7) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	return material


func gun_box(parent: Node3D, size: Vector3, at: Vector3, material: Material, tilt_degrees: float = 0.0) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	part.mesh = box
	part.position = at
	part.rotation_degrees.x = tilt_degrees
	part.material_override = material
	parent.add_child(part)
	return part


func gun_cylinder(parent: Node3D, radius: float, length: float, at: Vector3, material: Material, axis: int = 2, sides: int = 14) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = length
	cylinder.radial_segments = sides
	cylinder.rings = 1
	part.mesh = cylinder
	part.position = at
	if axis == 2:
		part.rotation_degrees.x = 90.0
	elif axis == 0:
		part.rotation_degrees.z = 90.0
	part.material_override = material
	parent.add_child(part)
	return part


func make_shell(spent: bool) -> Node3D:
	var shell := Node3D.new()
	var hull_color := Color(0.78, 0.07, 0.05) if not spent else Color(0.42, 0.05, 0.04)
	var hull := make_material(hull_color, 0.0, 0.45)
	var crimp := make_material(hull_color.darkened(0.3), 0.0, 0.6)
	var cap := make_material(Color(0.93, 0.93, 0.9), 0.3, 0.4)
	var rim := make_material(Color(0.7, 0.7, 0.68), 0.3, 0.3)
	var primer := make_material(Color(0.5, 0.5, 0.5), 0.3, 0.4)
	gun_cylinder(shell, 0.0092, 0.048, Vector3(0.0, -0.038, 0.0), hull, 1, 14)
	gun_cylinder(shell, 0.0075, 0.003, Vector3(0.0, -0.0635, 0.0), crimp, 1, 12)
	gun_cylinder(shell, 0.0102, 0.014, Vector3(0.0, -0.007, 0.0), cap, 1, 14)
	gun_cylinder(shell, 0.0113, 0.0022, Vector3(0.0, -0.0011, 0.0), rim, 1, 14)
	gun_cylinder(shell, 0.0035, 0.0012, Vector3(0.0, 0.0006, 0.0), primer, 1, 8)
	return shell


func gun_profile(parent: Node3D, points: Array, width: float, material: Material, at: Vector3 = Vector3.ZERO) -> CSGPolygon3D:
	var csg := CSGPolygon3D.new()
	csg.polygon = PackedVector2Array(points)
	csg.mode = CSGPolygon3D.MODE_DEPTH
	csg.depth = width
	csg.material = material
	csg.rotation_degrees.y = -90.0
	csg.position = at + Vector3(-width * 0.5, 0.0, 0.0)
	parent.add_child(csg)
	return csg


func gun_section(parent: Node3D, points: Array, length: float, material: Material, at: Vector3) -> CSGPolygon3D:
	var csg := CSGPolygon3D.new()
	csg.polygon = PackedVector2Array(points)
	csg.mode = CSGPolygon3D.MODE_DEPTH
	csg.depth = length
	csg.material = material
	csg.position = at
	parent.add_child(csg)
	return csg


var chamber_points: Array = [CHAMBER_LOCAL[0], CHAMBER_LOCAL[1]]
var spent_ejected: Array = [false, false]
var reload_total: float = 1.5
var reload_start_p: float = 0.0
var session_fired: int = 0
var unloaded_store: Dictionary = {}


func build_shotgun_model() -> void:
	# drop_v2
	if load_shotgun_scene():
		return
	pistol_muzzle = muzzle_node
	shotgun_node = Node3D.new()
	shotgun_node.visible = false
	shotgun_node.position = Vector3(0.0, 0.0, -0.22)
	weapon_mesh.add_child(shotgun_node)

	var blued := make_material(Color(0.17, 0.18, 0.22), 0.35, 0.4)
	var steel := make_material(Color(0.52, 0.54, 0.58), 0.35, 0.35)
	var plate := make_material(Color(0.66, 0.68, 0.72), 0.35, 0.3)
	var brass := make_material(Color(0.85, 0.65, 0.22), 0.4, 0.35)
	var wood := make_material(Color(0.42, 0.24, 0.1), 0.0, 0.5)
	var wood_dark := make_material(Color(0.30, 0.16, 0.07), 0.0, 0.55)
	var rubber := make_material(Color(0.08, 0.08, 0.08), 0.0, 0.9)
	var black := make_material(Color(0.0, 0.0, 0.0), 0.0, 1.0)
	var bead := make_material(Color(0.95, 0.95, 0.88), 0.0, 0.4)

	gun_box(shotgun_node, Vector3(0.058, 0.044, 0.09), Vector3(0.0, 0.028, 0.075), steel)
	gun_box(shotgun_node, Vector3(0.050, 0.022, 0.075), Vector3(0.0, 0.011, -0.0075), steel)
	gun_box(shotgun_node, Vector3(0.0605, 0.034, 0.07), Vector3(0.0, 0.027, 0.085), plate)
	gun_box(shotgun_node, Vector3(0.0615, 0.003, 0.07), Vector3(0.0, 0.0505, 0.085), steel)
	gun_cylinder(shotgun_node, 0.0055, 0.062, SHOTGUN_HINGE, brass, 0)
	gun_box(shotgun_node, Vector3(0.006, 0.003, 0.034), Vector3(0.0, 0.0535, 0.105), brass)
	gun_box(shotgun_node, Vector3(0.008, 0.003, 0.012), Vector3(0.0, 0.0535, 0.128), steel)
	for side in [-1.0, 1.0]:
		var sx: float = float(side) * 0.0312
		gun_cylinder(shotgun_node, 0.0045, 0.002, Vector3(sx, 0.027, 0.065), brass, 0, 12)
		gun_cylinder(shotgun_node, 0.0045, 0.002, Vector3(sx, 0.027, 0.105), brass, 0, 12)

	gun_box(shotgun_node, Vector3(0.006, 0.004, 0.062), Vector3(0.0, -0.016, 0.082), steel)
	gun_box(shotgun_node, Vector3(0.006, 0.026, 0.004), Vector3(0.0, -0.002, 0.051), steel)
	gun_box(shotgun_node, Vector3(0.006, 0.026, 0.004), Vector3(0.0, -0.002, 0.113), steel)
	gun_box(shotgun_node, Vector3(0.004, 0.018, 0.006), Vector3(0.0, -0.001, 0.070), brass)
	gun_box(shotgun_node, Vector3(0.004, 0.018, 0.006), Vector3(0.0, -0.001, 0.090), brass)

	var stock_profile: Array = [
		Vector2(0.12, 0.064), Vector2(0.19, 0.050), Vector2(0.27, 0.030),
		Vector2(0.357, 0.012), Vector2(0.340, -0.088), Vector2(0.27, -0.066),
		Vector2(0.20, -0.030), Vector2(0.165, -0.020), Vector2(0.12, 0.004),
	]
	gun_profile(shotgun_node, stock_profile, 0.040, wood)
	gun_box(shotgun_node, Vector3(0.0415, 0.018, 0.05), Vector3(0.0, 0.032, 0.165), wood_dark)
	gun_box(shotgun_node, Vector3(0.042, 0.108, 0.010), Vector3(0.0, -0.038, 0.3485), rubber, 9.6)

	barrels_node = Node3D.new()
	barrels_node.position = SHOTGUN_HINGE
	shotgun_node.add_child(barrels_node)
	for side in [-1.0, 1.0]:
		var bx: float = float(side) * 0.0126
		gun_cylinder(barrels_node, 0.0125, 0.46, Vector3(bx, 0.0205, -0.165), blued, 2, 20)
		gun_cylinder(barrels_node, 0.0136, 0.014, Vector3(bx, 0.0205, -0.388), blued, 2, 20)
		gun_cylinder(barrels_node, 0.0104, 0.0016, Vector3(bx, 0.0205, -0.3962), black, 2, 16)
		gun_cylinder(barrels_node, 0.0108, 0.0016, Vector3(bx, 0.0205, 0.0662), black, 2, 16)
	gun_box(barrels_node, Vector3(0.054, 0.030, 0.06), Vector3(0.0, 0.0205, 0.035), blued)
	gun_box(barrels_node, Vector3(0.011, 0.0035, 0.43), Vector3(0.0, 0.0345, -0.15), steel)
	gun_box(barrels_node, Vector3(0.005, 0.006, 0.005), Vector3(0.0, 0.0395, -0.37), bead)

	var forend_section: Array = [
		Vector2(-0.022, 0.012), Vector2(-0.023, 0.000), Vector2(-0.017, -0.012),
		Vector2(-0.008, -0.017), Vector2(0.008, -0.017), Vector2(0.017, -0.012),
		Vector2(0.023, 0.000), Vector2(0.022, 0.012),
	]
	gun_section(barrels_node, forend_section, 0.17, wood_dark, Vector3(0.0, 0.0, -0.05))
	gun_box(barrels_node, Vector3(0.040, 0.020, 0.012), Vector3(0.0, -0.002, -0.226), steel)

	for i in range(2):
		var fresh := make_shell(false)
		fresh.rotation_degrees.x = 90.0
		fresh.visible = false
		barrels_node.add_child(fresh)
		fresh_shells.append(fresh)
		var spent := make_shell(true)
		spent.rotation_degrees.x = 90.0
		spent.visible = false
		shotgun_node.add_child(spent)
		spent_shells.append(spent)

	shotgun_muzzle = Marker3D.new()
	shotgun_muzzle.position = Vector3(0.0, 0.0365, -0.43)
	shotgun_node.add_child(shotgun_muzzle)


func update_shotgun_pose(_delta: float) -> void:
	if shotgun_node == null or not shotgun_node.visible or barrels_node == null:
		return
	var reloading: bool = reload_remaining > 0.0
	var p: float = reload_progress() if reloading else 0.0
	var open_amount: float = 0.0
	if reloading:
		open_amount = smoothstep(0.0, 0.14, reload_raw()) * (1.0 - smoothstep(0.90, 1.0, p))
	barrels_node.rotation.x = -deg_to_rad(SHOTGUN_OPEN_DEGREES) * open_amount

	var fired: int = session_fired if reloading else clampi(magazine - ammo, 0, 2)
	for i in range(2):
		var chamber: Vector3 = chamber_points[i]
		var was_fired: bool = i < fired

		var spent: Node3D = spent_shells[i]
		var spent_visible: bool = reloading and was_fired and p >= 0.07 and not bool(spent_ejected[i])
		spent.visible = spent_visible
		if spent_visible:
			var pull: float = smoothstep(0.10, 0.17, p)
			spent.position = barrels_node.transform * (chamber + Vector3(0.0, 0.0, 0.03 * pull))
			spent.rotation = Vector3(deg_to_rad(90.0) + barrels_node.rotation.x, 0.0, 0.0)
			if p >= 0.17:
				spent_ejected[i] = true
				spent.visible = false
				eject_shotgun_shell(i, spent)

		var fresh: Node3D = fresh_shells[i]
		if was_fired:
			var order: int = fired - 1 - i
			var begin: float = 0.46 + 0.16 * float(order)
			var k: float = smoothstep(begin, begin + 0.17, p)
			var shown: bool = reloading and p >= begin - 0.04 and p < 0.96
			fresh.visible = shown
			if shown:
				var stage_point: Vector3 = chamber + Vector3(0.0, 0.0, 0.05)
				var start_point: Vector3 = chamber + Vector3(0.03 + 0.02 * float(i), -0.075, 0.2)
				if k < 0.65:
					var u: float = smoothstep(0.0, 1.0, k / 0.65)
					fresh.position = start_point.lerp(stage_point, u)
					fresh.rotation_degrees = Vector3(90.0, 0.0, 0.0)
				else:
					fresh.position = stage_point.lerp(chamber, (k - 0.65) / 0.35)
					fresh.rotation_degrees = Vector3(90.0, 0.0, 0.0)
				if k >= 1.0 and not bool(shell_clicked[i]):
					shell_clicked[i] = true
					ammo = mini(magazine, ammo + 1)
					reload_audio.play()
		else:
			fresh.visible = reloading and open_amount > 0.05
			fresh.position = chamber
			fresh.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	if not reloading:
		shell_clicked = [false, false]
		if not bool(unloaded_store.get(weapon_id, false)):
			spent_ejected = [false, false]


func dump_shotgun_parts() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if barrels_node == null:
		return
	var inv := barrels_node.global_transform.affine_inverse()
	for node in barrels_node.find_children("*", "VisualInstance3D", true, false):
		var inst := node as VisualInstance3D
		var box: AABB = (inv * inst.global_transform) * inst.get_aabb()
		print("[parts] %s | %s | vis=%s | z %.4f..%.4f | y %.4f..%.4f" % [
			str(barrels_node.get_path_to(inst)), inst.get_class(), str(inst.visible),
			box.position.z, box.end.z, box.position.y, box.end.y])


func fillet_polygon(points: PackedVector2Array, radii: Array, steps: int = 6) -> PackedVector2Array:
	var out := PackedVector2Array()
	var count: int = points.size()
	for i in range(count):
		var v: Vector2 = points[i]
		var r: float = float(radii[i])
		if r <= 0.0:
			out.append(v)
			continue
		var prev_v: Vector2 = points[(i + count - 1) % count]
		var next_v: Vector2 = points[(i + 1) % count]
		var a: Vector2 = (prev_v - v).normalized()
		var b: Vector2 = (next_v - v).normalized()
		var theta: float = acos(clampf(a.dot(b), -1.0, 1.0))
		var limit: float = minf(prev_v.distance_to(v), next_v.distance_to(v)) * 0.49
		var tangent: float = minf(r / tan(theta * 0.5), limit)
		var radius: float = tangent * tan(theta * 0.5)
		var center: Vector2 = v + (a + b).normalized() * (radius / sin(theta * 0.5))
		var start: Vector2 = v + a * tangent
		var finish: Vector2 = v + b * tangent
		var a1: float = (start - center).angle()
		var delta: float = wrapf((finish - center).angle() - a1, -PI, PI)
		for k in range(steps + 1):
			var ang: float = a1 + delta * float(k) / float(steps)
			out.append(center + Vector2(cos(ang), sin(ang)) * radius)
	return out


func trapezoid_profile(bottom_hw: float, top_hw: float, y0: float, y1: float, r_top: float, r_bottom: float) -> PackedVector2Array:
	var pts := PackedVector2Array([
		Vector2(-bottom_hw, y0), Vector2(bottom_hw, y0),
		Vector2(top_hw, y1), Vector2(-top_hw, y1),
	])
	return fillet_polygon(pts, [r_bottom, r_bottom, r_top, r_top], 6)


func rounded_rect_profile(width: float, height: float, radius: float) -> PackedVector2Array:
	var hw: float = width * 0.5
	var hh: float = height * 0.5
	var pts := PackedVector2Array([
		Vector2(-hw, -hh), Vector2(hw, -hh), Vector2(hw, hh), Vector2(-hw, hh),
	])
	return fillet_polygon(pts, [radius, radius, radius, radius], 5)


func profile_half_width(profile: PackedVector2Array, y: float) -> float:
	var best: float = 0.0
	var n: int = profile.size()
	for i in range(n):
		var p: Vector2 = profile[i]
		var q: Vector2 = profile[(i + 1) % n]
		if (p.y - y) * (q.y - y) <= 0.0 and absf(q.y - p.y) > 0.00001:
			var t: float = (y - p.y) / (q.y - p.y)
			best = maxf(best, lerpf(p.x, q.x, t))
	return best


func prism_rings(profile: PackedVector2Array, z0: float, z1: float, origin: Vector3) -> Array:
	var rings: Array = []
	for z in [z0, z1]:
		var ring := PackedVector3Array()
		for p in profile:
			ring.append(Vector3(p.x - origin.x, p.y - origin.y, float(z) - origin.z))
		rings.append(ring)
	return rings


func loft_mesh(rings: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var m: int = (rings[0] as PackedVector3Array).size()
	for s in range(rings.size() - 1):
		var r0: PackedVector3Array = rings[s]
		var r1: PackedVector3Array = rings[s + 1]
		for i in range(m):
			var j: int = (i + 1) % m
			st.add_vertex(r0[i])
			st.add_vertex(r1[i])
			st.add_vertex(r1[j])
			st.add_vertex(r0[i])
			st.add_vertex(r1[j])
			st.add_vertex(r0[j])
	st.set_smooth_group(-1)
	for end_index in [0, rings.size() - 1]:
		var ring: PackedVector3Array = rings[end_index]
		var center := Vector3.ZERO
		for p in ring:
			center += p
		center /= float(m)
		for i in range(m):
			var j2: int = (i + 1) % m
			st.add_vertex(center)
			st.add_vertex(ring[i])
			st.add_vertex(ring[j2])
	st.generate_normals()
	return st.commit()


func make_two_sided(node: MeshInstance3D) -> void:
	var material := node.material_override as StandardMaterial3D
	if material == null:
		return
	var copy := material.duplicate() as StandardMaterial3D
	copy.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = copy


func hermite_slope(points: Array, i: int) -> float:
	var n: int = points.size()
	var a: Vector2 = points[maxi(i - 1, 0)]
	var b: Vector2 = points[mini(i + 1, n - 1)]
	return (b.y - a.y) / (b.x - a.x)


func hermite_value(points: Array, x: float) -> float:
	var n: int = points.size()
	var i: int = 0
	while i < n - 2 and x > (points[i + 1] as Vector2).x:
		i += 1
	var p0: Vector2 = points[i]
	var p1: Vector2 = points[i + 1]
	var h: float = p1.x - p0.x
	var t: float = clampf((x - p0.x) / h, 0.0, 1.0)
	var t2: float = t * t
	var t3: float = t2 * t
	var m0: float = hermite_slope(points, i)
	var m1: float = hermite_slope(points, i + 1)
	return (2.0 * t3 - 3.0 * t2 + 1.0) * p0.y + (t3 - 2.0 * t2 + t) * h * m0 \
		+ (-2.0 * t3 + 3.0 * t2) * p1.y + (t3 - t2) * h * m1


func build_stock_mesh() -> ArrayMesh:
	var top: Array = [Vector2(0.115, 0.062), Vector2(0.19, 0.050), Vector2(0.27, 0.030), Vector2(0.35, 0.013)]
	var bottom: Array = [Vector2(0.115, 0.020), Vector2(0.16, -0.008), Vector2(0.22, -0.040), Vector2(0.27, -0.062), Vector2(0.35, -0.092)]
	var widths: Array = [Vector2(0.115, 0.034), Vector2(0.18, 0.030), Vector2(0.27, 0.034), Vector2(0.35, 0.038)]
	var rings: Array = []
	var stations: int = 26
	for s in range(stations + 1):
		var z: float = lerpf(0.115, 0.35, float(s) / float(stations))
		var y_top: float = hermite_value(top, z)
		var y_bot: float = hermite_value(bottom, z)
		var w: float = hermite_value(widths, z)
		var h: float = y_top - y_bot
		var mid: float = (y_top + y_bot) * 0.5
		var section := rounded_rect_profile(w, h, minf(w, h) * 0.45)
		var ring := PackedVector3Array()
		for p in section:
			ring.append(Vector3(p.x, p.y + mid, z))
		rings.append(ring)
	return loft_mesh(rings)


func refine_shotgun_shapes(model: Node3D) -> void:
	var body := model.get_node_or_null("Receiver/Body") as MeshInstance3D
	if body != null:
		var profile := trapezoid_profile(0.031, 0.022, 0.006, 0.052, 0.010, 0.004)
		body.mesh = loft_mesh(prism_rings(profile, 0.03, 0.12, body.position))
		make_two_sided(body)
		for part_name in ["SidePlates", "TopStrap"]:
			var hidden := model.get_node_or_null("Receiver/" + String(part_name)) as Node3D
			if hidden != null:
				hidden.visible = false
		var receiver := model.get_node_or_null("Receiver")
		if receiver != null:
			for child in receiver.get_children():
				var screw := child as MeshInstance3D
				if screw != null and screw.mesh is CylinderMesh:
					var cyl := screw.mesh as CylinderMesh
					if absf(cyl.height - 0.002) < 0.0003 and absf(cyl.top_radius - 0.0045) < 0.0005:
						screw.position.x = signf(screw.position.x) * (profile_half_width(profile, screw.position.y) + 0.0007)

	var action := model.get_node_or_null("Receiver/ActionBar") as MeshInstance3D
	if action != null and action.mesh is BoxMesh:
		var box: Vector3 = (action.mesh as BoxMesh).size
		var section := rounded_rect_profile(box.x, box.y, 0.008)
		action.mesh = loft_mesh(prism_rings(section, -box.z * 0.5, box.z * 0.5, Vector3.ZERO))
		make_two_sided(action)

	var wood := model.get_node_or_null("Stock/StockWood") as MeshInstance3D
	if wood != null:
		wood.mesh = build_stock_mesh()
		make_two_sided(wood)

	var pad := model.get_node_or_null("Stock/ButtPad") as MeshInstance3D
	if pad != null and pad.mesh is BoxMesh:
		var pb: Vector3 = (pad.mesh as BoxMesh).size
		var pad_section := rounded_rect_profile(pb.x, pb.y, 0.014)
		pad.mesh = loft_mesh(prism_rings(pad_section, -pb.z * 0.5, pb.z * 0.5, Vector3.ZERO))
		make_two_sided(pad)


func reload_raw() -> float:
	var total: float = reload_total if reload_total > 0.0 else reload_duration
	if reload_remaining <= 0.0 or total <= 0.0:
		return 1.0
	return clampf(1.0 - reload_remaining / total, 0.0, 1.0)


func begin_reload() -> void:
	reload_start_p = 0.0
	var scale_factor: float = reload_time_scale()
	session_fired = clampi(magazine - ammo, 0, 2)
	if bool(unloaded_store.get(weapon_id, false)):
		reload_start_p = float(weapon_stats.get("resume_point", 0.4))
		scale_factor *= 1.0 - reload_start_p
		if model_kind() == "shotgun":
			spent_ejected = [true, true]
	reload_total = reload_duration * scale_factor
	reload_remaining = reload_total


func update_reload_flags() -> void:
	if reload_remaining <= 0.0 or bool(unloaded_store.get(weapon_id, false)):
		return
	var point: float = float(weapon_stats.get("unload_point", -1.0))
	if point < 0.0 or reload_progress() < point:
		return
	if model_kind() == "shotgun" and session_fired <= 0:
		return
	unloaded_store[weapon_id] = true
	if model_kind() != "shotgun":
		ammo = 0


func reload_time_scale() -> float:
	if model_kind() == "shotgun" and magazine - ammo == 1:
		return 0.7
	return 1.0


func rounded_profile(width: float, height: float, radius: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var hw: float = width * 0.5
	var hh: float = height * 0.5
	var r: float = minf(radius, minf(hw, hh) * 0.9)
	points.append(Vector2(-hw, -hh))
	points.append(Vector2(hw, -hh))
	for step in range(7):
		var a: float = float(step) / 6.0 * PI * 0.5
		points.append(Vector2(hw - r + cos(a) * r, hh - r + sin(a) * r))
	for step in range(7):
		var b: float = PI * 0.5 + float(step) / 6.0 * PI * 0.5
		points.append(Vector2(-hw + r + cos(b) * r, hh - r + sin(b) * r))
	return points


func rebuild_breech_block(barrels: Node3D) -> void:
	var block := barrels.get_node_or_null("BreechBlock") as MeshInstance3D
	if block == null or not (block.mesh is BoxMesh):
		return
	var size: Vector3 = (block.mesh as BoxMesh).size
	var tubes: Array[MeshInstance3D] = []
	for child in barrels.get_children():
		var inst := child as MeshInstance3D
		if inst == null or not (inst.mesh is CylinderMesh):
			continue
		var cyl := inst.mesh as CylinderMesh
		if cyl.height > 0.3:
			tubes.append(inst)
		elif absf(cyl.height - 0.0016) < 0.0002 and inst.position.z > 0.0:
			barrels.remove_child(inst)
			inst.free()
	if tubes.size() < 2:
		return
	if tubes[0].position.x > tubes[1].position.x:
		tubes.reverse()

	var hole_radius: float = 0.0115
	var hole_depth: float = 0.0115
	var hx: float = (absf(tubes[0].position.x) + absf(tubes[1].position.x)) * 0.5
	var cy: float = block.position.y
	var face: float = block.position.z + size.z * 0.5
	var floor_z: float = face - hole_depth

	var cut_z: float = floor_z - 0.002
	for tube in tubes:
		var tube_mesh := (tube.mesh as CylinderMesh).duplicate() as CylinderMesh
		var before: AABB = tube.transform * tube_mesh.get_aabb()
		var axis_scale: float = maxf(0.0001, tube.transform.basis.y.length())
		tube_mesh.height = (cut_z - before.position.z) / axis_scale
		tube.mesh = tube_mesh
		tube.position.z = (before.position.z + cut_z) * 0.5
		var after: AABB = tube.transform * tube_mesh.get_aabb()
		print("[tube] %s z %.4f..%.4f -> %.4f..%.4f scale=%.3f" % [
			str(tube.name), before.position.z, before.end.z, after.position.z, after.end.z, axis_scale])
	for child in barrels.get_children():
		var stray := child as MeshInstance3D
		if stray == null or tubes.has(stray) or not (stray.mesh is CylinderMesh):
			continue
		var stray_mesh := stray.mesh as CylinderMesh
		if stray_mesh.height < 0.03 and stray.position.z > floor_z - 0.02:
			stray.visible = false
	print("[breech] face=%.4f floor=%.4f cut=%.4f tubes=%d" % [face, floor_z, cut_z, tubes.size()])

	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.03, 0.03, 0.035)
	dark.roughness = 0.9

	var csg := CSGCombiner3D.new()
	csg.name = "BreechBlockCSG"
	csg.use_collision = false
	var profile := CSGPolygon3D.new()
	profile.polygon = trapezoid_profile(size.x * 0.5 + 0.003, size.x * 0.5 - 0.004, -size.y * 0.5, size.y * 0.5, 0.009, 0.003)
	profile.mode = CSGPolygon3D.MODE_DEPTH
	profile.depth = size.z
	profile.position = Vector3(0.0, cy, face)
	profile.material = block.material_override
	csg.add_child(profile)
	for sx in [-hx, hx]:
		var hole := CSGCylinder3D.new()
		hole.operation = CSGShape3D.OPERATION_SUBTRACTION
		hole.radius = hole_radius
		hole.height = hole_depth + 0.004
		hole.sides = 20
		hole.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		hole.position = Vector3(sx, cy - 0.002, face - hole_depth * 0.5 + 0.002)
		hole.material = dark
		csg.add_child(hole)
	barrels.add_child(csg)
	barrels.remove_child(block)
	block.free()

	var seat_z: float = face - 0.0015
	chamber_points = [Vector3(-hx, cy - 0.002, seat_z), Vector3(hx, cy - 0.002, seat_z)]


func eject_shotgun_shell(index: int, spent: Node3D) -> void:
	var casing := Node3D.new()
	casing.set_script(CasingScript)
	get_tree().current_scene.add_child(casing)
	var visual := spent.duplicate() as Node3D
	visual.rotation = Vector3.ZERO
	visual.position = Vector3.ZERO
	visual.visible = true
	casing.add_child(visual)
	var model_scale: float = shotgun_node.scale.x
	casing.global_position = spent.global_position
	casing.global_rotation = spent.global_rotation
	casing.scale = Vector3.ONE * model_scale
	casing.set("rest_height", 0.0113 * model_scale)

	var axes := camera.global_basis
	var side: float = -1.0 if index == 0 else 1.0
	var launch_velocity: Vector3 = axes.x * (side * randf_range(0.2, 0.7) + randf_range(0.6, 1.2)) \
		+ axes.y * randf_range(1.0, 1.7) \
		+ axes.z * randf_range(0.8, 1.5)
	if player != null:
		launch_velocity += player.velocity * 0.5
	casing.call("launch", launch_velocity)


func attach_muzzle_effects(target: Node3D) -> void:
	if target == null:
		return
	for node in [muzzle_light, muzzle_flash, gas_particles]:
		if node != null and node.get_parent() != target:
			node.reparent(target, false)
	muzzle_node = target


func update_weapon_model() -> void:
	if shotgun_node == null:
		return
	var kind: String = model_kind()
	var use_shotgun: bool = kind == "shotgun"
	var active_blank: Node3D = blank_nodes.get(weapon_id) as Node3D
	shotgun_node.position = Vector3.ZERO
	shotgun_node.scale = Vector3.ONE * float(Weapons.DATA["shotgun"].get("model_scale", 1.0))
	for child in weapon_mesh.get_children():
		if child is Node3D and child != shotgun_node:
			var node := child as Node3D
			if blank_nodes.values().has(node):
				node.visible = node == active_blank
			else:
				node.visible = kind == "pistol"
	shotgun_node.visible = use_shotgun
	if active_blank != null:
		attach_muzzle_effects(blank_muzzles[weapon_id])
	else:
		attach_muzzle_effects(shotgun_muzzle if use_shotgun else pistol_muzzle)


func load_shotgun_scene() -> bool:
	var path := "res://weapons/double_barrel/double_barrel_model.tscn"
	if not ResourceLoader.exists(path):
		return false
	var scene := load(path) as PackedScene
	if scene == null:
		return false
	var model := scene.instantiate() as Node3D
	if model == null:
		return false
	var barrels := model.get_node_or_null("Barrels") as Node3D
	var muzzle := model.get_node_or_null("Muzzle") as Marker3D
	var fresh_a := model.get_node_or_null("Barrels/FreshShell0") as Node3D
	var fresh_b := model.get_node_or_null("Barrels/FreshShell1") as Node3D
	var spent_a := model.get_node_or_null("SpentShell0") as Node3D
	var spent_b := model.get_node_or_null("SpentShell1") as Node3D
	if barrels == null or muzzle == null or fresh_a == null or fresh_b == null or spent_a == null or spent_b == null:
		push_warning("В shotgun_model.tscn не хватает узлов, использую модель из кода")
		model.free()
		return false
	pistol_muzzle = muzzle_node
	shotgun_node = model
	shotgun_node.visible = false
	shotgun_node.position = Vector3(0.0, 0.0, -0.22)
	weapon_mesh.add_child(shotgun_node)
	barrels_node = barrels
	shotgun_muzzle = muzzle
	var front_local: float = 0.0
	for child in barrels.get_children():
		var tube := child as MeshInstance3D
		if tube != null and tube.mesh is CylinderMesh and (tube.mesh as CylinderMesh).height > 0.3:
			front_local = minf(front_local, tube.position.z - (tube.mesh as CylinderMesh).height * 0.5)
	if front_local < -0.1:
		muzzle.position = Vector3(0.0, barrels.position.y + 0.0205, barrels.position.z + front_local - 0.01)
		for child in barrels.get_children():
			var bore := child as MeshInstance3D
			if bore != null and bore.mesh is CylinderMesh:
				var bore_mesh := bore.mesh as CylinderMesh
				if absf(bore_mesh.height - 0.0016) < 0.0002 and absf(bore_mesh.top_radius - 0.0104) < 0.0003:
					bore.position.z = front_local - 0.0007
	var shell_zfix: float = 0.0003
	for shell in [fresh_a, fresh_b, spent_a, spent_b]:
		for part_name in ["Rim", "Primer"]:
			var part := shell.get_node_or_null(part_name) as Node3D
			if part != null:
				part.position.y += shell_zfix
	refine_shotgun_shapes(model)
	rebuild_breech_block(barrels)
	dump_shotgun_parts()
	fresh_shells = [fresh_a, fresh_b]
	spent_shells = [spent_a, spent_b]
	return true


func init_wear_state() -> void:
	for id in Weapons.DATA.keys():
		wear_store[id] = 0.0
		jam_state[id] = false
		shots_fresh[id] = 0
		since_jam[id] = 99
		last_fired[id] = -100.0


func is_jammed() -> bool:
	return bool(jam_state.get(weapon_id, false))


func jam_chance_for(id: String) -> float:
	var stats: Dictionary = Weapons.DATA[id]
	var wear: float = float(wear_store.get(id, 0.0))
	var tiers: Array = stats["wear_tiers"]
	var chances: Array = stats["jam_chances"]
	var chance: float = 0.0
	for i in range(tiers.size()):
		if wear >= float(tiers[i]):
			chance = float(chances[i])
	return chance


func zombie_too_close() -> bool:
	for zombie in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(zombie) and (zombie as Node3D).global_position.distance_to(player.global_position) < JAM_SAFE_DISTANCE:
			return true
	return false


func roll_jam() -> bool:
	if int(shots_fresh.get(weapon_id, 0)) < int(weapon_stats["jam_grace"]):
		return false
	if int(since_jam.get(weapon_id, 99)) < JAM_COOLDOWN_SHOTS:
		return false
	var chance: float = jam_chance_for(weapon_id)
	if chance <= 0.0 or randf() >= chance or zombie_too_close():
		return false
	jam_state[weapon_id] = true
	since_jam[weapon_id] = 0
	empty_audio.play()
	cooldown = 0.4
	feedback_label.text = "ЗАКЛИНИЛО — перезарядка (R)"
	feedback_remaining = 2.0
	return true


func add_wear() -> void:
	var added: float = float(weapon_stats["wear_per_shot"])
	wear_store[weapon_id] = minf(WEAR_CAP, float(wear_store.get(weapon_id, 0.0)) + added)
	last_fired[weapon_id] = Time.get_ticks_msec() / 1000.0
	shots_fresh[weapon_id] = int(shots_fresh.get(weapon_id, 0)) + 1
	since_jam[weapon_id] = int(since_jam.get(weapon_id, 99)) + 1


func clear_jam_after_reload() -> void:
	jam_state[weapon_id] = false
	shots_fresh[weapon_id] = 0


func apply_maintenance(fraction: float) -> void:
	for id in wear_store.keys():
		wear_store[id] = float(wear_store[id]) * (1.0 - clampf(fraction, 0.0, 1.0))


func check_stage_change() -> void:
	var combat := get_tree().current_scene.get_node_or_null("Combat")
	if combat == null:
		return
	var value: Variant = combat.get("stage_number")
	if value == null:
		return
	var stage: int = int(value)
	if stage != last_stage_seen:
		last_stage_seen = stage
		apply_maintenance(STAGE_RECOVERY)


func update_wear(delta: float) -> void:
	check_stage_change()
	var now: float = Time.get_ticks_msec() / 1000.0
	for id in Weapons.DATA.keys():
		var stats: Dictionary = Weapons.DATA[id]
		var current: float = float(wear_store.get(id, 0.0))
		if current > 0.0:
			var rate: float = 0.0
			if id == weapon_id:
				if now - float(last_fired.get(id, -100.0)) > WEAR_REST_DELAY:
					rate = float(stats["cool_idle"])
			else:
				rate = float(stats["cool_holstered"])
			wear_store[id] = maxf(0.0, current - rate * delta)
	update_wear_label()


func update_wear_label() -> void:
	if wear_label == null:
		return
	var wear: float = float(wear_store.get(weapon_id, 0.0))
	var tiers: Array = weapon_stats["wear_tiers"]
	var chance: float = jam_chance_for(weapon_id)
	var color := Color(0.62, 0.85, 0.62)
	if wear >= float(tiers[2]):
		color = Color(0.95, 0.25, 0.2)
	elif wear >= float(tiers[1]):
		color = Color(1.0, 0.55, 0.15)
	elif wear >= float(tiers[0]):
		color = Color(1.0, 0.85, 0.25)
	wear_label.add_theme_color_override("font_color", color)
	if is_jammed():
		wear_label.text = "ЗАКЛИНИЛО"
	else:
		wear_label.text = "Износ %d | клин %d%%" % [int(wear), int(round(chance * 100.0))]


var last_in_category: Dictionary = {}


func model_kind() -> String:
	return String(weapon_stats.get("model", weapon_id))


func select_category(slot: int) -> void:
	var category: String = Weapons.CATEGORIES[slot]
	var owned: Array = []
	for id in Weapons.DATA.keys():
		if unlocked_weapons.has(id) and String(Weapons.DATA[id].get("category", "")) == category:
			owned.append(id)
	if owned.is_empty():
		feedback_label.text = "%s: нет оружия" % String(Weapons.CATEGORY_NAMES[category])
		feedback_remaining = 1.0
		return
	var target: String = String(owned[0])
	if String(weapon_stats.get("category", "")) == category:
		target = String(owned[(owned.find(weapon_id) + 1) % owned.size()])
	elif owned.has(last_in_category.get(category, "")):
		target = String(last_in_category[category])
	last_in_category[category] = target
	select_weapon(target)


const WeaponBlanks = preload("res://weapons/core/weapon_blanks.gd")
var blank_nodes: Dictionary = {}
var blank_muzzles: Dictionary = {}


func build_blank_models() -> void:
	for id in Weapons.DATA.keys():
		if String(Weapons.DATA[id].get("model", id)) != "blank":
			continue
		var model: Node3D = WeaponModels.build(String(id), weapon_mesh)
		if model == null:
			model = WeaponBlanks.build(String(id))
			weapon_mesh.add_child(model)
		model.visible = false
		blank_nodes[id] = model
		blank_muzzles[id] = model.get_node("Muzzle")


var damage_mult: float = 1.0
var reload_mult: float = 1.0


const WeaponModels = preload("res://weapons/core/weapon_models.gd")
