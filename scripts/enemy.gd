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
var base_speed: float = 2.5
var attack_damage: float = 10.0
var part_hp := {"arms": 40.0, "legs": 40.0}
var broken: Dictionary = {}
var legs: Array[Node3D] = []
var arms: Array[Node3D] = []
var body_root: Node3D
var walk_phase: float = 0.0
var part_materials: Dictionary = {}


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
	visual.visible = false
	build_body()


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
	animate(delta)


func attack_player() -> void:
	var start := global_position + Vector3(0.0, 1.0, 0.0)
	var end := player.global_position + Vector3(0.0, 1.0, 0.0)
	var query := PhysicsRayQueryParameters3D.create(start, end)
	query.exclude = [get_rid()]

	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty() and hit["collider"] == player:
		var health := float(player.get_meta("health"))
		player.set_meta("health", maxf(0.0, health - attack_damage))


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


func register_hit(at: Vector3, base_damage: float) -> float:
	var local := to_local(at)
	var part := "torso"
	var multiplier := 1.0

	if local.y >= 1.45:
		part = "head"
		multiplier = 1.5
	elif local.y < 0.75:
		part = "legs"
		multiplier = 0.75
	elif absf(local.x) > 0.22:
		part = "arms"
		multiplier = 0.75

	var dealt := base_damage * multiplier
	var text := "Туловище"

	if part == "head":
		text = "ГОЛОВА x1.5"
	elif part != "torso":
		part_hp[part] = float(part_hp[part]) - dealt
		text = "Ноги" if part == "legs" else "Руки"

		if float(part_hp[part]) <= 0.0 and not broken.has(part):
			broken[part] = true
			if part == "legs":
				speed = base_speed * 0.4
				tint_part("legs")
				text = "НОГИ ПОВРЕЖДЕНЫ"
			else:
				attack_damage = 5.0
				tint_part("arms")
				text = "РУКИ ПОВРЕЖДЕНЫ"

	show_popup(text, part == "head" or broken.has(part))
	return multiplier


func show_popup(text: String, strong: bool) -> void:
	var parent := get_parent()
	if parent == null:
		return

	var label := Label3D.new()
	label.text = text
	label.font_size = 48
	label.pixel_size = 0.006
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.modulate = Color(1.0, 0.8, 0.2) if strong else Color(0.85, 0.85, 0.85)
	parent.add_child(label)
	label.global_position = global_position + Vector3(
		randf_range(-0.3, 0.3), 2.3, 0.0
	)

	var tween := label.create_tween()
	tween.tween_property(label, "position:y", label.position.y + 0.8, 0.7)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.7)
	tween.tween_callback(label.queue_free)


func build_body() -> void:
	if load_model():
		return
	body_root = Node3D.new()
	add_child(body_root)

	var skin := Color(0.7, 0.78, 0.5)

	var torso_mesh := BoxMesh.new()
	torso_mesh.size = Vector3(0.44, 0.7, 0.26)
	make_part(body_root, "torso", torso_mesh, Vector3(0.0, 1.1, 0.0), Color(0.25, 0.45, 0.2))

	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.2
	head_mesh.height = 0.4
	make_part(body_root, "head", head_mesh, Vector3(0.0, 1.62, 0.0), skin)

	for side in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(float(side) * 0.11, 0.75, 0.0)
		body_root.add_child(leg)
		legs.append(leg)

		var leg_mesh := BoxMesh.new()
		leg_mesh.size = Vector3(0.18, 0.75, 0.2)
		make_part(leg, "legs", leg_mesh, Vector3(0.0, -0.375, 0.0), Color(0.2, 0.25, 0.4))

		var arm := Node3D.new()
		arm.position = Vector3(float(side) * 0.3, 1.42, 0.0)
		body_root.add_child(arm)
		arms.append(arm)

		var arm_mesh := BoxMesh.new()
		arm_mesh.size = Vector3(0.14, 0.5, 0.14)
		make_part(arm, "arms", arm_mesh, Vector3(0.0, -0.25, 0.0), skin)


func make_part(parent: Node3D, kind: String, mesh: Mesh, at: Vector3, color: Color) -> void:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = at

	var material := StandardMaterial3D.new()
	material.albedo_color = color
	node.material_override = material
	parent.add_child(node)

	var list: Array = part_materials.get(kind, [])
	list.append(material)
	part_materials[kind] = list


func tint_part(kind: String) -> void:
	for material in part_materials.get(kind, []):
		(material as StandardMaterial3D).albedo_color = Color(0.6, 0.1, 0.1)


func animate(delta: float) -> void:
	if body_root == null:
		return

	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var moving := flat.length()

	var face := Vector3.ZERO
	if sees_player and is_instance_valid(player):
		face = player.global_position - global_position
	elif moving > 0.1:
		face = flat
	face.y = 0.0

	if face.length() > 0.1:
		var target_yaw := atan2(-face.x, -face.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, delta * 8.0))

	walk_phase += delta * moving * 3.5
	var amplitude := clampf(moving / base_speed, 0.0, 1.0) * 0.7
	var legs_broken := broken.has("legs")
	if legs_broken:
		amplitude *= 0.5

	var swing := sin(walk_phase) * amplitude
	legs[0].rotation.x = swing
	legs[1].rotation.x = -swing
	body_root.rotation.z = 0.15 if legs_broken else 0.0

	var raise := 0.9
	if broken.has("arms"):
		raise = 0.15
	else:
		raise += clampf((attack_cooldown - 0.6) / 0.4, 0.0, 1.0) * 0.5

	arms[0].rotation.x = raise + swing * 0.3
	arms[1].rotation.x = raise - swing * 0.3


func load_model() -> bool:
	var path := "res://scenes/models/enemy_model.tscn"
	if not ResourceLoader.exists(path):
		return false

	var scene := load(path) as PackedScene
	if scene == null:
		return false

	var root := scene.instantiate() as Node3D
	if root == null:
		return false

	for node_name in ["Torso", "Head", "LegL", "LegR", "ArmL", "ArmR"]:
		if root.get_node_or_null(String(node_name)) == null:
			push_warning("В enemy_model.tscn нет узла " + String(node_name))
			root.free()
			return false

	body_root = root
	add_child(root)
	legs.append(root.get_node("LegL") as Node3D)
	legs.append(root.get_node("LegR") as Node3D)
	arms.append(root.get_node("ArmL") as Node3D)
	arms.append(root.get_node("ArmR") as Node3D)

	register_meshes(root.get_node("Torso"), "torso")
	register_meshes(root.get_node("Head"), "head")
	register_meshes(root.get_node("LegL"), "legs")
	register_meshes(root.get_node("LegR"), "legs")
	register_meshes(root.get_node("ArmL"), "arms")
	register_meshes(root.get_node("ArmR"), "arms")
	return true


func register_meshes(node: Node, kind: String) -> void:
	if node is MeshInstance3D:
		var instance := node as MeshInstance3D
		if instance.material_override != null:
			var material := instance.material_override.duplicate() as StandardMaterial3D
			instance.material_override = material
			var list: Array = part_materials.get(kind, [])
			list.append(material)
			part_materials[kind] = list

	for child in node.get_children():
		register_meshes(child, kind)
