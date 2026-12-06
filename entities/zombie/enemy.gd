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
var investigating: bool = false
var searching: bool = false
var search_left: float = 0.0
var mark_age: float = 0.0
var route_target: Vector3 = Vector3.ZERO
var alert_label: Label3D
var base_speed: float = 2.5
var attack_damage: float = 10.0
var part_hp := {"arms": 40.0, "legs": 40.0}
var broken: Dictionary = {}
var legs: Array[Node3D] = []
var arms: Array[Node3D] = []
var body_root: Node3D
var walk_phase: float = 0.0
var part_materials: Dictionary = {}
const ARM_SECTIONS := [["shoulder", 0.0, 0.18, 40.0], ["forearm", 0.18, 0.34, 30.0], ["hand", 0.34, 0.5, 20.0]]
const LEG_SECTIONS := [["thigh", 0.0, 0.29, 45.0], ["shin", 0.29, 0.57, 35.0], ["foot", 0.57, 0.75, 20.0]]
const SECTION_LABELS := {"shoulder": "Плечо", "forearm": "Предплечье", "hand": "Кисть", "thigh": "Бедро", "shin": "Голень", "foot": "Ступня"}
var section_hp: Dictionary = {}
var section_lost: Dictionary = {}
var section_materials: Dictionary = {}
var section_meshes: Dictionary = {}
var section_shapes: Dictionary = {}
var section_boxes: Dictionary = {}
var bounds_area: Area3D
var bounds_shape: CollisionShape3D
var limb_nodes: Dictionary = {}
var level_cache: Dictionary = {}
var attack_interval: float = 1.0
var attack_range: float = 1.15
var biting: bool = false
var crawling: bool = false
var body_shape: CapsuleShape3D
var body_collision: CollisionShape3D
const KNOCKDOWN_FORCE: float = 2.5
const GETUP_TIME: float = 2.0
var last_power: float = 1.0
var last_shot_dir: Vector3 = Vector3.ZERO
var down_time: float = 0.0
var launch_dir: Vector3 = Vector3.ZERO
var launch_speed: float = 0.0
var reaction_muted: bool = false
const LUNGE_STALL: float = 2.0
const LUNGE_RANGE: float = 3.5
const LUNGE_SPEED: float = 7.5
const LUNGE_TIME: float = 0.6
const LUNGE_COOLDOWN: float = 5.0
var stall_time: float = 0.0
var lunge_time: float = 0.0
var lunge_cooldown: float = 0.0
const RUSH_RANGE: float = 5.0
const RUSH_FULL_RANGE: float = 3.0
const RUSH_MAX: float = 1.6


func _ready() -> void:
	set_meta("target_hp", 100.0)
	add_to_group("zombies")
	collision_layer = 4
	collision_mask = 1
	base_speed *= randf_range(0.88, 1.15)
	speed = base_speed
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
	body_shape = shape
	body_collision = collision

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
	lod_capsule = visual
	build_body()
	build_hitboxes()
	make_bounds()


const TICK_NEAR: float = 12.0
const TICK_MID: float = 28.0
static var tick_lod_enabled: bool = true
var tick_skipped: int = randi() % 4
var tick_scale: float = 1.0
const VISUAL_STRIDE: int = 2
const RANK_FULL: int = 40
const RANK_HALF: int = 80
var visual_skip: int = randi() % 2
var visual_accum: float = 0.0
var sep_skip: int = randi() % 2
var sep_push: Vector2 = Vector2.ZERO
static var rank_frame: int = -1
static var rank_limits: Vector2 = Vector2(INF, INF)


static func rebuild_rank(tree: SceneTree, origin: Vector3) -> void:
	rank_frame = Engine.get_physics_frames()
	var ds: Array = []
	for z in tree.get_nodes_in_group("zombies"):
		if is_instance_valid(z):
			ds.append((z as Node3D).global_position.distance_squared_to(origin))
	ds.sort()
	var full: float = INF if ds.size() <= RANK_FULL else float(ds[RANK_FULL - 1])
	var half: float = INF if ds.size() <= RANK_HALF else float(ds[RANK_HALF - 1])
	rank_limits = Vector2(full, half)


func apply_hitboxes(on: bool) -> void:
	if bounds_shape != null and is_instance_valid(bounds_shape):
		bounds_shape.set_deferred("disabled", not on)


func tick_stride() -> int:
	if not tick_lod_enabled or dying or down_time > 0.0 or dash_state != 0 or lunge_time > 0.0:
		return 1
	if rank_frame != Engine.get_physics_frames():
		rebuild_rank(get_tree(), player.global_position)
	var d_sq: float = global_position.distance_squared_to(player.global_position)
	var stride: int = 1
	if d_sq > rank_limits.x:
		stride = 2
	if d_sq > rank_limits.y:
		stride = 4
	var d: float = sqrt(d_sq)
	if d > TICK_MID:
		stride = 4
	elif d > TICK_NEAR:
		stride = maxi(stride, 2)
	return stride


static var prof: Dictionary = {}


static func prof_lap(key: String, t0: int) -> int:
	var now: int = Time.get_ticks_usec()
	prof[key] = int(prof.get(key, 0)) + (now - t0)
	return now


