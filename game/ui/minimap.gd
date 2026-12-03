extends CanvasLayer

const GridGenerator = preload("res://world/generator/grid_generator.gd")
const SIZE: int = 220
const MARGIN: int = 24
const SUPERSAMPLE: int = 2
const VIEW_METERS: float = 26.0
const FLOOR_COLOR := Color(0.62, 0.74, 0.62, 0.30)
const HERE_COLOR := Color(0.7, 0.85, 0.7, 0.45)
const WALL_COLOR := Color(0.8, 0.95, 0.8, 0.95)

var generator: RefCounted
var player: CharacterBody3D
var combat: Node
var explored: Dictionary = {}
var view: Control
var big: Control
var current_cell := Vector2i(-99, -99)
const SIGHT_INTERVAL: float = 0.15
const SIGHT_RANGE: float = 48.0
const SIGHT_STEP: float = 3.0
const SIGHT_RAYS: int = 11
const SIGHT_SPREAD_DEG: float = 100.0
var sight_timer: float = 0.0


class MapView extends Control:
	var map: Node

	func _draw() -> void:
		if map != null:
			map.draw_map(self)


class BigView extends Control:
	var map: Node

	func _draw() -> void:
		if map != null:
			map.draw_big(self)



func _ready() -> void:
	layer = 5
	var disc := TextureRect.new()
	disc.texture = make_disc_texture()
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	disc.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	disc.stretch_mode = TextureRect.STRETCH_SCALE
	disc.anchor_left = 1.0
	disc.anchor_right = 1.0
	disc.offset_left = -float(SIZE + MARGIN)
	disc.offset_right = -float(MARGIN)
	disc.offset_top = float(MARGIN)
	disc.offset_bottom = float(MARGIN + SIZE)
	disc.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	add_child(disc)

	var sub := SubViewport.new()
	sub.size = Vector2i(SIZE * SUPERSAMPLE, SIZE * SUPERSAMPLE)
	sub.transparent_bg = true
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sub)
	sub.canvas_transform = Transform2D.IDENTITY.scaled(Vector2(SUPERSAMPLE, SUPERSAMPLE))
	var map_view := MapView.new()
	map_view.map = self
	map_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_view.position = Vector2.ZERO
	map_view.size = Vector2(SIZE, SIZE)
	sub.add_child(map_view)
	view = map_view
	var shown := TextureRect.new()
	shown.texture = sub.get_texture()
	shown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shown.stretch_mode = TextureRect.STRETCH_SCALE
	shown.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	shown.set_anchors_preset(Control.PRESET_FULL_RECT)
	disc.add_child(shown)
	var big_layer := CanvasLayer.new()
	big_layer.layer = 30
	add_child(big_layer)
	var big_view := BigView.new()
	big_view.map = self
	big_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	big_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	big_view.visible = false
	big_layer.add_child(big_view)
	big = big_view


func make_disc_texture() -> ImageTexture:
	var image := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	var c := float(SIZE) * 0.5
	for y in range(SIZE):
		for x in range(SIZE):
			var d := Vector2(float(x) + 0.5 - c, float(y) + 0.5 - c).length()
			if d <= c - 3.0:
				image.set_pixel(x, y, Color(0.04, 0.09, 0.06, 0.6))
			elif d <= c:
				image.set_pixel(x, y, Color(0.75, 0.9, 0.78, 0.9))
			else:
				image.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
	return ImageTexture.create_from_image(image)


func cell_of(p: Vector3) -> Vector2i:
	var size := GridGenerator.CELL
	return Vector2i(
		floori((p.x + size * 0.5) / size),
		floori((-p.z + size * 0.5) / size)
	) + GridGenerator.START_CELL


func _process(_delta: float) -> void:
	var scene := get_tree().current_scene
	if player == null:
		for child in scene.get_children():
			if child is CharacterBody3D and child.get("camera") != null:
				player = child
				break
		return
	if combat == null:
		combat = scene.get_node_or_null("Combat")
	if generator == null:
		return

	var c := cell_of(player.global_position)
	if c != current_cell:
		current_cell = c
		if generator.cells.has(c):
			explored[c] = true
	sight_timer -= _delta
	if sight_timer <= 0.0:
		sight_timer = SIGHT_INTERVAL
		reveal_by_sight()
	view.queue_redraw()
	if big != null and big.visible:
		big.queue_redraw()


