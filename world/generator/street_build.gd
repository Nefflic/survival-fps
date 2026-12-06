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
const BUILDING_INSET: float = -0.2
const TROPE_WIDTH: float = 5.0
const OPEN_KINDS := ["u", "o", "P", "N"]


static func build_street_skeleton(g) -> bool:
    var sk = Skeleton.new()
    var skeleton_seed: int = int(g.rng.randi() % 2147483646) + 1
    print("SKELETON_SEED ", skeleton_seed)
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
    if is_open_street(g, c) and is_narrow(g, n):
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
            if nb_kind == "u" or nb_kind == "t" or nb_kind == "T":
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
        if nb_kind == "u" or nb_kind == "t" or nb_kind == "T":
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


static func corner_diag_owner(g, c: Vector2i, piece: PackedVector2Array) -> Vector2i:
    for v in piece:
        if absf(absf(v.x) - 6.0) < 0.03 and absf(absf(v.y) - 6.0) < 0.03:
            var d: Vector2i = c + Vector2i(1 if v.x > 0.0 else -1, -1 if v.y > 0.0 else 1)
            if has_building(g, d):
                return d
    return Vector2i(-1000, -1000)


static func owner_for_seg(g, geo, c: Vector2i, a: Vector2, b: Vector2, nrm: Vector2) -> Vector2i:
    var side: String = "E" if nrm.x > 0.0 else "W"
    if absf(nrm.y) > absf(nrm.x):
        side = "S" if nrm.y > 0.0 else "N"
    var first: Vector2i = c + g.DIRS[side]
    if has_building(g, first):
        return first
    var mid: Vector2 = (a + b) * 0.5
    var best_po := Vector2i(-1000, -1000)
    var best_d: float = 0.4
    for piece in geo.facade_pieces(c):
        var pc: PackedVector2Array = piece
        var dmin: float = INF
        for i in range(pc.size()):
            var q: Vector2 = Geometry2D.get_closest_point_to_segment(mid, pc[i], pc[(i + 1) % pc.size()])
            dmin = minf(dmin, mid.distance_to(q))
        if dmin < best_d:
            var po: Vector2i = piece_owner_near(g, c, pc, mid)
            if has_building(g, po):
                best_d = dmin
                best_po = po
    if best_po.x > -100:
        return best_po
    print("NOOWNER_SEG ", c, " ", g.skind.get(c, ""), " side=", side, " neighbor=", first, " ", g.skind.get(first, ""))
    return owner_for_dir(g, c, nrm)


static func piece_owner_near(g, c: Vector2i, piece: PackedVector2Array, mid: Vector2) -> Vector2i:
    var best := Vector2i(-1000, -1000)
    var best_d: float = INF
    var cnt: int = piece.size()
    for i in range(cnt):
        var a: Vector2 = piece[i]
        var b: Vector2 = piece[(i + 1) % cnt]
        var side: String = ""
        if absf(a.y + 6.0) < 0.03 and absf(b.y + 6.0) < 0.03:
            side = "N"
        elif absf(a.y - 6.0) < 0.03 and absf(b.y - 6.0) < 0.03:
            side = "S"
        elif absf(a.x - 6.0) < 0.03 and absf(b.x - 6.0) < 0.03:
            side = "E"
        elif absf(a.x + 6.0) < 0.03 and absf(b.x + 6.0) < 0.03:
            side = "W"
        if side == "":
            continue
        var nb: Vector2i = c + g.DIRS[side]
        if not has_building(g, nb):
            continue
        var q: Vector2 = Geometry2D.get_closest_point_to_segment(mid, a, b)
        var d: float = mid.distance_to(q)
        if d < best_d:
            best_d = d
            best = nb
    if best.x > -100:
        return best
    return piece_owner(g, c, piece)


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
    var bcount: int = 0
    for sd in ["N", "E", "S", "W"]:
        if has_building(g, c + g.DIRS[sd]) and float(sums[sd]) > 0.03:
            bcount += 1
    if bcount >= 2:
        print("MULTIPIECE ", c, " ", g.skind.get(c, ""), " sums=", sums, " poly=", piece)
    if best_side != "" and best_v >= 0.03:
        return c + g.DIRS[best_side]
    var diag: Vector2i = corner_diag_owner(g, c, piece)
    if diag.x > -100:
        return diag
    if best_side == "":
        return c
    return c + g.DIRS[best_side]


static func add_prism(g, base: Vector3, poly: PackedVector2Array, y0: float, y1: float, color: Color) -> void:
    dbg_rec_prism(g, base, poly, y0, y1)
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