func _physics_process(delta: float) -> void:
	var t_all: int = Time.get_ticks_usec()
	if not is_instance_valid(player):
		return

	if float(player.get_meta("health", 0.0)) <= 0.0:
		return

	var stride: int = tick_stride()
	if stride > 1:
		tick_skipped += 1
		if tick_skipped < stride:
			return
		tick_scale = float(tick_skipped)
		delta *= tick_scale
		tick_skipped = 0
	else:
		tick_skipped = 0
		tick_scale = 1.0

	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	sense_timer -= delta
	wander_timer -= delta
	if investigating:
		mark_age += delta
		if searching:
			search_left -= delta
			if search_left <= 0.0:
				end_investigation(true)

	if sense_timer <= 0.0:
		sense_timer = 0.2
		sees_player = hunting or can_see_player()

		if sees_player:
			interest_position = player.global_position
			wander_center = interest_position
			if investigating:
				end_investigation(false)

	if not sees_player:
		var to_interest := interest_position - global_position
		to_interest.y = 0.0
		var arrived := to_interest.length() < 0.8
		if is_instance_valid(agent):
			arrived = arrived or agent.is_navigation_finished()

		if investigating and not searching:
			var to_mark := wander_center - global_position
			to_mark.y = 0.0
			arrived = to_mark.length() < 2.5 or mark_age > 15.0
		if arrived and wander_timer <= 0.0:
			if investigating and not searching:
				searching = true
				search_left = randf_range(3.0, 5.0)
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

	if distance > attack_range or not sees_player:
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
				var run_speed: float = speed * (HUNT_SPEED if hunting else 1.0)
				velocity.x = direction.x * run_speed
				velocity.z = direction.z * run_speed
	elif can_reach_player(offset) and attack_cooldown <= 0.0:
		attack_player()
		attack_cooldown = attack_interval

	if not is_on_floor():
		velocity.y -= 18.0 * delta

	var t0: int = prof_lap("sense_nav", t_all)
	apply_behavior(delta)
	t0 = prof_lap("behavior", t0)
	sep_skip += 1
	if not tick_lod_enabled or sep_skip >= 2:
		sep_skip = 0
		var vx0: float = velocity.x
		var vz0: float = velocity.z
		apply_separation(delta)
		sep_push = Vector2(velocity.x - vx0, velocity.z - vz0)
	else:
		velocity.x += sep_push.x
		velocity.z += sep_push.y
	t0 = prof_lap("separation", t0)
	apply_anticolumn(delta)
	t0 = prof_lap("anticolumn", t0)
	apply_lunge(delta)
	t0 = prof_lap("lunge", t0)
	apply_dodge(delta)
	t0 = prof_lap("dodge", t0)
	apply_reaction(delta)
	t0 = prof_lap("reaction", t0)
	var idle: bool = tick_lod_enabled and is_on_floor() and absf(velocity.x) + absf(velocity.z) < 0.02 and absf(velocity.y) < 0.05
	if not idle:
		velocity *= tick_scale
		move_and_slide()
		velocity /= tick_scale
	t0 = prof_lap("move_and_slide", t0)
	visual_accum += delta
	visual_skip += 1
	if not tick_lod_enabled or tick_scale > 1.0 or visual_skip >= VISUAL_STRIDE:
		visual_skip = 0
		update_lod(visual_accum)
		visual_accum = 0.0
	prof_lap("visuals", t0)


const LOD_MID_DIST: float = 18.0
const LOD_FAR_DIST: float = 36.0
static var lod_enabled: bool = true
var lod_level: int = 0
var lod_accum: float = 0.0
var lod_capsule: MeshInstance3D


func lod_level_for(dist: float) -> int:
	if not lod_enabled:
		return 0
	if dist > LOD_FAR_DIST:
		return 2
	if dist > LOD_MID_DIST:
		return 1
	return 0


func update_lod(delta: float) -> void:
	var level: int = lod_level_for(global_position.distance_to(player.global_position))
	if level != lod_level:
		lod_level = level
		if body_root != null:
			body_root.visible = level < 2
		if lod_capsule != null:
			lod_capsule.visible = level >= 2
	lod_accum = minf(lod_accum + delta, 0.25)
	if lod_level == 2:
		return
	if lod_level == 1 and (Engine.get_physics_frames() + get_instance_id()) % 3 != 0:
		return
	run_visuals(lod_accum)
	lod_accum = 0.0


func run_visuals(step: float) -> void:
	remove_sway()
	animate(step)
	animate_joints()
	apply_pose_effects(step)


const SEPARATION_RADIUS: float = 0.85
const SEPARATION_PUSH: float = 1.6
static var separation_enabled: bool = true
static var grid_frame: int = -1
static var grid: Dictionary = {}


static func rebuild_grid(tree: SceneTree) -> void:
	grid_frame = Engine.get_physics_frames()
	grid.clear()
	for other in tree.get_nodes_in_group("zombies"):
		if not is_instance_valid(other) or bool(other.get("dying")):
			continue
		var p: Vector3 = (other as Node3D).global_position
		var key := Vector2i(floori(p.x / SEPARATION_RADIUS), floori(p.z / SEPARATION_RADIUS))
		if not grid.has(key):
			grid[key] = []
		grid[key].append([other, p])


func apply_separation(_delta: float) -> void:
	if not separation_enabled or dying or down_time > 0.0:
		return
	if grid_frame != Engine.get_physics_frames():
		rebuild_grid(get_tree())
	var mine: Vector3 = global_position
	var cx: int = floori(mine.x / SEPARATION_RADIUS)
	var cz: int = floori(mine.z / SEPARATION_RADIUS)
	var push := Vector3.ZERO
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var bucket: Array = grid.get(Vector2i(cx + dx, cz + dz), [])
			for entry in bucket:
				if entry[0] == self:
					continue
				var away: Vector3 = mine - entry[1]
				away.y = 0.0
				var d: float = away.length()
				if d >= SEPARATION_RADIUS:
					continue
				if d < 0.01:
					away = Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0))
					d = 0.01
				push += away.normalized() * (1.0 - d / SEPARATION_RADIUS)
	velocity.x += push.x * SEPARATION_PUSH
	velocity.z += push.z * SEPARATION_PUSH


const REACH_UP: float = 0.7
const REACH_UP_CRAWL: float = 0.4
const REACH_DOWN: float = 1.4


func can_reach_player(offset: Vector3) -> bool:
	var up: float = REACH_UP_CRAWL if crawling else REACH_UP
	return offset.y < up and offset.y > -REACH_DOWN


static var god_mode: bool = false


func attack_player() -> void:
	if god_mode or not can_reach_player(player.global_position - global_position):
		return
	var start := global_position + Vector3(0.0, 1.0, 0.0)
	var end := player.global_position + Vector3(0.0, clampf(start.y - player.global_position.y, 0.2, 1.6), 0.0)
	var query := PhysicsRayQueryParameters3D.create(start, end)
	query.exclude = [get_rid()]
	query.collision_mask = 1

	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty() and hit["collider"] == player:
		var health := float(player.get_meta("health"))
		player.set_meta("health", maxf(0.0, health - attack_damage))


func hear_noise(at: Vector3) -> void:
	if sees_player or investigating:
		return
	interest_position = at
	wander_center = at
	wander_timer = 2.0
	path_refresh = 0.0


