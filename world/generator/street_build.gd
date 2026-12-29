extends RefCounted
const WallPaintDecor = preload("res://world/generator/facade_decor.gd")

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
const TOWER_CHANCE: float = 0.35
const TOWER_ROOF: Color = Color(0.30, 0.18, 0.14)
const TOWER_BELL: Color = Color(0.62, 0.45, 0.18)
const BUILDING_INSET: float = 0.0
const TROPE_WIDTH: float = 5.0
const OPEN_KINDS := ["u", "o", "P", "N"]
const ROOFS_ENABLED: bool = true
const EAVE_OVERHANG: float = 1.08
const ROOF_RISE: float = 2.16
const ROOF_CAP: float = 3.0
const ROOF_SLOPE: float = ROOF_RISE / (CELL * 0.5 + EAVE_OVERHANG)
const EAVE_COLOR: Color = Color(0.80, 0.74, 0.62)
const ROOF_COLOR: Color = Color(0.62, 0.28, 0.18)
const RoofSkel = preload("res://world/generator/roof_skeleton.gd")
const ROOF_SKEL: bool = true
const RS_PAD: float = 0.35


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
    for fk in plan.id_of.keys():
        var fc: Vector2i = fk
        var fnode: Node = g.root.get_node_or_null("Filler_%d_%d" % [fc.x, fc.y])
        if fnode != null:
            fnode.queue_free()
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


static func add_roof_surface(g, base: Vector3, tv: PackedVector3Array, color: Color, want_up: bool) -> void:
    var batches: Dictionary = g.get_meta("prism_batches", {})
    var tex: bool = want_up and color.is_equal_approx(ROOF_COLOR)
    var key: String = "roof_tex" if tex else color.to_html()
    if not batches.has(key):
        batches[key] = {"color": color, "v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array(), "tex": tex, "uv": PackedVector2Array()}
    var batch: Dictionary = batches[key]
    var verts: PackedVector3Array = batch["v"]
    var norms: PackedVector3Array = batch["n"]
    var idx: PackedInt32Array = batch["i"]
    var uvs: PackedVector2Array = batch["uv"]
    var ymin: float = INF
    for pt in tv:
        ymin = minf(ymin, base.y + pt.y)
    var sgn: float = 1.0 if want_up else -1.0
    var n_tri: int = int(tv.size() / 3)
    for t in range(n_tri):
        var p0: Vector3 = tv[t * 3]
        var p1: Vector3 = tv[t * 3 + 1]
        var p2: Vector3 = tv[t * 3 + 2]
        var geom: Vector3 = (p1 - p0).cross(p2 - p0)
        if geom.length_squared() < 0.00000001:
            continue
        geom = geom.normalized()
        var out: Vector3 = geom
        if geom.y * sgn > 0.0:
            var tmp: Vector3 = p1
            p1 = p2
            p2 = tmp
        else:
            out = -geom
        var st: int = verts.size()
        verts.append(base + p0)
        verts.append(base + p1)
        verts.append(base + p2)
        for k in range(3):
            norms.append(out)
        if tex:
            var sy: float = sqrt(maxf(1.0 - out.y * out.y, 0.0))
            var e3: Vector3 = Vector3.UP.cross(out)
            if e3.length() > 0.001:
                e3 = e3.normalized()
                if e3.dot(Vector3(1.0, 0.0, 0.37)) < 0.0:
                    e3 = -e3
            for q in [p0, p1, p2]:
                var w: Vector3 = base + q
                if sy > 0.05:
                    uvs.append(Vector2(w.dot(e3) * 0.5, (w.y - ymin) / sy * 0.8333))
                else:
                    uvs.append(Vector2(w.x * 0.5, w.z * 0.8333))
        idx.append_array(PackedInt32Array([st, st + 1, st + 2]))
    batch["v"] = verts
    batch["n"] = norms
    batch["i"] = idx
    batch["uv"] = uvs
    batches[key] = batch
    g.set_meta("prism_batches", batches)


static func roof_h(mine: Array, x: float, z: float) -> float:
    var ci: int = clampi(int(floorf((x + CELL * 0.5) / CELL)), -1, 1)
    var cj: int = clampi(int(floorf((z + CELL * 0.5) / CELL)), -1, 1)
    var inside: bool = bool(mine[(ci + 1) * 3 + (cj + 1)])
    var best: float = 1000.0
    for i in range(-1, 2):
        for j in range(-1, 2):
            if bool(mine[(i + 1) * 3 + (j + 1)]) != inside:
                var dx: float = maxf(0.0, absf(x - float(i) * CELL) - CELL * 0.5)
                var dz: float = maxf(0.0, absf(z - float(j) * CELL) - CELL * 0.5)
                best = minf(best, maxf(dx, dz))
    var d: float = best
    if best >= 1000.0:
        d = 100.0
    if not inside:
        d = -best
    return clampf(ROOF_SLOPE * (d + EAVE_OVERHANG), 0.0, ROOF_CAP)


static func add_roof_cell(g, c: Vector2i, height: float) -> void:
    if not ROOFS_ENABLED:
        return
    var id: int = building_id_of(g, c)
    var mine: Array = []
    for i in range(-1, 2):
        for j in range(-1, 2):
            var nb: Vector2i = c + Vector2i(i, -j)
            mine.append(has_building(g, nb) and building_id_of(g, nb) == id)
    var half: float = CELL * 0.5
    var xs: Array = []
    if not bool(mine[1]):
        xs.append(-half - EAVE_OVERHANG)
    for k in range(-6, 7):
        xs.append(float(k))
    if not bool(mine[7]):
        xs.append(half + EAVE_OVERHANG)
    var zs: Array = []
    if not bool(mine[3]):
        zs.append(-half - EAVE_OVERHANG)
    for k in range(-6, 7):
        zs.append(float(k))
    if not bool(mine[5]):
        zs.append(half + EAVE_OVERHANG)
    var nx: int = xs.size()
    var nz: int = zs.size()
    var hs: Array = []
    for ix in range(nx):
        for iz in range(nz):
            hs.append(roof_h(mine, float(xs[ix]), float(zs[iz])))
    var tv := PackedVector3Array()
    for ix in range(nx - 1):
        for iz in range(nz - 1):
            var x0: float = xs[ix]
            var x1: float = xs[ix + 1]
            var z0: float = zs[iz]
            var z1: float = zs[iz + 1]
            var h00: float = hs[ix * nz + iz]
            var h10: float = hs[(ix + 1) * nz + iz]
            var h01: float = hs[ix * nz + iz + 1]
            var h11: float = hs[(ix + 1) * nz + iz + 1]
            var hc: float = roof_h(mine, (x0 + x1) * 0.5, (z0 + z1) * 0.5)
            var p00 := Vector3(x0, height + h00, z0)
            var p10 := Vector3(x1, height + h10, z0)
            var p01 := Vector3(x0, height + h01, z1)
            var p11 := Vector3(x1, height + h11, z1)
            if absf((h00 + h11) * 0.5 - hc) <= absf((h10 + h01) * 0.5 - hc):
                tv.append_array(PackedVector3Array([p00, p10, p11, p00, p11, p01]))
            else:
                tv.append_array(PackedVector3Array([p00, p10, p01, p10, p11, p01]))
    var base: Vector3 = g.cell_world(c)
    add_roof_surface(g, base, tv, ROOF_COLOR, true)
    var xl: float = xs[0]
    var xh: float = xs[nx - 1]
    var zl: float = zs[0]
    var zh: float = zs[nz - 1]
    var sv := PackedVector3Array([
        Vector3(xl, height, zl), Vector3(xh, height, zl), Vector3(xh, height, zh),
        Vector3(xl, height, zl), Vector3(xh, height, zh), Vector3(xl, height, zh)])
    add_roof_surface(g, base, sv, EAVE_COLOR, false)


static func roof_ccw(poly: PackedVector2Array) -> PackedVector2Array:
    if Geometry2D.is_polygon_clockwise(poly):
        var r := PackedVector2Array()
        for i in range(poly.size() - 1, -1, -1):
            r.append(poly[i])
        return r
    return poly


static func roof_area(poly: PackedVector2Array) -> float:
    var a: float = 0.0
    var n: int = poly.size()
    for i in range(n):
        var p: Vector2 = poly[i]
        var q: Vector2 = poly[(i + 1) % n]
        a += p.x * q.y - q.x * p.y
    return a * 0.5


static func roof_norm(poly: PackedVector2Array) -> PackedVector2Array:
    if roof_area(poly) >= 0.0:
        return poly
    var r := PackedVector2Array()
    for i in range(poly.size() - 1, -1, -1):
        r.append(poly[i])
    return r


static func roof_outers(polys: Array) -> Array:
    var ref: float = 0.0
    for p0 in polys:
        var ar: float = roof_area(p0)
        if absf(ar) > absf(ref):
            ref = ar
    var out: Array = []
    for p1 in polys:
        if roof_area(p1) * ref > 0.0:
            out.append(p1)
    return out


static func roof_clean(poly: PackedVector2Array) -> PackedVector2Array:
    var pts: Array = []
    for v in poly:
        pts.append(v)
    var guard: int = 0
    while pts.size() > 3 and guard < 2000:
        guard += 1
        var n: int = pts.size()
        var kill: int = -1
        for i in range(n):
            var pv: Vector2 = pts[(i + n - 1) % n]
            var cu: Vector2 = pts[i]
            var nx: Vector2 = pts[(i + 1) % n]
            var seg: Vector2 = nx - pv
            var dev: float = absf((cu - pv).cross(seg)) / maxf(seg.length(), 0.0001)
            if cu.distance_to(pv) < 0.05 or dev < 0.02:
                kill = i
                break
        if kill < 0:
            break
        pts.remove_at(kill)
    var res := PackedVector2Array()
    for v2 in pts:
        res.append(v2)
    return res


static func roof_smooth(outers: Array) -> Array:
    var cur: Array = []
    for o in outers:
        cur.append(roof_norm(o))
    var passes: Array = [ROOF_SMOOTH, -ROOF_SMOOTH, -ROOF_SMOOTH, ROOF_SMOOTH]
    for dlt in passes:
        var nxt: Array = []
        for q in cur:
            for r in roof_outers(Geometry2D.offset_polygon(q, float(dlt), Geometry2D.JOIN_MITER)):
                nxt.append(roof_norm(r))
        if nxt.is_empty():
            return outers
        cur = nxt
    var res: Array = []
    for q2 in cur:
        var cl: PackedVector2Array = roof_clean(q2)
        if cl.size() >= 3:
            res.append(cl)
    if res.is_empty():
        return outers
    return res


static func roof_union(polys: Array) -> Array:
    var acc: Array = []
    for p0 in polys:
        var cur: PackedVector2Array = roof_ccw(p0)
        var rest: Array = []
        for q in acc:
            var m: Array = Geometry2D.merge_polygons(cur, q)
            var outs: Array = []
            for mp in m:
                if not Geometry2D.is_polygon_clockwise(mp):
                    outs.append(mp)
            if outs.size() == 1:
                cur = outs[0]
            else:
                rest.append(q)
        rest.append(cur)
        acc = rest
    return acc


static func linf_seg(p: Vector2, a: Vector2, b: Vector2) -> float:
    if absf(a.y - b.y) < 0.001:
        var x0: float = minf(a.x, b.x)
        var x1: float = maxf(a.x, b.x)
        var dx: float = maxf(0.0, maxf(x0 - p.x, p.x - x1))
        return maxf(dx, absf(p.y - a.y))
    if absf(a.x - b.x) < 0.001:
        var y0: float = minf(a.y, b.y)
        var y1: float = maxf(a.y, b.y)
        var dy: float = maxf(0.0, maxf(y0 - p.y, p.y - y1))
        return maxf(dy, absf(p.x - a.x))
    return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))


