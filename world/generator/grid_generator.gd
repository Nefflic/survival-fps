extends RefCounted

const CELL: float = 12.0
const DOOR: float = 4.0
const WALL_H: float = 4.5
const GRID_W: int = 9
const GRID_D: int = 8
const START_CELL := Vector2i(4, 0)
const MAX_STRAIGHT: int = 3
const ROOMS_DIR := "res://world/prefabs/cells/"
const SIDES := ["N", "E", "S", "W"]
const DIRS := {"N": Vector2i(0, 1), "E": Vector2i(1, 0), "S": Vector2i(0, -1), "W": Vector2i(-1, 0)}
const OPPOSITE := {"N": "S", "E": "W", "S": "N", "W": "E"}
const LANES := ["left", "center", "right"]
const SPAWNS_PER_WAVE: int = 9
const StreetBuild = preload("res://world/generator/street_build.gd")
const StreetRules = preload("res://world/generator/street_rules.gd")

var rng := RandomNumberGenerator.new()
var seed_value: int = 0
var root: Node3D
var prototypes: Array[Dictionary] = []
var cells: Dictionary = {}
var failed: Dictionary = {}
var queue: Array[Vector2i] = []
var plaza_placed: bool = false
var distances: Dictionary = {}
var max_distance: int = 0
var spawn_points: Array[Dictionary] = []
var points_of_interest: Array[Dictionary] = []
var spawn_groups: Array = []
var gate_specs: Array = []
var links: Dictionary = {}
var allow_plaza: bool = true
var plaza_block: Dictionary = {}
var plaza_center := Vector2i(-99, -99)
var plaza_max_cells: int = 12
var route_of: Dictionary = {}
var goals: Array = []
var street_mode: bool = true
var skeleton: RefCounted = null
var skind: Dictionary = {}
var grid_rows: int = 8
var bridges: Array = []
var bridge_cells: Dictionary = {}


func generate(parent: Node3D, requested_seed: int = 0) -> void:
    root = parent
    if requested_seed == 0:
        rng.randomize()
    else:
        rng.seed = requested_seed
    seed_value = rng.seed

    cells.clear()
    failed.clear()
    queue.clear()
    links.clear()
    spawn_points.clear()
    points_of_interest.clear()
    spawn_groups = [[], [], []]
    gate_specs.clear()
    plaza_placed = false
    allow_plaza = rng.randf() < 0.7

    load_prototypes()
    var starts: Array = prototypes.filter(func(p): return String(p["kind"]) == "start")
    if starts.is_empty():
        push_error("Нет префаба типа start в " + ROOMS_DIR)
        return

    var start_proto: Dictionary = starts[0]
    var street_ok: bool = street_mode and StreetBuild.build_street_skeleton(self)
    if street_ok:
        place_cell(START_CELL, {"proto": start_proto, "rot": 0, "doors": derived_doors(START_CELL)})
        StreetBuild.assign_street_rooms(self)
    else:
        street_mode = false
        skind.clear()
        grid_rows = GRID_D
        build_skeleton()
        place_cell(START_CELL, {"proto": start_proto, "rot": 0, "doors": derived_doors(START_CELL)})
        assign_rooms()

    instantiate_rooms()
    build_walls()
    build_fillers()
    StreetBuild.build_trope_visuals(self)
    StreetRules.build_bridge_visuals(self)
    make_gate_specs()
    collect_points()
    build_spawn_groups()


func load_prototypes() -> void:
    prototypes.clear()
    var dir := DirAccess.open(ROOMS_DIR)
    if dir == null:
        push_error("Нет папки " + ROOMS_DIR)
        return
    var files := dir.get_files()
    files.sort()
    for file_name in files:
        var clean := file_name.trim_suffix(".remap")
        if not clean.ends_with(".tscn"):
            continue
        var scene := load(ROOMS_DIR + clean) as PackedScene
        if scene == null:
            continue
        var probe := scene.instantiate()
        var doors_value: Variant = probe.get("doors")
        if doors_value == null:
            probe.free()
            continue
        prototypes.append({
            "name": clean.get_basename(),
            "scene": scene,
            "kind": String(probe.get("kind")),
            "weight": float(probe.get("weight")),
            "doors": Array(doors_value),
        })
        probe.free()


func cell_world(c: Vector2i) -> Vector3:
    return Vector3(float(c.x - START_CELL.x) * CELL, 0.0, -float(c.y - START_CELL.y) * CELL)


func in_bounds(c: Vector2i) -> bool:
    return c.x >= 0 and c.x < GRID_W and c.y >= 0 and c.y < GRID_D


func door_point(door: String) -> Vector2:
    var side := door.substr(0, 1)
    var t := float(int(door.substr(1)) - 1) * DOOR
    var h := CELL * 0.5
    match side:
        "N":
            return Vector2(t, -h)
        "E":
            return Vector2(h, t)
        "S":
            return Vector2(t, h)
    return Vector2(-h, t)


func point_to_door(p: Vector2) -> String:
    var h := CELL * 0.5
    if absf(p.y + h) < 0.1:
        return "N%d" % (roundi(p.x / DOOR) + 1)
    if absf(p.y - h) < 0.1:
        return "S%d" % (roundi(p.x / DOOR) + 1)
    if absf(p.x - h) < 0.1:
        return "E%d" % (roundi(p.y / DOOR) + 1)
    return "W%d" % (roundi(p.y / DOOR) + 1)


func rotate_doors(doors: Array, quarter: int) -> Array:
    var out: Array = []
    for door in doors:
        var p := door_point(String(door))
        for i in range(quarter):
            p = Vector2(p.y, -p.x)
        out.append(point_to_door(p))
    return out


