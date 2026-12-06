extends RefCounted

const Skeleton = preload("res://world/generator/street_skeleton.gd")
const Plan = preload("res://world/generator/building_plan.gd")
const START := Vector2i(4, 0)
const CELL: float = 12.0
const DOOR: float = 4.0
const WALL_H: float = 4.5
const BUILDING_INSET: float = 0.1
const TROPE_WIDTH: float = 5.0
const OPEN_KINDS := ["u", "o", "P", "N"]


static func build_street_skeleton(g) -> bool:
    var sk = Skeleton.new()
    var skeleton_seed: int = int(g.rng.randi() % 2147483646) + 1
    if not sk.generate(skeleton_seed):
        return false
    g.skeleton = sk
    var plan = Plan.new()
    var plan_rng := RandomNumberGenerator.new()
    plan_rng.seed = skeleton_seed ^ 0x5BD1E995
    plan.build(sk.kind, plan_rng)
    g.set_meta("building_plan", plan)
    g.skind = sk.kind.duplicate()
    g.links = {}
    for key in sk.links.keys():
        g.links[key] = sk.links[key].duplicate()
    g.goals = sk.finals.duplicate()
    g.route_of.clear()
    var ids := {"L": 0, "C": 1, "R": 2}
    for b in sk.branches:
        var rid: int = int(ids[String(b["name"])])
        for c in b["path"]:
            g.route_of[c] = rid
    g.grid_rows = Skeleton.ROW_K + 1
    return true


static func is_open_street(g, c: Vector2i) -> bool:
    return OPEN_KINDS.has(String(g.skind.get(c, "")))


static func skip_wall(g, c: Vector2i, n: Vector2i) -> bool:
    if is_open_street(g, c) and is_open_street(g, n):
        return true
    return String(g.skind.get(c, "")) == "N" and String(g.skind.get(n, "")) == "C"


static func glyph_of(g, c: Vector2i) -> String:
    return g.skeleton.glyph(c)


static func ascii_text(g) -> String:
    if g.street_mode and g.skeleton != null:
        return g.skeleton.ascii_map()
    return g.ascii_map()


static func plaza_centers(g) -> Dictionary:
    var sk = g.skeleton
    var groups := {}
    for key in sk.plaza_of.keys():
        var id: int = int(sk.plaza_of[key])
        if not groups.has(id):
            groups[id] = []
        groups[id].append(key)
    var centers := {}
    for id in groups:
        var sum_x: float = 0.0
        var sum_y: float = 0.0
        for c in groups[id]:
            var cc: Vector2i = c
            sum_x += float(cc.x)
            sum_y += float(cc.y)
        var count: float = float(groups[id].size())
        var mid := Vector2(sum_x / count, sum_y / count)
        var best := Vector2i(-1, -1)
        var best_d: float = 1000000.0
        for c in groups[id]:
            var cc: Vector2i = c
            var d: float = Vector2(float(cc.x), float(cc.y)).distance_to(mid)
            if d < best_d:
                best_d = d
                best = cc
        centers[best] = true
    return centers


static func assign_street_rooms(g) -> void:
    g.plaza_block.clear()
    var centers: Dictionary = plaza_centers(g)
    var keys: Array = g.skind.keys()
    keys.sort_custom(func(a, b): return a.y < b.y or (a.y == b.y and a.x < b.x))
    for key in keys:
        var c: Vector2i = key
        if c == START:
            continue
        var sk_kind: String = String(g.skind[c])
        var kind_name: String = "normal"
        match sk_kind:
            "F":
                kind_name = "boss"
            "K":
                kind_name = "dead_end"
            "t", "T":
                kind_name = "corridor"
            "P":
                if centers.has(c):
                    kind_name = "plaza"
        var options: Array = g.cell_options(kind_name)
        if kind_name == "normal":
            var filtered: Array = options.filter(func(o): return not String(o["proto"]["name"]).contains("pillar") and not String(o["proto"]["name"]).contains("crate"))
            if not filtered.is_empty():
                options = filtered
        if options.is_empty() and kind_name != "normal":
            options = g.cell_options("normal")
        if options.is_empty():
            push_warning("Нет заготовок типа " + kind_name)
            continue
        var choice: Dictionary = g.pick_weighted(options)
        choice["doors"] = g.derived_doors(c)
        g.place_cell(c, choice)


static func is_narrow(g, c: Vector2i) -> bool:
    var k: String = String(g.skind.get(c, ""))
    return k == "u" or k == "t" or k == "T"


static func trope_width(_g, _c: Vector2i) -> float:
    return TROPE_WIDTH


static func u_width(g, c: Vector2i) -> float:
    var kind_here: String = String(g.skind.get(c, ""))
    if kind_here == "t" or kind_here == "T":
        return trope_width(g, c)
    var sk = g.skeleton
    if sk == null or not sk.cell_branch.has(c):
        return 4.0
    return float(sk.branches[int(sk.cell_branch[c])]["width"])