static func roof_height(p: Vector2, outers: Array, edges: Array) -> float:
    var inside: bool = false
    for o in outers:
        if Geometry2D.is_point_in_polygon(p, o):
            inside = true
            break
    var reach: float = ROOF_CAP / maxf(ROOF_SLOPE, 0.01) + EAVE_OVERHANG
    var best: float = 1000.0
    for e in edges:
        var a: Vector2 = e[0]
        var b: Vector2 = e[1]
        var d: Vector2 = b - a
        var len2: float = d.length_squared()
        if len2 < 0.0001:
            continue
        var ln: float = sqrt(len2)
        var t: Vector2 = d / ln
        var loc: Vector2 = p - a
        var proj: float = loc.dot(t)
        var line_d: float = absf(loc.x * t.y - loc.y * t.x)
        var dist: float = line_d
        if proj < 0.0:
            if not (bool(e[2]) and proj >= -reach):
                dist = loc.length()
        elif proj > ln:
            if not (bool(e[3]) and proj <= ln + reach):
                dist = (p - b).length()
        best = minf(best, dist)
    var dd: float = best if inside else -best
    return clampf(ROOF_SLOPE * (dd + EAVE_OVERHANG), 0.0, ROOF_CAP)


static func roof_dist(p: Vector2, outers: Array, edges: Array) -> float:
    var inside: bool = false
    for o in outers:
        if Geometry2D.is_point_in_polygon(p, o):
            inside = true
            break
    var reach: float = 14.0
    var best: float = 1000.0
    for e in edges:
        var a: Vector2 = e[0]
        var b: Vector2 = e[1]
        var d: Vector2 = b - a
        var len2: float = d.length_squared()
        if len2 < 0.0001:
            continue
        var ln: float = sqrt(len2)
        var t: Vector2 = d / ln
        var loc: Vector2 = p - a
        var proj: float = loc.dot(t)
        var dist: float = absf(loc.x * t.y - loc.y * t.x)
        if proj < 0.0:
            if not (bool(e[2]) and proj >= -reach):
                dist = loc.length()
        elif proj > ln:
            if not (bool(e[3]) and proj <= ln + reach):
                dist = (p - b).length()
        best = minf(best, dist)
    return best if inside else -best


static func roof_dd(cache: Dictionary, p: Vector2, outers: Array, edges: Array) -> float:
    var key: String = "%d,%d" % [roundi(p.x * 20.0), roundi(p.y * 20.0)]
    if cache.has(key):
        return float(cache[key])
    var d: float = roof_dist(p, outers, edges)
    cache[key] = d
    return d


static func roof_hs(cache: Dictionary, slope_eff: float, p: Vector2, outers: Array, edges: Array) -> float:
    return maxf(0.0, slope_eff * (roof_dd(cache, p, outers, edges) + EAVE_OVERHANG))


static func roof_h_cached(cache: Dictionary, p: Vector2, outers: Array, edges: Array) -> float:
    var key: String = "%d,%d" % [roundi(p.x * 20.0), roundi(p.y * 20.0)]
    if cache.has(key):
        return float(cache[key])
    var h: float = roof_height(p, outers, edges)
    cache[key] = h
    return h


static func roof_grp(grp: Array) -> Array:
    var sm: float = 0.0
    for q in grp:
        sm += float(q)
    return [float(grp[0]), float(grp[grp.size() - 1]), sm / float(grp.size())]


static func roof_cluster(vals: Array) -> Array:
    var v: Array = vals.duplicate()
    v.sort()
    var out: Array = []
    var grp: Array = []
    for x in v:
        if not grp.is_empty() and float(x) - float(grp[grp.size() - 1]) >= ROOF_CLUSTER_GAP:
            out.append(roof_grp(grp))
            grp = []
        grp.append(x)
    if not grp.is_empty():
        out.append(roof_grp(grp))
    return out


static func roof_full(ps: Array, nx: int, nz: int, i0: int, i1: int, j0: int, j1: int) -> bool:
    if i0 < 0 or j0 < 0 or i1 >= nx or j1 >= nz:
        return false
    var w: int = nz + 1
    var cnt: int = int(ps[(i1 + 1) * w + (j1 + 1)]) - int(ps[i0 * w + (j1 + 1)]) - int(ps[(i1 + 1) * w + j0]) + int(ps[i0 * w + j0])
    return cnt == (i1 - i0 + 1) * (j1 - j0 + 1)


static func roof_rects(outers: Array) -> Array:
    var xs: Array = []
    var zs: Array = []
    for o in outers:
        for v in o:
            xs.append(v.x)
            zs.append(v.y)
    var cx: Array = roof_cluster(xs)
    var cz: Array = roof_cluster(zs)
    var nx: int = cx.size() - 1
    var nz: int = cz.size() - 1
    var res: Array = []
    if nx < 1 or nz < 1:
        return res
    var w: int = nz + 1
    var ps: Array = []
    ps.resize((nx + 1) * w)
    ps.fill(0)
    for i in range(nx):
        for j in range(nz):
            var c := Vector2((float(cx[i][2]) + float(cx[i + 1][2])) * 0.5, (float(cz[j][2]) + float(cz[j + 1][2])) * 0.5)
            var ins: int = 0
            for o2 in outers:
                if Geometry2D.is_point_in_polygon(c, o2):
                    ins = 1
                    break
            ps[(i + 1) * w + (j + 1)] = ins + int(ps[i * w + (j + 1)]) + int(ps[(i + 1) * w + j]) - int(ps[i * w + j])
    for i0 in range(nx):
        for i1 in range(i0, nx):
            for j0 in range(nz):
                for j1 in range(j0, nz):
                    if not roof_full(ps, nx, nz, i0, i1, j0, j1):
                        break
                    if roof_full(ps, nx, nz, i0 - 1, i1, j0, j1) or roof_full(ps, nx, nz, i0, i1 + 1, j0, j1) or roof_full(ps, nx, nz, i0, i1, j0 - 1, j1) or roof_full(ps, nx, nz, i0, i1, j0, j1 + 1):
                        continue
                    var rx0: float = float(cx[i0][0])
                    var rx1: float = float(cx[i1 + 1][1])
                    var rz0: float = float(cz[j0][0])
                    var rz1: float = float(cz[j1 + 1][1])
                    if minf(rx1 - rx0, rz1 - rz0) < 1.0:
                        continue
                    res.append([rx0, rx1, rz0, rz1])
    return res


static func roof_tri(a: Vector3, b: Vector3, c: Vector3, out: Vector3) -> PackedVector3Array:
    var n: Vector3 = (b - a).cross(c - a)
    if n.dot(out) > 0.0:
        return PackedVector3Array([a, c, b])
    return PackedVector3Array([a, b, c])


static func roof_dbg_probe(un: Array, outers: Array, rects: Array) -> void:
    var dp := Vector2(-34.55, -76.6)
    var near: bool = false
    var in_un: bool = false
    var in_sm: bool = false
    var in_rc: bool = false
    for o in un:
        var op: PackedVector2Array = o
        for v in op:
            if v.distance_to(dp) < 9.0:
                near = true
        if Geometry2D.is_point_in_polygon(dp, op):
            in_un = true
    for o2 in outers:
        var op2: PackedVector2Array = o2
        if Geometry2D.is_point_in_polygon(dp, op2):
            in_sm = true
    for r in rects:
        var rr: Array = r
        if dp.x >= float(rr[0]) and dp.x <= float(rr[1]) and dp.y >= float(rr[2]) and dp.y <= float(rr[3]):
            in_rc = true
    if not (near or in_un or in_sm or in_rc):
        return
    print("ROOFDBG point=", dp, " in_union=", in_un, " in_smooth=", in_sm, " in_rects=", in_rc, " rects=", rects)
    for o3 in un:
        print("ROOFDBG union_poly=", o3)