func kinds_for(c: Vector2i) -> Array:
    if c == START_CELL + Vector2i(-1, 0) or c == START_CELL + Vector2i(1, 0):
        return ["side"]
    if c.y <= 1:
        return ["normal", "plaza"]
    return ["normal", "dead_end", "plaza"]


func constraints(c: Vector2i) -> Dictionary:
    var must := {}
    var banned := {}
    for side in SIDES:
        var n: Vector2i = c + DIRS[side]
        if not in_bounds(n) or failed.has(n):
            banned[side] = true
        elif cells.has(n):
            var opposite: String = OPPOSITE[side]
            var found := false
            for door in cells[n]["doors"]:
                if String(door).begins_with(opposite):
                    found = true
                    must[String(side) + String(door).substr(1)] = true
            if not found:
                banned[side] = true
    return {"must": must, "banned": banned}


func fits(doors: Array, must: Dictionary, banned: Dictionary) -> bool:
    for door in doors:
        if banned.has(String(door).substr(0, 1)):
            return false
    var counts := {}
    for key in must:
        if not doors.has(key):
            return false
        var s := String(key).substr(0, 1)
        counts[s] = int(counts.get(s, 0)) + 1
    for s in counts:
        var mine := 0
        for door in doors:
            if String(door).begins_with(String(s)):
                mine += 1
        if mine != int(counts[s]):
            return false
    return true


func run_length(c: Vector2i, side: String, idx: int) -> int:
    var count := 0
    var current := c
    var opposite: String = OPPOSITE[side]
    while true:
        var n: Vector2i = current + DIRS[side]
        if not cells.has(n):
            break
        var d: Array = cells[n]["doors"]
        if d.has("%s%d" % [opposite, idx]) and d.has("%s%d" % [side, idx]):
            count += 1
            current = n
        else:
            break
    return count


func too_straight(c: Vector2i, doors: Array) -> bool:
    for idx in range(3):
        for pair in [["N", "S"], ["E", "W"]]:
            var a: String = pair[0]
            var b: String = pair[1]
            if doors.has("%s%d" % [a, idx]) and doors.has("%s%d" % [b, idx]):
                if 1 + run_length(c, a, idx) + run_length(c, b, idx) > MAX_STRAIGHT:
                    return true
    return false


func candidates_for(c: Vector2i) -> Array:
    var kinds := kinds_for(c)
    var cons := constraints(c)
    var must: Dictionary = cons["must"]
    var banned: Dictionary = cons["banned"]
    var result: Array = []

    for proto in prototypes:
        var kind := String(proto["kind"])
        if not kinds.has(kind):
            continue
        if kind == "plaza" and (plaza_placed or must.size() < 2 or absi(c.x - START_CELL.x) > 1):
            continue

        var seen := {}
        for rot in range(4):
            var doors := rotate_doors(proto["doors"], rot)
            var sorted_doors := doors.duplicate()
            sorted_doors.sort()
            var key := ",".join(PackedStringArray(sorted_doors))
            if seen.has(key):
                continue
            seen[key] = true
            if not fits(doors, must, banned) or too_straight(c, doors):
                continue

            var free_out := 0
            for door in doors:
                var n: Vector2i = c + DIRS[String(door).substr(0, 1)]
                if in_bounds(n) and not cells.has(n) and not failed.has(n):
                    free_out += 1
            var factor: float = [0.35 if c.y < GRID_D - 2 else 1.0, 1.0, 0.7, 0.35, 0.15][mini(free_out, 4)]
            var weight := float(proto["weight"]) * factor
            if kind == "dead_end":
                weight *= 1.0 + 0.25 * float(c.y)
            result.append({"proto": proto, "rot": rot, "doors": doors, "weight": weight})
    return result


func pick_weighted(options: Array) -> Dictionary:
    var total := 0.0
    for option in options:
        total += float(option["weight"])
    var roll := rng.randf() * total
    for option in options:
        roll -= float(option["weight"])
        if roll <= 0.0:
            return option
    return options[options.size() - 1]


func place_cell(c: Vector2i, choice: Dictionary) -> void:
    cells[c] = {"proto": choice["proto"], "rot": choice["rot"], "doors": choice["doors"], "node": null}
    if String(choice["proto"]["kind"]) == "plaza":
        plaza_placed = true
    for door in choice["doors"]:
        var n: Vector2i = c + DIRS[String(door).substr(0, 1)]
        if in_bounds(n) and not cells.has(n) and not failed.has(n) and not queue.has(n):
            queue.append(n)


func instantiate_rooms() -> void:
    for key in cells:
        var c: Vector2i = key
        var data: Dictionary = cells[c]
        var node := (data["proto"]["scene"] as PackedScene).instantiate() as Node3D
        node.name = "Room_%d_%d" % [c.x, c.y]
        node.position = cell_world(c)
        node.rotation.y = float(data["rot"]) * PI * 0.5
        root.add_child(node)
        data["node"] = node


func make_box(at: Vector3, size: Vector3, color: Color, yaw: float = 0.0) -> StaticBody3D:
    var body := StaticBody3D.new()
    body.position = at
    body.rotation.y = yaw
    root.add_child(body)

    var visual := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
    visual.mesh = mesh
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    visual.material_override = material
    body.add_child(visual)

    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = size
    collision.shape = shape
    body.add_child(collision)
    return body


func seal_open_doors() -> void:
    var sealed := 0
    for key in cells:
        var c: Vector2i = key
        for door in cells[c]["doors"]:
            var side := String(door).substr(0, 1)
            var idx := int(String(door).substr(1))
            var n: Vector2i = c + DIRS[side]
            var open := false
            if cells.has(n):
                open = cells[n]["doors"].has("%s%d" % [OPPOSITE[side], idx])
            if not open:
                seal(c, side, idx)
                sealed += 1
    print("Клеток: ", cells.size(), " | запечатано проёмов: ", sealed)


