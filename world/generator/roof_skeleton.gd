extends RefCounted


class Piece:
    var edge: int = 0
    var L: Array = []
    var R: Array = []


class SV:
    var p0: Vector2 = Vector2.ZERO
    var t0: float = 0.0
    var vel: Vector2 = Vector2.ZERO
    var e_in: int = 0
    var e_out: int = 0
    var prev: SV = null
    var next: SV = null
    var piece: Piece = null
    var alive: bool = true
    var reflex: bool = false
    var spike: bool = false

    func pos(t: float) -> Vector2:
        return p0 + vel * (t - t0)


var n: int = 0
var dirs: Array = []
var norms: Array = []
var ep0: Array = []
var faces: Array = []
var events: Array = []
var verts: Array = []
var why: String = ""


func nd(p: Vector2, t: float) -> Vector3:
    return Vector3(p.x, t, p.y)


func poly_area(pts: PackedVector2Array) -> float:
    var s: float = 0.0
    var m: int = pts.size()
    for i in range(m):
        var a: Vector2 = pts[i]
        var b: Vector2 = pts[(i + 1) % m]
        s += a.x * b.y - b.x * a.y
    return s * 0.5


func dedupe(pts: Array, eps: float) -> PackedVector2Array:
    var out := PackedVector2Array()
    for p in pts:
        var q: Vector2 = p
        if out.is_empty() or out[out.size() - 1].distance_to(q) > eps:
            out.append(q)
    while out.size() > 1 and out[0].distance_to(out[out.size() - 1]) <= eps:
        out.remove_at(out.size() - 1)
    return out


func dedupe3(pts: Array, eps: float) -> Array:
    var out: Array = []
    for p in pts:
        var q: Vector3 = p
        if out.is_empty():
            out.append(q)
            continue
        var l: Vector3 = out[out.size() - 1]
        if Vector2(l.x, l.z).distance_to(Vector2(q.x, q.z)) > eps:
            out.append(q)
    while out.size() > 1:
        var f0: Vector3 = out[0]
        var l0: Vector3 = out[out.size() - 1]
        if Vector2(f0.x, f0.z).distance_to(Vector2(l0.x, l0.z)) <= eps:
            out.pop_back()
        else:
            break
    return out


func clean_poly(pin: PackedVector2Array) -> PackedVector2Array:
    var pts: Array = []
    for p in pin:
        var q: Vector2 = p
        if pts.is_empty() or (pts[pts.size() - 1] as Vector2).distance_to(q) > 0.06:
            pts.append(q)
    while pts.size() > 1 and (pts[0] as Vector2).distance_to(pts[pts.size() - 1] as Vector2) <= 0.06:
        pts.pop_back()
    if pts.size() < 3:
        return PackedVector2Array()
    var arr := PackedVector2Array(pts)
    if poly_area(arr) < 0.0:
        arr.reverse()
    var changed: bool = true
    while changed and arr.size() > 3:
        changed = false
        var m: int = arr.size()
        for i in range(m):
            var a: Vector2 = arr[(i - 1 + m) % m]
            var b: Vector2 = arr[i]
            var c: Vector2 = arr[(i + 1) % m]
            var d1: Vector2 = (b - a).normalized()
            var d2: Vector2 = (c - b).normalized()
            if absf(d1.cross(d2)) < 0.002 and d1.dot(d2) > 0.0:
                arr.remove_at(i)
                changed = true
                break
    return arr


func make_vertex(p: Vector2, t: float, ei: int, eo: int) -> SV:
    var v := SV.new()
    v.p0 = p
    v.t0 = t
    v.e_in = ei
    v.e_out = eo
    var na: Vector2 = norms[ei]
    var nb: Vector2 = norms[eo]
    var den: float = 1.0 + na.dot(nb)
    if den < 0.01:
        v.spike = true
        v.vel = Vector2.ZERO
    else:
        v.vel = (na + nb) / den
    var da: Vector2 = dirs[ei]
    var db: Vector2 = dirs[eo]
    v.reflex = da.cross(db) < -0.000001
    return v


func edge_time(u: SV, w: SV) -> float:
    var d: Vector2 = dirs[u.e_out]
    var a: float = ((w.p0 - w.vel * w.t0) - (u.p0 - u.vel * u.t0)).dot(d)
    var b: float = (w.vel - u.vel).dot(d)
    if b > -0.000000001:
        return INF
    return -a / b