static func add_roof_building_sk(g, polys: Array, y0: float):
    var outers: Array = roof_smooth(roof_union(polys))
    var tv := PackedVector3Array()
    var sv := PackedVector3Array()
    var fasc: Array = []
    var eaves: Array = []
    var up := Vector3.UP
    for o in outers:
        var op: PackedVector2Array = o
        var offs: Array = roof_outers(Geometry2D.offset_polygon(op, EAVE_OVERHANG + RS_PAD, Geometry2D.JOIN_MITER))
        for q in offs:
            var qp: PackedVector2Array = q
            var res: Dictionary = RoofSkel.new().run(qp, ROOF_SLOPE, ROOF_CAP)
            if bool(res["ok"]):
                print("ROOFSK ok pts=", qp.size(), " cov=", snappedf(float(res["cov"]), 0.001), " hd=", snappedf(float(res["hd"]), 0.001))
            if not bool(res["ok"]):
                print("ROOFSK fallback why=", res["why"], " pts=", qp.size())
                return null
            var pl: PackedVector2Array = res["poly"]
            var rt: PackedVector3Array = res["tris"]
            for k in range(0, rt.size(), 3):
                var ta: Vector3 = rt[k]
                var tb: Vector3 = rt[k + 1]
                var tc: Vector3 = rt[k + 2]
                tv.append_array(roof_tri(Vector3(ta.x, y0 + ta.y, ta.z), Vector3(tb.x, y0 + tb.y, tb.z), Vector3(tc.x, y0 + tc.y, tc.z), up))
            var idx: PackedInt32Array = Geometry2D.triangulate_polygon(pl)
            for k2 in range(0, idx.size(), 3):
                var ua: Vector2 = pl[idx[k2]]
                var ub: Vector2 = pl[idx[k2 + 1]]
                var uc: Vector2 = pl[idx[k2 + 2]]
                sv.append_array(roof_tri(Vector3(ua.x, y0, ua.y), Vector3(ub.x, y0, ub.y), Vector3(uc.x, y0, uc.y), Vector3.DOWN))
            for i3 in range(pl.size()):
                fasc.append([pl[i3], pl[(i3 + 1) % pl.size()]])
            eaves.append(pl)
    if tv.is_empty():
        return null
    add_roof_surface(g, Vector3(0.0, ROOF_THICK, 0.0), tv, ROOF_COLOR, true)
    for fe in fasc:
        add_fascia(g, fe[0], fe[1], y0, y0 + ROOF_THICK, ROOF_COLOR.darkened(0.15))
    add_roof_surface(g, Vector3.ZERO, sv, EAVE_COLOR, false)
    return eaves


static func add_roof_building(g, polys: Array, y0: float) -> Array:
    var un: Array = roof_union(polys)
    var outers: Array = roof_smooth(un)
    var rects: Array = roof_rects(outers)
    roof_dbg_probe(un, outers, rects)
    var eaves: Array = []
    var tv := PackedVector3Array()
    var sv := PackedVector3Array()
    var fasc: Array = []
    var up := Vector3.UP
    for r in rects:
        var rr: Array = r
        var X0: float = float(rr[0]) - EAVE_OVERHANG
        var X1: float = float(rr[1]) + EAVE_OVERHANG
        var Z0: float = float(rr[2]) - EAVE_OVERHANG
        var Z1: float = float(rr[3]) + EAVE_OVERHANG
        var ex: float = X1 - X0
        var ez: float = Z1 - Z0
        var half: float = minf(ex, ez) * 0.5
        var inset: float = minf(half, ROOF_CAP / maxf(ROOF_SLOPE, 0.001))
        var rise: float = ROOF_SLOPE * inset
        var A := Vector3(X0, y0, Z0)
        var B := Vector3(X1, y0, Z0)
        var C := Vector3(X1, y0, Z1)
        var D := Vector3(X0, y0, Z1)
        var dxs: float = ex * 0.5 - inset
        var dzs: float = ez * 0.5 - inset
        var xm: float = (X0 + X1) * 0.5
        var zm: float = (Z0 + Z1) * 0.5
        if dxs < 0.05 and dzs < 0.05:
            var ap := Vector3(xm, y0 + rise, zm)
            tv.append_array(roof_tri(A, B, ap, up))
            tv.append_array(roof_tri(B, C, ap, up))
            tv.append_array(roof_tri(C, D, ap, up))
            tv.append_array(roof_tri(D, A, ap, up))
        elif dzs < 0.05:
            var R0 := Vector3(X0 + inset, y0 + rise, zm)
            var R1 := Vector3(X1 - inset, y0 + rise, zm)
            tv.append_array(roof_tri(A, B, R1, up))
            tv.append_array(roof_tri(A, R1, R0, up))
            tv.append_array(roof_tri(C, D, R0, up))
            tv.append_array(roof_tri(C, R0, R1, up))
            tv.append_array(roof_tri(B, C, R1, up))
            tv.append_array(roof_tri(D, A, R0, up))
        elif dxs < 0.05:
            var Q0 := Vector3(xm, y0 + rise, Z0 + inset)
            var Q1 := Vector3(xm, y0 + rise, Z1 - inset)
            tv.append_array(roof_tri(A, D, Q1, up))
            tv.append_array(roof_tri(A, Q1, Q0, up))
            tv.append_array(roof_tri(B, C, Q1, up))
            tv.append_array(roof_tri(B, Q1, Q0, up))
            tv.append_array(roof_tri(A, B, Q0, up))
            tv.append_array(roof_tri(C, D, Q1, up))
        else:
            var ta := Vector3(X0 + inset, y0 + rise, Z0 + inset)
            var tb := Vector3(X1 - inset, y0 + rise, Z0 + inset)
            var tc := Vector3(X1 - inset, y0 + rise, Z1 - inset)
            var td := Vector3(X0 + inset, y0 + rise, Z1 - inset)
            tv.append_array(roof_tri(A, B, tb, up))
            tv.append_array(roof_tri(A, tb, ta, up))
            tv.append_array(roof_tri(B, C, tc, up))
            tv.append_array(roof_tri(B, tc, tb, up))
            tv.append_array(roof_tri(C, D, td, up))
            tv.append_array(roof_tri(C, td, tc, up))
            tv.append_array(roof_tri(D, A, ta, up))
            tv.append_array(roof_tri(D, ta, td, up))
            tv.append_array(roof_tri(ta, tb, tc, up))
            tv.append_array(roof_tri(ta, tc, td, up))
        fasc.append([Vector2(X0, Z0), Vector2(X1, Z0)])
        fasc.append([Vector2(X1, Z0), Vector2(X1, Z1)])
        fasc.append([Vector2(X1, Z1), Vector2(X0, Z1)])
        fasc.append([Vector2(X0, Z1), Vector2(X0, Z0)])
        sv.append_array(roof_tri(A, B, C, Vector3.DOWN))
        sv.append_array(roof_tri(A, C, D, Vector3.DOWN))
        eaves.append(PackedVector2Array([Vector2(X0, Z0), Vector2(X1, Z0), Vector2(X1, Z1), Vector2(X0, Z1)]))
    if tv.is_empty():
        return eaves
    add_roof_surface(g, Vector3(0.0, ROOF_THICK, 0.0), tv, ROOF_COLOR, true)
    for fe in fasc:
        add_fascia(g, fe[0], fe[1], y0, y0 + ROOF_THICK, ROOF_COLOR.darkened(0.15))
    add_roof_surface(g, Vector3.ZERO, sv, EAVE_COLOR, false)
    return eaves