func seal(c: Vector2i, side: String, idx: int) -> void:
    var t := float(idx - 1) * DOOR
    var h := CELL * 0.5 - 0.1
    var y := WALL_H * 0.5
    var at := cell_world(c)
    var size := Vector3(DOOR, WALL_H, 0.2)
    match side:
        "N":
            at += Vector3(t, y, -h)
        "S":
            at += Vector3(t, y, h)
        "E":
            at += Vector3(h, y, t)
            size = Vector3(0.2, WALL_H, DOOR)
        "W":
            at += Vector3(-h, y, t)
            size = Vector3(0.2, WALL_H, DOOR)
    make_box(at, size, Color(0.46, 0.43, 0.39))


func build_fillers() -> void:
    for gx in range(-1, GRID_W + 1):
        for r in range(-1, grid_rows + 1):
            var c := Vector2i(gx, r)
            if cells.has(c):
                continue
            var height := rng.randf_range(3.0, 3.6)
            var visual := MeshInstance3D.new()
            var mesh := BoxMesh.new()
            mesh.size = Vector3(CELL - 0.05, height, CELL - 0.05)
            visual.mesh = mesh
            var material := StandardMaterial3D.new()
            var shade := rng.randf_range(0.28, 0.4)
            material.albedo_color = Color(shade, shade, shade + 0.03)
            visual.material_override = material
            visual.position = cell_world(c) + Vector3(0.0, height * 0.5, 0.0)
            visual.name = "Filler_%d_%d" % [c.x, c.y]
            if street_mode and has_meta("building_plan") and StreetBuild.has_building(self, c):
                visual.free()
                continue
            root.add_child(visual)


func make_gate_specs() -> void:
    var center := cell_world(START_CELL)
    var h := CELL * 0.5
    for door in cells[START_CELL]["doors"]:
        var side := String(door).substr(0, 1)
        var t := float(int(String(door).substr(1)) - 1) * DOOR
        match side:
            "N":
                gate_specs.append({"pos": center + Vector3(t, 1.6, -h), "size": Vector3(DOOR, 3.2, 0.3)})
            "S":
                gate_specs.append({"pos": center + Vector3(t, 1.6, h), "size": Vector3(DOOR, 3.2, 0.3)})
            "E":
                gate_specs.append({"pos": center + Vector3(h, 1.6, t), "size": Vector3(0.3, 3.2, DOOR)})
            "W":
                gate_specs.append({"pos": center + Vector3(-h, 1.6, t), "size": Vector3(0.3, 3.2, DOOR)})


func compute_distances() -> void:
    distances = {START_CELL: 0}
    var frontier: Array[Vector2i] = [START_CELL]
    while not frontier.is_empty():
        var c: Vector2i = frontier.pop_front()
        for door in cells[c]["doors"]:
            var side := String(door).substr(0, 1)
            var idx := int(String(door).substr(1))
            var n: Vector2i = c + DIRS[side]
            if cells.has(n) and not distances.has(n) and cells[n]["doors"].has("%s%d" % [OPPOSITE[side], idx]):
                distances[n] = int(distances[c]) + 1
                frontier.append(n)
    max_distance = 0
    for key in distances:
        max_distance = maxi(max_distance, int(distances[key]))


func collect_points() -> void:
    compute_distances()
    for key in cells:
        var c: Vector2i = key
        if c == START_CELL or not distances.has(c):
            continue
        var node: Node3D = cells[c]["node"]
        var lane := "center"
        if c.x < START_CELL.x - 1:
            lane = "left"
        elif c.x > START_CELL.x + 1:
            lane = "right"

        for marker in node.find_children("Spawn*", "Marker3D", true, false):
            var p: Vector3 = (marker as Node3D).global_position
            if street_mode and not StreetBuild.marker_ok(self, c, p):
                continue
            spawn_points.append({"pos": Vector3(p.x, 0.1, p.z), "lane": lane, "dist": int(distances[c])})

        for marker in node.find_children("Poi*", "Marker3D", true, false):
            var p: Vector3 = (marker as Node3D).global_position
            var parts := String(marker.name).split("_")
            var kind := parts[1] if parts.size() > 1 else "loot"
            if street_mode and not StreetBuild.marker_ok(self, c, p):
                continue
            points_of_interest.append({"pos": Vector3(p.x, 0.1, p.z), "type": kind, "room": String(node.name)})


func wave_of(dist: int) -> int:
    var t := float(dist - 2) / float(maxi(1, max_distance - 2))
    if t < 0.34:
        return 0
    if t < 0.67:
        return 1
    return 2


func build_spawn_groups() -> void:
    spawn_groups = [[], [], []]
    var usable: Array = spawn_points.filter(func(p): return int(p["dist"]) >= 2)
    if usable.is_empty():
        usable = spawn_points.duplicate()
    for wave in range(3):
        var candidates: Array = usable.filter(func(p): return wave_of(int(p["dist"])) == wave)
        for lane in LANES:
            var by_lane: Array = candidates.filter(func(p): return String(p["lane"]) == lane)
            if not by_lane.is_empty():
                spawn_groups[wave].append(by_lane[rng.randi_range(0, by_lane.size() - 1)]["pos"])
        var source: Array = candidates if not candidates.is_empty() else usable
        while spawn_groups[wave].size() < SPAWNS_PER_WAVE and not source.is_empty():
            var pick: Vector3 = source[rng.randi_range(0, source.size() - 1)]["pos"]
            var tries: int = 0
            while spawn_groups[wave].has(pick) and tries < 8:
                pick = source[rng.randi_range(0, source.size() - 1)]["pos"]
                tries += 1
            spawn_groups[wave].append(pick)