func push_edge(u: SV, now: float) -> void:
    var w: SV = u.next
    if u.spike or w.spike:
        return
    var t: float = edge_time(u, w)
    if is_inf(t) or t < now - 0.000001:
        return
    events.append([maxf(t, now), 0, u, w, -1])


func push_splits(v: SV, now: float) -> void:
    if (not v.reflex) or v.spike:
        return
    var q: Vector2 = v.p0 - v.vel * v.t0
    for ei in range(n):
        if ei == v.e_in or ei == v.e_out:
            continue
        var ne: Vector2 = norms[ei]
        var den: float = 1.0 - v.vel.dot(ne)
        if den < 0.000000001:
            continue
        var base: Vector2 = ep0[ei]
        var t: float = (q - base).dot(ne) / den
        if t < now - 0.000001:
            continue
        events.append([maxf(t, now), 1, v, null, ei])


func loop_size(v: SV) -> int:
    var c: int = 1
    var u: SV = v.next
    while u != v and c < 100000:
        c += 1
        u = u.next
    return c


func same_loop(a: SV, b: SV) -> bool:
    var u: SV = a
    var c: int = 0
    while c < 100000:
        if u == b:
            return true
        u = u.next
        c += 1
        if u == a:
            break
    return false


func finalize_two(a: SV, t: float) -> void:
    var b: SV = a.next
    var pa: Vector2 = a.pos(t)
    var pb: Vector2 = b.pos(t)
    a.piece.L.append(nd(pa, t))
    a.piece.R.append(nd(pb, t))
    b.piece.L.append(nd(pb, t))
    b.piece.R.append(nd(pa, t))
    a.alive = false
    b.alive = false


func do_spike(t: float, s: SV) -> void:
    var a: SV = s.next
    var b: SV = s.prev
    if a == b or a == s:
        why = "spike_small"
        return
    var pt: Vector2 = s.pos(t)
    var pa_pos: Vector2 = a.pos(t)
    var pb_pos: Vector2 = b.pos(t)
    var la: float = pa_pos.distance_to(pt)
    var lb: float = pb_pos.distance_to(pt)
    s.alive = false
    var ea: Piece = s.piece
    var eb: Piece = b.piece
    var nn: SV = null
    if la <= lb:
        ea.L.append(nd(pt, t))
        ea.R.append(nd(pa_pos, t))
        eb.R.append(nd(pt, t))
        eb.R.append(nd(pa_pos, t))
        var fp: Piece = a.piece
        fp.L.append(nd(pa_pos, t))
        a.alive = false
        nn = make_vertex(pa_pos, t, b.e_out, a.e_out)
        nn.prev = b
        b.next = nn
        nn.next = a.next
        a.next.prev = nn
        nn.piece = fp
    else:
        var gv: SV = b.prev
        eb.L.append(nd(pb_pos, t))
        eb.R.append(nd(pt, t))
        var gp: Piece = gv.piece
        gp.R.append(nd(pb_pos, t))
        ea.L.append(nd(pt, t))
        ea.L.append(nd(pb_pos, t))
        b.alive = false
        nn = make_vertex(pb_pos, t, b.e_in, s.e_out)
        nn.prev = gv
        gv.next = nn
        nn.next = a
        a.prev = nn
        nn.piece = ea
    verts.append(nn)
    var sz: int = loop_size(nn)
    if sz < 2:
        why = "spike_loop"
        return
    if sz == 2:
        finalize_two(nn, t)
        return
    if nn.spike:
        do_spike(t, nn)
        return
    push_edge(nn.prev, t)
    push_edge(nn, t)
    push_splits(nn, t)