static func neighbor_half_open(g, n: Vector2i, hw: float) -> float:
    var k: String = String(g.skind.get(n, ""))
    if k == "o" or k == "P" or k == "N":
        return hw
    if k == "t" or k == "T":
        return minf(hw, TROPE_WIDTH * 0.5)
    return minf(hw, DOOR * 0.5)


static func u_segments(g, c: Vector2i) -> Array:
    var out: Array = []
    var h: float = CELL * 0.5
    var hw: float = u_width(g, c) * 0.5
    for side in ["N", "E", "S", "W"]:
        var neighbor: Vector2i = c + g.DIRS[side]
        var linked: bool = g.links.has(c) and g.links[c].has(side) and g.cells.has(neighbor)
        var close_edge: bool = false
        var k2: float = hw
        if linked and String(g.skind.get(neighbor, "")) != "u":
            close_edge = true
            k2 = neighbor_half_open(g, neighbor, hw)
        match side:
            "N":
                if linked:
                    out.append([Vector2(-hw, -h), Vector2(-hw, -hw), Vector2(-1.0, 0.0)])
                    out.append([Vector2(hw, -h), Vector2(hw, -hw), Vector2(1.0, 0.0)])
                    if close_edge:
                        out.append([Vector2(-h, -h), Vector2(-k2, -h), Vector2(0.0, -1.0)])
                        out.append([Vector2(k2, -h), Vector2(h, -h), Vector2(0.0, -1.0)])
                else:
                    out.append([Vector2(-hw, -hw), Vector2(hw, -hw), Vector2(0.0, -1.0)])
            "S":
                if linked:
                    out.append([Vector2(-hw, hw), Vector2(-hw, h), Vector2(-1.0, 0.0)])
                    out.append([Vector2(hw, hw), Vector2(hw, h), Vector2(1.0, 0.0)])
                    if close_edge:
                        out.append([Vector2(-h, h), Vector2(-k2, h), Vector2(0.0, 1.0)])
                        out.append([Vector2(k2, h), Vector2(h, h), Vector2(0.0, 1.0)])
                else:
                    out.append([Vector2(-hw, hw), Vector2(hw, hw), Vector2(0.0, 1.0)])
            "E":
                if linked:
                    out.append([Vector2(hw, -hw), Vector2(h, -hw), Vector2(0.0, -1.0)])
                    out.append([Vector2(hw, hw), Vector2(h, hw), Vector2(0.0, 1.0)])
                    if close_edge:
                        out.append([Vector2(h, -h), Vector2(h, -k2), Vector2(1.0, 0.0)])
                        out.append([Vector2(h, k2), Vector2(h, h), Vector2(1.0, 0.0)])
                else:
                    out.append([Vector2(hw, -hw), Vector2(hw, hw), Vector2(1.0, 0.0)])
            "W":
                if linked:
                    out.append([Vector2(-h, -hw), Vector2(-hw, -hw), Vector2(0.0, -1.0)])
                    out.append([Vector2(-h, hw), Vector2(-hw, hw), Vector2(0.0, 1.0)])
                    if close_edge:
                        out.append([Vector2(-h, -h), Vector2(-h, -k2), Vector2(-1.0, 0.0)])
                        out.append([Vector2(-h, k2), Vector2(-h, h), Vector2(-1.0, 0.0)])
                else:
                    out.append([Vector2(-hw, -hw), Vector2(-hw, hw), Vector2(-1.0, 0.0)])
    return out


static func u_floor(g, c: Vector2i) -> Array:
    var h: float = CELL * 0.5
    var w: float = u_width(g, c)
    var hw: float = w * 0.5
    var out: Array = [Rect2(Vector2(-hw, -hw), Vector2(w, w))]
    for side in ["N", "E", "S", "W"]:
        var neighbor: Vector2i = c + g.DIRS[side]
        if not (g.links.has(c) and g.links[c].has(side) and g.cells.has(neighbor)):
            continue
        match side:
            "N":
                out.append(Rect2(Vector2(-hw, -h), Vector2(w, h - hw)))
            "S":
                out.append(Rect2(Vector2(-hw, hw), Vector2(w, h - hw)))
            "E":
                out.append(Rect2(Vector2(hw, -hw), Vector2(h - hw, w)))
            "W":
                out.append(Rect2(Vector2(-h, -hw), Vector2(h - hw, w)))
    return out


static func marker_ok(g, c: Vector2i, p: Vector3) -> bool:
    if not is_narrow(g, c):
        return true
    var w: Vector3 = g.cell_world(c)
    var local := Vector2(p.x - w.x, p.z - w.z)
    for r in u_floor(g, c):
        var rect: Rect2 = r
        if rect.grow(-0.4).has_point(local):
            return true
    return false


