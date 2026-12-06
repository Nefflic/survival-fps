extends RefCounted

const Skeleton = preload("res://world/generator/street_skeleton.gd")
const Plan = preload("res://world/generator/building_plan.gd")
const FacadeDecor = preload("res://world/generator/facade_decor.gd")
const Passages = preload("res://world/generator/passage_plan.gd")
const Geo = preload("res://world/generator/passage_geometry.gd")
const START := Vector2i(4, 0)
const CELL: float = 12.0
const DOOR: float = 4.0
const WALL_H: float = 4.5
const COLUMN_MAX: float = 3.5
const COLUMN_H: float = 6.0
const COLUMN_COLOR: Color = Color(0.56, 0.55, 0.52)
const BUILDING_INSET: float = -0.03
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
    var passages = Passages.new()
    passages.build(sk, skeleton_seed ^ 0x2F6B3A1D)
    var geo = Geo.new()
    geo.setup(sk, passages)
    g.set_meta("passage_geo", geo)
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
    var geo = g.get_meta("passage_geo", null)
    if geo != null:
        return geo.wall_segments(c)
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
    var geo = g.get_meta("passage_geo", null)
    if geo != null:
        return geo.floor_rects(c)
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
    var geo = g.get_meta("passage_geo", null)
    if geo != null:
        var w0: Vector3 = g.cell_world(c)
        return geo.point_ok(c, Vector2(p.x - w0.x, p.z - w0.z), 0.4)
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
    if g.has_meta("passage_geo"):
        build_u_visuals_geo(g)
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
        decorate_u_cell(g, c, base, hw, h, margin, mid)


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
        decorate_building_cell(g, c, height, color)


const SIDE_VEC := {
    "N": Vector3(0.0, 0.0, -1.0),
    "E": Vector3(1.0, 0.0, 0.0),
    "S": Vector3(0.0, 0.0, 1.0),
    "W": Vector3(-1.0, 0.0, 0.0),
}


static func building_id_of(g, c: Vector2i) -> int:
    var plan = g.get_meta("building_plan", null)
    if plan != null and plan.id_of.has(c):
        return int(plan.id_of[c])
    return -1


static func side_linked(g, c: Vector2i, side: String) -> bool:
    var neighbor: Vector2i = c + g.DIRS[side]
    return g.links.has(c) and g.links[c].has(side) and g.cells.has(neighbor)


static func decorate_u_cell(g, c: Vector2i, base: Vector3, hw: float, _h: float, margin: float, mid: float) -> void:
    var decor = g.get_meta("facade_decor", null)
    if decor == null:
        return
    for sx in [-1, 1]:
        for sz in [-1, 1]:
            var owner_cell: Vector2i = corner_owner(g, c, sx, sz)
            var look: Dictionary = building_look(g, owner_cell)
            var height: float = float(look["height"])
            var color: Color = look["color"]
            var bid: int = building_id_of(g, owner_cell)
            if side_linked(g, c, "S" if sz > 0 else "N"):
                decor.add_face(base + Vector3(float(sx) * hw, 0.0, float(sz) * mid), Vector3(-float(sx), 0.0, 0.0), margin, height, bid, color)
            if side_linked(g, c, "E" if sx > 0 else "W"):
                decor.add_face(base + Vector3(float(sx) * mid, 0.0, float(sz) * hw), Vector3(0.0, 0.0, -float(sz)), margin, height, bid, color)
    for side in ["N", "E", "S", "W"]:
        if side_linked(g, c, side):
            continue
        var neighbor: Vector2i = c + g.DIRS[side]
        var look2: Dictionary = building_look(g, neighbor)
        var dir: Vector3 = SIDE_VEC[side]
        decor.add_face(base + dir * hw, -dir, hw * 2.0, float(look2["height"]), building_id_of(g, neighbor), look2["color"])


static func decorate_building_cell(g, c: Vector2i, height: float, color: Color) -> void:
    var decor = g.get_meta("facade_decor", null)
    if decor == null:
        return
    var bid: int = building_id_of(g, c)
    var base: Vector3 = g.cell_world(c)
    for side in ["N", "E", "S", "W"]:
        var nb: Vector2i = c + g.DIRS[side]
        if has_building(g, nb):
            continue
        var nb_kind: String = String(g.skind.get(nb, ""))
        if nb_kind == "u" or nb_kind == "t":
            continue
        var dir: Vector3 = SIDE_VEC[side]
        decor.add_face(base + dir * (CELL * 0.5 - BUILDING_INSET), dir, CELL, height, bid, color)