static func build_roofs(g) -> void:
    if not ROOFS_ENABLED:
        return
    var plan = g.get_meta("building_plan", null)
    if plan == null:
        return
    var geo = g.get_meta("passage_geo", null)
    var hh: float = CELL * 0.5
    var polys_by: Dictionary = {}
    for dyy in range(3, 8):
        for dxx in range(-1, 2):
            var dcc := Vector2i(dxx, dyy)
            var did: int = int(plan.id_of.get(dcc, -1))
            var dhh: float = -1.0
            if did >= 0:
                dhh = float(plan.buildings[did]["height"])
            print("CELLID ", dcc, " kind=", String(g.skind.get(dcc, "")), " id=", did, " h=", dhh)
    for key in plan.id_of.keys():
        var c: Vector2i = key
        if String(g.skind.get(c, "")) == "T":
            continue
        var id: int = int(plan.id_of[c])
        var b: Vector3 = g.cell_world(c)
        if not polys_by.has(id):
            polys_by[id] = []
        (polys_by[id] as Array).append(PackedVector2Array([Vector2(b.x - hh, b.z - hh), Vector2(b.x + hh, b.z - hh), Vector2(b.x + hh, b.z + hh), Vector2(b.x - hh, b.z + hh)]))
    if geo != null:
        for key in g.skind.keys():
            var c2: Vector2i = key
            if not is_narrow(g, c2):
                continue
            var cols: Array = column_pieces(g, c2)
            print("PCCOLS ", c2, " cols=", cols.size())
            var base: Vector3 = g.cell_world(c2)
            for piece in geo.facade_pieces(c2):
                var pc: PackedVector2Array = piece
                if cols.has(pc):
                    continue
                var oc: Vector2i = piece_owner(g, c2, pc)
                if c2 == Vector2i(0, 6) or c2 == Vector2i(0, 5):
                    var dbgn: Array = []
                    for sd in ["N", "E", "S", "W"]:
                        dbgn.append(sd + ":" + str(has_building(g, c2 + g.DIRS[sd])))
                    var oid: int = int(plan.id_of.get(oc, -1))
                    var oh: float = -1.0
                    if oid >= 0:
                        oh = float(plan.buildings[oid]["height"])
                    print("PCOWN ", c2, " owner=", oc, " id=", oid, " h=", oh, " nb=", dbgn, " pts=", pc)
                if not plan.id_of.has(oc):
                    continue
                var id2: int = int(plan.id_of[oc])
                if not polys_by.has(id2):
                    continue
                var wp := PackedVector2Array()
                for v in pc:
                    wp.append(Vector2(base.x + v.x, base.z + v.y))
                (polys_by[id2] as Array).append(wp)
        if g.skeleton != null:
            for tr in g.skeleton.tropes:
                print("ROOFTROPE ", tr["cell"], " closed=", tr["closed"], " in_plan=", plan.id_of.has(tr["cell"]))
                if not bool(tr["closed"]):
                    continue
                var tcell: Vector2i = tr["cell"]
                if not plan.id_of.has(tcell):
                    continue
                var id3: int = int(plan.id_of[tcell])
                if not polys_by.has(id3):
                    continue
                var th: float = float(plan.buildings[id3]["height"])
                var roof_h2: float = th
                for piece in geo.facade_pieces(tcell):
                    var pcp: PackedVector2Array = piece
                    var oc2: Vector2i = piece_owner(g, tcell, pcp)
                    if plan.id_of.has(oc2):
                        roof_h2 = minf(roof_h2, float(plan.buildings[int(plan.id_of[oc2])]["height"]))
                print("ROOFBRIDGE ", tcell, " id=", id3, " th=", th, " roof_h2=", roof_h2)
                if absf(roof_h2 - th) > 0.05:
                    continue
                var tb: Vector3 = g.cell_world(tcell)
                var tw := PackedVector2Array()
                for v in geo.walkable(tcell):
                    tw.append(Vector2(tb.x + v.x, tb.z + v.y))
                (polys_by[id3] as Array).append(tw)
    var bro: Dictionary = g.get_meta("border_roof_polys", {})
    for bid in bro.keys():
        var bi: int = int(bid)
        if polys_by.has(bi):
            (polys_by[bi] as Array).append_array(bro[bid])
        else:
            polys_by[bi] = (bro[bid] as Array).duplicate()
    var reg: Dictionary = {}
    var sk_ok: int = 0
    var sk_fb: int = 0
    for id4 in polys_by.keys():
        var y0: float = float(plan.buildings[int(id4)]["height"])
        var sk = null
        if ROOF_SKEL:
            sk = add_roof_building_sk(g, polys_by[id4], y0)
        if sk == null:
            sk_fb += 1
            reg[id4] = add_roof_building(g, polys_by[id4], y0)
        else:
            sk_ok += 1
            reg[id4] = sk
    print("ROOFSK built=", sk_ok, " fallback=", sk_fb)
    g.set_meta("roof_polys", reg)


const ARCHES_ENABLED: bool = true
const ARCH_SEGS: int = 12
const ARCH_RISE: float = 1.5
const ROOF_THICK: float = 0.14
const BORDER_RUN: int = 3
const BORDER_DEEP_CELLS: int = 3
const ROOF_SMOOTH: float = 0.35
const ROOF_CLUSTER_GAP: float = 0.5


