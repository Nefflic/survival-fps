extends RefCounted

const LANES := ["left", "center", "right"]
const MIN_DEPTH: int = 3
const MAX_DEPTH: int = 4
const LEVEL_SPACING: int = 16
const CORRIDOR_WIDTH: int = 4

var rng := RandomNumberGenerator.new()
var seed_value: int = 0
var depth_count: int = 4
var modules: Array[Dictionary] = []
var rooms: Array[Dictionary] = []
var spawn_points: Array[Dictionary] = []
var points_of_interest: Array[Dictionary] = []
var spawn_groups: Array = []


func generate(requested_seed: int = 0) -> void:
    if requested_seed == 0:
        rng.randomize()
    else:
        rng.seed = requested_seed
    seed_value = rng.seed

    modules.clear()
    rooms.clear()
    spawn_points.clear()
    points_of_interest.clear()
    spawn_groups.clear()

    add_module("shop", "start", Rect2i(-4, -3, 8, 8), "", 0)
    depth_count = rng.randi_range(MIN_DEPTH, MAX_DEPTH)

    var plaza_level := 0
    if rng.randf() < 0.7:
        plaza_level = rng.randi_range(2, depth_count - 1)

    var lane_base := {"left": -17, "center": 0, "right": 17}
    var lane_rooms := {"left": [], "center": [], "right": []}

    for lane in LANES:
        for level in range(1, depth_count + 1):
            var cz := -(10 + (level - 1) * LEVEL_SPACING) + rng.randi_range(-1, 1)
            var cx: int = int(lane_base[lane])
            if not (lane == "center" and level == 1):
                cx += rng.randi_range(-1, 1)

            var w := rng.randi_range(8, 11)
            var d := rng.randi_range(8, 11)
            var role := "room"
            var room_id := "%s_%d" % [lane, level]
            if lane == "center" and level == plaza_level:
                w = 2 * rng.randi_range(7, 8)
                d = rng.randi_range(12, 14)
                role = "plaza"
                room_id = "plaza"

            var room := add_room(room_id, role, lane, level, Vector2i(cx, cz), Vector2i(w, d))
            lane_rooms[lane].append(room)

    add_corridor("entry_left", Vector2i(-4, 0), lane_rooms["left"][0]["center"], CORRIDOR_WIDTH)
    add_corridor("entry_right", Vector2i(4, 0), lane_rooms["right"][0]["center"], CORRIDOR_WIDTH)
    add_corridor("entry_center", Vector2i(0, -3), lane_rooms["center"][0]["center"], CORRIDOR_WIDTH)

    for lane in LANES:
        var chain: Array = lane_rooms[lane]
        for i in range(chain.size() - 1):
            add_corridor("%s_link_%d" % [lane, i + 1], chain[i]["center"], chain[i + 1]["center"], CORRIDOR_WIDTH)

    for level in range(1, depth_count + 1):
        var linked := level == depth_count or level == plaza_level
        if not linked and level > 1 and rng.randf() < 0.35:
            linked = true
        if not linked:
            continue
        var width := 6 if level == plaza_level else CORRIDOR_WIDTH
        var middle: Dictionary = lane_rooms["center"][level - 1]
        add_corridor("cross_left_%d" % level, lane_rooms["left"][level - 1]["center"], middle["center"], width)
        add_corridor("cross_right_%d" % level, lane_rooms["right"][level - 1]["center"], middle["center"], width)

    for lane in ["left", "right"]:
        var outward := -1 if lane == "left" else 1
        for level in range(2, depth_count):
            if rng.randf() >= 0.6:
                continue
            var host: Dictionary = lane_rooms[lane][level - 1]
            var host_rect: Rect2i = host["rect"]
            var sw := rng.randi_range(6, 8)
            var sd := rng.randi_range(6, 8)
            var host_center: Vector2i = host["center"]
            var sx := host_center.x + outward * (int(host_rect.size.x * 0.5) + 5 + int(sw * 0.5))
            var sz := host_center.y + rng.randi_range(-2, 2)
            var yard := add_room("%s_yard_%d" % [lane, level], "yard", lane, level, Vector2i(sx, sz), Vector2i(sw, sd))
            add_corridor("%s_yard_link_%d" % [lane, level], host_center, yard["center"], CORRIDOR_WIDTH)

    for room in rooms:
        scatter_points(room)
    build_spawn_groups()


func add_module(id: String, role: String, rect: Rect2i, lane: String, depth: int) -> void:
    modules.append({
        "id": id, "role": role, "lane": lane, "depth": depth,
        "bounds": Vector4i(rect.position.x, rect.position.y, rect.end.x, rect.end.y),
    })


func add_room(id: String, role: String, lane: String, depth: int, center: Vector2i, size: Vector2i) -> Dictionary:
    var origin := Vector2i(center.x - int(size.x * 0.5), center.y - int(size.y * 0.5))
    var rect := Rect2i(origin, size)
    add_module(id, role, rect, lane, depth)
    var room := {"id": id, "role": role, "lane": lane, "depth": depth, "center": center, "rect": rect}
    rooms.append(room)
    return room