static func building_look(g, c: Vector2i) -> Dictionary:
    var plan = g.get_meta("building_plan", null)
    if plan != null and plan.id_of.has(c):
        return plan.buildings[int(plan.id_of[c])]
    return {"height": Plan.HEIGHT_MIN, "color": Plan.PALETTE[0]}


static func has_building(g, c: Vector2i) -> bool:
    var plan = g.get_meta("building_plan", null)
    return plan != null and plan.id_of.has(c)


static func corner_owner(g, c: Vector2i, sx: int, sz: int) -> Vector2i:
    var in_x: Vector2i = c + Vector2i(sx, 0)
    var in_z: Vector2i = c + Vector2i(0, -sz)
    if has_building(g, in_x):
        return in_x
    if has_building(g, in_z):
        return in_z
    return c + Vector2i(sx, -sz)


static func add_facade(g, base: Vector3, off_x: float, off_z: float, size_x: float, size_z: float, owner_cell: Vector2i) -> void:
    var look: Dictionary = building_look(g, owner_cell)
    var height: float = float(look["height"])
    var color: Color = look["color"]
    add_visual_box(g, base + Vector3(off_x, height * 0.5, off_z), Vector3(size_x - 0.05, height, size_z - 0.05), color)


static func build_u_visuals(g) -> void:
    if g.skeleton == null:
        return
    var h: float = CELL * 0.5
    for key in g.skind.keys():
        var c: Vector2i = key
        var kind_here: String = String(g.skind[c])
        if kind_here != "u" and kind_here != "t" and kind_here != "T":
            continue
        var hw: float = u_width(g, c) * 0.5
        var margin: float = h - hw
        var base: Vector3 = g.cell_world(c)
        var mid: float = hw + margin * 0.5
        for sx in [-1.0, 1.0]:
            for sz in [-1.0, 1.0]:
                add_facade(g, base, float(sx) * mid, float(sz) * mid, margin, margin, corner_owner(g, c, int(sx), int(sz)))
        for side in ["N", "E", "S", "W"]:
            var neighbor: Vector2i = c + g.DIRS[side]
            if g.links.has(c) and g.links[c].has(side) and g.cells.has(neighbor):
                continue
            match side:
                "N":
                    add_facade(g, base, 0.0, -mid, hw * 2.0, margin, neighbor)
                "S":
                    add_facade(g, base, 0.0, mid, hw * 2.0, margin, neighbor)
                "E":
                    add_facade(g, base, mid, 0.0, margin, hw * 2.0, neighbor)
                "W":
                    add_facade(g, base, -mid, 0.0, margin, hw * 2.0, neighbor)


static func build_building_visuals(g) -> void:
    var plan = g.get_meta("building_plan", null)
    if plan == null:
        return
    for key in plan.id_of.keys():
        var c: Vector2i = key
        if String(g.skind.get(c, "")) == "T":
            continue
        var look: Dictionary = plan.buildings[int(plan.id_of[c])]
        var height: float = float(look["height"])
        var color: Color = look["color"]
        var lo := Vector2(-CELL * 0.5, -CELL * 0.5)
        var hi := Vector2(CELL * 0.5, CELL * 0.5)
        for side in ["N", "E", "S", "W"]:
            var nb: Vector2i = c + g.DIRS[side]
            if has_building(g, nb):
                continue
            var nb_kind: String = String(g.skind.get(nb, ""))
            if nb_kind == "u" or nb_kind == "t":
                continue
            match side:
                "N":
                    lo.y += BUILDING_INSET
                "S":
                    hi.y -= BUILDING_INSET
                "E":
                    hi.x -= BUILDING_INSET
                "W":
                    lo.x += BUILDING_INSET
        var center: Vector2 = (lo + hi) * 0.5
        add_visual_box(g, g.cell_world(c) + Vector3(center.x, height * 0.5, center.y), Vector3(hi.x - lo.x, height, hi.y - lo.y), color)


static func add_visual_box(g, at: Vector3, size: Vector3, color: Color) -> void:
    var visual := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
    visual.mesh = mesh
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    visual.material_override = material
    visual.position = at
    g.root.add_child(visual)


static func build_trope_visuals(g) -> void:
    if not g.street_mode or g.skeleton == null:
        return
    build_u_visuals(g)
    build_building_visuals(g)
    for t in g.skeleton.tropes:
        if not bool(t["closed"]):
            continue
        var cell: Vector2i = t["cell"]
        var base: Vector3 = g.cell_world(cell)
        var w: float = u_width(g, cell)
        var look: Dictionary = building_look(g, cell)
        var height: float = float(look["height"])
        var color: Color = look["color"]
        var roof: float = height - WALL_H
        var roof_at: Vector3 = base + Vector3(0.0, WALL_H + roof * 0.5, 0.0)
        if int(t["axis"]) == 0:
            add_visual_box(g, roof_at, Vector3(CELL - 0.05, roof, w), color)
        else:
            add_visual_box(g, roof_at, Vector3(w, roof, CELL - 0.05), color)