static func add_solid_tri(g, p0: Vector3, p1: Vector3, p2: Vector3, color: Color, want: Vector3) -> void:
    var geom: Vector3 = (p1 - p0).cross(p2 - p0)
    if geom.length_squared() < 0.000001:
        return
    geom = geom.normalized()
    var out: Vector3 = geom
    if geom.dot(want) > 0.0:
        var tmp: Vector3 = p1
        p1 = p2
        p2 = tmp
    else:
        out = -geom
    var batches: Dictionary = g.get_meta("prism_batches", {})
    var key: String = color.to_html()
    if not batches.has(key):
        batches[key] = {"color": color, "v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
    var batch: Dictionary = batches[key]
    var verts: PackedVector3Array = batch["v"]
    var norms: PackedVector3Array = batch["n"]
    var idx: PackedInt32Array = batch["i"]
    var st: int = verts.size()
    verts.append(p0)
    verts.append(p1)
    verts.append(p2)
    for k in range(3):
        norms.append(out)
    idx.append_array(PackedInt32Array([st, st + 1, st + 2]))
    batch["v"] = verts
    batch["n"] = norms
    batch["i"] = idx
    batches[key] = batch
    g.set_meta("prism_batches", batches)


static func arch_point(base: Vector3, axis_x: bool, lat0: float, u: float, y: float, along: float) -> Vector3:
    if axis_x:
        return Vector3(base.x + along, y, base.z + lat0 + u)
    return Vector3(base.x + lat0 + u, y, base.z + along)


static func uv_of(p: Vector2, axis_x: bool) -> Vector2:
    if axis_x:
        return p
    return Vector2(p.y, p.x)


static func arch_pt(base: Vector3, axis_x: bool, u: float, v: float, y: float) -> Vector3:
    if axis_x:
        return Vector3(base.x + u, y, base.z + v)
    return Vector3(base.x + v, y, base.z + u)


static func build_trope_arches(g) -> void:
    if not ARCHES_ENABLED:
        return
    var geo = g.get_meta("passage_geo", null)
    if geo == null or g.skeleton == null:
        return
    for tr in g.skeleton.tropes:
        if not bool(tr["closed"]):
            continue
        var cell: Vector2i = tr["cell"]
        var arms: Array = geo.arm_sides(cell)
        var axis_x: bool = false
        if arms.size() == 2 and arms.has("E") and arms.has("W"):
            axis_x = true
        elif arms.size() == 2 and arms.has("N") and arms.has("S"):
            axis_x = false
        else:
            continue
        var wp: PackedVector2Array = geo.walkable(cell)
        if wp.is_empty():
            continue
        var umin: float = INF
        var umax: float = -INF
        var vmin: float = INF
        var vmax: float = -INF
        for pw in wp:
            var qw: Vector2 = uv_of(pw, axis_x)
            umin = minf(umin, qw.x)
            umax = maxf(umax, qw.x)
            vmin = minf(vmin, qw.y)
            vmax = maxf(vmax, qw.y)
        var vc: float = (vmin + vmax) * 0.5
        var low_a := Vector2.ZERO
        var low_b := Vector2.ZERO
        var high_a := Vector2.ZERO
        var high_b := Vector2.ZERO
        var low_mv: float = -INF
        var high_mv: float = INF
        var have_low: bool = false
        var have_high: bool = false
        for piece in geo.facade_pieces(cell):
            var pcf: PackedVector2Array = piece
            var n: int = pcf.size()
            for i2 in range(n):
                var ea: Vector2 = uv_of(pcf[i2], axis_x)
                var eb: Vector2 = uv_of(pcf[(i2 + 1) % n], axis_x)
                if absf(eb.x - ea.x) < 2.0:
                    continue
                if absf(eb.y - ea.y) / absf(eb.x - ea.x) > 0.6:
                    continue
                if absf(ea.y) > 5.97 and absf(eb.y) > 5.97:
                    continue
                var mv: float = (ea.y + eb.y) * 0.5
                if mv < vc and mv > low_mv:
                    low_mv = mv
                    low_a = ea
                    low_b = eb
                    have_low = true
                elif mv > vc and mv < high_mv:
                    high_mv = mv
                    high_a = ea
                    high_b = eb
                    have_high = true
        var s_k: float = 0.0
        var vl0: float = vmin
        var vh0: float = vmax
        var fb: bool = true
        if have_low and have_high:
            var sl: float = (low_b.y - low_a.y) / (low_b.x - low_a.x)
            var sh: float = (high_b.y - high_a.y) / (high_b.x - high_a.x)
            s_k = (sl + sh) * 0.5
            vl0 = low_mv - (low_a.x + low_b.x) * 0.5 * s_k
            vh0 = high_mv - (high_a.x + high_b.x) * 0.5 * s_k
            fb = false
        var cosf: float = 1.0 / sqrt(1.0 + s_k * s_k)
        var hl: float = (vh0 - vl0) * 0.5
        var rad: float = hl * cosf
        var rise: float = minf(ARCH_RISE, WALL_H - 1.0)
        var ys: float = WALL_H - rise
        var cmid: float = (vl0 + vh0) * 0.5
        print("ARCH ", cell, " axis_x=", axis_x, " slope=", snappedf(s_k, 0.001), " R=", snappedf(rad, 0.01), " centre@0=", snappedf(cmid, 0.01), " fallback=", fb)
        if rad < 0.5 or ys < 1.0:
            continue
        var base: Vector3 = g.cell_world(cell)
        var color: Color = building_look(g, cell)["color"]
        var prof: Array = []
        for k in range(ARCH_SEGS + 1):
            var th: float = PI - PI * float(k) / float(ARCH_SEGS)
            prof.append(Vector2(hl * cos(th), ys + rise * sin(th)))
        var ext_lo_side: String = "W" if axis_x else "N"
        var ext_hi_side: String = "E" if axis_x else "S"
        var ext_lo_nb: Vector2i = cell + g.DIRS[ext_lo_side]
        var ext_hi_nb: Vector2i = cell + g.DIRS[ext_hi_side]
        var ext_lo: bool = g.skind.has(ext_lo_nb) and is_open_street(g, ext_lo_nb) and not border_edge_blocked(g, cell, ext_lo_side)
        var ext_hi: bool = g.skind.has(ext_hi_nb) and is_open_street(g, ext_hi_nb) and not border_edge_blocked(g, cell, ext_hi_side)
        if ext_lo:
            umin -= 0.3
        if ext_hi:
            umax += 0.3
        var um: float = (umin + umax) * 0.5
        var ctr: Vector3 = arch_pt(base, axis_x, um, cmid + s_k * um, ys)
        for k in range(ARCH_SEGS):
            var pa: Vector2 = prof[k]
            var pb: Vector2 = prof[k + 1]
            var q00: Vector3 = arch_pt(base, axis_x, umin, cmid + s_k * umin + pa.x, pa.y)
            var q10: Vector3 = arch_pt(base, axis_x, umax, cmid + s_k * umax + pa.x, pa.y)
            var q11: Vector3 = arch_pt(base, axis_x, umax, cmid + s_k * umax + pb.x, pb.y)
            var q01: Vector3 = arch_pt(base, axis_x, umin, cmid + s_k * umin + pb.x, pb.y)
            var want: Vector3 = ctr - (q00 + q10 + q11 + q01) * 0.25
            add_solid_tri(g, q00, q10, q11, color, want)
            add_solid_tri(g, q00, q11, q01, color, want)
        var cap := PackedVector2Array()
        for pp in prof:
            cap.append(pp)
        cap.append(Vector2(hl, WALL_H))
        cap.append(Vector2(-hl, WALL_H))
        var cidx: PackedInt32Array = Geometry2D.triangulate_polygon(cap)
        for end_i in range(2):
            var ue: float = umin if end_i == 0 else umax
            var sgn: float = -1.0 if end_i == 0 else 1.0
            var wdir: Vector3 = Vector3(sgn, 0.0, 0.0) if axis_x else Vector3(0.0, 0.0, sgn)
            for k in range(0, cidx.size() - 2, 3):
                var t0: Vector2 = cap[cidx[k]]
                var t1: Vector2 = cap[cidx[k + 1]]
                var t2: Vector2 = cap[cidx[k + 2]]
                add_solid_tri(g, arch_pt(base, axis_x, ue, cmid + s_k * ue + t0.x, t0.y), arch_pt(base, axis_x, ue, cmid + s_k * ue + t1.x, t1.y), arch_pt(base, axis_x, ue, cmid + s_k * ue + t2.x, t2.y), color, wdir)
        var top_h: float = float(building_look(g, cell)["height"])
        for pc_x in geo.facade_pieces(cell):
            var pc_y: PackedVector2Array = pc_x
            top_h = minf(top_h, float(building_look(g, piece_owner(g, cell, pc_y))["height"]))
        var dec_a = g.get_meta("facade_decor", null)
        if top_h > WALL_H + 0.2 and dec_a != null:
            var fwin = load("res://world/generator/facade_windows.gd").new(dec_a)
            var nfl: int = dec_a.floors_of(top_h)
            var use_h: float = top_h - dec_a.PLINTH_H - dec_a.CORNICE_H
            var fk_w: float = use_h / (dec_a.GROUND_H + dec_a.UPPER_H * float(nfl - 1))
            var y_cur: float = dec_a.PLINTH_H
            var top_y0: float = y_cur
            var top_hh: float = 2.5
            var fl_list: Array = []
            for f_i in range(nfl):
                var hh_i: float = (dec_a.GROUND_H if f_i == 0 else dec_a.UPPER_H) * fk_w
                if f_i == nfl - 1:
                    top_y0 = y_cur
                    top_hh = hh_i
                if f_i >= 1:
                    fl_list.append([y_cur, hh_i, f_i])
                y_cur += hh_i
            var win_h: float = minf(1.4, top_hh * 0.62)
            var win_yc: float = top_y0 + top_hh * 0.5
            var fw_s: float = hl * 2.0 + 0.02
            for end_j in range(2):
                var open_j: bool = ext_lo if end_j == 0 else ext_hi
                if not open_j:
                    continue
                var ue_j: float = umin if end_j == 0 else umax
                var sg_j: float = -1.0 if end_j == 0 else 1.0
                var wd_j: Vector3 = Vector3(sg_j, 0.0, 0.0) if axis_x else Vector3(0.0, 0.0, sg_j)
                var ue_o: float = ue_j - sg_j * 0.3
                var org: Vector3 = arch_pt(base, axis_x, ue_o, cmid + s_k * ue_o, 0.0)
                var cuts_a: Array = [[-fw_s * 0.5 - 0.1, fw_s * 0.5 + 0.1, 0.0, WALL_H]]
                var wins_a: Array = []
                for fl_w in fl_list:
                    var fyc_w: float = float(fl_w[0]) + float(fl_w[1]) * 0.5
                    var fww_w: float = 0.9 if int(fl_w[2]) == 1 else 1.0
                    var fwh_w: float = minf(1.3 if int(fl_w[2]) == 1 else 1.4, float(fl_w[1]) * 0.62)
                    if fyc_w - fwh_w * 0.5 > WALL_H + 0.3 and fw_s > 2.0:
                        cuts_a.append([-fww_w * 0.5, fww_w * 0.5, fyc_w - fwh_w * 0.5, fyc_w + fwh_w * 0.5])
                        wins_a.append([0.0, fyc_w, fww_w, fwh_w, 0.2, false, 1.0])
                dec_a.build_slab(org, wd_j, fw_s, top_h - 0.03, cuts_a, color)
                dec_a.set_tag("trim/cornice")
                dec_a.add_box(org, wd_j, 0.0, top_h - dec_a.CORNICE_H * 0.5 + 0.05, Vector3(fw_s + 0.02, dec_a.CORNICE_H, dec_a.LAYER + dec_a.CORNICE_OUT), color.lightened(0.18))
                var top2_a: Vector3 = org + wd_j * (dec_a.LAYER + 0.02)
                fwin.build(org, wd_j, top2_a, wins_a, color.lightened(0.38), dec_a.SHUTTERS[0])


static func add_fascia(g, a: Vector2, b: Vector2, y0: float, y1: float, color: Color) -> void:
    var d: Vector2 = b - a
    if d.length() < 0.01:
        return
    var nrm: Vector2 = Vector2(d.y, -d.x).normalized()
    var n3 := Vector3(nrm.x, 0.0, nrm.y)
    var batches: Dictionary = g.get_meta("prism_batches", {})
    var key: String = color.to_html()
    if not batches.has(key):
        batches[key] = {"color": color, "v": PackedVector3Array(), "n": PackedVector3Array(), "i": PackedInt32Array()}
    var batch: Dictionary = batches[key]
    var verts: PackedVector3Array = batch["v"]
    var norms: PackedVector3Array = batch["n"]
    var idx: PackedInt32Array = batch["i"]
    var s0: int = verts.size()
    verts.append(Vector3(a.x, y0, a.y))
    verts.append(Vector3(b.x, y0, b.y))
    verts.append(Vector3(b.x, y1, b.y))
    verts.append(Vector3(a.x, y1, a.y))
    for k in range(4):
        norms.append(n3)
    idx.append_array(PackedInt32Array([s0, s0 + 1, s0 + 2, s0, s0 + 2, s0 + 3]))
    batch["v"] = verts
    batch["n"] = norms
    batch["i"] = idx
    batches[key] = batch
    g.set_meta("prism_batches", batches)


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
        if not g.cells.has(nb):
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
        if batch.get("tex", false):
            arrays[Mesh.ARRAY_TEX_UV] = batch["uv"]
        var mesh := ArrayMesh.new()
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
        var mat: Material
        if batch.get("tex", false):
            var rmat := StandardMaterial3D.new()
            rmat.albedo_color = batch["color"]
            rmat.albedo_texture = get_roof_tex()
            rmat.cull_mode = BaseMaterial3D.CULL_DISABLED
            mat = rmat
        else:
            mat = WallPaintDecor.make_wall_mat_tinted(batch["color"])
        var inst := MeshInstance3D.new()
        inst.mesh = mesh
        inst.material_override = mat
        g.root.add_child(inst)
        var body := StaticBody3D.new()
        body.name = "PrismCollision"
        var cs := CollisionShape3D.new()
        var tshape: ConcavePolygonShape3D = mesh.create_trimesh_shape()
        tshape.backface_collision = true
        cs.shape = tshape
        body.add_child(cs)
        g.root.add_child(body)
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
    var trope_axis: Dictionary = {}
    if g.skeleton != null and geo != null:
        for trc in g.skeleton.tropes:
            if bool(trc["closed"]):
                var tcc: Vector2i = trc["cell"]
                var tarms: Array = geo.arm_sides(tcc)
                if tarms.size() == 2 and tarms.has("E") and tarms.has("W"):
                    trope_axis[tcc] = true
                elif tarms.size() == 2 and tarms.has("N") and tarms.has("S"):
                    trope_axis[tcc] = false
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
                build_column_piece(g, base, pc, c, look)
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
            var fh: float = face_h
            var nt_face: bool = false
            if trope_axis.has(c):
                var ax_x: bool = bool(trope_axis[c])
                if (ax_x and absf(nrm.y) > 0.7) or ((not ax_x) and absf(nrm.x) > 0.7):
                    fh = minf(face_h, WALL_H)
                    nt_face = true
            decor.add_face(base + Vector3(mid2.x, 0.0, mid2.y), Vector3(fn.x, 0.0, fn.y), a2.distance_to(b2), fh, building_id_of(g, owner_cell), look2["color"], nt_face)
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
            decor.add_face(g.cell_world(c) + dir * (CELL * 0.5 - BUILDING_INSET), dir, CELL - 0.08, float(look["height"]), building_id_of(g, best_cell), look["color"])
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
    build_roofs(g)
    build_beacons(g)
    build_trope_arches(g)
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
        if open_sides >= 2 and corner_diag_owner(g, c, pc).x < -100:
            out.append(pc)
    return out


static func add_visual_box_yaw(g, at: Vector3, size: Vector3, color: Color, yaw: float) -> void:
    dbg_rec_box(g, at, size)
    var visual := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
    visual.mesh = mesh
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    visual.material_override = material
    visual.position = at
    visual.rotation.y = yaw
    g.root.add_child(visual)


static func clean_poly(pc: PackedVector2Array) -> PackedVector2Array:
    var out := PackedVector2Array()
    for p in pc:
        if out.is_empty() or out[out.size() - 1].distance_to(p) >= 0.15:
            out.append(p)
    while out.size() > 3 and out[0].distance_to(out[out.size() - 1]) < 0.15:
        out.remove_at(out.size() - 1)
    return out


static func inset_poly(pc: PackedVector2Array, d: float) -> PackedVector2Array:
    pc = clean_poly(pc)
    var n: int = pc.size()
    if n < 3:
        return PackedVector2Array()
    var area: float = 0.0
    for i in range(n):
        var p: Vector2 = pc[i]
        var q: Vector2 = pc[(i + 1) % n]
        area += p.x * q.y - q.x * p.y
    if absf(area) < 0.01:
        return PackedVector2Array()
    var sgn: float = 1.0 if area > 0.0 else -1.0
    var out := PackedVector2Array()
    for i in range(n):
        var a: Vector2 = pc[(i + n - 1) % n]
        var b: Vector2 = pc[i]
        var c2: Vector2 = pc[(i + 1) % n]
        var e1: Vector2 = b - a
        var e2: Vector2 = c2 - b
        if e1.length() < 0.001 or e2.length() < 0.001:
            return PackedVector2Array()
        var n1: Vector2 = Vector2(e1.y, -e1.x).normalized() * sgn
        var n2: Vector2 = Vector2(e2.y, -e2.x).normalized() * sgn
        var den: float = maxf(1.0 + n1.dot(n2), 0.15)
        out.append(b + (n1 + n2) / den * d)
    var area2: float = 0.0
    for i in range(n):
        var p2: Vector2 = out[i]
        var q2: Vector2 = out[(i + 1) % n]
        area2 += p2.x * q2.y - q2.x * p2.y
    if area2 * area <= 0.0 or absf(area2) < 0.2:
        return PackedVector2Array()
    return out


static func add_solid_prism(g, base: Vector3, poly: PackedVector2Array, y0: float, y1: float, color: Color, collide: bool = false) -> void:
    if poly.size() < 3:
        return
    var tris: PackedInt32Array = Geometry2D.triangulate_polygon(poly)
    if tris.is_empty():
        return
    var verts := PackedVector3Array()
    var norms := PackedVector3Array()
    var idx := PackedInt32Array()
    for p in poly:
        verts.append(base + Vector3(p.x, y1, p.y))
        norms.append(Vector3.UP)
    for ti in tris:
        idx.append(ti)
    var bs: int = verts.size()
    for p in poly:
        verts.append(base + Vector3(p.x, y0, p.y))
        norms.append(Vector3.DOWN)
    for ti in tris:
        idx.append(bs + ti)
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
    var arrays: Array = []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = verts
    arrays[Mesh.ARRAY_NORMAL] = norms
    arrays[Mesh.ARRAY_INDEX] = idx
    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
    var mat: Material = WallPaintDecor.make_wall_mat_tinted(color)
    var inst := MeshInstance3D.new()
    inst.mesh = mesh
    inst.material_override = mat
    g.root.add_child(inst)
    if collide:
        var body = g.get_meta("solid_body", null)
        if body == null or not is_instance_valid(body):
            body = StaticBody3D.new()
            body.name = "TowerSolidBody"
            g.root.add_child(body)
            g.set_meta("solid_body", body)
        var shp: ConcavePolygonShape3D = mesh.create_trimesh_shape()
        shp.backface_collision = true
        var cs := CollisionShape3D.new()
        cs.shape = shp
        body.add_child(cs)


static func add_contour_band(g, base: Vector3, pc: PackedVector2Array, y: float, hgt: float, thick: float, color: Color) -> void:
    add_solid_prism(g, base, inset_poly(pc, thick), y, y + hgt, color)


static func build_column_piece(g, base: Vector3, pc: PackedVector2Array, c: Vector2i, look: Dictionary) -> void:
    var h: float = float(look["height"])
    var col: Color = look["color"]
    add_prism(g, base, pc, 0.0, h, col)
    var dark: Color = col.darkened(0.35)
    var light: Color = col.lightened(0.2)
    var fd = load("res://world/generator/facade_decor.gd")
    var plh: float = float(fd.PLINTH_H)
    add_contour_band(g, base, pc, 0.0, plh, float(fd.PLINTH_OUT), dark)
    add_contour_band(g, base, pc, h - 0.3, 0.35, 0.6, light)
    var floors: int = maxi(roundi(h / 3.1), 1)
    for fl in range(1, floors):
        add_contour_band(g, base, pc, float(fl) * 3.1 - 0.1, 0.2, 0.1, light)
    var roll: int = absi(hash(Vector3i(c.x, c.y, roundi(pc[0].x * 10.0)))) % 100
    if roll >= int(TOWER_CHANCE * 100.0):
        return
    var inner: PackedVector2Array = inset_poly(pc, -0.3)
    var n: int = inner.size()
    if n < 3 or n > 6:
        return
    var cen := Vector2.ZERO
    var best_len: float = 0.0
    var yaw: float = 0.0
    for i in range(n):
        cen += inner[i]
        var e: Vector2 = inner[(i + 1) % n] - inner[i]
        if e.length() > best_len:
            best_len = e.length()
            yaw = atan2(-e.y, e.x)
    cen /= float(n)
    var bh: float = 2.4
    var post: float = 0.35
    add_solid_prism(g, base, inset_poly(pc, -0.1), h, h + 0.25, col, true)
    for p in inner:
        var pcm := CylinderMesh.new()
        pcm.top_radius = post * 0.5
        pcm.bottom_radius = post * 0.5
        pcm.height = bh
        pcm.radial_segments = 16
        pcm.rings = 1
        add_prim(g, base + Vector3(p.x, h + 0.25 + bh * 0.5, p.y), pcm, col, true)
    var top: float = h + 0.25 + bh
    add_solid_prism(g, base, inset_poly(pc, 0.15), top, top + 0.25, TOWER_ROOF, true)
    var y: float = top + 0.25
    y += add_tower_roof(g, base, inset_poly(pc, 0.15), Vector2(cos(yaw), -sin(yaw)), y)
    y -= 0.05
    var mid: Vector3 = base + Vector3(cen.x, 0.0, cen.y)
    var rope := CylinderMesh.new()
    rope.top_radius = 0.035
    rope.bottom_radius = 0.035
    rope.height = 0.4
    rope.radial_segments = 8
    rope.rings = 1
    add_prim(g, mid + Vector3(0.0, top - 0.2, 0.0), rope, TOWER_ROOF, false)
    var ud := Vector2(cos(yaw), -sin(yaw))
    var cwf: bool = Geometry2D.is_polygon_clockwise(pc)
    var bc: Vector3 = base + Vector3(cen.x, 0.0, cen.y)
    var bm := CylinderMesh.new()
    bm.top_radius = 0.24
    bm.bottom_radius = 0.34
    bm.height = 0.5
    bm.radial_segments = 20
    bm.rings = 1
    add_prim(g, bc + Vector3(0.0, top - 0.6, 0.0), bm, TOWER_BELL, true)
    var dm := SphereMesh.new()
    dm.radius = 0.24
    dm.height = 0.48
    dm.radial_segments = 20
    dm.rings = 8
    add_prim(g, bc + Vector3(0.0, top - 0.35, 0.0), dm, TOWER_BELL, true)
    var sp := CylinderMesh.new()
    sp.top_radius = 0.04
    sp.bottom_radius = 0.09
    sp.height = 1.2
    sp.radial_segments = 10
    sp.rings = 1
    add_prim(g, bc + Vector3(0.0, y + 0.15, 0.0), sp, TOWER_BELL, true)


static var roof_tex: ImageTexture = null


static func get_roof_tex() -> ImageTexture:
    if roof_tex != null:
        return roof_tex
    var img := Image.create(64, 64, true, Image.FORMAT_RGB8)
    for y in range(64):
        var r: int = y >> 4
        var yy: int = y & 15
        var off: int = 8 if (r % 2) == 1 else 0
        for x in range(64):
            var xs: int = x + off
            var xx: int = xs & 15
            var shade: float = 1.0
            if yy >= 14:
                shade = 0.55
            elif yy >= 12:
                shade = 0.8
            if xx == 0:
                shade *= 0.7
            var var_i: int = ((xs >> 4) + r * 3) % 3
            shade *= 0.93 + 0.035 * float(var_i)
            img.set_pixel(x, y, Color(shade, shade, shade))
    img.generate_mipmaps()
    roof_tex = ImageTexture.create_from_image(img)
    return roof_tex


static func add_prim(g, at: Vector3, mesh: Mesh, color: Color, collide: bool) -> void:
    var mat := StandardMaterial3D.new()
    mat.albedo_color = color
    var inst := MeshInstance3D.new()
    inst.mesh = mesh
    inst.material_override = mat
    inst.position = at
    g.root.add_child(inst)
    if collide:
        var body = g.get_meta("solid_body", null)
        if body == null or not is_instance_valid(body):
            body = StaticBody3D.new()
            body.name = "TowerSolidBody"
            g.root.add_child(body)
            g.set_meta("solid_body", body)
        var shp: ConcavePolygonShape3D = mesh.create_trimesh_shape()
        shp.backface_collision = true
        var cs := CollisionShape3D.new()
        cs.shape = shp
        cs.position = at
        body.add_child(cs)


static func add_tower_roof(g, base: Vector3, poly: PackedVector2Array, u: Vector2, y0: float) -> float:
    if poly.size() < 3:
        return 0.0
    var k: float = 0.7
    var eave: float = 0.2
    var v := Vector2(-u.y, u.x)
    var u0: float = INF
    var u1: float = -INF
    var v0: float = INF
    var v1: float = -INF
    for p in poly:
        u0 = minf(u0, p.dot(u))
        u1 = maxf(u1, p.dot(u))
        v0 = minf(v0, p.dot(v))
        v1 = maxf(v1, p.dot(v))
    u0 -= eave
    u1 += eave
    v0 -= eave
    v1 += eave
    var rise: float = minf(u1 - u0, v1 - v0) * 0.5 * k
    var a2: Vector2 = u * u0 + v * v0
    var b2: Vector2 = u * u1 + v * v0
    var c2: Vector2 = u * u1 + v * v1
    var d2: Vector2 = u * u0 + v * v1
    var m2: Vector2 = u * ((u0 + u1) * 0.5) + v * ((v0 + v1) * 0.5)
    var A := base + Vector3(a2.x, y0, a2.y)
    var B := base + Vector3(b2.x, y0, b2.y)
    var C := base + Vector3(c2.x, y0, c2.y)
    var D := base + Vector3(d2.x, y0, d2.y)
    var T := base + Vector3(m2.x, y0 + rise, m2.y)
    var verts := PackedVector3Array()
    var norms := PackedVector3Array()
    var uvs := PackedVector2Array()
    var idx := PackedInt32Array()
    for tri in [[A, B, T], [B, C, T], [C, D, T], [D, A, T]]:
        var p0: Vector3 = tri[0]
        var p1: Vector3 = tri[1]
        var p2: Vector3 = tri[2]
        var e: Vector3 = (p1 - p0).normalized()
        var sl: Vector3 = (p2 - (p0 + p1) * 0.5).normalized()
        var q0 := Vector2.ZERO
        var elen: float = (p1 - p0).length()
        var slen: float = (p2 - (p0 + p1) * 0.5).length()
        var su: float = float(maxi(roundi(elen / 0.5), 1)) / 4.0 / maxf(elen, 0.01)
        var sv: float = float(maxi(roundi(slen / 0.3), 1)) / 4.0 / maxf(slen, 0.01)
        var q1 := Vector2((p1 - p0).dot(e) * su, (p1 - p0).dot(sl) * sv)
        var q2 := Vector2((p2 - p0).dot(e) * su, (p2 - p0).dot(sl) * sv)
        var n: Vector3 = (p1 - p0).cross(p2 - p0)
        var nup: Vector3 = n.normalized()
        if nup.y < 0.0:
            nup = -nup
        if n.y > 0.0:
            var tmp: Vector3 = p1
            p1 = p2
            p2 = tmp
            var tq: Vector2 = q1
            q1 = q2
            q2 = tq
        n = nup
        var s0: int = verts.size()
        verts.append(p0)
        verts.append(p1)
        verts.append(p2)
        uvs.append(q0)
        uvs.append(q1)
        uvs.append(q2)
        for q in range(3):
            norms.append(n)
        idx.append_array(PackedInt32Array([s0, s0 + 1, s0 + 2]))
    var arrays: Array = []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = verts
    arrays[Mesh.ARRAY_NORMAL] = norms
    arrays[Mesh.ARRAY_TEX_UV] = uvs
    arrays[Mesh.ARRAY_INDEX] = idx
    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
    var mat := StandardMaterial3D.new()
    mat.albedo_color = ROOF_COLOR.darkened(0.1)
    mat.albedo_texture = get_roof_tex()
    mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    var inst := MeshInstance3D.new()
    inst.mesh = mesh
    inst.material_override = mat
    g.root.add_child(inst)
    var body = g.get_meta("solid_body", null)
    if body == null or not is_instance_valid(body):
        body = StaticBody3D.new()
        body.name = "TowerSolidBody"
        g.root.add_child(body)
        g.set_meta("solid_body", body)
    var shp: ConcavePolygonShape3D = mesh.create_trimesh_shape()
    shp.backface_collision = true
    var cs := CollisionShape3D.new()
    cs.shape = shp
    body.add_child(cs)
    var f0: Vector3 = A + Vector3(0.0, -0.01, 0.0)
    var f1: Vector3 = B + Vector3(0.0, -0.01, 0.0)
    var f2: Vector3 = C + Vector3(0.0, -0.01, 0.0)
    var f3: Vector3 = D + Vector3(0.0, -0.01, 0.0)
    var nn: Vector3 = (f1 - f0).cross(f2 - f0)
    var sidx := PackedInt32Array([0, 1, 2, 0, 2, 3])
    if nn.y < 0.0:
        sidx = PackedInt32Array([0, 2, 1, 0, 3, 2])
    var sarr: Array = []
    sarr.resize(Mesh.ARRAY_MAX)
    sarr[Mesh.ARRAY_VERTEX] = PackedVector3Array([f0, f1, f2, f3])
    sarr[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN])
    sarr[Mesh.ARRAY_INDEX] = sidx
    var smesh := ArrayMesh.new()
    smesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sarr)
    var smat := StandardMaterial3D.new()
    smat.albedo_color = Color(0.34, 0.23, 0.16)
    var sinst := MeshInstance3D.new()
    sinst.mesh = smesh
    sinst.material_override = smat
    g.root.add_child(sinst)
    return rise


