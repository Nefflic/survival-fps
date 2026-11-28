extends CharacterBody3D

@export var walk_speed: float = 4.0
@export var run_speed: float = 7.0
@export var jump_speed: float = 6.0
@export var mouse_sensitivity: float = 0.002

var camera: Camera3D
var jump_requested: bool = false
var lean: float = 0.0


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
	pistol.set_script(preload("res://scripts/pistol.gd"))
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

	velocity.x = direction.x * speed
	velocity.z = direction.z * speed

	if not is_on_floor():
		velocity.y -= 18.0 * delta
	elif jump_requested:
		velocity.y = jump_speed

	jump_requested = false
	update_lean(delta)
	move_and_slide()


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
	camera.position.x = lerpf(camera.position.x, lean * 0.4 * allowed, blend)
	camera.rotation.z = lerpf(
		camera.rotation.z, -lean * deg_to_rad(10.0) * allowed, blend
	)