func do_edge(t: float, v1: SV, v2: SV) -> void:
    var pt: Vector2 = (v1.pos(t) + v2.pos(t)) * 0.5
    var w: SV = v1.prev
    var y: SV = v2.next
    var sz: int = loop_size(v1)
    if sz < 3:
        why = "edge_small"
        return
    var pw: Piece = w.piece
    var px: Piece = v1.piece
    var py: Piece = v2.piece
    var nt: Vector3 = nd(pt, t)
    pw.R.append(nt)
    px.L.append(nt)
    px.R.append(nt)
    py.L.append(nt)
    v1.alive = false
    v2.alive = false
    if sz == 3:
        var wp: Vector3 = nd(w.pos(t), t)
        pw.L.append(wp)
        py.R.append(wp)
        w.alive = false
        return
    var nv: SV = make_vertex(pt, t, v1.e_in, v2.e_out)
    nv.prev = w
    nv.next = y
    w.next = nv
    y.prev = nv
    nv.piece = py
    verts.append(nv)
    if nv.spike:
        do_spike(t, nv)
        return
    push_edge(w, t)
    push_edge(nv, t)
    push_splits(nv, t)


func do_split(t: float, v: SV, e: int) -> void:
    var pt: Vector2 = v.pos(t)
    var d: Vector2 = dirs[e]
    var sp: float = pt.dot(d)
    var q1: SV = null
    for uu in verts:
        var u: SV = uu
        if (not u.alive) or u.e_out != e:
            continue
        var s0: float = u.pos(t).dot(d)
        var s1: float = u.next.pos(t).dot(d)
        if sp < s0 - 0.00001 or sp > s1 + 0.00001:
            continue
        if not same_loop(v, u):
            continue
        q1 = u
        break
    if q1 == null:
        return
    var pv: SV = v.prev
    var nx: SV = v.next
    var w2: SV = q1.next
    var pa: Piece = pv.piece
    var pb: Piece = v.piece
    var pe: Piece = q1.piece
    var nt: Vector3 = nd(pt, t)
    pa.R.append(nt)
    pb.L.append(nt)
    var pe2 := Piece.new()
    pe2.edge = e
    pe2.L = [nt]
    pe2.R = pe.R
    pe.R = [nt]
    var fl: Array = faces[e]
    fl.insert(fl.find(pe) + 1, pe2)
    var va: SV = make_vertex(pt, t, v.e_in, e)
    var vb: SV = make_vertex(pt, t, e, v.e_out)
    va.piece = pe2
    vb.piece = pb
    va.prev = pv
    pv.next = va
    va.next = w2
    w2.prev = va
    vb.prev = q1
    q1.next = vb
    vb.next = nx
    nx.prev = vb
    v.alive = false
    verts.append(va)
    verts.append(vb)
    var sza: int = loop_size(va)
    var szb: int = loop_size(vb)
    if sza < 2 or szb < 2:
        why = "split_loop"
        return
    if sza == 2:
        finalize_two(va, t)
    elif va.spike:
        do_spike(t, va)
    else:
        push_edge(pv, t)
        push_edge(va, t)
        push_splits(va, t)
    if why != "":
        return
    if szb == 2:
        finalize_two(vb, t)
    elif vb.spike:
        do_spike(t, vb)
    else:
        push_edge(q1, t)
        push_edge(vb, t)
        push_splits(vb, t)


func assemble(ei: int) -> Array:
    var pcs: Array = faces[ei]
    var pts: Array = []
    for k in range(pcs.size() - 1, -1, -1):
        var pc: Piece = pcs[k]
        for p in pc.R:
            pts.append(p)
        for i in range(pc.L.size() - 1, -1, -1):
            pts.append(pc.L[i])
    return dedupe3(pts, 0.00001)