func linked(c: Vector2i, side: String) -> bool:
    if not cells.has(c):
        return false
    var n: Vector2i = c + DIRS[side]
    if not cells.has(n):
        return false
    for door in cells[c]["doors"]:
        if String(door).begins_with(side) and cells[n]["doors"].has("%s%s" % [OPPOSITE[side], String(door).substr(1)]):
            return true
    return false


func glyph(c: Vector2i) -> String:
    if not cells.has(c):
        return "#"
    if street_mode and skind.has(c):
        return StreetBuild.glyph_of(self, c)
    if plaza_block.has(c):
        return "P"
    if c.y == 0 and absi(c.x - START_CELL.x) == 1:
        return "s"
    match String(cells[c]["proto"]["kind"]):
        "start":
            return "S"
        "boss":
            return "K"
        "plaza":
            return "P"
        "corridor":
            for bridge in bridges:
                if bridge["closed"] and bridge["cells"].has(c):
                    return "п"
            return "П"
        "dead_end":
            return "e"
    return "o"


func ascii_map() -> String:
    var text := "seed: %d\n" % seed_value
    for r in range(GRID_D - 1, -1, -1):
        var row := ""
        for x in range(GRID_W):
            var c := Vector2i(x, r)
            var g := glyph(c)
            if cells.has(c) and c.y == 0 and absi(c.x - START_CELL.x) == 1:
                g = "s"
            row += g
            if x < GRID_W - 1:
                row += "-" if linked(c, "E") else "#"
        text += row + "\n"
        if r > 0:
            var gap := ""
            for x in range(GRID_W):
                gap += "|" if linked(Vector2i(x, r), "S") else "#"
                if x < GRID_W - 1:
                    gap += "#"
            text += gap + "\n"
    text += "\nЛегенда (верх схемы — дальний конец карты, низ — магазин):\n"
    text += "  P  площадь (одна или несколько клеток без внутренних стен)\n"
    text += "  П  коридор-перемычка (проход шириной 4 м)\n"
    text += "  п  закрытая перемычка (проход сквозь здание, с потолком)\n"
    text += "  s  комната рядом с магазином\n"
    text += "  o  обычная комната\n"
    text += "  K  финальная комната (боссы и помощники)\n"
    text += "  P  площадь\n"
    text += "  -  открытый проход запад-восток между комнатами\n"
    text += "  |  открытый проход север-юг между комнатами\n"
    text += "  #  пусто или стена\n"
    text += "Одна клетка = 12 x 12 м, проход шириной 4 м.\n"
    var closed_total := 0
    for bridge in bridges:
        if bridge["closed"]:
            closed_total += 1
    text += "Перемычек: %d, закрытых: %d\n" % [bridges.size(), closed_total]
    return text


func save_ascii(path: String) -> void:
    var file := FileAccess.open(path, FileAccess.WRITE)
    if file == null:
        return
    file.store_string(StreetBuild.ascii_text(self))
    file.close()
    print("Карта сохранена: ", ProjectSettings.globalize_path(path), " | seed: ", seed_value)


func link(a: Vector2i, side: String) -> void:
    var b: Vector2i = a + DIRS[side]
    if not links.has(a):
        links[a] = {}
    if not links.has(b):
        links[b] = {}
    links[a][side] = true
    links[b][OPPOSITE[side]] = true


func has_link(a: Vector2i, side: String) -> bool:
    return links.has(a) and links[a].has(side)


func chain_edges(c: Vector2i, side: String) -> int:
    var count := 0
    var current := c
    while has_link(current, side):
        count += 1
        current += DIRS[side]
    return count


func would_straight(a: Vector2i, side: String) -> bool:
    var total := 1 + chain_edges(a, OPPOSITE[side]) + chain_edges(a + DIRS[side], side)
    return total > MAX_STRAIGHT - 1


func pick_index(weights: Array) -> int:
    var total := 0.0
    for w in weights:
        total += float(w)
    var roll := rng.randf() * total
    for i in range(weights.size()):
        roll -= float(weights[i])
        if roll <= 0.0:
            return i
    return weights.size() - 1


func walk(start: Vector2i, heading: String, max_steps: int) -> Array:
    var path: Array = [start]
    var pos := start
    var last_dir := heading
    for step in range(max_steps):
        var sides: Array = []
        var weights: Array = []
        for side in SIDES:
            if side == "S" or side == OPPOSITE[last_dir]:
                continue
            var n: Vector2i = pos + DIRS[side]
            if not in_bounds(n) or n == START_CELL:
                continue
            if links.has(n) and (n.y < 2 or has_link(pos, side)):
                continue
            if would_straight(pos, side):
                continue
            var w := 1.0
            if side == "N":
                w = 3.0
            elif side != last_dir:
                w = 1.6
            if links.has(n):
                w *= 0.4
            sides.append(side)
            weights.append(w)
        if sides.is_empty():
            break
        var chosen: String = sides[pick_index(weights)]
        var target: Vector2i = pos + DIRS[chosen]
        var merged := links.has(target)
        link(pos, chosen)
        pos = target
        last_dir = chosen
        path.append(pos)
        if merged or pos.y >= GRID_D - 1:
            break
    return path


func mark_route(c: Vector2i, id: int) -> void:
    if not route_of.has(c):
        route_of[c] = id