static func trim_face(pieces: Array, a: Vector2, b: Vector2, fn: Vector2) -> Array:
    var length: float = a.distance_to(b)
    if length < 0.6:
        return [a, b]
    var off: Vector2 = -fn * 0.15
    var steps: int = maxi(int(ceil(length / 0.1)), 1)
    var ok: Array = []
    for i in range(steps + 1):
        var pt: Vector2 = a.lerp(b, float(i) / float(steps)) + off
        var inside: bool = false
        for pc in pieces:
            if Geometry2D.is_point_in_polygon(pt, pc):
                inside = true
                break
        ok.append(inside)
    var m: int = int(steps * 0.5)
    if not ok[m]:
        return [a, b]
    var lo: int = m
    while lo > 0 and ok[lo - 1]:
        lo -= 1
    var hi: int = m
    while hi < steps and ok[hi + 1]:
        hi += 1
    if lo == 0 and hi == steps:
        return [a, b]
    return [a.lerp(b, float(lo) / float(steps)), a.lerp(b, float(hi) / float(steps))]


static func support_height(g, geo, c: Vector2i, a: Vector2, b: Vector2, fn: Vector2, default_h: float) -> float:
    var pt: Vector2 = (a + b) * 0.5 - fn * 0.15
    for piece in geo.facade_pieces(c):
        var pc: PackedVector2Array = piece
        if Geometry2D.is_point_in_polygon(pt, pc):
            var lk: Dictionary = building_look(g, piece_owner(g, c, pc))
            return minf(default_h, float(lk["height"]))
    var bn: Vector2 = -fn
    var sd: String = "E" if bn.x > 0.0 else "W"
    if absf(bn.y) > absf(bn.x):
        sd = "S" if bn.y > 0.0 else "N"
    var nb: Vector2i = c + g.DIRS[sd]
    if g.skind.has(nb) and not is_narrow(g, nb):
        var lk2: Dictionary = building_look(g, nb)
        return minf(default_h, float(lk2["height"]))
    return default_h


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
            var owner_cell: Vector2i = owner_for_seg(g, geo, c, a, b, nrm)
            var look2: Dictionary = building_look(g, owner_cell)
            var mid: Vector2 = (a + b) * 0.5
            var fn: Vector2 = -nrm
            var qp: Vector2 = mid + fn * 0.2
            var sd: String = "E" if nrm.x > 0.0 else "W"
            if absf(nrm.y) > absf(nrm.x):
                sd = "S" if nrm.y > 0.0 else "N"
            if absf(qp.x) < CELL * 0.5 - 0.01 and absf(qp.y) < CELL * 0.5 - 0.01 and not Geometry2D.is_point_in_polygon(qp, geo.walkable(c)) and not has_building(g, c + g.DIRS[sd]):
                fn = nrm
            var span: Array = trim_face(geo.facade_pieces(c), a, b, fn)
            var a2: Vector2 = span[0]
            var b2: Vector2 = span[1]
            var blocked: int = 0
            for tt in [0.17, 0.5, 0.83]:
                var tt_f: float = tt
                var sp: Vector2 = a2.lerp(b2, tt_f) + fn * 0.25
                if absf(sp.x) < CELL * 0.5 - 0.01 and absf(sp.y) < CELL * 0.5 - 0.01 and not Geometry2D.is_point_in_polygon(sp, geo.walkable(c)):
                    blocked += 1
            if blocked >= 2:
                continue
            var bn2: Vector2 = -fn
            var mid_e: Vector2 = (a2 + b2) * 0.5
            if mid_e.dot(bn2) > CELL * 0.5 - 0.1:
                var sd2: String = "E" if bn2.x > 0.0 else "W"
                if absf(bn2.y) > absf(bn2.x):
                    sd2 = "S" if bn2.y > 0.0 else "N"
                var nb2: Vector2i = c + g.DIRS[sd2]
                if g.skind.has(nb2) and not is_open_street(g, nb2) and not has_building(g, nb2):
                    continue
            var mid2: Vector2 = (a2 + b2) * 0.5
            var face_h: float = support_height(g, geo, c, a2, b2, fn, float(look2["height"]))
            print("FACEU ", snappedf(base.x + mid2.x, 0.01), " ", snappedf(base.z + mid2.y, 0.01), " c=", c, " ", g.skind.get(c, ""), " owner=", owner_cell, " nrm=", nrm, " fn=", fn)
            decor.add_face(base + Vector3(mid2.x, 0.0, mid2.y), Vector3(fn.x, 0.0, fn.y), a2.distance_to(b2), face_h, building_id_of(g, owner_cell), look2["color"])
    for tr in g.skeleton.tropes:
        if not bool(tr["closed"]):
            continue
        var cell: Vector2i = tr["cell"]
        var look3: Dictionary = building_look(g, cell)
        var roof_h: float = float(look3["height"])
        for piece in geo.facade_pieces(cell):
            var pcp: PackedVector2Array = piece
            var lk: Dictionary = building_look(g, piece_owner(g, cell, pcp))
            roof_h = minf(roof_h, float(lk["height"]))
        if roof_h > WALL_H + 0.2:
            add_prism(g, g.cell_world(cell), geo.walkable(cell), WALL_H, roof_h, look3["color"])