func can_see_player() -> bool:
	if global_position.distance_to(player.global_position) > VISION_RADIUS:
		return false

	var start := global_position + Vector3(0.0, 1.4, 0.0)
	var finish := player.global_position + Vector3(0.0, 1.2, 0.0)
	var query := PhysicsRayQueryParameters3D.create(start, finish)
	query.exclude = [get_rid()]
	query.collision_mask = 1

	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return not hit.is_empty() and hit["collider"] == player


func register_hit(at: Vector3, base_damage: float, hit_key: String = "", shot_dir: Vector3 = Vector3.ZERO, power: float = 1.0) -> float:
	reaction_muted = power < 0.0
	last_power = maxf(power, 0.0)
	last_shot_dir = shot_dir
	notice_shot()
	start_hunting()
	if hit_key != "" and section_hp.has(hit_key) and not section_lost.has(hit_key):
		return hit_section(hit_key, base_damage)

	var local := to_local(at)
	if body_root != null:
		local = body_root.to_local(at)

		if try_dodge():
			return 0.0
	if local.y >= 1.45:
		react_to_hit("head", "")
		show_popup("ГОЛОВА x1.5", true)
		return 1.5

	if local.y < 0.75:
		var leg_key := leg_section_at(local)
		if leg_key != "":
			return hit_section(leg_key, base_damage)

	react_to_hit("torso", "")
	show_popup("Туловище", false)
	return 1.0


func show_popup(text: String, strong: bool) -> void:
	if reaction_muted and not strong:
		return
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
	if body_root == null or legs.size() < 2 or arms.size() < 2:
		return

	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var moving := flat.length()

	var face := Vector3.ZERO
	if sees_player and is_instance_valid(player):
		face = player.global_position - global_position
		face.y = 0.0
		if moving > 0.3 and face.length() > 6.0 and flat.dot(face.normalized()) < moving * 0.2:
			face = flat
	elif moving > 0.1:
		face = flat
	face.y = 0.0

	if face.length() > 0.1:
		var target_yaw := atan2(-face.x, -face.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, delta * 8.0))

	var leg_a := cached_level("leg_0")
	var leg_b := cached_level("leg_1")
	var crippled := crawling or leg_a >= 1 or leg_b >= 1

	walk_phase += delta * moving * (5.0 if crawling else 3.5)
	var amplitude := clampf(moving / maxf(speed, 0.1), 0.0, 1.0) * (0.45 if crippled else 0.7)
	var swing := sin(walk_phase) * amplitude
	var blend := minf(1.0, delta * 8.0)
	var blend_fast := minf(1.0, delta * 14.0)
	var lunge := clampf((attack_cooldown - (attack_interval - 0.4)) / 0.4, 0.0, 1.0)

	var target_pitch := 0.0
	var target_tilt := 0.0
	var target_pos := Vector3.ZERO
	if crawling:
		target_pitch = -1.45
		target_pos = Vector3(0.0, 0.2, 0.8)
	elif biting:
		target_pitch = -0.6 - lunge * 0.4
	else:
		target_tilt = 0.14 * float(leg_a >= 1) - 0.14 * float(leg_b >= 1)

	if down_time > 0.0:
		var rise: float = smoothstep(0.0, 1.0, clampf(down_time / GETUP_TIME, 0.0, 1.0))
		target_pitch = 1.5 * rise
		target_pos = Vector3(0.0, 0.1 * rise, 0.0)
		target_tilt = 0.0
	body_root.rotation.x = lerpf(body_root.rotation.x, target_pitch, blend)
	body_root.rotation.z = lerpf(body_root.rotation.z, target_tilt, blend)
	body_root.position = body_root.position.lerp(target_pos, blend)

	for i in range(2):
		var side := 1.0 if i == 0 else -1.0
		var leg_target := swing * side
		if crawling:
			leg_target = sin(walk_phase) * 0.12 * side
		elif cached_level("leg_%d" % i) >= 1:
			leg_target = -0.5 + swing * 0.2
		legs[i].rotation.x = lerpf(legs[i].rotation.x, leg_target, blend_fast)

	for i in range(2):
		var side := 1.0 if i == 0 else -1.0
		var level := cached_level("arm_%d" % i)
		var arm_target := 0.9 + lunge * 0.5 + swing * 0.3 * side
		if crawling:
			if level >= 2:
				arm_target = 2.9
			else:
				arm_target = 2.5 + sin(walk_phase + (0.0 if i == 0 else PI)) * 0.5
		elif level >= 2:
			arm_target = 0.12 + sin(walk_phase * 0.5 + float(i)) * 0.06
		arms[i].rotation.x = lerpf(arms[i].rotation.x, arm_target, blend_fast)


func load_model() -> bool:
	var path := "res://entities/zombie/enemy_model.tscn"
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


func sections_for(limb_id: String) -> Array:
	return ARM_SECTIONS if limb_id.begins_with("arm") else LEG_SECTIONS


func limb_level(limb_id: String) -> int:
	var level := 0
	for entry in sections_for(limb_id):
		if section_lost.has(limb_id + ":" + String(entry[0])):
			level += 1
	return level


func cached_level(limb_id: String) -> int:
	return int(level_cache.get(limb_id, 0))


func build_hitboxes() -> void:
	if arms.size() < 2 or legs.size() < 2:
		return

	limb_nodes = {"arm_0": arms[0], "arm_1": arms[1], "leg_0": legs[0], "leg_1": legs[1]}
	var paths := {
		"shoulder": "Shoulder",
		"forearm": "Elbow/Forearm",
		"hand": "Elbow/Wrist/Hand",
		"thigh": "Thigh",
		"shin": "Knee/Shin",
		"foot": "Knee/Ankle/Foot",
	}
	var joints := {
		"forearm": "Elbow/ElbowJoint",
		"hand": "Elbow/Wrist/WristJoint",
		"shin": "Knee/KneeJoint",
		"foot": "Knee/Ankle/AnkleJoint",
	}

	for limb_key in limb_nodes:
		var limb_id := String(limb_key)
		var limb := limb_nodes[limb_id] as Node3D

		for entry in sections_for(limb_id):
			var section_name := String(entry[0])
			var key := limb_id + ":" + section_name
			var segment := limb.get_node_or_null(String(paths[section_name])) as MeshInstance3D
			if segment == null:
				push_warning("Нет сегмента модели для секции " + key)
				continue

			var materials: Array = []
			if segment.material_override != null:
				materials.append(segment.material_override)
			if joints.has(section_name):
				var joint_mesh := limb.get_node_or_null(String(joints[section_name])) as MeshInstance3D
				if joint_mesh != null and joint_mesh.material_override != null:
					materials.append(joint_mesh.material_override)

			section_materials[key] = materials
			section_meshes[key] = segment
			section_hp[key] = float(entry[3])

			var box_size := Vector3(0.2, 0.2, 0.2)
			if segment.mesh is BoxMesh:
				box_size = (segment.mesh as BoxMesh).size + Vector3(0.06, 0.0, 0.06)

			section_boxes[key] = box_size

	update_condition()


