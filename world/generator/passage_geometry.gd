extends RefCounted

const H: float = 6.0
const DOOR_HALF: float = 2.0
const EPS: float = 0.03
const OPEN_KINDS := ["o", "P", "N"]
const OPPOSITE := {"N": "S", "S": "N", "E": "W", "W": "E"}

var sk
var plan
var walk_cache: Dictionary = {}
var seg_cache: Dictionary = {}


func setup(skeleton, passage_plan) -> void:
    sk = skeleton
    plan = passage_plan
    walk_cache.clear()
    seg_cache.clear()


static func poly_area(poly: PackedVector2Array) -> float:
    var s: float = 0.0
    for i in range(poly.size()):
        var a: Vector2 = poly[i]
        var b: Vector2 = poly[(i + 1) % poly.size()]
        s += a.x * b.y - b.x * a.y
    return absf(s) * 0.5


static func corner_a(side: String, o: float, hh: float) -> Vector2:
    match side:
        "N":
            return Vector2(o - hh, -H)
        "S":
            return Vector2(o - hh, H)
        "E":
            return Vector2(H, o - hh)
    return Vector2(-H, o - hh)


static func corner_b(side: String, o: float, hh: float) -> Vector2:
    match side:
        "N":
            return Vector2(o + hh, -H)
        "S":
            return Vector2(o + hh, H)
        "E":
            return Vector2(H, o + hh)
    return Vector2(-H, o + hh)


func arm_sides(c: Vector2i) -> Array:
    var out: Array = []
    if sk.links.has(c):
        for side in ["N", "E", "S", "W"]:
            if sk.links[c].has(side):
                out.append(side)
    return out


func through_poly(c: Vector2i, s1: String, s2: String) -> PackedVector2Array:
    var o1: float = plan.offset_at(c, s1)
    var h1: float = plan.half_at(c, s1)
    var o2: float = plan.offset_at(c, s2)
    var h2: float = plan.half_at(c, s2)
    return PackedVector2Array([corner_a(s1, o1, h1), corner_b(s1, o1, h1), corner_b(s2, o2, h2), corner_a(s2, o2, h2)])


func stem_poly(c: Vector2i, s: String) -> PackedVector2Array:
    var o: float = plan.offset_at(c, s)
    var hh: float = plan.half_at(c, s)
    if s == "N" or s == "S":
        var zc: float = lerpf(plan.offset_at(c, "W"), plan.offset_at(c, "E"), (o + H) / (2.0 * H))
        var ez: float = -H if s == "N" else H
        return PackedVector2Array([Vector2(o - hh, ez), Vector2(o + hh, ez), Vector2(o + hh, zc), Vector2(o - hh, zc)])
    var xc: float = lerpf(plan.offset_at(c, "N"), plan.offset_at(c, "S"), (o + H) / (2.0 * H))
    var ex: float = H if s == "E" else -H
    return PackedVector2Array([Vector2(ex, o - hh), Vector2(ex, o + hh), Vector2(xc, o + hh), Vector2(xc, o - hh)])


func end_poly(c: Vector2i, s: String) -> PackedVector2Array:
    var o: float = plan.offset_at(c, s)
    var hh: float = plan.half_at(c, s)
    if s == "N" or s == "S":
        var ez: float = -H if s == "N" else H
        return PackedVector2Array([Vector2(o - hh, ez), Vector2(o + hh, ez), Vector2(o + hh, 0.0), Vector2(o - hh, 0.0)])
    var ex: float = H if s == "E" else -H
    return PackedVector2Array([Vector2(ex, o - hh), Vector2(ex, o + hh), Vector2(0.0, o + hh), Vector2(0.0, o - hh)])


func elbow_polys(c: Vector2i, arms: Array) -> Array:
    var v: String = "N" if arms.has("N") else "S"
    var hs: String = "E" if arms.has("E") else "W"
    var ov: float = plan.offset_at(c, v)
    var hv: float = plan.half_at(c, v)
    var oh: float = plan.offset_at(c, hs)
    var hh: float = plan.half_at(c, hs)
    var ev: float = -H if v == "N" else H
    var z_end: float = oh + hh if v == "N" else oh - hh
    var pv := PackedVector2Array([Vector2(ov - hv, ev), Vector2(ov + hv, ev), Vector2(ov + hv, z_end), Vector2(ov - hv, z_end)])
    var eh: float = H if hs == "E" else -H
    var x_end: float = ov - hv if hs == "E" else ov + hv
    var ph := PackedVector2Array([Vector2(eh, oh - hh), Vector2(eh, oh + hh), Vector2(x_end, oh + hh), Vector2(x_end, oh - hh)])
    return [pv, ph]


func union_polys(polys: Array) -> PackedVector2Array:
    if polys.is_empty():
        return PackedVector2Array()
    var cur: PackedVector2Array = polys[0]
    for i in range(1, polys.size()):
        var merged: Array = Geometry2D.merge_polygons(cur, polys[i])
        var best := PackedVector2Array()
        var best_area: float = -1.0
        for q in merged:
            var qq: PackedVector2Array = q
            if Geometry2D.is_polygon_clockwise(qq):
                continue
            var ar: float = poly_area(qq)
            if ar > best_area:
                best_area = ar
                best = qq
        if not best.is_empty():
            cur = best
    return cur


