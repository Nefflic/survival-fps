extends CharacterBody3D

@export var walk_speed: float = 3.4
@export var run_speed: float = 6.5
@export var jump_speed: float = 6.0
@export var mouse_sensitivity: float = 0.002

var camera: Camera3D
var jump_requested: bool = false
var lean: float = 0.0
var lean_x: float = 0.0
var lean_roll: float = 0.0
var bob_phase: float = 0.0
var bob_speed: float = 0.0
var breath_time: float = 0.0
var sprinting: bool = false
var unsteady: bool = false
var land_lock: float = 0.0
const BOB_BASE_SCALE: float = 2.25
const STAMINA_DRAIN: float = 20.0
const STAMINA_REGEN: float = 12.0
const STAMINA_REST_DELAY: float = 0.5
const SPRINT_START: float = 20.0
const STAMINA_RESUME: float = 25.0
const JUMP_COST: float = 10.0
var stamina_max: float = 100.0
var stamina: float = 100.0
var stamina_rest: float = 0.0
var exhausted: bool = false
const FLY_SPEED: float = 10.0
const FLY_FAST: float = 40.0
var fly_mode: bool = false


func _ready() -> void:
	collision_mask = 1 | 4
	var shape := CapsuleShape3D.new()
	shape.radius = 0.3
	shape.height = 1.8

	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = 0.9
	add_child(collider)

	camera = Camera3D.new()
	camera.position.y = 1.65
	camera.fov = 85.0
	camera.current = true
	add_child(camera)

	var pistol := Node3D.new()
	pistol.set_script(preload("res://weapons/core/weapon_controller.gd"))
	camera.add_child(pistol)
	setup_stamina_hud()

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if event.physical_keycode == KEY_SPACE:
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				jump_requested = true

	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if event is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			rotate_y(-event.screen_relative.x * mouse_sensitivity)
			camera.rotation.x = clampf(
				camera.rotation.x - event.screen_relative.y * mouse_sensitivity,
				deg_to_rad(-89.0),
				deg_to_rad(89.0)
			)


func _physics_process(delta: float) -> void:
	if fly_mode:
		fly_step(delta)
		return
	var movement := Vector2.ZERO
	var speed := walk_speed

	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		movement.x = float(Input.is_physical_key_pressed(KEY_D)) \
			- float(Input.is_physical_key_pressed(KEY_A))
		movement.y = float(Input.is_physical_key_pressed(KEY_S)) \
			- float(Input.is_physical_key_pressed(KEY_W))

		if Input.is_physical_key_pressed(KEY_SHIFT) and movement != Vector2.ZERO and can_sprint():
			speed = run_speed

	var direction := basis * Vector3(movement.x, 0.0, movement.y)
	direction = direction.normalized()

	var move_scale := 0.9 if movement.y > 0.0 else 1.0
	velocity.x = direction.x * speed * move_scale
	velocity.z = direction.z * speed * move_scale
	sprinting = speed == run_speed and movement != Vector2.ZERO
	update_stamina(delta)

	if not is_on_floor():
		velocity.y -= 18.0 * delta
	elif jump_requested:
		velocity.y = jump_speed
		stamina = maxf(0.0, stamina - JUMP_COST)
		stamina_rest = STAMINA_REST_DELAY
		if sprinting or movement.y > 0.0:
			unsteady = true

	jump_requested = false
	update_lean(delta)
	move_and_slide()
	land_lock = maxf(0.0, land_lock - delta)
	if unsteady and is_on_floor():
		unsteady = false
		land_lock = 0.35


func toggle_fly() -> void:
	fly_mode = not fly_mode
	velocity = Vector3.ZERO
	if fly_mode:
		collision_mask = 0
	else:
		collision_mask = 1 | 4
		global_position.y = 0.1


func fly_step(delta: float) -> void:
	var move := Vector3.ZERO
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		move.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		move.z = float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
		move.y = float(Input.is_physical_key_pressed(KEY_SPACE)) - float(Input.is_physical_key_pressed(KEY_CTRL))
	var dir: Vector3 = camera.global_basis * Vector3(move.x, 0.0, move.z) + Vector3(0.0, move.y, 0.0)
	var speed: float = FLY_FAST if Input.is_physical_key_pressed(KEY_SHIFT) else FLY_SPEED
	velocity = Vector3.ZERO
	jump_requested = false
	global_position += dir.normalized() * speed * delta


func can_sprint() -> bool:
	if exhausted:
		return false
	return sprinting or stamina >= SPRINT_START


func update_stamina(delta: float) -> void:
	if sprinting:
		stamina = maxf(0.0, stamina - STAMINA_DRAIN * delta)
		stamina_rest = STAMINA_REST_DELAY
		if stamina <= 0.0:
			exhausted = true
	else:
		stamina_rest = maxf(0.0, stamina_rest - delta)
		if stamina_rest <= 0.0:
			stamina = minf(stamina_max, stamina + STAMINA_REGEN * delta)
	if exhausted and stamina >= STAMINA_RESUME:
		exhausted = false