func reveal_by_sight() -> void:
	var camera := player.get("camera") as Camera3D
	if camera == null:
		return
	var forward := -camera.global_transform.basis.z
	var flat := Vector3(forward.x, 0.0, forward.z)
	if flat.length() < 0.01:
		return
	flat = flat.normalized()
	var origin: Vector3 = camera.global_position
	var space := player.get_world_3d().direct_space_state
	var spread := deg_to_rad(SIGHT_SPREAD_DEG)

	for i in range(SIGHT_RAYS):
		var t: float = float(i) / float(SIGHT_RAYS - 1) - 0.5
		var dir := flat.rotated(Vector3.UP, t * spread)
		var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * SIGHT_RANGE)
		query.exclude = [player.get_rid()]
		var reach: float = SIGHT_RANGE
		for attempt in range(4):
			var hit := space.intersect_ray(query)
			if hit.is_empty():
				break
			var collider := hit["collider"] as Node
			if collider is CharacterBody3D or (collider != null and collider.has_meta("hit_owner")):
				var skipped: Array[RID] = query.exclude
				skipped.append(hit["rid"])
				query.exclude = skipped
				continue
			reach = maxf(0.0, origin.distance_to(hit["position"]) - 0.3)
			break
		var d: float = 0.0
		while d < reach:
			mark_seen(origin + dir * d)
			d += SIGHT_STEP
		mark_seen(origin + dir * reach)


func mark_seen(point: Vector3) -> void:
	var c := cell_of(point)
	if generator.cells.has(c):
		explored[c] = true


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_TAB:
			big.visible = not big.visible
			if big.visible:
				big.queue_redraw()
		if event.physical_keycode == KEY_M:
			visible = not visible


func draw_map(canvas: Control) -> void:
	if player == null or generator == null:
		return
	var camera := player.get("camera") as Camera3D
	if camera == null:
		return

	var center := canvas.size * 0.5
	var zoom := (float(SIZE) * 0.5) / VIEW_METERS
	var forward := -camera.global_transform.basis.z
	var yaw := atan2(-forward.x, -forward.z)
	var origin := player.global_position

	canvas.draw_set_transform(center, yaw, Vector2.ONE)

	for key in explored:
		var c: Vector2i = key
		var data: Dictionary = generator.cells[c]
		var w: Vector3 = generator.cell_world(c)
		var rel := Vector2(w.x - origin.x, w.z - origin.z)
		var fill := HERE_COLOR if c == current_cell else FLOOR_COLOR
		for part in generator.floor_rects(c):
			canvas.draw_rect(Rect2((rel + part.position) * zoom, part.size * zoom), fill)
		draw_cell_walls(canvas, c, data, rel, zoom)

	if combat != null:
		for enemy in combat.get("enemies"):
			if not is_instance_valid(enemy) or bool(enemy.get("dying")):
				continue
			var pan: Vector3 = enemy.global_position - origin
			var flat := Vector2(pan.x, pan.z)
			if flat.length() >= 7.0 and not bool(enemy.get("sees_player")):
				continue
			var p := flat * zoom
			if p.length() > float(SIZE) * 0.5 - 6.0:
				continue
			canvas.draw_circle(p, 3.5, Color(0.95, 0.15, 0.1))

	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var arrow := PackedVector2Array([
		center + Vector2(0.0, -7.0),
		center + Vector2(-5.0, 6.0),
		center + Vector2(0.0, 3.0),
		center + Vector2(5.0, 6.0),
	])
	canvas.draw_colored_polygon(arrow, Color(1.0, 1.0, 1.0))

	var north := center + Vector2(0.0, -1.0).rotated(yaw) * (float(SIZE) * 0.5 - 14.0)
	canvas.draw_string(
		ThemeDB.fallback_font, north + Vector2(-5.0, 5.0), "N",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 0.85, 0.3)
	)


func draw_cell_walls(canvas: Control, c: Vector2i, _data: Dictionary, rel: Vector2, zoom: float) -> void:
	for seg in generator.wall_segments(c):
		canvas.draw_line((rel + seg[0]) * zoom, (rel + seg[1]) * zoom, WALL_COLOR, 2.0)



func player_yaw() -> float:
	if player == null:
		return 0.0
	var camera := player.get("camera") as Camera3D
	if camera == null:
		return 0.0
	var forward := -camera.global_transform.basis.z
	return atan2(-forward.x, -forward.z)


