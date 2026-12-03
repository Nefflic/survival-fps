extends CharacterBody3D

@export var walk_speed: float = 4.0
@export var run_speed: float = 7.0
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


func _ready() -> void:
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
	var movement := Vector2.ZERO
	var speed := walk_speed

	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		movement.x = float(Input.is_physical_key_pressed(KEY_D)) \
			- float(Input.is_physical_key_pressed(KEY_A))
		movement.y = float(Input.is_physical_key_pressed(KEY_S)) \
			- float(Input.is_physical_key_pressed(KEY_W))

		if Input.is_physical_key_pressed(KEY_SHIFT):
			speed = run_speed

	var direction := basis * Vector3(movement.x, 0.0, movement.y)
	direction = direction.normalized()

	var move_scale := 0.9 if movement.y > 0.0 else 1.0
	velocity.x = direction.x * speed * move_scale
	velocity.z = direction.z * speed * move_scale
	sprinting = speed == run_speed and movement != Vector2.ZERO

	if not is_on_floor():
		velocity.y -= 18.0 * delta
	elif jump_requested:
		velocity.y = jump_speed
		if sprinting or movement.y > 0.0:
			unsteady = true

	jump_requested = false
	update_lean(delta)
	move_and_slide()
	land_lock = maxf(0.0, land_lock - delta)
	if unsteady and is_on_floor():
		unsteady = false
		land_lock = 0.35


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