static func bell_sq(cen: Vector2, u: Vector2, half: float, cw: bool) -> PackedVector2Array:
    var v := Vector2(-u.y, u.x)
    var q := PackedVector2Array([cen - u * half - v * half, cen + u * half - v * half, cen + u * half + v * half, cen - u * half + v * half])
    if Geometry2D.is_polygon_clockwise(q) != cw:
        q.reverse()
    return q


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


const BORDER_MIN_DIFF: float = 1.0


static func border_pick(plan, side: String, run: int, memo: Dictionary) -> int:
    var key: String = "%s%d" % [side, run]
    if memo.has(key):
        return int(memo[key])
    var n: int = plan.buildings.size()
    var prev_h: float = -1000.0
    if run > 0:
        prev_h = float(plan.buildings[border_pick(plan, side, run - 1, memo)]["height"])
    var idx: int = absi(hash([side, run])) % n
    for t in range(n):
        var cand: int = (idx + t) % n
        if absf(float(plan.buildings[cand]["height"]) - prev_h) >= BORDER_MIN_DIFF:
            idx = cand
            break
    memo[key] = idx
    return idx


static func border_owner_idx(g, c: Vector2i, side: String) -> int:
    var geo = g.get_meta("passage_geo", null)
    if geo == null or not is_narrow(g, c):
        return -1
    var cols: Array = column_pieces(g, c)
    var best_len: float = 0.03
    var best_oc := Vector2i(-1000, -1000)
    for piece in geo.facade_pieces(c):
        var pc: PackedVector2Array = piece
        if cols.has(pc):
            continue
        var sum: float = 0.0
        var cnt: int = pc.size()
        for i in range(cnt):
            var a: Vector2 = pc[i]
            var b: Vector2 = pc[(i + 1) % cnt]
            var on: bool = false
            if side == "N":
                on = absf(a.y + 6.0) < 0.03 and absf(b.y + 6.0) < 0.03
            elif side == "S":
                on = absf(a.y - 6.0) < 0.03 and absf(b.y - 6.0) < 0.03
            elif side == "E":
                on = absf(a.x - 6.0) < 0.03 and absf(b.x - 6.0) < 0.03
            elif side == "W":
                on = absf(a.x + 6.0) < 0.03 and absf(b.x + 6.0) < 0.03
            if on:
                sum += a.distance_to(b)
        if sum > best_len:
            var oc: Vector2i = piece_owner(g, c, pc)
            if has_building(g, oc):
                best_len = sum
                best_oc = oc
    if best_oc.x < -100:
        return -1
    return building_id_of(g, best_oc)