func add_corridor(id: String, a: Vector2i, b: Vector2i, width: int) -> void:
    var half := int(width * 0.5)
    if a.x != b.x:
        var x0 := mini(a.x, b.x) - half
        var x1 := maxi(a.x, b.x) + half
        add_module(id + "_h", "corridor", Rect2i(x0, a.y - half, x1 - x0, width), "", 0)
    if a.y != b.y:
        var y0 := mini(a.y, b.y) - half
        var y1 := maxi(a.y, b.y) + half
        add_module(id + "_v", "corridor", Rect2i(b.x - half, y0, width, y1 - y0), "", 0)


func pick_point(rect: Rect2i, taken: Array[Vector3], spacing: float) -> Vector3:
    var margin := 2
    var min_x := rect.position.x + margin
    var max_x := rect.end.x - margin
    var min_z := rect.position.y + margin
    var max_z := rect.end.y - margin
    if max_x <= min_x or max_z <= min_z:
        return Vector3.INF

    for attempt in range(16):
        var candidate := Vector3(float(rng.randi_range(min_x, max_x)), 0.1, float(rng.randi_range(min_z, max_z)))
        var free := true
        for other in taken:
            if other.distance_to(candidate) < spacing:
                free = false
                break
        if free:
            taken.append(candidate)
            return candidate
    return Vector3.INF


func scatter_points(room: Dictionary) -> void:
    var rect: Rect2i = room["rect"]
    var is_plaza: bool = String(room["role"]) == "plaza"
    var spawn_count := rng.randi_range(5, 6) if is_plaza else rng.randi_range(2, 3)
    var poi_count := rng.randi_range(2, 3) if is_plaza else rng.randi_range(1, 2)

    var taken: Array[Vector3] = []
    if is_plaza:
        var center: Vector2i = room["center"]
        taken.append(Vector3(float(center.x), 0.1, float(center.y)))

    for i in range(spawn_count):
        var point := pick_point(rect, taken, 3.0)
        if point != Vector3.INF:
            spawn_points.append({"pos": point, "room": room["id"], "lane": room["lane"], "depth": room["depth"]})

    for i in range(poi_count):
        var point := pick_point(rect, taken, 3.0)
        if point == Vector3.INF:
            continue
        var roll := rng.randf()
        var kind := "loot" if roll < 0.5 else ("terminal" if roll < 0.75 else "cover")
        points_of_interest.append({"pos": point, "type": kind, "room": room["id"]})


func wave_of(depth: int) -> int:
    var t := 0.0
    if depth_count > 1:
        t = float(depth - 1) / float(depth_count - 1)
    if t < 0.34:
        return 0
    if t < 0.67:
        return 1
    return 2


func build_spawn_groups() -> void:
    spawn_groups = [[], [], []]
    for wave in range(3):
        var candidates: Array = spawn_points.filter(func(p): return wave_of(int(p["depth"])) == wave)
        for lane in LANES:
            var by_lane: Array = candidates.filter(func(p): return String(p["lane"]) == lane)
            if not by_lane.is_empty():
                spawn_groups[wave].append(by_lane[rng.randi_range(0, by_lane.size() - 1)]["pos"])
        var source: Array = candidates if not candidates.is_empty() else spawn_points
        while spawn_groups[wave].size() < 3 and not source.is_empty():
            spawn_groups[wave].append(source[rng.randi_range(0, source.size() - 1)]["pos"])


func ascii_map() -> String:
    var min_x := 1000000
    var max_x := -1000000
    var min_z := 1000000
    var max_z := -1000000
    for module in modules:
        var b: Vector4i = module["bounds"]
        min_x = mini(min_x, b.x)
        max_x = maxi(max_x, b.z)
        min_z = mini(min_z, b.y)
        max_z = maxi(max_z, b.w)

    var order := {"corridor": 0, "yard": 1, "room": 1, "plaza": 2, "start": 3}
    var glyph := {"corridor": ":", "yard": "y", "room": ".", "plaza": "O", "start": "H"}
    var ordered: Array = modules.duplicate()
    ordered.sort_custom(func(a, b): return int(order.get(a["role"], 1)) < int(order.get(b["role"], 1)))

    var grid := {}
    for module in ordered:
        var b: Vector4i = module["bounds"]
        for x in range(b.x, b.z):
            for z in range(b.y, b.w):
                grid[Vector2i(x, z)] = glyph.get(module["role"], "?")
    for point in spawn_points:
        grid[Vector2i(int(point["pos"].x), int(point["pos"].z))] = "s"
    for poi in points_of_interest:
        grid[Vector2i(int(poi["pos"].x), int(poi["pos"].z))] = "*"

    var text := "seed: %d\n" % seed_value
    for z in range(min_z, max_z):
        var row := ""
        for x in range(min_x, max_x):
            row += String(grid.get(Vector2i(x, z), " "))
        text += row + "\n"
    return text


func save_ascii(path: String) -> void:
    var file := FileAccess.open(path, FileAccess.WRITE)
    if file == null:
        return
    file.store_string(ascii_map())
    file.close()
    print("Карта сохранена: ", ProjectSettings.globalize_path(path), " | seed: ", seed_value)