static func owner_for_dir(g, c: Vector2i, nrm: Vector2) -> Vector2i:
    var side: String = "E" if nrm.x > 0.0 else "W"
    if absf(nrm.y) > absf(nrm.x):
        side = "S" if nrm.y > 0.0 else "N"
    var first: Vector2i = c + g.DIRS[side]
    if has_building(g, first):
        return first
    for s2 in ["N", "E", "S", "W"]:
        var nb: Vector2i = c + g.DIRS[s2]
        if has_building(g, nb):
            return nb
    return first


static func piece_owner(g, c: Vector2i, piece: PackedVector2Array) -> Vector2i:
    var sums := {"N": 0.0, "E": 0.0, "S": 0.0, "W": 0.0}
    var cnt: int = piece.size()
    for i in range(cnt):
        var a: Vector2 = piece[i]
        var b: Vector2 = piece[(i + 1) % cnt]
        var len: float = a.distance_to(b)
        if absf(a.y + 6.0) < 0.03 and absf(b.y + 6.0) < 0.03:
            sums["N"] += len
        elif absf(a.y - 6.0) < 0.03 and absf(b.y - 6.0) < 0.03:
            sums["S"] += len
        elif absf(a.x - 6.0) < 0.03 and absf(b.x - 6.0) < 0.03:
            sums["E"] += len
        elif absf(a.x + 6.0) < 0.03 and absf(b.x + 6.0) < 0.03:
            sums["W"] += len
    var best_side: String = ""
    var best_v: float = -1.0
    for side in ["N", "E", "S", "W"]:
        var nb: Vector2i = c + g.DIRS[side]
        if has_building(g, nb) and float(sums[side]) > best_v:
            best_v = float(sums[side])
            best_side = side
    if best_side == "":
        return c
    return c + g.DIRS[best_side]