static func build_border_facades(g) -> void:
    var decor = g.get_meta("facade_decor", null)
    var plan = g.get_meta("building_plan", null)
    if decor == null or plan == null or plan.buildings.is_empty():
        return
    var roofs: Dictionary = {}
    var pick_memo: Dictionary = {}
    for key in g.skind.keys():
        var c: Vector2i = key
        if not is_open_street(g, c):
            continue
        for side in ["N", "E", "S", "W"]:
            var nb: Vector2i = c + g.DIRS[side]
            if g.skind.has(nb) or has_building(g, nb):
                continue
            var lat: int = c.x if (side == "N" or side == "S") else c.y
            var run: int = floori(float(lat) / float(BORDER_RUN))
            var idx: int = border_pick(plan, side, run, pick_memo)
            var own_idx: int = border_owner_idx(g, c, side)
            if own_idx >= 0:
                idx = own_idx
            var look: Dictionary = plan.buildings[idx]
            var height: float = float(look["height"])
            var color: Color = look["color"]
            var dir: Vector3 = SIDE_VEC[side]
            var depth: float = 3.0
            var kdeep: int = 0
            var probe: Vector2i = nb
            while kdeep < BORDER_DEEP_CELLS:
                if g.skind.has(probe) or has_building(g, probe):
                    break
                if not (g.cells.has(probe) or g.root.get_node_or_null("Filler_%d_%d" % [probe.x, probe.y]) != null):
                    break
                kdeep += 1
                probe += g.DIRS[side]
            depth = maxf(depth, float(kdeep) * CELL)
            var face_at: Vector3 = g.cell_world(c) + dir * (CELL * 0.5 + BUILDING_INSET)
            var center: Vector3 = face_at + dir * (depth * 0.5) + Vector3(0.0, height * 0.5, 0.0)
            var size := Vector3(CELL, height, depth)
            if side == "E" or side == "W":
                size = Vector3(depth, height, CELL)
            add_visual_box(g, center, size, color)
            if not border_edge_blocked(g, c, side):
                decor.add_face(face_at, -dir, CELL, height, idx, color)
            var hx: float = size.x * 0.5
            var hz: float = size.z * 0.5
            var rp := PackedVector2Array([
                Vector2(center.x - hx, center.z - hz), Vector2(center.x + hx, center.z - hz),
                Vector2(center.x + hx, center.z + hz), Vector2(center.x - hx, center.z + hz)])
            if not roofs.has(idx):
                roofs[idx] = []
            (roofs[idx] as Array).append(rp)
    g.set_meta("border_roof_polys", roofs)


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
            bs = "%s %s x[%.2f..%.2f] z[%.2f..%.2f] y[%.1f..%.1f] d=%.2f" % [r["k"], r["who"], lo.x, hi.x, lo.z, hi.z, lo.y, hi.y, d]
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
            if hid > 0 and bad_hidden <= 60:
                for lat3 in lats:
                    var fp3: Vector3 = o + t * float(lat3) + n * 0.25 + Vector3(0.0, minf(h * 0.5, 2.0), 0.0)
                    if dbg_solid_at(recs, fp3):
                        print("TDBG-HIDDEN   закрывает: " + dbg_near(recs, fp3))
                        break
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