func route_walk(start: Vector2i, route_id: int, goal: Vector2i, outer_col: int, converge_row: int, min_x: int = 0, max_x: int = 8) -> void:
    var pos := start
    mark_route(pos, route_id)
    var last_dir := "N"
    for step in range(60):
        if pos == goal:
            return
        var sides: Array = []
        var weights: Array = []
        var target_col := outer_col
        if pos.y >= converge_row:
            target_col = goal.x
        for side in ["N", "E", "W"]:
            var n: Vector2i = pos + DIRS[side]
            if not in_bounds(n) or n == START_CELL or side == OPPOSITE[last_dir]:
                continue
            if n.y >= 2 and n.y < converge_row and (n.x < min_x or n.x > max_x):
                continue
            var w := 1.0
            if side == "N":
                w = 3.0 if pos.y < converge_row else 1.5
            else:
                var toward := (target_col - pos.x) * (1 if side == "E" else -1)
                if toward > 0:
                    w = 1.5 + 0.6 * float(mini(toward, 3))
                elif toward == 0:
                    w = 0.4
                else:
                    w = 0.15
                if pos.y == GRID_D - 1 and toward <= 0:
                    continue
            if links.has(n) and n != goal:
                if n.y < converge_row - 1 or int(route_of.get(n, -1)) == route_id:
                    continue
                w *= 0.5
            if would_straight(pos, side):
                continue
            sides.append(side)
            weights.append(w)
        if sides.is_empty():
            break
        var chosen: String = sides[pick_index(weights)]
        var target: Vector2i = pos + DIRS[chosen]
        var merged := links.has(target) and target != goal
        link(pos, chosen)
        pos = target
        last_dir = chosen
        mark_route(pos, route_id)
        if merged:
            return
    if pos != goal:
        connect_path(pos, goal, false, 14)


func connect_path(a: Vector2i, b: Vector2i, check_straight: bool, max_depth: int) -> bool:
    var came := {a: a}
    var depth := {a: 0}
    var frontier: Array[Vector2i] = [a]
    var found := false
    while not frontier.is_empty() and not found:
        var cur: Vector2i = frontier.pop_front()
        if int(depth[cur]) >= max_depth:
            continue
        for side in SIDES:
            var n: Vector2i = cur + DIRS[side]
            if came.has(n) or not in_bounds(n) or n == START_CELL:
                continue
            if n == b:
                if cur == a and has_link(a, side):
                    continue
                came[n] = cur
                found = true
                break
            if links.has(n):
                continue
            came[n] = cur
            depth[n] = int(depth[cur]) + 1
            frontier.append(n)
    if not found:
        return false

    var path: Array = [b]
    while path[0] != a:
        path.push_front(came[path[0]])
    var made: Array = []
    for i in range(path.size() - 1):
        var p: Vector2i = path[i]
        var side := side_between(p, path[i + 1])
        if check_straight and would_straight(p, side):
            for undo in made:
                unlink(undo[0], undo[1])
            return false
        link(p, side)
        made.append([p, side])
    return true


func add_bridges() -> void:
    var count := rng.randi_range(3, 5)
    var tries := 0
    while count > 0 and tries < 60:
        tries += 1
        var y := rng.randi_range(1, GRID_D - 3)
        var row: Array = []
        for key in links.keys():
            if key.y == y:
                row.append(key)
        row.sort_custom(func(a, b): return a.x < b.x)
        var pairs: Array = []
        for i in range(row.size() - 1):
            var a: Vector2i = row[i]
            var b: Vector2i = row[i + 1]
            if int(route_of.get(a, -1)) != int(route_of.get(b, -2)) and not has_link(a, "E") and b.x - a.x <= 4:
                pairs.append([a, b])
        if pairs.is_empty():
            continue
        var pair: Array = pairs[rng.randi_range(0, pairs.size() - 1)]
        if connect_path(pair[0], pair[1], true, 4):
            count -= 1


func close_dead_ends() -> void:
    for pass_index in range(30):
        var changed := false
        for key in dead_ends():
            var d: Vector2i = key
            if goals.has(d) or not links.has(d) or links[d].size() != 1:
                continue
            var any := {}
            for other in links.keys():
                if other != START_CELL and other != d and not bridge_cells.has(other):
                    any[other] = true
            if connect_to_targets(d, any):
                changed = true
                continue
            var near_start := d.y == 0 and absi(d.x - START_CELL.x) == 1
            if not near_start:
                unlink(d, links[d].keys()[0])
                changed = true
        if not changed:
            return


func build_skeleton() -> void:
    route_of.clear()
    goals.clear()
    bridges.clear()
    bridge_cells.clear()
    link(START_CELL, "W")
    link(START_CELL, "E")
    link(START_CELL, "N")

    var goal := Vector2i(START_CELL.x, GRID_D - 1)
    goals.append(goal)
    var left_goal := goal
    var right_goal := goal
    if rng.randf() < 0.45:
        var side_sign := 1 if rng.randf() < 0.5 else -1
        var second := Vector2i(goal.x + side_sign * 2, GRID_D - 1)
        goals.append(second)
        if side_sign < 0:
            left_goal = second
        else:
            right_goal = second
    var converge := GRID_D - 3

    var center_start := START_CELL + Vector2i(0, 1)
    route_walk(center_start, 1, goal, START_CELL.x, converge, 3, 5)
    if not links.has(goal):
        connect_path(center_start, goal, false, 20)
    route_walk(START_CELL + Vector2i(-1, 0), 0, left_goal, rng.randi_range(1, 2), converge, 0, 2)
    route_walk(START_CELL + Vector2i(1, 0), 2, right_goal, rng.randi_range(6, 7), converge, 6, 8)

    var lanes := pick_index([35.0, 40.0, 25.0]) + 1
    var flip := 1 if rng.randf() < 0.5 else -1
    for lane in range(1, lanes):
        var center_cells: Array = []
        for key in route_of.keys():
            if int(route_of[key]) == 1 and key.y >= 1 and key.y <= GRID_D - 5:
                center_cells.append(key)
        if center_cells.is_empty():
            break
        var spot: Vector2i = center_cells[rng.randi_range(0, center_cells.size() - 1)]
        var lane_col := START_CELL.x + flip * (1 if lane == 1 else -1)
        route_walk(spot, 2 + lane, goal, lane_col, converge, 3, 5)

    join_goals()

    StreetRules.add_bridges(self)
    close_dead_ends()


