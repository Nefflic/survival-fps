extends CharacterBody3D

var player: CharacterBody3D
var attack_cooldown: float = 0.0
var speed: float = 2.5
var agent: NavigationAgent3D
var path_refresh: float = 0.0
var interest_position: Vector3
var wander_center: Vector3
var sees_player: bool = false
var sense_timer: float = 0.0
var wander_timer: float = 0.0


func _ready() -> void:
	set_meta("target_hp", 100.0)
	wander_center = global_position
	interest_position = global_position

	agent = NavigationAgent3D.new()
	agent.path_desired_distance = 0.3
	agent.target_desired_distance = 0.8
	agent.avoidance_enabled = false
	add_child(agent)

	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.8

	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = 0.9
	add_child(collision)

	var visual := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.35
	mesh.height = 1.8
	visual.mesh = mesh
	visual.position.y = 0.9

	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.35, 0.65, 0.2)
	visual.material_override = material
	add_child(visual)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		return

	if float(player.get_meta("health", 0.0)) <= 0.0:
		return

	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	sense_timer -= delta
	wander_timer -= delta

	if sense_timer <= 0.0:
		sense_timer = 0.2
		sees_player = can_see_player()

		if sees_player:
			interest_position = player.global_position
			wander_center = interest_position

	if not sees_player:
		var to_interest := interest_position - global_position
		to_interest.y = 0.0
		var arrived := to_interest.length() < 0.8
		if is_instance_valid(agent):
			arrived = arrived or agent.is_navigation_finished()

		if arrived and wander_timer <= 0.0:
			interest_position = wander_center + Vector3(
				randf_range(-2.0, 2.0), 0.0, randf_range(-2.0, 2.0)
			)
			wander_timer = randf_range(2.0, 4.0)
			path_refresh = 0.0

	var offset := player.global_position - global_position
	var horizontal := Vector3(offset.x, 0.0, offset.z)
	var distance := horizontal.length()

	velocity.x = 0.0
	velocity.z = 0.0

	if distance > 1.15 or not sees_player:
		path_refresh -= delta
		var navigation_map := agent.get_navigation_map()

		if NavigationServer3D.map_get_iteration_id(navigation_map) > 0:
			if path_refresh <= 0.0:
				agent.target_position = interest_position
				path_refresh = 0.3

			var next_position := agent.get_next_path_position()
			var direction := next_position - global_position
			direction.y = 0.0

			if not agent.is_navigation_finished() and direction.length() > 0.05:
				direction = direction.normalized()
				velocity.x = direction.x * speed
				velocity.z = direction.z * speed
	elif absf(offset.y) < 1.5 and attack_cooldown <= 0.0:
		attack_player()
		attack_cooldown = 1.0

	if not is_on_floor():
		velocity.y -= 18.0 * delta

	move_and_slide()


func attack_player() -> void:
	var start := global_position + Vector3(0.0, 1.0, 0.0)
	var end := player.global_position + Vector3(0.0, 1.0, 0.0)
	var query := PhysicsRayQueryParameters3D.create(start, end)
	query.exclude = [get_rid()]

	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty() and hit["collider"] == player:
		var health := float(player.get_meta("health"))
		player.set_meta("health", maxf(0.0, health - 10.0))


func hear_noise(at: Vector3) -> void:
	if sees_player:
		return
	interest_position = at
	wander_center = at
	wander_timer = 2.0
	path_refresh = 0.0


func can_see_player() -> bool:
	if global_position.distance_to(player.global_position) > 12.0:
		return false

	var start := global_position + Vector3(0.0, 1.4, 0.0)
	var finish := player.global_position + Vector3(0.0, 1.2, 0.0)
	var query := PhysicsRayQueryParameters3D.create(start, finish)
	query.exclude = [get_rid()]

	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit["collider"] == player