static func build_trope_end_faces(g) -> void:
    var decor = g.get_meta("facade_decor", null)
    var geo = g.get_meta("passage_geo", null)
    if decor == null or geo == null:
        return
    for key in g.skind.keys():
        var c: Vector2i = key
        if not is_narrow(g, c):
            continue
        var cols: Array = column_pieces(g, c)
        for side in ["N", "E", "S", "W"]:
            var nb: Vector2i = c + g.DIRS[side]
            if not g.skind.has(nb) or not is_open_street(g, nb):
                continue
            if not border_edge_blocked(g, c, side):
                continue
            var dir: Vector3 = SIDE_VEC[side]
            var dvec := Vector2(dir.x, dir.z)
            var best_h: float = -1.0
            var best_cell: Vector2i = c
            for piece in geo.facade_pieces(c):
                var pc: PackedVector2Array = piece
                if cols.has(pc):
                    continue
                var touches: bool = false
                for v in pc:
                    if Vector2(v).dot(dvec) > CELL * 0.5 - 0.05:
                        touches = true
                if not touches:
                    continue
                var oc: Vector2i = piece_owner(g, c, pc)
                var lk: Dictionary = building_look(g, oc)
                if float(lk["height"]) > best_h:
                    best_h = float(lk["height"])
                    best_cell = oc
            var look: Dictionary = building_look(g, best_cell)
            decor.add_face(g.cell_world(c) + dir * (CELL * 0.5), dir, CELL - 0.08, float(look["height"]), building_id_of(g, best_cell), look["color"])
            print("TRFACE ", c, " ", side, " h=", look["height"], " owner=", best_cell)


static func add_visual_box(g, at: Vector3, size: Vector3, color: Color) -> void:
    dbg_rec_box(g, at, size)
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
    g.set_meta("dbg_geo", [])
    g.set_meta("prism_batches", {})
    build_u_visuals(g)
    build_building_visuals(g)
    build_border_facades(g)
    build_trope_end_faces(g)
    decor.flush(g.root)
    flush_prisms(g)
    dbg_floating(g)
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


static func border_edge_blocked(g, c: Vector2i, side: String) -> bool:
    if not is_narrow(g, c):
        return false
    var geo = g.get_meta("passage_geo", null)
    if geo == null:
        return false
    var d: Vector3 = SIDE_VEC[side]
    var wp = geo.walkable(c)
    for lat in [-4.0, 0.0, 4.0]:
        var lat_f: float = lat
        var q: Vector2 = Vector2(d.x, d.z) * (CELL * 0.5 - 0.25) + Vector2(-d.z, d.x) * lat_f
        if Geometry2D.is_point_in_polygon(q, wp):
            return false
    return true


static func build_border_facades(g) -> void:
    var decor = g.get_meta("facade_decor", null)
    var plan = g.get_meta("building_plan", null)
    if decor == null or plan == null or plan.buildings.is_empty():
        return
    for key in g.skind.keys():
        var c: Vector2i = key
        if not is_open_street(g, c):
            continue
        for side in ["N", "E", "S", "W"]:
            var nb: Vector2i = c + g.DIRS[side]
            if g.skind.has(nb) or has_building(g, nb):
                continue
            var idx: int = absi(hash([c.x, c.y, side])) % plan.buildings.size()
            var look: Dictionary = plan.buildings[idx]
            var height: float = float(look["height"])
            var color: Color = look["color"]
            var dir: Vector3 = SIDE_VEC[side]
            var depth: float = 3.0
            var face_at: Vector3 = g.cell_world(c) + dir * (CELL * 0.5 + BUILDING_INSET)
            var center: Vector3 = face_at + dir * (depth * 0.5) + Vector3(0.0, height * 0.5, 0.0)
            var size := Vector3(CELL, height, depth)
            if side == "E" or side == "W":
                size = Vector3(depth, height, CELL)
            add_visual_box(g, center, size, color)
            if not border_edge_blocked(g, c, side):
                decor.add_face(face_at, -dir, CELL, height, idx, color)