func gather_options(c: Vector2i, need: Array, only_side: bool) -> Array:
    var result: Array = []
    var degree := need.size()
    for proto in prototypes:
        var kind := String(proto["kind"])
        if kind == "start":
            continue
        if only_side and kind != "side":
            continue
        if not only_side and kind == "side":
            continue
        if kind == "plaza" and (not allow_plaza or plaza_placed or degree < 3 or absi(c.x - START_CELL.x) > 1):
            continue

        var seen := {}
        for rot in range(4):
            var doors := rotate_doors(proto["doors"], rot)
            var sorted_doors := doors.duplicate()
            sorted_doors.sort()
            var key := ",".join(PackedStringArray(sorted_doors))
            if seen.has(key):
                continue
            seen[key] = true

            var ok := true
            for door in need:
                if not doors.has(door):
                    ok = false
            if not ok:
                continue
            var extra := doors.size() - degree
            if extra != 0 and not (kind == "plaza" and extra == 1):
                continue

            var weight := float(proto["weight"])
            if kind == "plaza":
                weight *= 3.0
            result.append({"proto": proto, "rot": rot, "doors": doors, "weight": weight})
    return result


func assign_rooms() -> void:
    plaza_block.clear()
    plaza_center = Vector2i(-99, -99)
    if allow_plaza:
        find_plaza_block()
        if plaza_block.is_empty():
            var single := choose_plaza_cell()
            if single.x != -99:
                plaza_block[single] = true
                plaza_center = single

    var keys: Array = links.keys()
    keys.sort_custom(func(a, b): return a.y < b.y or (a.y == b.y and a.x < b.x))
    for key in keys:
        var c: Vector2i = key
        if c == START_CELL:
            continue
        var kind := "normal"
        if goals.has(c):
            kind = "boss"
        elif c == plaza_center:
            kind = "plaza"
        elif plaza_block.has(c):
            kind = "normal"
        elif links[c].size() == 1:
            kind = "dead_end"
        elif bridge_cells.has(c):
            kind = "corridor"
        var options := cell_options(kind)
        if options.is_empty() and kind != "normal":
            options = cell_options("normal")
        if options.is_empty():
            push_warning("Нет заготовок типа " + kind + " в " + ROOMS_DIR)
            continue
        var choice := pick_weighted(options)
        choice["doors"] = derived_doors(c)
        place_cell(c, choice)


func unlink(a: Vector2i, side: String) -> void:
    var b: Vector2i = a + DIRS[side]
    if links.has(a):
        links[a].erase(side)
        if links[a].is_empty():
            links.erase(a)
    if links.has(b):
        links[b].erase(OPPOSITE[side])
        if links[b].is_empty():
            links.erase(b)


func side_between(a: Vector2i, b: Vector2i) -> String:
    for side in SIDES:
        if a + DIRS[side] == b:
            return side
    return ""


func dead_ends() -> Array:
    var result: Array = []
    for key in links.keys():
        if key != START_CELL and links[key].size() == 1:
            result.append(key)
    return result


func connect_to_targets(d: Vector2i, targets: Dictionary) -> bool:
    var parent_cell: Vector2i = d + DIRS[links[d].keys()[0]]
    var came := {d: d}
    var depth := {d: 0}
    var frontier: Array[Vector2i] = [d]
    var found := Vector2i(-99, -99)
    while not frontier.is_empty() and found.x == -99:
        var cur: Vector2i = frontier.pop_front()
        if int(depth[cur]) >= 10:
            continue
        for side in SIDES:
            var n: Vector2i = cur + DIRS[side]
            if came.has(n) or not in_bounds(n) or n == START_CELL or n == parent_cell:
                continue
            if links.has(n):
                if targets.has(n) and links[n].size() < 4:
                    came[n] = cur
                    found = n
                    break
                continue
            came[n] = cur
            depth[n] = int(depth[cur]) + 1
            frontier.append(n)
    if found.x == -99:
        return false

    var path: Array = [found]
    while path[0] != d:
        path.push_front(came[path[0]])
    var made: Array = []
    for i in range(path.size() - 1):
        var a: Vector2i = path[i]
        var side := side_between(a, path[i + 1])
        if would_straight(a, side):
            for undo in made:
                unlink(undo[0], undo[1])
            return false
        link(a, side)
        made.append([a, side])
    return true


func close_loops() -> void:
    for pass_index in range(24):
        var ends := dead_ends()
        if ends.size() <= 1:
            return
        var anchor: Vector2i = ends[0]
        for key in ends:
            if key.y > anchor.y:
                anchor = key
        var anchor_parent: Vector2i = anchor + DIRS[links[anchor].keys()[0]]
        var near_e := {anchor_parent: true}
        var with_e := {anchor_parent: true, anchor: true}
        var changed := false

        for key in ends:
            var d: Vector2i = key
            if d == anchor or not links.has(d) or links[d].size() != 1:
                continue
            if connect_to_targets(d, near_e) or connect_to_targets(d, with_e):
                changed = true
                continue
            var any := {}
            for other in links.keys():
                if other != START_CELL and other != d and not bridge_cells.has(other):
                    any[other] = true
            if connect_to_targets(d, any):
                changed = true
                continue
            var near_start := d.y == 0 and absi(d.x - START_CELL.x) == 1
            if not near_start:
                unlink(d, links[d].keys()[0])
                changed = true
        if not changed:
            return