func walkable(c: Vector2i) -> PackedVector2Array:
    if walk_cache.has(c):
        return walk_cache[c]
    var arms: Array = arm_sides(c)
    var polys: Array = []
    var has_ns: bool = arms.has("N") and arms.has("S")
    var has_ew: bool = arms.has("E") and arms.has("W")
    if has_ns:
        polys.append(through_poly(c, "N", "S"))
    if has_ew:
        polys.append(through_poly(c, "E", "W"))
    if has_ns or has_ew:
        for s in arms:
            if not arms.has(OPPOSITE[s]):
                polys.append(stem_poly(c, String(s)))
    elif arms.size() == 2:
        polys = elbow_polys(c, arms)
    elif arms.size() == 1:
        polys.append(end_poly(c, String(arms[0])))
    var result: PackedVector2Array = union_polys(polys)
    walk_cache[c] = result
    return result


func on_border(a: Vector2, b: Vector2) -> bool:
    for s in [-H, H]:
        if absf(a.x - s) < EPS and absf(b.x - s) < EPS:
            return true
        if absf(a.y - s) < EPS and absf(b.y - s) < EPS:
            return true
    return false


func closers(side: String, o: float, hh: float) -> Array:
    var out: Array = []
    var spans: Array = [[-H, o - hh], [o + hh, H]]
    for span in spans:
        var lo: float = float(span[0])
        var hi: float = float(span[1])
        if hi - lo < 0.05:
            continue
        match side:
            "N":
                out.append([Vector2(lo, -H), Vector2(hi, -H), Vector2(0.0, -1.0)])
            "S":
                out.append([Vector2(lo, H), Vector2(hi, H), Vector2(0.0, 1.0)])
            "E":
                out.append([Vector2(H, lo), Vector2(H, hi), Vector2(1.0, 0.0)])
            "W":
                out.append([Vector2(-H, lo), Vector2(-H, hi), Vector2(-1.0, 0.0)])
    return out


func wall_segments(c: Vector2i) -> Array:
    if seg_cache.has(c):
        return seg_cache[c]
    var poly: PackedVector2Array = walkable(c)
    var out: Array = []
    var n: int = poly.size()
    for i in range(n):
        var a: Vector2 = poly[i]
        var b: Vector2 = poly[(i + 1) % n]
        if a.distance_to(b) < 0.05 or on_border(a, b):
            continue
        var d: Vector2 = b - a
        var nrm: Vector2 = Vector2(d.y, -d.x).normalized()
        if Geometry2D.is_point_in_polygon((a + b) * 0.5 + nrm * 0.05, poly):
            nrm = -nrm
        out.append([a, b, nrm])
    for side in arm_sides(c):
        var nb: Vector2i = c + sk.DIRS[side]
        if plan.is_narrow(nb):
            continue
        var o: float = plan.offset_at(c, String(side))
        var hh: float = plan.half_at(c, String(side))
        if not OPEN_KINDS.has(String(sk.kind.get(nb, ""))):
            hh = minf(hh, DOOR_HALF)
        out.append_array(closers(String(side), o, hh))
    seg_cache[c] = out
    return out


func solid_pieces(c: Vector2i) -> Array:
    var square := PackedVector2Array([Vector2(-H, -H), Vector2(H, -H), Vector2(H, H), Vector2(-H, H)])
    var out: Array = []
    for q in Geometry2D.clip_polygons(square, walkable(c)):
        var qq: PackedVector2Array = q
        if not Geometry2D.is_polygon_clockwise(qq):
            out.append(qq)
    return out


func point_ok(c: Vector2i, p: Vector2, margin: float) -> bool:
    if not Geometry2D.is_point_in_polygon(p, walkable(c)):
        return false
    for seg in wall_segments(c):
        var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, seg[0], seg[1])
        if p.distance_to(q) < margin:
            return false
    return true


func border_span(c: Vector2i, side: String) -> Vector2:
    var lo: float = INF
    var hi: float = -INF
    for p in walkable(c):
        var v: Vector2 = p
        var lat: float = 0.0
        var on: bool = false
        match side:
            "N":
                on = absf(v.y + H) < EPS
                lat = v.x
            "S":
                on = absf(v.y - H) < EPS
                lat = v.x
            "E":
                on = absf(v.x - H) < EPS
                lat = v.y
            "W":
                on = absf(v.x + H) < EPS
                lat = v.y
        if on:
            lo = minf(lo, lat)
            hi = maxf(hi, lat)
    return Vector2(lo, hi)


var floor_cache: Dictionary = {}


func floor_rects(c: Vector2i) -> Array:
    if floor_cache.has(c):
        return floor_cache[c]
    var poly: PackedVector2Array = walkable(c)
    var out: Array = []
    var step: float = 1.5
    var z: float = -H
    while z < H - 0.01:
        var zm: float = z + step * 0.5
        var xs: Array = []
        for i in range(poly.size()):
            var a: Vector2 = poly[i]
            var b: Vector2 = poly[(i + 1) % poly.size()]
            if (a.y <= zm) != (b.y <= zm):
                xs.append(a.x + (zm - a.y) / (b.y - a.y) * (b.x - a.x))
        xs.sort()
        var k: int = 0
        while k + 1 < xs.size():
            out.append(Rect2(Vector2(float(xs[k]), z), Vector2(float(xs[k + 1]) - float(xs[k]), step)))
            k += 2
        z += step
    floor_cache[c] = out
    return out


func facade_pieces(c: Vector2i) -> Array:
    var square := PackedVector2Array([Vector2(-H, -H), Vector2(H, -H), Vector2(H, H), Vector2(-H, H)])
    var out: Array = []
    for piece in solid_pieces(c):
        var grown: Array = Geometry2D.offset_polygon(piece, 0.03)
        for gp in grown:
            var gpp: PackedVector2Array = gp
            if Geometry2D.is_polygon_clockwise(gpp):
                continue
            for q in Geometry2D.intersect_polygons(square, gpp):
                var qq: PackedVector2Array = q
                if not Geometry2D.is_polygon_clockwise(qq):
                    out.append(qq)
    return out