func make_bounds() -> void:
	if section_boxes.is_empty():
		return
	var area := Area3D.new()
	area.collision_layer = 1 << 5
	area.collision_mask = 0
	area.monitoring = false
	area.set_meta("hit_owner", self)
	area.set_meta("hit_bounds", true)
	var shape_node := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.8, 2.3, 1.8)
	shape_node.shape = box
	shape_node.position = Vector3(0.0, 0.95, 0.0)
	area.add_child(shape_node)
	add_child(area)
	bounds_area = area
	bounds_shape = shape_node


func refine_hit(from: Vector3, to: Vector3) -> Dictionary:
	var best: Dictionary = {}
	var best_dist: float = INF
	for key in section_boxes:
		if section_lost.has(key):
			continue
		var segment := section_meshes.get(key) as MeshInstance3D
		if segment == null or not is_instance_valid(segment):
			continue
		var xf: Transform3D = segment.global_transform
		var inv: Transform3D = xf.affine_inverse()
		var size: Vector3 = section_boxes[key]
		var local_hit: Variant = AABB(-size * 0.5, size).intersects_segment(inv * from, inv * to)
		if local_hit == null:
			continue
		var world_point: Vector3 = xf * (local_hit as Vector3)
		var dist: float = from.distance_squared_to(world_point)
		if dist < best_dist:
			best_dist = dist
			best = {"position": world_point, "part": key}
	return best


func leg_section_at(local: Vector3) -> String:
	var limb_id := "leg_0" if local.x < 0.0 else "leg_1"
	var section_name := "thigh"
	if local.y < 0.18:
		section_name = "foot"
	elif local.y < 0.46:
		section_name = "shin"
	var key := limb_id + ":" + section_name
	if not section_hp.has(key) or section_lost.has(key):
		return ""
	return key


func hit_section(key: String, base_damage: float) -> float:
	var multiplier := 0.75
	react_to_hit("limb", key)
	section_hp[key] = float(section_hp[key]) - base_damage * multiplier
	var section_name := key.get_slice(":", 1)
	var label: String = SECTION_LABELS.get(section_name, section_name)

	if float(section_hp[key]) <= 0.0:
		lose_section(key)
		show_popup(label.to_upper() + " ПОВРЕЖДЕНА", true)
	else:
		show_popup(label, false)
	return multiplier


func lose_section(key: String) -> void:
	var limb_id := key.get_slice(":", 0)
	var section_name := key.get_slice(":", 1)
	var sections := sections_for(limb_id)

	var start := 0
	for index in range(sections.size()):
		if String(sections[index][0]) == section_name:
			start = index

	for index in range(start, sections.size()):
		var entry: Array = sections[index]
		var lost_key := limb_id + ":" + String(entry[0])
		if section_lost.has(lost_key):
			continue
		section_lost[lost_key] = true
		tint_section(lost_key)
		if String(entry[0]) == "hand":
			(section_meshes[lost_key] as MeshInstance3D).visible = false

	call_deferred("update_condition")


func tint_section(key: String) -> void:
	var entry: Variant = section_materials.get(key)
	if entry == null:
		return
	var list: Array = entry if entry is Array else [entry]
	for material in list:
		(material as StandardMaterial3D).albedo_color = Color(0.6, 0.1, 0.1)


func update_condition() -> void:
	if limb_nodes.is_empty():
		return

	var arm_a := limb_level("arm_0")
	var arm_b := limb_level("arm_1")
	var leg_a := limb_level("leg_0")
	var leg_b := limb_level("leg_1")
	level_cache = {"arm_0": arm_a, "arm_1": arm_b, "leg_0": leg_a, "leg_1": leg_b}

	biting = arm_a >= 2 and arm_b >= 2
	if biting:
		attack_damage = 8.0
		attack_interval = 1.4
	elif mini(arm_a, arm_b) == 0:
		attack_damage = 10.0
		attack_interval = 1.0
	else:
		attack_damage = 7.0
		attack_interval = 1.0

	crawling = leg_a >= 2 or leg_b >= 2
	if crawling:
		var usable := int(arm_a < 2) + int(arm_b < 2)
		speed = base_speed * [0.12, 0.22, 0.36][usable]
		attack_range = 1.5
	else:
		var dragging := int(leg_a >= 1) + int(leg_b >= 1)
		speed = base_speed * [1.0, 0.6, 0.35][dragging]
		attack_range = 0.85 if biting else 1.15

	apply_body_shape()


func apply_body_shape() -> void:
	if body_shape == null or body_collision == null:
		return
	if crawling:
		body_shape.radius = 0.28
		body_shape.height = 1.5
		body_collision.rotation.x = deg_to_rad(90.0)
		body_collision.position = Vector3(0.0, 0.3, -0.1)
	else:
		body_shape.radius = 0.35
		body_shape.height = 1.8
		body_collision.rotation.x = 0.0
		body_collision.position = Vector3(0.0, 0.9, 0.0)


var elbows: Array[Node3D] = []
var wrists: Array[Node3D] = []
var knees: Array[Node3D] = []
var ankles: Array[Node3D] = []
var joints_ready: bool = false


func collect_joints() -> void:
	joints_ready = true
	for arm_node in arms:
		elbows.append(arm_node.get_node_or_null("Elbow") as Node3D)
		wrists.append(arm_node.get_node_or_null("Elbow/Wrist") as Node3D)
	for leg_node in legs:
		knees.append(leg_node.get_node_or_null("Knee") as Node3D)
		ankles.append(leg_node.get_node_or_null("Knee/Ankle") as Node3D)