func derived_doors(c: Vector2i) -> Array:
    var out: Array = []
    for side in links[c]:
        out.append("%s1" % side)
    return out


func cell_options(kind: String) -> Array:
    var result: Array = []
    for proto in prototypes:
        if String(proto["kind"]) == kind:
            var rot := 0 if kind == "corridor" else rng.randi_range(0, 3)
            result.append({"proto": proto, "rot": rot, "doors": [], "weight": float(proto["weight"])})
    return result


func choose_plaza_cell() -> Vector2i:
    var best := Vector2i(-99, -99)
    var best_score := -1
    for key in links.keys():
        var c: Vector2i = key
        if c == START_CELL or links[c].size() < 3:
            continue
        if c.y < 2 or c.y > GRID_D - 3 or absi(c.x - START_CELL.x) > 2:
            continue
        var score: int = links[c].size() * 2
        for dx in range(-1, 2):
            for dy in range(-1, 2):
                if (dx != 0 or dy != 0) and links.has(c + Vector2i(dx, dy)):
                    score += 1
        if score > best_score:
            best_score = score
            best = c
    return best


func build_walls() -> void:
    var y := WALL_H * 0.5
    var wall_color := Color(0.46, 0.43, 0.39)
    for key in cells:
        var c: Vector2i = key
        var center := cell_world(c)
        for seg in wall_segments(c):
            var a: Vector2 = seg[0]
            var b: Vector2 = seg[1]
            var n: Vector2 = seg[2]
            var mid := (a + b) * 0.5 + n * 0.1
            var length := a.distance_to(b)
            var size := Vector3(0.2, WALL_H, length)
            var yaw: float = 0.0
            if absf(a.y - b.y) < 0.01:
                size = Vector3(length, WALL_H, 0.2)
            elif absf(a.x - b.x) >= 0.01:
                size = Vector3(length + 0.2, WALL_H, 0.2)
                yaw = atan2(-(b.y - a.y), b.x - a.x)
            var wall_body := make_box(center + Vector3(mid.x, y, mid.y), size, wall_color, yaw)
            if street_mode and StreetBuild.is_open_street(self, c):
                var nbc := c + Vector2i(roundi(n.x), -roundi(n.y))
                var ng: String = StreetBuild.glyph_of(self, nbc)
                if StreetBuild.is_narrow(self, nbc) or ng in ["U", "T", "У", "Т"] or not skind.has(nbc):
                    wall_body.get_child(0).visible = false
            if street_mode and StreetBuild.is_narrow(self, c):
                wall_body.get_child(0).visible = false
                for sd in SIDES:
                    var sv := Vector2(DIRS[sd])
                    if StreetBuild.is_open_street(self, c + DIRS[sd]) and minf(a.dot(sv), b.dot(sv)) > CELL * 0.5 - 1.5:
                        wall_body.get_child(0).visible = false
                if street_mode and StreetBuild.is_narrow(self, c) and StreetBuild.column_hit(self, c, (a + b) * 0.5):
                    wall_body.get_child(0).visible = false
                if street_mode and String(skind.get(c, "")) == "T":
                    wall_body.get_child(0).visible = false
            if wall_body.get_child(0).visible:
                add_deco_wall(wall_body, size, wall_style_for(c))


const WALL_STYLES: Dictionary = {
    "street": {
        "color": Color(0.52, 0.27, 0.20),
        "rough": 0.95,
        "thick": 0.5,
        "cap": true,
        "cap_color": Color(0.30, 0.20, 0.16),
        "cap_rough": 0.9,
        "cap_h": 0.25,
        "cap_thick": 0.7,
    },
}


func wall_style_for(_c: Vector2i) -> String:
    return "street"


func add_deco_wall(body: Node3D, size: Vector3, style_name: String = "street") -> void:
    print("DECO wall ", body.name)
    if not WALL_STYLES.has(style_name):
        return
    var style: Dictionary = WALL_STYLES[style_name]
    var thin_x: bool = size.x < size.z
    var thick := Vector3(size.x, size.y, size.z)
    var t: float = style["thick"]
    if thin_x:
        thick.x = t
    else:
        thick.z = t
    var wall_mi := body.get_child(0) as MeshInstance3D
    var bm := BoxMesh.new()
    bm.size = thick
    wall_mi.mesh = bm
    var wall_mat := StandardMaterial3D.new()
    wall_mat.albedo_color = style["color"]
    wall_mat.roughness = style["rough"]
    wall_mi.material_override = wall_mat
    wall_mi.visible = true
    var inset: float = ((thick.x - size.x) if thin_x else (thick.z - size.z)) * 0.5
    body.set_meta("fx_inset", inset)
    body.set_meta("fx_axis", Vector3.RIGHT if thin_x else Vector3.BACK)
    if not bool(style["cap"]):
        return
    var cap := Vector3(size.x, float(style["cap_h"]), size.z)
    var ct: float = style["cap_thick"]
    if thin_x:
        cap.x = ct
    else:
        cap.z = ct
    var cap_mat := StandardMaterial3D.new()
    cap_mat.albedo_color = style["cap_color"]
    cap_mat.roughness = style["cap_rough"]
    var cm := BoxMesh.new()
    cm.size = cap
    var cap_mi := MeshInstance3D.new()
    cap_mi.mesh = cm
    cap_mi.material_override = cap_mat
    cap_mi.position = Vector3(0.0, size.y * 0.5 + cap.y * 0.5, 0.0)
    body.add_child(cap_mi)