static func dbg_who() -> String:
    var st: Array = get_stack()
    if st.size() > 3:
        return "%s:%d" % [st[3]["function"], st[3]["line"]]
    return "?"


static func dbg_push(g, kind: String, lo: Vector3, hi: Vector3, who: String, poly = null) -> void:
    if not g.has_meta("dbg_geo"):
        return
    var arr: Array = g.get_meta("dbg_geo")
    var d := {"k": kind, "lo": lo, "hi": hi, "who": who}
    if poly != null:
        d["poly"] = poly
    arr.append(d)


static func dbg_rec_box(g, at: Vector3, size: Vector3) -> void:
    dbg_push(g, "box", at - size * 0.5, at + size * 0.5, dbg_who())


static func dbg_rec_prism(g, base: Vector3, poly, y0, y1) -> void:
    var lox: float = INF
    var loy: float = INF
    var hix: float = -INF
    var hiy: float = -INF
    var wp := PackedVector2Array()
    for p in poly:
        lox = minf(lox, p.x)
        loy = minf(loy, p.y)
        hix = maxf(hix, p.x)
        hiy = maxf(hiy, p.y)
        wp.append(Vector2(base.x + p.x, base.z + p.y))
    dbg_push(g, "prism", Vector3(base.x + lox, base.y + float(y0), base.z + loy), Vector3(base.x + hix, base.y + float(y1), base.z + hiy), dbg_who(), wp)


static func dbg_solid_at(recs: Array, p: Vector3) -> bool:
    for r in recs:
        var lo: Vector3 = r["lo"]
        var hi: Vector3 = r["hi"]
        if p.y < lo.y - 0.05 or p.y > hi.y + 0.05:
            continue
        if r.has("poly"):
            if Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), r["poly"]):
                return true
        elif p.x >= lo.x - 0.05 and p.x <= hi.x + 0.05 and p.z >= lo.z - 0.05 and p.z <= hi.z + 0.05:
            return true
    return false


static func dbg_near(recs: Array, p: Vector3) -> String:
    var best: float = INF
    var bs: String = "нет"
    for r in recs:
        var lo: Vector3 = r["lo"]
        var hi: Vector3 = r["hi"]
        var dx: float = maxf(maxf(lo.x - p.x, 0.0), p.x - hi.x)
        var dy: float = maxf(maxf(lo.y - p.y, 0.0), p.y - hi.y)
        var dz: float = maxf(maxf(lo.z - p.z, 0.0), p.z - hi.z)
        var d: float = sqrt(dx * dx + dy * dy + dz * dz)
        if d < best:
            best = d
            bs = "%s x[%.2f..%.2f] z[%.2f..%.2f] y[%.1f..%.1f] d=%.2f" % [r["k"], lo.x, hi.x, lo.z, hi.z, lo.y, hi.y, d]
    return bs