func animate_joints() -> void:
	if body_root == null or arms.size() < 2 or legs.size() < 2:
		return
	if not joints_ready:
		collect_joints()

	var moving := Vector3(velocity.x, 0.0, velocity.z).length()
	var legs_broken := broken.has("legs")
	var arms_broken := broken.has("arms")
	var drive := clampf(moving / maxf(base_speed, 0.1), 0.0, 1.0)
	if legs_broken:
		drive *= 0.5

	var lunge := 0.0
	if not arms_broken:
		lunge = clampf((attack_cooldown - 0.6) / 0.4, 0.0, 1.0)

	for i in range(mini(2, knees.size())):
		if knees[i] == null:
			continue
		var phase := walk_phase + (0.0 if i == 0 else PI)
		var bend := (0.08 + maxf(0.0, cos(phase)) * 0.95) * drive
		if legs_broken:
			bend += 0.25
		knees[i].rotation.x = -bend
		if ankles[i] != null:
			ankles[i].rotation.x = (bend - legs[i].rotation.x) * 0.6

	for i in range(mini(2, elbows.size())):
		if elbows[i] == null:
			continue
		var side := 1.0 if i == 0 else -1.0
		var elbow_bend := 0.15 - lunge * 0.12 + sin(walk_phase + side) * 0.08 * drive
		var wrist_bend := -0.3 + sin(walk_phase - side * 0.9) * 0.12 * drive + lunge * 0.2
		if arms_broken:
			elbow_bend = 0.12
			wrist_bend = 0.3
		elbows[i].rotation.x = elbow_bend
		if wrists[i] != null:
			wrists[i].rotation.x = wrist_bend


var dash_state: int = 0
var dash_timer: float = 0.0
var dash_cooldown: float = 0.0
var dash_rolled: bool = false
var weave_time: float = 0.0
var weave_rate: float = 0.0
var weave_phase: float = 0.0
var sway_roll: float = 0.0
var sway_yaw: float = 0.0
var sway_lift: float = 0.0
var crouch_amount: float = 0.0


func apply_behavior(delta: float) -> void:
	dash_cooldown = maxf(0.0, dash_cooldown - delta)
	weave_time += delta
	if weave_rate == 0.0:
		weave_rate = randf_range(3.1, 5.2)
		weave_phase = randf() * TAU

	if not is_instance_valid(player):
		return

	var to_player := player.global_position - global_position
	to_player.y = 0.0
	var distance := to_player.length()

	var foot_hurt := cached_level("leg_0") >= 1 or cached_level("leg_1") >= 1
	var crippled := crawling or foot_hurt

	if distance > 7.0:
		dash_rolled = false

	if crippled or not sees_player:
		dash_state = 0
	elif (
		dash_state == 0
		and not dash_rolled
		and dash_cooldown <= 0.0
		and distance <= 5.0
		and distance > attack_range + 0.5
	):
		dash_rolled = true
		if randf() < 0.3:
			dash_state = 1
			dash_timer = 0.3

	if dash_state == 1:
		dash_timer -= delta
		velocity.x = 0.0
		velocity.z = 0.0
		if dash_timer <= 0.0:
			dash_state = 2
			dash_timer = 1.5
	elif dash_state == 2:
		dash_timer -= delta
		velocity.x *= 2.0
		velocity.z *= 2.0
		if dash_timer <= 0.0 or distance <= attack_range + 0.2:
			dash_state = 0
			dash_cooldown = 6.0

	if dash_state == 0 and sees_player and not crippled and distance <= RUSH_RANGE and distance > attack_range:
		var rush: float = 1.0 + (RUSH_MAX - 1.0) * (1.0 - smoothstep(RUSH_FULL_RANGE, RUSH_RANGE, distance))
		velocity.x *= rush
		velocity.z *= rush

	if dash_state == 0 and sees_player and not crawling and distance > 2.0 and distance < 12.0:
		var flat := Vector3(velocity.x, 0.0, velocity.z)
		var flat_speed := flat.length()
		if flat_speed > 0.1:
			var side := Vector3(-flat.z, 0.0, flat.x).normalized()
			var amount := 0.5 * (0.5 if foot_hurt else 1.0)
			var fade := clampf((distance - 2.0) / 2.0, 0.0, 1.0)
			var wave := sin(weave_time * weave_rate + weave_phase)
			var steered := (flat + side * flat_speed * amount * wave * fade).normalized() * flat_speed
			velocity.x = steered.x
			velocity.z = steered.z


func remove_sway() -> void:
	if body_root == null:
		return
	body_root.rotation.z -= sway_roll
	body_root.rotation.y -= sway_yaw
	body_root.rotation.x -= flinch_applied
	body_root.position.y -= sway_lift
	sway_roll = 0.0
	sway_yaw = 0.0
	sway_lift = 0.0
	flinch_applied = 0.0


func apply_pose_effects(delta: float) -> void:
	if body_root == null or legs.size() < 2 or arms.size() < 2:
		return

	var crouch_target := 1.0 if dash_state == 1 else 0.0
	crouch_amount = move_toward(crouch_amount, crouch_target, delta * 6.0)

	if crouch_amount > 0.0:
		var c := smoothstep(0.0, 1.0, crouch_amount)
		body_root.position.y = lerpf(body_root.position.y, -0.28, c)
		body_root.rotation.x = lerpf(body_root.rotation.x, -0.45, c)
		for i in range(2):
			legs[i].rotation.x = lerpf(legs[i].rotation.x, 1.0, c)
			arms[i].rotation.x = lerpf(arms[i].rotation.x, 1.3, c)
			if i < knees.size() and knees[i] != null:
				knees[i].rotation.x = lerpf(knees[i].rotation.x, -2.0, c)
			if i < ankles.size() and ankles[i] != null:
				ankles[i].rotation.x = lerpf(ankles[i].rotation.x, 0.6, c)
	elif dash_state == 2:
		body_root.rotation.x = lerpf(body_root.rotation.x, -0.3, 0.4)
		for i in range(2):
			arms[i].rotation.x = lerpf(arms[i].rotation.x, 1.25, 0.4)

	for i in range(2):
		var arm_flinch := float(limb_flinch.get("arm_%d" % i, 0.0))
		var leg_flinch := float(limb_flinch.get("leg_%d" % i, 0.0))
		if i < elbows.size() and elbows[i] != null:
			elbows[i].rotation.x += arm_flinch * 0.9
		if i < knees.size() and knees[i] != null:
			knees[i].rotation.x -= leg_flinch * 0.8

	for i in range(2):
		var arm_side := 1.0 if i == 0 else -1.0
		if not crawling:
			arms[i].rotation.x = clampf(arms[i].rotation.x, -0.4, 1.45)
		arms[i].rotation.z = -arm_side * 0.12

	for i in range(2):
		var arm_side := 1.0 if i == 0 else -1.0
		if not crawling:
			arms[i].rotation.x = clampf(arms[i].rotation.x, -0.4, 1.45)
		arms[i].rotation.z = -arm_side * 0.12

	flinch_applied = flinch * flinch_strength
	body_root.rotation.x += flinch_applied

	if crawling:
		return

	var moving := Vector3(velocity.x, 0.0, velocity.z).length()
	var drive := clampf(moving / maxf(base_speed, 0.1), 0.0, 1.0)
	var weight := (1.0 - crouch_amount) * drive
	sway_roll = sin(walk_phase) * deg_to_rad(3.5) * weight
	sway_yaw = cos(walk_phase) * deg_to_rad(4.0) * weight
	sway_lift = absf(sin(walk_phase)) * 0.03 * weight
	body_root.rotation.z += sway_roll
	body_root.rotation.y += sway_yaw
	body_root.position.y += sway_lift