func draw_big(canvas: Control) -> void:
	if generator == null:
		return
	var cell := GridGenerator.CELL
	var half := cell * 0.5
	var size := canvas.size
	var top := 60.0
	var zoom := minf(
		(size.x - 60.0) / (float(GridGenerator.GRID_W) * cell),
		(size.y - top - 20.0) / (float(generator.grid_rows) * cell)
	)
	var min_x := -(float(GridGenerator.START_CELL.x) + 0.5) * cell
	var min_z := -(float(generator.grid_rows - 1 - GridGenerator.START_CELL.y) + 0.5) * cell
	var pan := Vector2(
		(size.x - float(GridGenerator.GRID_W) * cell * zoom) * 0.5, top
	) - Vector2(min_x, min_z) * zoom
	var font := ThemeDB.fallback_font

	canvas.draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.05, 0.04, 0.94))
	canvas.draw_set_transform(pan, 0.0, Vector2.ONE)

	for key in generator.cells:
		var c: Vector2i = key
		var data: Dictionary = generator.cells[c]
		var w: Vector3 = generator.cell_world(c)
		var base := Color(0.55, 0.62, 0.55)
		match String(data["proto"]["kind"]):
			"start":
				base = Color(0.4, 0.6, 0.95)
			"boss":
				base = Color(0.95, 0.35, 0.3)
			"plaza":
				base = Color(0.95, 0.8, 0.35)
		base.a = 0.55 if explored.has(c) else 0.3
		var corner := Vector2(w.x - half, w.z - half) * zoom
		for part in generator.floor_rects(c):
			canvas.draw_rect(Rect2((Vector2(w.x, w.z) + part.position) * zoom, part.size * zoom), base)
		draw_cell_walls(canvas, c, data, Vector2(w.x, w.z), zoom)

		var rid := int(generator.route_of.get(c, -1))
		var letter := "-"
		if rid == 0:
			letter = "L"
		elif rid == 1:
			letter = "C"
		elif rid == 2:
			letter = "R"
		elif rid > 2:
			letter = "c"
		canvas.draw_string(font, corner + Vector2(8.0, 20.0), "%d,%d %s" % [c.x, c.y, letter],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1.0, 1.0, 1.0, 0.8))
		canvas.draw_string(font, Vector2(w.x, w.z) * zoom + Vector2(-9.0, 10.0), generator.glyph(c),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(1.0, 1.0, 1.0, 0.9))

	for point in generator.spawn_points:
		canvas.draw_circle(Vector2(point["pos"].x, point["pos"].z) * zoom, 3.0, Color(0.7, 0.7, 0.7, 0.8))

	var poi_colors := {
		"loot": Color(1.0, 0.8, 0.2),
		"terminal": Color(0.2, 0.85, 1.0),
		"cover": Color(0.62, 0.62, 0.68),
	}
	for poi in generator.points_of_interest:
		var pp := Vector2(poi["pos"].x, poi["pos"].z) * zoom
		canvas.draw_rect(Rect2(pp - Vector2(4.0, 4.0), Vector2(8.0, 8.0)), poi_colors.get(String(poi["type"]), Color.WHITE))

	var wave_colors := [Color(1.0, 0.9, 0.3), Color(1.0, 0.55, 0.15), Color(1.0, 0.2, 0.2)]
	for wave in range(generator.spawn_groups.size()):
		for pos in generator.spawn_groups[wave]:
			var sp := Vector2(pos.x, pos.z) * zoom
			canvas.draw_circle(sp, 9.0, wave_colors[wave])
			canvas.draw_string(font, sp + Vector2(-4.0, 5.0), str(wave + 1),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.0, 0.0, 0.0))

	if player != null:
		var ps := Vector2(player.global_position.x, player.global_position.z) * zoom
		canvas.draw_set_transform(pan + ps, -player_yaw(), Vector2.ONE)
		canvas.draw_colored_polygon(PackedVector2Array([
			Vector2(0.0, -12.0), Vector2(-8.0, 9.0), Vector2(0.0, 5.0), Vector2(8.0, 9.0)
		]), Color(1.0, 1.0, 1.0))

	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	canvas.draw_string(font, Vector2(24.0, 34.0),
		"КАРТА | seed %d | Tab — закрыть | круги 1/2/3 — спавн волн | квадраты — точки интереса | L/C/R — ветка" % generator.seed_value,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.9, 1.0, 0.9))