static func dbg_floating(g) -> void:
    if not g.has_meta("dbg_geo"):
        return
    var recs: Array = g.get_meta("dbg_geo")
    var decor = g.get_meta("facade_decor", null)
    var bad_obj: int = 0
    var bad_face: int = 0
    var bad_hidden: int = 0
    for i in range(recs.size()):
        var r: Dictionary = recs[i]
        var lo: Vector3 = r["lo"]
        var hi: Vector3 = r["hi"]
        if lo.y < 0.05:
            continue
        var touched: bool = false
        for j in range(recs.size()):
            if j == i:
                continue
            var q: Dictionary = recs[j]
            var ql: Vector3 = q["lo"]
            var qh: Vector3 = q["hi"]
            if hi.x + 0.12 < ql.x or lo.x - 0.12 > qh.x or hi.y + 0.12 < ql.y or lo.y - 0.12 > qh.y or hi.z + 0.12 < ql.z or lo.z - 0.12 > qh.z:
                continue
            touched = true
            break
        if not touched:
            bad_obj += 1
            if bad_obj <= 60:
                print("TDBG-FLOAT объект %s %s x[%.1f..%.1f] z[%.1f..%.1f] y[%.1f..%.1f]" % [r["k"], r["who"], lo.x, hi.x, lo.z, hi.z, lo.y, hi.y])
    if decor != null:
        for e in decor.dbg_faces:
            var o: Vector3 = e["o"]
            var n: Vector3 = e["n"]
            var w: float = float(e["w"])
            var h: float = float(e["h"])
            var t := Vector3(n.z, 0.0, -n.x)
            var lats: Array = [0.0]
            if w > 2.0:
                lats = [-w * 0.5 + 0.4, 0.0, w * 0.5 - 0.4]
            var miss: Array = []
            var total: int = 0
            for lat in lats:
                for yy in [1.0, minf(h - 1.0, 3.5)]:
                    total += 1
                    var pt: Vector3 = o + t * float(lat) - n * 0.15 + Vector3(0.0, float(yy), 0.0)
                    if not dbg_solid_at(recs, pt):
                        miss.append([float(lat), pt])
            var hid: int = 0
            for lat2 in lats:
                var fp: Vector3 = o + t * float(lat2) + n * 0.25 + Vector3(0.0, minf(h * 0.5, 2.0), 0.0)
                if dbg_solid_at(recs, fp):
                    hid += 1
            if hid > 0:
                bad_hidden += 1
                if bad_hidden <= 60:
                    var cc: Vector3 = o - n * 3.0
                    var cd: Vector3 = o + n * 3.0
                    print("TDBG-HIDDEN грань %s o=(%.2f,%.2f) n=(%.0f,%.0f) w=%.1f h=%.1f закрыта %d/%d | клетка-n=(%d,%d) клетка+n=(%d,%d)" % [e["who"], o.x, o.z, n.x, n.z, w, h, hid, lats.size(), roundi(cc.x / 12.0) + 4, -roundi(cc.z / 12.0), roundi(cd.x / 12.0) + 4, -roundi(cd.z / 12.0)])
            if miss.size() > 0:
                bad_face += 1
                if bad_face <= 40:
                    var p0: Vector3 = miss[0][1]
                    var ca: Vector3 = o + n * 3.0
                    var cb: Vector3 = o - n * 3.0
                    print("TDBG-FLOAT грань %s o=(%.2f,%.2f) n=(%.0f,%.0f) w=%.1f h=%.1f промах %d/%d lat=%.1f pt=(%.2f,%.2f,y%.1f) | клетка+n=(%d,%d) клетка-n=(%d,%d)" % [e["who"], o.x, o.z, n.x, n.z, w, h, miss.size(), total, float(miss[0][0]), p0.x, p0.z, p0.y, roundi(ca.x / 12.0) + 4, -roundi(ca.z / 12.0), roundi(cb.x / 12.0) + 4, -roundi(cb.z / 12.0)])
                    print("TDBG-FLOAT   ближайшая опора: " + dbg_near(recs, p0))
    print("TDBG-FLOAT итого: объектов %d, граней %d (записей %d)" % [bad_obj, bad_face, recs.size()])
    print("TDBG-HIDDEN итого: %d" % bad_hidden)

static func dbg_dump_tropes(g) -> void:
    if g.skeleton == null or not g.has_meta("dbg_geo"):
        return
    var geo = g.get_meta("passage_geo", null)
    var recs: Array = g.get_meta("dbg_geo")
    var decor = g.get_meta("facade_decor", null)
    for tr in g.skeleton.tropes:
        if not bool(tr["closed"]):
            continue
        var cell: Vector2i = tr["cell"]
        var base: Vector3 = g.cell_world(cell)
        var nbs: String = ""
        for sd in ["N", "E", "S", "W"]:
            nbs += "%s=%s " % [sd, String(g.skind.get(cell + g.DIRS[sd], "-"))]
        print("TDBG === Т клетка (%d,%d) axis=%s wide=%s соседи: %s" % [cell.x, cell.y, str(tr["axis"]), str(tr["wide"]), nbs])
        if geo != null:
            print("TDBG   walkable: ", geo.walkable(cell))
            for seg in geo.wall_segments(cell):
                print("TDBG   стена a=", seg[0], " b=", seg[1], " n=", seg[2])
        for r in recs:
            var lo: Vector3 = r["lo"] - base
            var hi: Vector3 = r["hi"] - base
            if hi.x < -5.8 or lo.x > 5.8 or hi.z < -5.8 or lo.z > 5.8:
                continue
            print("TDBG   %s %s x[%.2f..%.2f] z[%.2f..%.2f] y[%.2f..%.2f]" % [r["k"], r["who"], lo.x, hi.x, lo.z, hi.z, lo.y, hi.y])
        if decor != null:
            for e in decor.dbg_faces:
                var o: Vector3 = e["o"] - base
                if absf(o.x) < 6.05 and absf(o.z) < 6.05:
                    print("TDBG   грань o=(%.2f,%.2f) n=(%d,%d) w=%.2f %s" % [o.x, o.z, roundi(e["n"].x), roundi(e["n"].z), float(e["w"]), e["who"]])