const HEAD_DODGE_CHANCE: float = 0.05
var dodge_time: float = 0.0
var dodge_cooldown: float = 0.0
var dodge_dir: Vector3 = Vector3.ZERO


func apply_dodge(delta: float) -> void:
	dodge_cooldown = maxf(0.0, dodge_cooldown - delta)
	if dodge_time <= 0.0:
		return
	dodge_time -= delta
	velocity.x = dodge_dir.x * 4.0
	velocity.z = dodge_dir.z * 4.0


func try_dodge() -> bool:
	if dodge_cooldown > 0.0 or crawling or dodge_time > 0.0 or dash_state != 0 or down_time > 0.0:
		return false
	if not sees_player or not is_instance_valid(player):
		return false
	if cached_level("leg_0") >= 1 or cached_level("leg_1") >= 1:
		return false

	var to_player := player.global_position - global_position
	to_player.y = 0.0
	if to_player.length() < 3.0:
		return false
	if randf() >= HEAD_DODGE_CHANCE:
		return false

	var direction := choose_dodge_direction()
	if direction == Vector3.ZERO:
		return false

	dodge_dir = direction
	dodge_time = 0.25
	set_meta("last_dodge", Engine.get_physics_frames())
	dodge_cooldown = 2.0
	show_popup("УВЕРНУЛСЯ", true)
	return true


func choose_dodge_direction() -> Vector3:
	var to_player := player.global_position - global_position
	to_player.y = 0.0
	var forward := to_player.normalized()
	var side := Vector3(-forward.z, 0.0, forward.x)
	var sign_value := 1.0 if randf() < 0.5 else -1.0
	var space := get_world_3d().direct_space_state

	for attempt in range(2):
		var direction := side * sign_value
		var origin := global_position + Vector3(0.0, 0.9, 0.0)
		var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 1.2)
		query.exclude = [get_rid()]
		query.collision_mask = 1
		if space.intersect_ray(query).is_empty():
			return direction
		sign_value = -sign_value
	return Vector3.ZERO


var dying: bool = false
var flinch: float = 0.0
var flinch_strength: float = 0.0
var flinch_applied: float = 0.0
var stagger_time: float = 0.0
var stagger_cooldown: float = 0.0
var knock_time: float = 0.0
var knock_dir: Vector3 = Vector3.ZERO
var knock_speed: float = 0.0
var limb_flinch: Dictionary = {"arm_0": 0.0, "arm_1": 0.0, "leg_0": 0.0, "leg_1": 0.0}


func apply_reaction(delta: float) -> void:
	stagger_cooldown = maxf(0.0, stagger_cooldown - delta)
	flinch = move_toward(flinch, 0.0, delta * 6.0)
	for limb_key in limb_flinch.keys():
		limb_flinch[limb_key] = move_toward(float(limb_flinch[limb_key]), 0.0, delta * 5.0)

	if down_time > 0.0 and not dying:
		down_time = maxf(0.0, down_time - delta)
		launch_speed = move_toward(launch_speed, 0.0, delta * 14.0)
		velocity.x = launch_dir.x * launch_speed
		velocity.z = launch_dir.z * launch_speed
		stagger_time = 0.0
		knock_time = 0.0
		return

	if stagger_time > 0.0:
		stagger_time -= delta
		velocity.x *= 0.5
		velocity.z *= 0.5
	if knock_time > 0.0:
		knock_time -= delta
		velocity.x += knock_dir.x * knock_speed
		velocity.z += knock_dir.z * knock_speed


func react_to_hit(kind: String, key: String) -> void:
	if dying or reaction_muted:
		return

	var away := Vector3.ZERO
	if is_instance_valid(player):
		away = global_position - player.global_position
		away.y = 0.0
		away = away.normalized()

	var strength := 0.2
	var knock := 1.6
	var stagger := 0.15
	if kind == "head":
		strength = 0.35
		knock = 2.5
		if dash_state != 0:
			dash_state = 0
			dash_cooldown = 3.0
	elif kind == "limb":
		strength = 0.12
		knock = 1.2
		var limb_id := key.get_slice(":", 0)
		if limb_flinch.has(limb_id):
			limb_flinch[limb_id] = 1.0
		if limb_id.begins_with("leg"):
			stagger = 0.25

	var power_scale: float = clampf(last_power, 0.5, 4.0)
	strength = minf(strength * power_scale, 0.9)
	knock *= power_scale
	stagger = minf(stagger * power_scale, 0.8)
	flinch = 1.0
	flinch_strength = strength

	if stagger_cooldown <= 0.0:
		stagger_cooldown = 0.5
		stagger_time = stagger
		knock_time = 0.12
		knock_dir = away
		knock_speed = knock

	var zone: float = 1.2 if kind == "head" else (0.6 if kind == "limb" else 1.0)
	if last_power * zone >= KNOCKDOWN_FORCE:
		start_knockdown(last_power * zone, away)


const DEATH_SLIDE_MIN: float = 0.5
const DEATH_SLIDE_MAX: float = 1.2
const DEATH_SLIDE_TIME: float = 0.7
const MICRO_DISTANCE: float = 0.4
const MICRO_TIME: float = 0.35
const STRONG_LAUNCH: float = 0.5
const SLIDE_MAX_WAIT: float = 1.2