func setup_stamina_hud() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 6
	add_child(layer)
	var hud := StaminaHud.new()
	hud.who = self
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(hud)


func update_lean(delta: float) -> void:
	var target := 0.0
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		target = float(Input.is_physical_key_pressed(KEY_E)) \
			- float(Input.is_physical_key_pressed(KEY_Q))

	lean = move_toward(lean, target, delta * 6.0)

	var allowed := 1.0
	var side := signf(lean)
	if side != 0.0:
		var from := global_position + Vector3(0.0, 1.65, 0.0)
		var query := PhysicsRayQueryParameters3D.create(
			from, from + global_basis.x * side * 0.55
		)
		query.exclude = [get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			var distance := from.distance_to(hit["position"])
			allowed = clampf((distance - 0.15) / 0.4, 0.0, 1.0)

	var blend := minf(1.0, delta * 14.0)
	lean_x = lerpf(lean_x, lean * 0.4 * allowed, blend)
	lean_roll = lerpf(lean_roll, -lean * deg_to_rad(10.0) * allowed, blend)

	var factor: float = float(Engine.get_meta("bob_factor", 1.0)) * BOB_BASE_SCALE
	var flat_speed := Vector2(velocity.x, velocity.z).length()
	var walking := is_on_floor() and flat_speed > 0.5 \
		and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED

	bob_speed = move_toward(bob_speed, flat_speed if walking else 0.0, delta * 24.0)
	bob_phase += delta * bob_speed * 1.7
	breath_time += delta

	var moving := clampf(bob_speed / 2.0, 0.0, 1.0)
	var idle := 1.0 - moving

	var bob_y: float = sin(bob_phase * 2.0) * 0.003 * bob_speed
	bob_y += sin(breath_time * 1.6) * 0.0022 * idle
	var bob_x: float = sin(bob_phase) * 0.0015 * bob_speed
	bob_x += sin(breath_time * 0.9 + 1.0) * 0.0012 * idle
	var bob_roll: float = sin(bob_phase) * deg_to_rad(0.35) * (bob_speed / 4.0)
	bob_roll += sin(breath_time * 1.1) * deg_to_rad(0.12) * idle

	camera.position = Vector3(lean_x + bob_x * factor, 1.65 + bob_y * factor, 0.0)
	camera.rotation.z = lean_roll + bob_roll * factor


class StaminaHud extends Control:
	var who: CharacterBody3D
	var shown: float = 0.0

	func _process(delta: float) -> void:
		var busy: bool = false
		if who != null:
			busy = bool(who.get("sprinting")) or float(who.get("stamina")) < float(who.get("stamina_max")) - 0.1
		shown = move_toward(shown, 1.0 if busy else 0.0, delta * (10.0 if busy else 3.0))
		queue_redraw()

	func _draw() -> void:
		if who == null:
			return
		var ratio: float = clampf(float(who.get("stamina")) / float(who.get("stamina_max")), 0.0, 1.0)
		var exhausted_now: bool = bool(who.get("exhausted"))
		if shown <= 0.01:
			return
		var alpha: float = 0.95 * shown
		var color := Color(0.95, 0.85, 0.3, alpha)
		if exhausted_now or ratio < 0.25:
			color = Color(0.95, 0.25, 0.2, alpha)
		var bar_w: float = 150.0
		var bar_h: float = 6.0
		var total: float = bar_w + 12.0 + 14.0
		var x0: float = (size.x - total) * 0.5
		var y0: float = size.y - 88.0
		var back := StyleBoxFlat.new()
		back.bg_color = Color(0.0, 0.0, 0.0, 0.45 * alpha)
		back.set_corner_radius_all(3)
		draw_style_box(back, Rect2(Vector2(x0, y0), Vector2(bar_w, bar_h)))
		var fill_w: float = bar_w * ratio
		if fill_w >= 3.0:
			var fill := StyleBoxFlat.new()
			fill.bg_color = color
			fill.set_corner_radius_all(3)
			draw_style_box(fill, Rect2(Vector2(x0, y0), Vector2(fill_w, bar_h)))
		var ix: float = x0 + bar_w + 12.0
		var iy: float = y0 + bar_h * 0.5
		var bolt := PackedVector2Array([
			Vector2(ix + 8.0, iy - 11.0), Vector2(ix + 1.0, iy + 1.0), Vector2(ix + 6.0, iy + 1.0),
			Vector2(ix + 4.0, iy + 11.0), Vector2(ix + 13.0, iy - 3.0), Vector2(ix + 8.0, iy - 3.0),
		])
		draw_colored_polygon(bolt, color)