static func add_prism(g, base: Vector3, poly: PackedVector2Array, y0: float, y1: float, color: Color) -> void:
    var tris: PackedInt32Array = Geometry2D.triangulate_polygon(poly)
    if tris.is_empty():
        return
    var batches: Dictionary = g.get_meta("prism_batches", {})
    var key: String = color.to_html()
    if not batches.has(key):
        batches[key] = {"color": color, "v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
    var batch: Dictionary = batches[key]
    var verts: PackedVector3Array = batch["v"]
    var norms: PackedVector3Array = batch["n"]
    var idx: PackedInt32Array = batch["i"]
    var start: int = verts.size()
    for p in poly:
        verts.append(base + Vector3(p.x, y1, p.y))
        norms.append(Vector3.UP)
    for ti in tris:
        idx.append(start + ti)
    var cnt: int = poly.size()
    for i in range(cnt):
        var a: Vector2 = poly[i]
        var b: Vector2 = poly[(i + 1) % cnt]
        var d: Vector2 = b - a
        if d.length() < 0.01:
            continue
        var nrm: Vector2 = Vector2(d.y, -d.x).normalized()
        if Geometry2D.is_point_in_polygon((a + b) * 0.5 + nrm * 0.05, poly):
            nrm = -nrm
        var n3 := Vector3(nrm.x, 0.0, nrm.y)
        var s0: int = verts.size()
        verts.append(base + Vector3(a.x, y0, a.y))
        verts.append(base + Vector3(b.x, y0, b.y))
        verts.append(base + Vector3(b.x, y1, b.y))
        verts.append(base + Vector3(a.x, y1, a.y))
        for k in range(4):
            norms.append(n3)
        idx.append_array(PackedInt32Array([s0, s0 + 1, s0 + 2, s0, s0 + 2, s0 + 3]))
    batch["v"] = verts
    batch["n"] = norms
    batch["i"] = idx
    batches[key] = batch
    g.set_meta("prism_batches", batches)


static func flush_prisms(g) -> void:
    var batches: Dictionary = g.get_meta("prism_batches", {})
    for key in batches:
        var batch: Dictionary = batches[key]
        var arrays: Array = []
        arrays.resize(Mesh.ARRAY_MAX)
        arrays[Mesh.ARRAY_VERTEX] = batch["v"]
        arrays[Mesh.ARRAY_NORMAL] = batch["n"]
        arrays[Mesh.ARRAY_INDEX] = batch["i"]
        var mesh := ArrayMesh.new()
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
        var mat := StandardMaterial3D.new()
        mat.albedo_color = batch["color"]
        mat.cull_mode = BaseMaterial3D.CULL_DISABLED
        var inst := MeshInstance3D.new()
        inst.mesh = mesh
        inst.material_override = mat
        g.root.add_child(inst)
    g.set_meta("prism_batches", {})


static func build_u_visuals_geo(g) -> void:
    var geo = g.get_meta("passage_geo", null)
    var decor = g.get_meta("facade_decor", null)
    for key in g.skind.keys():
        var c: Vector2i = key
        if not is_narrow(g, c):
            continue
        var base: Vector3 = g.cell_world(c)
        var cols: Array = column_pieces(g, c)
        for piece in geo.facade_pieces(c):
            var pc: PackedVector2Array = piece
            var look: Dictionary = building_look(g, piece_owner(g, c, pc))
            if cols.has(pc):
                add_prism(g, base, pc, 0.0, COLUMN_H, COLUMN_COLOR)
            else:
                add_prism(g, base, pc, 0.0, float(look["height"]), look["color"])
        if decor == null:
            continue
        for seg in geo.wall_segments(c):
            var a: Vector2 = seg[0]
            var b: Vector2 = seg[1]
            var nrm: Vector2 = seg[2]
            if column_hit(g, c, (a + b) * 0.5):
                continue
            var owner_cell: Vector2i = owner_for_dir(g, c, nrm)
            var look2: Dictionary = building_look(g, owner_cell)
            var mid: Vector2 = (a + b) * 0.5
            decor.add_face(base + Vector3(mid.x, 0.0, mid.y), Vector3(-nrm.x, 0.0, -nrm.y), a.distance_to(b), float(look2["height"]), building_id_of(g, owner_cell), look2["color"])
    for tr in g.skeleton.tropes:
        if not bool(tr["closed"]):
            continue
        var cell: Vector2i = tr["cell"]
        var look3: Dictionary = building_look(g, cell)
        add_prism(g, g.cell_world(cell), geo.walkable(cell), WALL_H, float(look3["height"]), look3["color"])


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
    var decor = FacadeDecor.new()
    g.set_meta("facade_decor", decor)
    g.set_meta("prism_batches", {})
    build_u_visuals(g)
    build_building_visuals(g)
    decor.flush(g.root)
    flush_prisms(g)
    for t in g.skeleton.tropes:
        if not bool(t["closed"]) or g.has_meta("passage_geo"):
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


static func column_pieces(g, c: Vector2i) -> Array:
    var out: Array = []
    var geo = g.get_meta("passage_geo", null)
    if geo == null:
        return out
    var h: float = CELL * 0.5
    for piece in geo.facade_pieces(c):
        var pc: PackedVector2Array = piece
        var lox: float = INF
        var loy: float = INF
        var hix: float = -INF
        var hiy: float = -INF
        for p in pc:
            lox = minf(lox, p.x)
            loy = minf(loy, p.y)
            hix = maxf(hix, p.x)
            hiy = maxf(hiy, p.y)
        if maxf(hix - lox, hiy - loy) > COLUMN_MAX:
            continue
        var open_sides: int = 0
        if loy < -h + 0.1 and is_open_street(g, c + g.DIRS["N"]):
            open_sides += 1
        if hiy > h - 0.1 and is_open_street(g, c + g.DIRS["S"]):
            open_sides += 1
        if lox < -h + 0.1 and is_open_street(g, c + g.DIRS["W"]):
            open_sides += 1
        if hix > h - 0.1 and is_open_street(g, c + g.DIRS["E"]):
            open_sides += 1
        if open_sides >= 2:
            out.append(pc)
    return out


static func column_hit(g, c: Vector2i, mid: Vector2) -> bool:
    for pc in column_pieces(g, c):
        for gp in Geometry2D.offset_polygon(pc, 0.1):
            if Geometry2D.is_point_in_polygon(mid, gp):
                return true
    return false