func run(poly_in: PackedVector2Array, slope: float, cap: float) -> Dictionary:
    var poly: PackedVector2Array = clean_poly(poly_in)
    n = poly.size()
    if n < 3 or slope < 0.0001:
        return {"ok": false, "why": "poly"}
    var area0: float = poly_area(poly)
    for i in range(n):
        var pa: Vector2 = poly[i]
        var pb: Vector2 = poly[(i + 1) % n]
        var dv: Vector2 = (pb - pa).normalized()
        dirs.append(dv)
        norms.append(Vector2(-dv.y, dv.x))
        ep0.append(pa)
        var pc := Piece.new()
        pc.edge = i
        pc.L = [nd(pa, 0.0)]
        pc.R = [nd(pb, 0.0)]
        faces.append([pc])
    var first: Array = []
    for j in range(n):
        var vj: SV = make_vertex(poly[j], 0.0, (j - 1 + n) % n, j)
        if vj.spike:
            return {"ok": false, "why": "spike0"}
        vj.piece = faces[j][0]
        first.append(vj)
        verts.append(vj)
    for k in range(n):
        var vk: SV = first[k]
        vk.next = first[(k + 1) % n]
        vk.prev = first[(k - 1 + n) % n]
    for vm in first:
        var vs0: SV = vm
        push_edge(vs0, 0.0)
        push_splits(vs0, 0.0)
    var tcap: float = cap / slope
    var guard: int = 0
    var limit: int = 60 * n + 400
    while guard < limit:
        guard += 1
        var bi: int = -1
        var bt: float = INF
        var bk: int = 9
        for ii in range(events.size()):
            var ev: Array = events[ii]
            var et: float = ev[0]
            var ek: int = ev[1]
            if et < bt - 0.000000001 or (absf(et - bt) <= 0.000000001 and ek < bk):
                bi = ii
                bt = et
                bk = ek
        if bi < 0:
            break
        var e2: Array = events[bi]
        events.remove_at(bi)
        if bt > tcap:
            break
        if int(e2[1]) == 0:
            var a1: SV = e2[2]
            var a2: SV = e2[3]
            if a1.alive and a2.alive and a1.next == a2:
                do_edge(bt, a1, a2)
        else:
            var vv: SV = e2[2]
            if vv.alive:
                do_split(bt, vv, int(e2[4]))
        if why != "":
            return {"ok": false, "why": why}
    if guard >= limit:
        return {"ok": false, "why": "guard"}
    for v4 in verts:
        var vs: SV = v4
        if not vs.alive:
            continue
        if vs.spike:
            return {"ok": false, "why": "spike_left"}
        var pp: Vector3 = nd(vs.pos(tcap), tcap)
        vs.piece.L.append(pp)
        vs.prev.piece.R.append(pp)
    var tops: Array = []
    var seen: Dictionary = {}
    for v5 in verts:
        var vt: SV = v5
        if (not vt.alive) or seen.has(vt):
            continue
        var lp: Array = []
        var u2: SV = vt
        var c2: int = 0
        while c2 < 10000:
            seen[u2] = true
            lp.append(u2.pos(tcap))
            u2 = u2.next
            c2 += 1
            if u2 == vt:
                break
        tops.append(dedupe(lp, 0.0001))
    var tris := PackedVector3Array()
    var sum_area: float = 0.0
    var hd: float = 0.0
    for ei in range(n):
        var p3a: Array = assemble(ei)
        if p3a.size() < 3:
            continue
        var pts := PackedVector2Array()
        for q3 in p3a:
            var qv: Vector3 = q3
            pts.append(Vector2(qv.x, qv.z))
        var ar: float = absf(poly_area(pts))
        if ar < 0.000001:
            continue
        var idx: PackedInt32Array = Geometry2D.triangulate_polygon(pts)
        if idx.is_empty():
            return {"ok": false, "why": "tri_face"}
        sum_area += ar
        var base: Vector2 = ep0[ei]
        var nrm: Vector2 = norms[ei]
        for k2 in range(0, idx.size(), 3):
            for j2 in range(3):
                var qq: Vector3 = p3a[idx[k2 + j2]]
                var ht: float = clampf(slope * qq.y, 0.0, cap)
                var hp: float = clampf(slope * (Vector2(qq.x, qq.z) - base).dot(nrm), 0.0, cap)
                hd = maxf(hd, absf(ht - hp))
                tris.append(Vector3(qq.x, ht, qq.z))
    for tp in tops:
        var tpp: PackedVector2Array = tp
        if tpp.size() < 3:
            continue
        var ar2: float = absf(poly_area(tpp))
        if ar2 < 0.000001:
            continue
        var idx2: PackedInt32Array = Geometry2D.triangulate_polygon(tpp)
        if idx2.is_empty():
            return {"ok": false, "why": "tri_top"}
        sum_area += ar2
        for k3 in range(idx2.size()):
            var p4: Vector2 = tpp[idx2[k3]]
            tris.append(Vector3(p4.x, cap, p4.y))
    if absf(sum_area - area0) > 0.04 * area0 + 0.05:
        return {"ok": false, "why": "area %.1f vs %.1f" % [sum_area, area0]}
    return {"ok": true, "poly": poly, "tris": tris, "cov": sum_area / maxf(area0, 0.0001), "hd": hd}