func start_death_slide(shot_dir: Variant) -> void:
	var dir := Vector3.ZERO
	if shot_dir is Vector3:
		dir = Vector3(shot_dir.x, 0.0, shot_dir.z)
	if dir.length() < 0.05:
		dir = Vector3(last_shot_dir.x, 0.0, last_shot_dir.z)
	if dir.length() < 0.05:
		return
	dir = dir.normalized()
	if launch_speed > STRONG_LAUNCH:
		var waited: float = 0.0
		while waited < SLIDE_MAX_WAIT and launch_speed > 0.3:
			await get_tree().physics_frame
			if not is_inside_tree():
				return
			waited += get_physics_process_delta_time()
		run_slide(dir, MICRO_DISTANCE, MICRO_TIME)
	else:
		var distance: float = clampf(0.5 + last_power * 0.5, DEATH_SLIDE_MIN, DEATH_SLIDE_MAX)
		run_slide(dir, distance, DEATH_SLIDE_TIME)


func run_slide(dir: Vector3, distance: float, duration: float) -> void:
	var from := global_position + Vector3(0.0, 0.5, 0.0)
	var query := PhysicsRayQueryParameters3D.create(from, from + dir * (distance + 0.4))
	query.exclude = [get_rid()]
	query.collision_mask = 1
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		distance = maxf(0.0, from.distance_to(hit["position"]) - 0.4)
	if distance < 0.05:
		return
	var state := {"prev": 0.0}
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:
		var eased: float = 1.0 - (1.0 - t) * (1.0 - t)
		var step: float = eased - float(state["prev"])
		state["prev"] = eased
		global_position += dir * distance * step,
		0.0, 1.0, duration)


func die(shot_direction: Vector3) -> void:
	if dying:
		return
	_die_base(shot_direction)
	start_death_slide(shot_direction)


func _die_base(shot_direction: Vector3) -> void:
	if dying:
		return
	dying = true
	set_meta("dying", true)
	set_physics_process(false)
	velocity = Vector3.ZERO
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	if body_collision != null:
		body_collision.set_deferred("disabled", true)
	if bounds_shape != null and is_instance_valid(bounds_shape):
		bounds_shape.set_deferred("disabled", true)

	var flat := Vector3(shot_direction.x, 0.0, shot_direction.z)
	var fall_back := true
	var push := Vector3.ZERO
	if flat.length() > 0.01:
		fall_back = flat.dot(-global_basis.z) < 0.0
		push = flat.normalized() * 0.3

	var pitch := 1.5 if fall_back else -1.5
	if crawling:
		pitch = -1.5

	var fall := create_tween()
	fall.set_parallel(true)
	if body_root != null:
		fall.tween_property(body_root, "rotation:x", pitch, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		fall.tween_property(body_root, "position:y", 0.14, 0.45)
		fall.tween_property(body_root, "rotation:z", 0.0, 0.2)
		fall.tween_property(body_root, "rotation:y", 0.0, 0.2)
	var star := randf() < 0.3
	for i in range(mini(2, arms.size())):
		var side := 1.0 if i == 0 else -1.0
		fall.tween_property(arms[i], "rotation:x", 0.0 if star else randf_range(-0.2, 0.35), 0.45)
		fall.tween_property(arms[i], "rotation:z", -side * (randf_range(1.15, 1.45) if star else randf_range(0.2, 0.5)), 0.45)
	for i in range(mini(2, legs.size())):
		var side := 1.0 if i == 0 else -1.0
		fall.tween_property(legs[i], "rotation:x", 0.0 if star else randf_range(-0.3, 0.3), 0.45)
		fall.tween_property(legs[i], "rotation:z", -side * (randf_range(0.35, 0.55) if star else randf_range(0.1, 0.25)), 0.45)
	for i in range(mini(2, knees.size())):
		if knees[i] != null:
			fall.tween_property(knees[i], "rotation:x", -0.2, 0.45)
	for i in range(mini(2, elbows.size())):
		if elbows[i] != null:
			fall.tween_property(elbows[i], "rotation:x", 0.05 if star else 0.25, 0.45)
	fall.tween_property(self, "global_position", global_position + push, 0.3)

	var cleanup := create_tween()
	cleanup.tween_interval(5.45)
	if body_root != null:
		cleanup.tween_property(body_root, "position:y", -0.4, 1.0)
	cleanup.tween_callback(queue_free)
	get_tree().create_timer(6.6).timeout.connect(queue_free)


func notice_shot() -> void:
	if dying or sees_player or not is_instance_valid(player):
		return
	if not investigating:
		route_target = interest_position
	investigating = true
	searching = false
	mark_age = 0.0
	interest_position = player.global_position
	wander_center = interest_position
	wander_timer = 0.0
	path_refresh = 0.0

	if alert_label == null:
		alert_label = Label3D.new()
		alert_label.text = "?"
		alert_label.font_size = 64
		alert_label.pixel_size = 0.008
		alert_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		alert_label.no_depth_test = true
		alert_label.modulate = Color(1.0, 0.85, 0.2)
		alert_label.position = Vector3(0.0, 2.3, 0.0)
		add_child(alert_label)
	alert_label.visible = true


func end_investigation(return_to_route: bool) -> void:
	investigating = false
	searching = false
	if alert_label != null:
		alert_label.visible = false
	if return_to_route:
		interest_position = route_target
		wander_center = route_target
		wander_timer = 0.0
		path_refresh = 0.0


const VISION_RADIUS: float = 48.0
const HUNT_SPEED: float = 1.7
var hunting: bool = false


func start_hunting() -> void:
	if hunting or dying:
		return
	hunting = true
	sees_player = true
	sense_timer = 0.0
	if is_instance_valid(player):
		interest_position = player.global_position
		wander_center = interest_position
	if investigating:
		end_investigation(false)
	if is_instance_valid(alert_label):
		alert_label.text = "!"

const AVOID_RANGE: float = 7.0
const AVOID_CONE: float = 0.8
var avoid_blend: float = 0.0
var avoid_side: float = 0.0


func side_is_clear(direction: Vector3) -> bool:
	var origin := global_position + Vector3(0.0, 0.9, 0.0)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 1.3)
	query.exclude = [get_rid()]
	query.collision_mask = 1
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