const BEACON_BASE_H: float = 9.0
const BEACON_FIRE: Dictionary = {"C": Color(1.0, 0.55, 0.15), "K": Color(0.35, 0.85, 1.0)}
const BEACON_WIDTHS: Array = [0.0, 8.6, 6.4, 4.4]
const BEACON_HEIGHTS: Array = [0.0, 7.5, 6.5, 5.5]


static func build_beacons(g) -> void:
    var specs: Array = [["C", ["S", "N", "E", "W"]], ["K", ["N", "S", "E", "W"]]]
    var done: Dictionary = {}
    for spec in specs:
        var tag: String = spec[0]
        var origins: Array = []
        for key in g.skind.keys():
            if String(g.skind[key]) == tag:
                origins.append(key)
        if origins.is_empty() and tag == "C":
            origins.append(g.START_CELL)
        for o in origins:
            var oc: Vector2i = o
            for side in spec[1]:
                var n: Vector2i = oc + g.DIRS[side]
                if g.cells.has(n) or g.skind.has(n) or has_building(g, n) or done.has(n):
                    continue
                add_beacon(g, n, BEACON_FIRE[tag], tag)
                done[n] = true
                print("[beacon] ", tag, " от ", oc, " башня в ", n)
                break


static func beacon_sq(half: float) -> PackedVector2Array:
    return PackedVector2Array([Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)])


static func beacon_look(g, c: Vector2i) -> Dictionary:
    var plan = g.get_meta("building_plan", null)
    var sum: float = 0.0
    var cnt: int = 0
    var col: Color = Plan.PALETTE[1]
    if plan != null:
        for dx in range(-2, 3):
            for dy in range(-2, 3):
                var m: Vector2i = c + Vector2i(dx, dy)
                if plan.id_of.has(m):
                    var b: Dictionary = plan.buildings[int(plan.id_of[m])]
                    sum += float(b["height"])
                    cnt += 1
                    col = b["color"]
    var h: float = BEACON_BASE_H
    if cnt > 0:
        h = snappedf(sum / float(cnt), 0.25)
    return {"height": h, "color": col}


static func beacon_windows(g, base: Vector3, half: float, y0: float, hh: float, tier: int) -> void:
    var cols: int = 3 if tier == 0 else (2 if tier < 3 else 1)
    var rows: Array = [0.38, 0.78] if tier == 0 else [0.5]
    var ww: float = 0.55 if tier < 3 else 0.28
    var wh: float = 0.95 if tier < 3 else 1.3
    var frame := Color(0.86, 0.80, 0.68)
    var glass := Color(0.12, 0.14, 0.18)
    var spacing: float = 2.0 * half / float(cols + 1)
    for nrm in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
        var n: Vector3 = nrm
        var along := Vector3(n.z, 0.0, -n.x)
        var on_x: bool = absf(n.x) > 0.5
        for k in range(cols):
            var off: float = float(k + 1) * spacing - half
            for r in rows:
                var yy: float = y0 + hh * float(r)
                var p: Vector3 = base + along * off + Vector3(0.0, yy, 0.0)
                var fs: Vector3 = Vector3(0.12, wh + 0.3, ww + 0.3) if on_x else Vector3(ww + 0.3, wh + 0.3, 0.12)
                var gs: Vector3 = Vector3(0.12, wh, ww) if on_x else Vector3(ww, wh, 0.12)
                add_visual_box(g, p + n * (half + 0.03), fs, frame)
                add_visual_box(g, p + n * (half + 0.07), gs, glass)


static func add_beacon(g, c: Vector2i, fire: Color, tag: String) -> void:
    var look: Dictionary = beacon_look(g, c)
    var base: Vector3 = g.cell_world(c)
    var wall: Color = look["color"]
    var dark: Color = wall.darkened(0.35)
    var light: Color = wall.lightened(0.2)
    var y: float = 0.0
    var half: float = 0.0
    var tiers: int = BEACON_WIDTHS.size()
    for i in range(tiers):
        var w: float = float(BEACON_WIDTHS[i])
        var hh: float = float(BEACON_HEIGHTS[i])
        if i == 0:
            w = CELL - 0.3
            hh = float(look["height"])
        half = w * 0.5
        var col: Color = wall if i % 2 == 0 else wall.lightened(0.08)
        add_solid_prism(g, base, beacon_sq(half), y, y + hh, col, true)
        if i == 0:
            add_solid_prism(g, base, beacon_sq(half + 0.12), 0.0, 0.8, dark, true)
        beacon_windows(g, base, half, y, hh, i)
        add_visual_box(g, base + Vector3(0.0, y + hh - 0.05, 0.0), Vector3(w + 0.6, 0.35, w + 0.6), light)
        if i < tiers - 1:
            add_tower_roof(g, base, beacon_sq(half), Vector2(1.0, 0.0), y + hh + 0.12)
        y += hh
    var pw: float = half + 0.3
    var py: float = y + 0.125 + 0.55
    for s in [-1.0, 1.0]:
        var sf: float = float(s)
        add_visual_box(g, base + Vector3(0.0, py, sf * (pw - 0.125)), Vector3(pw * 2.0, 1.1, 0.25), wall)
        add_visual_box(g, base + Vector3(sf * (pw - 0.125), py, 0.0), Vector3(0.25, 1.1, pw * 2.0 - 0.5), wall)
        for t in [-1.0, 1.0]:
            add_visual_box(g, base + Vector3(sf * (pw - 0.2), y + 0.125 + 0.75, float(t) * (pw - 0.2)), Vector3(0.4, 1.5, 0.4), light)
    var bowl := CylinderMesh.new()
    bowl.top_radius = 1.2
    bowl.bottom_radius = 0.7
    bowl.height = 0.8
    bowl.radial_segments = 24
    bowl.rings = 1
    add_prim(g, base + Vector3(0.0, y + 0.55, 0.0), bowl, dark, false)

    var node := Node3D.new()
    node.name = "BeaconFire_%s_%d_%d" % [tag, c.x, c.y]
    node.position = base + Vector3(0.0, y + 1.5, 0.0)
    var soft := Gradient.new()
    soft.offsets = PackedFloat32Array([0.0, 1.0])
    soft.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
    var gt := GradientTexture2D.new()
    gt.gradient = soft
    gt.fill = GradientTexture2D.FILL_RADIAL
    gt.fill_from = Vector2(0.5, 0.5)
    gt.fill_to = Vector2(1.0, 0.5)
    gt.width = 64
    gt.height = 64
    var pm := StandardMaterial3D.new()
    pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    pm.vertex_color_use_as_albedo = true
    pm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
    pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    pm.cull_mode = BaseMaterial3D.CULL_DISABLED
    pm.albedo_texture = gt
    var quad := QuadMesh.new()
    quad.size = Vector2(1.0, 1.0)
    quad.material = pm
    var ramp := Gradient.new()
    ramp.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
    ramp.colors = PackedColorArray([Color(1.0, 0.92, 0.45, 0.95), Color(fire.r, fire.g, fire.b, 0.85), Color(fire.r * 0.25, fire.g * 0.15, fire.b * 0.15, 0.0)])
    var shrink := Curve.new()
    shrink.add_point(Vector2(0.0, 1.0))
    shrink.add_point(Vector2(1.0, 0.25))
    var p := CPUParticles3D.new()
    p.amount = 72
    p.lifetime = 1.2
    p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
    p.emission_sphere_radius = 0.7
    p.direction = Vector3.UP
    p.spread = 10.0
    p.initial_velocity_min = 1.5
    p.initial_velocity_max = 3.4
    p.gravity = Vector3(0.0, 2.0, 0.0)
    p.scale_amount_min = 1.2
    p.scale_amount_max = 2.4
    p.scale_amount_curve = shrink
    p.mesh = quad
    p.color_ramp = ramp
    node.add_child(p)
    var lamp := OmniLight3D.new()
    lamp.light_color = fire
    lamp.light_energy = 3.0
    lamp.omni_range = 45.0
    lamp.position = Vector3(0.0, 1.0, 0.0)
    node.add_child(lamp)
    g.root.add_child(node)
    var tw: Tween = lamp.create_tween()
    tw.set_loops()
    tw.tween_property(lamp, "light_energy", 4.2, 0.13)
    tw.tween_property(lamp, "light_energy", 2.4, 0.17)
    tw.tween_property(lamp, "light_energy", 3.5, 0.11)