func join_goals() -> void:
    if goals.size() < 2:
        return
    var a: Vector2i = goals[0]
    var b: Vector2i = goals[1]
    var mid := Vector2i(int(float(a.x + b.x) * 0.5), a.y)
    var chain: Array = [a, mid, b]
    for i in range(2):
        var p: Vector2i = chain[i]
        var q: Vector2i = chain[i + 1]
        var side := side_between(p, q)
        if side != "" and not has_link(p, side):
            link(p, side)


func block_ok(x0: int, y0: int, w: int, h: int) -> bool:
    for x in range(x0, x0 + w):
        for y in range(y0, y0 + h):
            var c := Vector2i(x, y)
            if not links.has(c) or c == START_CELL or goals.has(c) or c.y == 0 or bridge_cells.has(c):
                return false
    return true


func find_plaza_block() -> void:
    plaza_block.clear()
    plaza_center = Vector2i(-99, -99)
    var best: Array = []
    var best_area := 0
    for x0 in range(1, GRID_W - 1):
        for y0 in range(2, GRID_D - 2):
            for w in range(2, 6):
                for h in range(2, 5):
                    var area := w * h
                    if area < 4 or area > plaza_max_cells or area < best_area:
                        continue
                    if x0 + w > GRID_W or y0 + h > GRID_D - 1:
                        continue
                    if not block_ok(x0, y0, w, h):
                        continue
                    if area > best_area:
                        best_area = area
                        best = []
                    best.append(Rect2i(x0, y0, w, h))
    if best.is_empty():
        return
    var rect: Rect2i = best[rng.randi_range(0, best.size() - 1)]
    for x in range(rect.position.x, rect.end.x):
        for y in range(rect.position.y, rect.end.y):
            plaza_block[Vector2i(x, y)] = true
    @warning_ignore("integer_division")
    plaza_center = rect.position + rect.size / 2


func floor_rects(c: Vector2i) -> Array:
    if street_mode and StreetBuild.is_narrow(self, c):
        return StreetBuild.u_floor(self, c)
    var h := CELL * 0.5
    var k := DOOR * 0.5
    if String(cells[c]["proto"]["kind"]) != "corridor":
        return [Rect2(Vector2(-h, -h), Vector2(CELL, CELL))]
    var out: Array = [Rect2(Vector2(-k, -k), Vector2(DOOR, DOOR))]
    for side in SIDES:
        if not (links.has(c) and links[c].has(side) and cells.has(c + DIRS[side])):
            continue
        match side:
            "N":
                out.append(Rect2(Vector2(-k, -h), Vector2(DOOR, h - k)))
            "S":
                out.append(Rect2(Vector2(-k, k), Vector2(DOOR, h - k)))
            "E":
                out.append(Rect2(Vector2(k, -k), Vector2(h - k, DOOR)))
            "W":
                out.append(Rect2(Vector2(-h, -k), Vector2(h - k, DOOR)))
    return out


func wall_segments(c: Vector2i) -> Array:
    if street_mode and StreetBuild.is_narrow(self, c):
        return StreetBuild.u_segments(self, c)
    var out: Array = []
    var h := CELL * 0.5
    var k := DOOR * 0.5
    var corridor := String(cells[c]["proto"]["kind"]) == "corridor"
    for side in SIDES:
        var neighbor: Vector2i = c + DIRS[side]
        var open: bool = links.has(c) and links[c].has(side) and cells.has(neighbor)
        if street_mode and open and not corridor and StreetBuild.skip_wall(self, c, neighbor):
            continue

        if corridor:
            match side:
                "N":
                    if open:
                        out.append([Vector2(-k, -h), Vector2(-k, -k), Vector2(-1.0, 0.0)])
                        out.append([Vector2(k, -h), Vector2(k, -k), Vector2(1.0, 0.0)])
                    else:
                        out.append([Vector2(-k, -k), Vector2(k, -k), Vector2(0.0, -1.0)])
                "S":
                    if open:
                        out.append([Vector2(-k, k), Vector2(-k, h), Vector2(-1.0, 0.0)])
                        out.append([Vector2(k, k), Vector2(k, h), Vector2(1.0, 0.0)])
                    else:
                        out.append([Vector2(-k, k), Vector2(k, k), Vector2(0.0, 1.0)])
                "E":
                    if open:
                        out.append([Vector2(k, -k), Vector2(h, -k), Vector2(0.0, -1.0)])
                        out.append([Vector2(k, k), Vector2(h, k), Vector2(0.0, 1.0)])
                    else:
                        out.append([Vector2(k, -k), Vector2(k, k), Vector2(1.0, 0.0)])
                "W":
                    if open:
                        out.append([Vector2(-h, -k), Vector2(-k, -k), Vector2(0.0, -1.0)])
                        out.append([Vector2(-h, k), Vector2(-k, k), Vector2(0.0, 1.0)])
                    else:
                        out.append([Vector2(-k, -k), Vector2(-k, k), Vector2(-1.0, 0.0)])
            continue

        if plaza_block.has(c) and plaza_block.has(neighbor):
            continue

        var normal := Vector2.ZERO
        var along := Vector2.ZERO
        match side:
            "N":
                normal = Vector2(0.0, -1.0)
                along = Vector2(1.0, 0.0)
            "S":
                normal = Vector2(0.0, 1.0)
                along = Vector2(1.0, 0.0)
            "E":
                normal = Vector2(1.0, 0.0)
                along = Vector2(0.0, 1.0)
            "W":
                normal = Vector2(-1.0, 0.0)
                along = Vector2(0.0, 1.0)
        var spans: Array = [[-h, h]]
        if open:
            spans = [[-h, -k], [k, h]]
        for span in spans:
            out.append([normal * h + along * float(span[0]), normal * h + along * float(span[1]), normal])
    return out