var avoid_scan_in: int = 0
var avoid_cached_blocker: bool = false
var avoid_cached_lateral: float = 0.0
static var avoid_grid: Dictionary = {}
static var avoid_grid_frame: int = -1


static func rebuild_avoid_grid(tree: SceneTree) -> void:
	avoid_grid_frame = Engine.get_physics_frames()
	avoid_grid.clear()
	for other in tree.get_nodes_in_group("zombies"):
		if not is_instance_valid(other) or bool(other.get("dying")):
			continue
		var p: Vector3 = (other as Node3D).global_position
		var key := Vector2i(floori(p.x / AVOID_RANGE), floori(p.z / AVOID_RANGE))
		if not avoid_grid.has(key):
			avoid_grid[key] = []
		avoid_grid[key].append([other, p])


func scan_blocker(forward: Vector3, side_vec: Vector3, my_distance: float) -> bool:
	if avoid_grid_frame != Engine.get_physics_frames():
		rebuild_avoid_grid(get_tree())
	var mine: Vector3 = global_position
	var cx: int = floori(mine.x / AVOID_RANGE)
	var cz: int = floori(mine.z / AVOID_RANGE)
	var found: bool = false
	var best_dist: float = AVOID_RANGE
	avoid_cached_lateral = 0.0
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var bucket: Array = avoid_grid.get(Vector2i(cx + dx, cz + dz), [])
			for entry in bucket:
				if entry[0] == self:
					continue
				var other_pos: Vector3 = entry[1]
				var offset: Vector3 = other_pos - mine
				offset.y = 0.0
				var d: float = offset.length()
				if d < 0.1 or d > best_dist:
					continue
				var along: float = offset.dot(forward)
				if along <= 0.0 or along / d < AVOID_CONE:
					continue
				var other_to_player: Vector3 = player.global_position - other_pos
				other_to_player.y = 0.0
				if other_to_player.length() >= my_distance:
					continue
				found = true
				best_dist = d
				avoid_cached_lateral = offset.dot(side_vec)
	return found


func apply_anticolumn(delta: float) -> void:
	if not is_instance_valid(player) or dying or not sees_player:
		avoid_blend = move_toward(avoid_blend, 0.0, delta * 3.0)
		return
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var flat_speed := flat.length()
	var to_player := player.global_position - global_position
	to_player.y = 0.0
	var my_distance := to_player.length()
	if flat_speed < 0.1 or my_distance < 3.0:
		avoid_blend = move_toward(avoid_blend, 0.0, delta * 3.0)
		return

	var forward := to_player / my_distance
	var side_vec := Vector3(-forward.z, 0.0, forward.x)
	avoid_scan_in -= 1
	if avoid_scan_in <= 0:
		avoid_scan_in = 3 + int(get_instance_id() % 3)
		avoid_cached_blocker = scan_blocker(forward, side_vec, my_distance)
	var blocker_found: bool = avoid_cached_blocker

	if blocker_found:
		var sign_value := -1.0 if avoid_cached_lateral > 0.0 else 1.0
		if absf(avoid_cached_lateral) < 0.2:
			sign_value = 1.0 if (get_instance_id() % 2) == 0 else -1.0
		avoid_side = sign_value
	avoid_blend = move_toward(avoid_blend, 1.0 if blocker_found else 0.0, delta * 4.0)
	if avoid_blend <= 0.01 or avoid_side == 0.0:
		return

	var direction := side_vec * avoid_side
	if not side_is_clear(direction):
		direction = -direction
		if not side_is_clear(direction):
			return
	var steered := (flat + direction * flat_speed * 1.1 * avoid_blend).normalized() * flat_speed
	velocity.x = steered.x
	velocity.z = steered.z


func start_knockdown(force: float, fallback_dir: Vector3) -> void:
	var direction := Vector3(last_shot_dir.x, 0.0, last_shot_dir.z)
	if direction.length() < 0.1:
		direction = fallback_dir
	if direction.length() < 0.1:
		return
	launch_dir = direction.normalized()
	launch_speed = clampf(force * 2.4, 4.0, 11.0)
	down_time = clampf(0.8 + 0.1 * force, 0.8, 1.4) + GETUP_TIME
	knock_time = 0.0
	stagger_time = 0.0
	dash_state = 0
	dash_cooldown = 4.0
	attack_cooldown = maxf(attack_cooldown, down_time + 0.4)
	show_popup("ОТБРОШЕН", true)


func apply_lunge(delta: float) -> void:
	lunge_cooldown = maxf(0.0, lunge_cooldown - delta)
	if not is_instance_valid(player) or dying or down_time > 0.0 or crawling or not sees_player or not can_reach_player(player.global_position - global_position):
		stall_time = 0.0
		lunge_time = 0.0
		return

	var to_player := player.global_position - global_position
	to_player.y = 0.0
	var distance := to_player.length()

	if lunge_time > 0.0:
		lunge_time -= delta
		var direction := to_player.normalized()
		velocity.x = direction.x * LUNGE_SPEED
		velocity.z = direction.z * LUNGE_SPEED
		if distance <= attack_range + 0.35:
			lunge_time = 0.0
			attack_player()
			attack_cooldown = attack_interval
		if lunge_time <= 0.0:
			lunge_cooldown = LUNGE_COOLDOWN
		return

	var cannot_hit: bool = distance > attack_range and distance < LUNGE_RANGE and attack_cooldown <= 0.0
	if cannot_hit:
		stall_time += delta
	else:
		stall_time = maxf(0.0, stall_time - delta * 2.0)
	if stall_time >= LUNGE_STALL and lunge_cooldown <= 0.0:
		lunge_time = LUNGE_TIME
		stall_time = 0.0
		dash_state = 2
		dash_timer = LUNGE_TIME


func launch_corpse(direction: Vector3, force: float) -> void:
	if force < 1.5:
		return
	var flat := Vector3(direction.x, 0.0, direction.z)
	if flat.length() < 0.1:
		return
	flat = flat.normalized()
	var distance: float = clampf(force * 0.9, 0.0, 4.5)
	var origin := global_position + Vector3(0.0, 0.9, 0.0)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + flat * (distance + 0.5))
	query.exclude = [get_rid()]
	query.collision_mask = 1
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		distance = maxf(0.0, origin.distance_to(hit["position"]) - 0.5)
	if distance < 0.2:
		return
	var tween := create_tween()
	tween.tween_property(self, "global_position", global_position + flat * distance, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
