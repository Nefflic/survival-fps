extends RefCounted

const MODULE_WIDTH: float = 3.0
const FLOOR_HEIGHT: float = 3.0
const PLINTH_H: float = 0.8
const PLINTH_OUT: float = 0.12
const CORNICE_H: float = 0.35
const CORNICE_OUT: float = 0.3
const WIN_W: float = 1.1
const WIN_H: float = 1.5
const DOOR_W: float = 1.4
const DOOR_H: float = 2.4
const STEP_OUT: float = 0.4
const MIN_FACE: float = 1.4
const EXTRA_DOOR_CHANCE: float = 0.2
const SHUTTER_CHANCE: float = 0.08
const SHUTTERS := [Color(0.20, 0.34, 0.24), Color(0.32, 0.21, 0.13), Color(0.24, 0.32, 0.40)]

const LAYER: float = 0.3
const RING: float = 0.25
const RECESS_MIN: float = 0.1
const RECESS_MAX: float = 0.3
const GROUND_H: float = 2.9
const UPPER_H: float = 2.5
const ARCH_DOOR_CHANCE: float = 0.88
const ARCH_W: float = 1.4
const ARCH_H: float = 2.6
const FRAME_PAD: float = 0.22
const COL_STEP: float = 6.0
const MISS_CHANCE: float = 0.12
const WEDGE_RISE: float = 0.45
const ROOF_TINT := Color(0.62, 0.28, 0.18)
const BRICKS := [Color(0.52, 0.27, 0.20), Color(0.58, 0.32, 0.22), Color(0.46, 0.25, 0.20)]
const FacadeTrim = preload("res://world/generator/facade_trim.gd")
const FacadeDoor = preload("res://world/generator/facade_door.gd")
const FacadeWindows = preload("res://world/generator/facade_windows.gd")
const SRC_BY_NAME := {
    "Facade_wall_slab": "facade_decor.gd:build_slab",
    "Facade_trim_plinth": "facade_trim.gd:face_trim",
    "Facade_trim_cornice": "facade_trim.gd:face_trim",
    "Facade_trim_corner": "facade_trim.gd:add_corner_posts",
    "Facade_trim_bridge_wall": "facade_trim.gd:add_joint_bridges",
    "Facade_trim_bridge_cornice": "facade_trim.gd:add_joint_bridges",
    "Facade_trim_bridge_plinth": "facade_trim.gd:add_joint_bridges",
    "Facade_window_frame": "facade_windows.gd:build",
    "Facade_door_ring": "facade_door.gd:build",
    "Facade_door_jamb": "facade_door.gd:build",
    "Facade_door_threshold": "facade_door.gd:build",
    "Facade_door_arch_bricks": "facade_door.gd:build",
    "Facade_Quad": "facade_decor.gd:add_quad (двери, окна, ставни)",
    "Facade_Wedge": "facade_trim.gd:face_trim",
    "Facade_ArchBlock": "facade_door.gd:build",
    "Facade_Arch": "facade_door.gd:build",
}
var box_xf: Array[Transform3D] = []
var box_col: Array[Color] = []
var tag_marks: Array = []


func set_tag(tag: String) -> void:
    if tag_marks.is_empty() or String(tag_marks[tag_marks.size() - 1][1]) != tag:
        tag_marks.append([box_xf.size(), tag])


var quad_xf: Array[Transform3D] = []
var quad_col: Array[Color] = []
var quad_root: Array[String] = []
var glass_xf: Array[Transform3D] = []
var glass_col: Array[Color] = []
var curtain_xf: Array = [[], [], []]
var curtain_col: Array = [[], [], []]
const CURTAIN_COLS := [Color(0.93, 0.90, 0.82), Color(0.80, 0.86, 0.92), Color(0.92, 0.80, 0.80), Color(0.88, 0.92, 0.84)]
static var curtain_tex: Array = []
var door_of: Dictionary = {}
var arch_xf: Array[Transform3D] = []
var arch_col: Array[Color] = []
var frame_xf: Array[Transform3D] = []
var frame_col: Array[Color] = []
var block_xf: Array[Transform3D] = []
var block_col: Array[Color] = []
var col_xf: Array[Transform3D] = []
var col_size: Array[Vector3] = []
var face_rec: Array = []
var pending_faces: Array = []
var wedge_xf: Array[Transform3D] = []
var wedge_col: Array[Color] = []


func add_box(origin: Vector3, n: Vector3, along: float, yc: float, size: Vector3, color: Color) -> void:
    var t := Vector3(n.z, 0.0, -n.x)
    var basis := Basis(t * size.x, Vector3.UP * size.y, n * size.z)
    box_xf.append(Transform3D(basis, origin + t * along + Vector3.UP * yc + n * (size.z * 0.5 - 0.02)))
    box_col.append(color)


func add_quad(origin: Vector3, n: Vector3, along: float, yc: float, w: float, h: float, out: float, color: Color) -> void:
    var t := Vector3(n.z, 0.0, -n.x)
    var basis := Basis(t * w, Vector3.UP * h, n)
    quad_xf.append(Transform3D(basis, origin + t * along + Vector3.UP * yc + n * out))
    quad_col.append(color)
    quad_root.append(String(tag_marks[tag_marks.size() - 1][1]).get_slice("/", 0) if not tag_marks.is_empty() else "")


var dbg_on: bool = true
var dbg_faces: Array = []
var dbg_printed: int = 0


func dbg_check(origin: Vector3, n: Vector3, width: float, height: float) -> void:
    if not dbg_on:
        return
    var st: Array = get_stack()
    var who: String = "?"
    if st.size() > 2:
        who = "%s:%d" % [st[2]["function"], st[2]["line"]]
    var t := Vector3(n.z, 0.0, -n.x)
    for e in dbg_faces:
        var d: Vector3 = origin - e["o"]
        var dn: float = n.dot(e["n"])
        if absf(dn) < 0.99:
            continue
        var plane: float = absf(d.dot(n))
        var lat: float = absf(d.dot(t))
        if plane < 0.3 and lat < (width + float(e["w"])) * 0.5 - 0.1 and dbg_printed < 60:
            dbg_printed += 1
            var kind_s: String = "встречные" if dn < 0.0 else "одинаковые"
            print("ДУБЛЬ[%s] клетка~(%d,%d) n=(%d,%d) %s <-> %s" % [kind_s, roundi(origin.x / 12.0) + 4, -roundi(origin.z / 12.0), roundi(n.x), roundi(n.z), who, e["who"]])
    dbg_faces.append({"o": origin, "n": n, "w": width, "h": height, "who": who})


static func p3(p: Vector2, z: float) -> Vector3:
    return Vector3(p.x, p.y, z)


static func tri(verts: PackedVector3Array, norms: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, want: Vector3) -> void:
    var fn: Vector3 = (b - a).cross(c - a)
    verts.append(a)
    if fn.dot(want) > 0.0:
        verts.append(c)
        verts.append(b)
    else:
        verts.append(b)
        verts.append(c)
    norms.append(want)
    norms.append(want)
    norms.append(want)


static func mesh_from(verts: PackedVector3Array, norms: PackedVector3Array) -> ArrayMesh:
    var arrays: Array = []
    arrays.resize(Mesh.ARRAY_MAX)
    arrays[Mesh.ARRAY_VERTEX] = verts
    arrays[Mesh.ARRAY_NORMAL] = norms
    var m := ArrayMesh.new()
    m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
    return m


static func make_arch(w: float, h: float) -> ArrayMesh:
    var r: float = w * 0.5
    var cy: float = h - r
    var pts := PackedVector2Array()
    pts.append(Vector2(-r, 0.0))
    pts.append(Vector2(r, 0.0))
    for i in range(13):
        var ang: float = float(i) / 12.0 * PI
        pts.append(Vector2(r * cos(ang), cy + r * sin(ang)))
    var tris: PackedInt32Array = Geometry2D.triangulate_polygon(pts)
    var verts := PackedVector3Array()
    var norms := PackedVector3Array()
    for k in range(0, tris.size(), 3):
        tri(verts, norms, p3(pts[tris[k]], 0.0), p3(pts[tris[k + 1]], 0.0), p3(pts[tris[k + 2]], 0.0), Vector3(0.0, 0.0, 1.0))
    return mesh_from(verts, norms)


static func make_arch_block(big_r: float, r: float, ysp: float, depth: float) -> ArrayMesh:
    var arcp: Array = []
    for i in range(13):
        var ang: float = PI - float(i) / 12.0 * PI
        arcp.append(Vector2(r * cos(ang), ysp + r * sin(ang)))
    var pts := PackedVector2Array()
    pts.append(Vector2(-big_r, ysp))
    for q in arcp:
        pts.append(q)
    pts.append(Vector2(big_r, ysp))
    pts.append(Vector2(big_r, ysp + big_r))
    pts.append(Vector2(-big_r, ysp + big_r))
    var tris: PackedInt32Array = Geometry2D.triangulate_polygon(pts)
    var verts := PackedVector3Array()
    var norms := PackedVector3Array()
    for k in range(0, tris.size(), 3):
        tri(verts, norms, p3(pts[tris[k]], depth), p3(pts[tris[k + 1]], depth), p3(pts[tris[k + 2]], depth), Vector3(0.0, 0.0, 1.0))
    for j in range(12):
        var pa: Vector2 = arcp[j]
        var pb: Vector2 = arcp[j + 1]
        var mid: Vector2 = (pa + pb) * 0.5
        var want := Vector3(-mid.x, -(mid.y - ysp), 0.0).normalized()
        tri(verts, norms, p3(pa, 0.0), p3(pb, 0.0), p3(pb, depth), want)
        tri(verts, norms, p3(pa, 0.0), p3(pb, depth), p3(pa, depth), want)
    return mesh_from(verts, norms)


func floors_of(height: float) -> int:
    return clampi(roundi((height - 4.05) / UPPER_H) + 1, 1, 4)


func build_slab(origin: Vector3, n: Vector3, width: float, height: float, cuts: Array, color: Color) -> void:
    var xs: Array = [-width * 0.5, width * 0.5]
    for c in cuts:
        xs.append(clampf(float(c[0]), -width * 0.5, width * 0.5))
        xs.append(clampf(float(c[1]), -width * 0.5, width * 0.5))
    xs.sort()
    var groups: Array = []
    for i in range(xs.size() - 1):
        var xa: float = xs[i]
        var xb: float = xs[i + 1]
        if xb - xa < 0.02:
            continue
        var xm: float = (xa + xb) * 0.5
        var ivs: Array = []
        for c in cuts:
            if float(c[0]) <= xm and xm <= float(c[1]):
                ivs.append([float(c[2]), float(c[3])])
        ivs.sort_custom(func(p, q): return p[0] < q[0])
        var solid: Array = []
        var y: float = 0.0
        for iv in ivs:
            if float(iv[0]) > y + 0.02:
                solid.append([y, float(iv[0])])
            y = maxf(y, float(iv[1]))
        if height > y + 0.02:
            solid.append([y, height])
        var sig: String = str(solid)
        var last: int = groups.size() - 1
        if last >= 0 and String(groups[last]["sig"]) == sig and absf(float(groups[last]["xb"]) - xa) < 0.03:
            groups[last]["xb"] = xb
        else:
            groups.append({"xa": xa, "xb": xb, "sig": sig, "solid": solid})
    for grp in groups:
        var gxa: float = grp["xa"]
        var gxb: float = grp["xb"]
        for sv in grp["solid"]:
            var y0: float = sv[0]
            var y1: float = sv[1]
            set_tag("wall/slab")
            add_box(origin, n, (gxa + gxb) * 0.5, (y0 + y1) * 0.5, Vector3(gxb - gxa, y1 - y0, LAYER + 0.02), color)


func add_face(origin: Vector3, n: Vector3, width: float, height: float, building_id: int, base: Color) -> void:
    pending_faces.append({"o": origin, "n": n, "w": width, "h": height, "id": building_id, "c": base})


func build_face(origin: Vector3, n: Vector3, width: float, height: float, building_id: int, base: Color) -> void:
    dbg_check(origin, n, width, height)
    if width < MIN_FACE or height < PLINTH_H + CORNICE_H + 1.5:
        return
    face_rec.append({"o": origin, "n": n, "w": width, "h": height, "c": base})
    var rng := RandomNumberGenerator.new()
    rng.seed = hash([roundi(origin.x * 4.0), roundi(origin.z * 4.0), roundi(n.x), roundi(n.z)])
    var trim: Color = base.lightened(0.18)
    var dark: Color = base.darkened(0.35)
    var frame: Color = base.lightened(0.38)
    var shutter: Color = SHUTTERS[maxi(building_id, 0) % SHUTTERS.size()]
    var wood := Color(0.26, 0.17, 0.10)
    var top: Vector3 = origin + n * LAYER
    var top2: Vector3 = top + n * 0.02
    var t := Vector3(n.z, 0.0, -n.x)
    col_xf.append(Transform3D(Basis(t, Vector3.UP, n), origin + Vector3.UP * (height * 0.5) + n * ((LAYER - 0.2) * 0.5)))
    col_size.append(Vector3(width, height, LAYER + 0.2))
    var cuts: Array = []
    var wins: Array = []
    var has_door: bool = false
    var door_arch: bool = false
    var door_a: float = 0.0
    var door_d: float = 0.2
    var dx0: float = 0.0
    var dx1: float = 0.0

    if width >= 2.2:
        var floors: int = floors_of(height)
        var usable: float = height - PLINTH_H - CORNICE_H
        var fk: float = usable / (GROUND_H + UPPER_H * float(floors - 1))
        var ys: Array = []
        var hs: Array = []
        var y0: float = PLINTH_H
        for f in range(floors):
            var hh: float = (GROUND_H if f == 0 else UPPER_H) * fk
            ys.append(y0)
            hs.append(hh)
            y0 += hh
        var cols: int = clampi(roundi(width / COL_STEP), 1, 2)
        var cw: float = width / float(cols)
        var door_col: int = -1
        if building_id >= 0 and cw >= ARCH_W + 0.8:
            if not door_of.has(building_id) or rng.randf() < EXTRA_DOOR_CHANCE:
                door_col = rng.randi_range(0, cols - 1)
                door_of[building_id] = true
        for i in range(cols):
            var jit: float = rng.randf_range(-0.3, 0.3)
            var a: float = -width * 0.5 + cw * (float(i) + 0.5) + jit
            if i == door_col:
                has_door = true
                door_a = a
                door_arch = rng.randf() < ARCH_DOOR_CHANCE
                door_d = rng.randf_range(RECESS_MIN, RECESS_MAX)
                if door_arch:
                    var rr0: float = ARCH_W * 0.5
                    var ysp0: float = ARCH_H - rr0
                    cuts.append([a - rr0, a + rr0, 0.0, ysp0])
                    cuts.append([a - rr0 - RING, a + rr0 + RING, ysp0, ysp0 + rr0 + RING])
                    dx0 = a - rr0 - RING
                    dx1 = a + rr0 + RING
                else:
                    cuts.append([a - DOOR_W * 0.5, a + DOOR_W * 0.5, 0.0, DOOR_H])
                    dx0 = a - DOOR_W * 0.5 - 0.15
                    dx1 = a + DOOR_W * 0.5 + 0.15
            if cw < WIN_W + 0.6:
                continue
            for f in range(floors):
                if f == 0 and i == door_col:
                    continue
                if rng.randf() < MISS_CHANCE:
                    continue
                var fy: float = ys[f]
                var fh: float = hs[f]
                var ww: float = 1.0
                var wh: float = 1.4
                var yc: float = fy + fh * 0.5
                var sh_p: float = 0.25
                if f == 0:
                    ww = 0.6
                    wh = 0.7
                    yc = fy + fh * 0.62
                    sh_p = 0.0
                elif f == floors - 1:
                    sh_p = 0.85
                elif f == 1:
                    ww = 0.9
                    wh = 1.3
                    sh_p = 0.2
                wh = minf(wh, fh * 0.62)
                var has_sh: bool = rng.randf() < sh_p
                var tone: float = rng.randf_range(0.85, 1.25)
                var wd: float = rng.randf_range(RECESS_MIN, RECESS_MAX)
                cuts.append([a - ww * 0.5, a + ww * 0.5, yc - wh * 0.5, yc + wh * 0.5])
                wins.append([a, yc, ww, wh, wd, has_sh, tone])

    build_slab(origin, n, width + 0.04, height - 0.03, cuts, base)

    FacadeTrim.new(self).face_trim(origin, n, top, t, width, height, building_id, has_door, dx0, dx1, dark, trim)

    FacadeWindows.new(self).build(origin, n, top2, wins, frame, shutter)

    if has_door:
        FacadeDoor.new(self).build(origin, n, t, top2, base, wood, trim, dark, door_a, door_d, door_arch, rng)


static func make_wedge() -> ArrayMesh:
    var v := PackedVector3Array()
    var nn := PackedVector3Array()
    var a0 := Vector3(-0.5, 0.0, 0.0)
    var a1 := Vector3(0.5, 0.0, 0.0)
    var b0 := Vector3(-0.5, 1.0, 0.0)
    var b1 := Vector3(0.5, 1.0, 0.0)
    var c0 := Vector3(-0.5, 0.0, 1.0)
    var c1 := Vector3(0.5, 0.0, 1.0)
    tri(v, nn, b0, b1, c1, Vector3(0, 1, 1))
    tri(v, nn, b0, c1, c0, Vector3(0, 1, 1))
    tri(v, nn, a0, a1, b1, Vector3(0, 0, -1))
    tri(v, nn, a0, b1, b0, Vector3(0, 0, -1))
    tri(v, nn, a0, c0, c1, Vector3(0, -1, 0))
    tri(v, nn, a0, c1, a1, Vector3(0, -1, 0))
    tri(v, nn, a0, b0, c0, Vector3(-1, 0, 0))
    tri(v, nn, a1, c1, b1, Vector3(1, 0, 0))
    return mesh_from(v, nn)


func align_pair(a: Dictionary, b: Dictionary) -> void:
    var na: Vector3 = a["n"]
    var nb: Vector3 = b["n"]
    if na.dot(nb) < 0.9995:
        return
    var ta: Vector3 = a["t"]
    for ka in ["p0", "p1"]:
        var kb: String = "p0" if ka == "p1" else "p1"
        var delta: Vector3 = (b[kb] as Vector3) - (a[ka] as Vector3)
        var along: float = delta.dot(ta)
        var lat: float = delta.dot(na)
        if absf(along) > 0.35 or absf(lat) < 0.01 or absf(lat) > 0.35:
            continue
        if lat > 0.0:
            b["p0"] = (b["p0"] as Vector3) - na * lat
            b["p1"] = (b["p1"] as Vector3) - na * lat
        else:
            a["p0"] = (a["p0"] as Vector3) + na * lat
            a["p1"] = (a["p1"] as Vector3) + na * lat
        return


func snap_pair(a: Dictionary, b: Dictionary) -> int:
    var na: Vector3 = a["n"]
    var nb: Vector3 = b["n"]
    if na.dot(nb) < 0.97:
        return 0
    var ta: Vector3 = a["t"]
    var tb: Vector3 = b["t"]
    var cnt: int = 0
    for ka in ["p0", "p1"]:
        var kb: String = "p0" if ka == "p1" else "p1"
        var ea: Vector3 = a[ka]
        var eb: Vector3 = b[kb]
        var gap: float = Vector2(ea.x - eb.x, ea.z - eb.z).length()
        if gap > 0.3 or gap < 0.002:
            continue
        var den: float = ta.x * tb.z - ta.z * tb.x
        var jp: Vector3 = (ea + eb) * 0.5
        if absf(den) >= 0.01:
            var d: Vector3 = eb - ea
            var sv: float = (d.x * tb.z - d.z * tb.x) / den
            var cand: Vector3 = ea + ta * sv
            if Vector2(cand.x - ea.x, cand.z - ea.z).length() <= 0.4:
                jp = cand
        var ja: Vector3 = ea + ta * (jp - ea).dot(ta)
        var jb: Vector3 = eb + tb * (jp - eb).dot(tb)
        a[ka] = Vector3(ja.x, ea.y, ja.z)
        b[kb] = Vector3(jb.x, eb.y, jb.z)
        cnt += 1
    return cnt


func snap_corner(a: Dictionary, b: Dictionary) -> int:
    var na: Vector3 = a["n"]
    var nb: Vector3 = b["n"]
    if absf(na.dot(nb)) > 0.2:
        return 0
    var ta: Vector3 = a["t"]
    var tb: Vector3 = b["t"]
    var den: float = ta.dot(nb)
    if absf(den) < 0.5:
        return 0
    var cnt: int = 0
    for ka in ["p0", "p1"]:
        for kb in ["p0", "p1"]:
            var ea: Vector3 = a[ka]
            var eb: Vector3 = b[kb]
            var gap: float = Vector2(ea.x - eb.x, ea.z - eb.z).length()
            if gap > 0.4 or gap < 0.002:
                continue
            if absf(ea.y - eb.y) > 0.5:
                continue
            var sv: float = (eb - ea).dot(nb) / den
            var jp: Vector3 = ea + ta * sv
            if Vector2(jp.x - ea.x, jp.z - ea.z).length() > 0.4:
                continue
            var jb: Vector3 = eb + tb * (jp - eb).dot(tb)
            if Vector2(jb.x - jp.x, jb.z - jp.z).length() > 0.02:
                continue
            a[ka] = Vector3(jp.x, ea.y, jp.z)
            b[kb] = Vector3(jb.x, eb.y, jb.z)
            cnt += 1
    return cnt


func snap_pending() -> void:
    var groups: Dictionary = {}
    for f in pending_faces:
        var n: Vector3 = f["n"]
        var t := Vector3(n.z, 0.0, -n.x)
        var o: Vector3 = f["o"]
        var hw: float = float(f["w"]) * 0.5
        f["t"] = t
        f["p0"] = o - t * hw
        f["p1"] = o + t * hw
        var col: Color = f["c"]
        var key: String = "%d|%d|%s" % [int(f["id"]), roundi(float(f["h"]) * 20.0), col.to_html()]
        if not groups.has(key):
            groups[key] = []
        (groups[key] as Array).append(f)
    for pass_i in range(3):
        for gkey in groups.keys():
            var fl2: Array = groups[gkey]
            for i2 in range(fl2.size()):
                for j2 in range(i2 + 1, fl2.size()):
                    align_pair(fl2[i2], fl2[j2])
    var snaps: int = 0
    for key in groups.keys():
        var fl: Array = groups[key]
        for i in range(fl.size()):
            for j in range(i + 1, fl.size()):
                snaps += snap_pair(fl[i], fl[j])
                snaps += snap_corner(fl[i], fl[j])
    var total: int = pending_faces.size()
    for f in pending_faces:
        var q0: Vector3 = f["p0"]
        var q1: Vector3 = f["p1"]
        var tt: Vector3 = f["t"]
        var wnew: float = (q1 - q0).dot(tt)
        if wnew <= 0.05:
            wnew = float(f["w"])
        var mid: Vector3 = (q0 + q1) * 0.5
        var org: Vector3 = f["o"]
        var dbg_sh: float = (mid - org).dot(f["n"] as Vector3)
        if absf(dbg_sh) > 0.05:
            print("TDBG-SHIFT o=(%.2f,%.2f) n=(%d,%d) shift=%.2f" % [org.x, org.z, roundi((f["n"] as Vector3).x), roundi((f["n"] as Vector3).z), dbg_sh])
        build_face(Vector3(mid.x, org.y, mid.z), f["n"], wnew, f["h"], f["id"], f["c"])
    pending_faces.clear()
    print("DECOR snap=", snaps, " граней=", total)


func flush(parent: Node) -> void:
    snap_pending()
    var trim = FacadeTrim.new(self)
    set_tag("trim/corner")
    trim.add_corner_posts()
    if not OS.has_environment("NOBRIDGE"):
        trim.add_joint_bridges()
    var roots: Dictionary = {}
    for rn in ["window", "trim", "door", "wall"]:
        var rnode := Node3D.new()
        rnode.name = "Facade_" + String(rn).capitalize()
        parent.add_child(rnode)
        roots[rn] = rnode
    var win_root: Node3D = roots["window"]
    var cs_acc: float = 0.0
    for xf in box_xf:
        cs_acc += xf.origin.x * 1.3 + xf.origin.y * 2.1 + xf.origin.z * 3.7 + xf.basis.x.length() + xf.basis.y.length() * 1.7 + xf.basis.z.length() * 2.3
    for xf in quad_xf:
        cs_acc += xf.origin.x * 1.3 + xf.origin.y * 2.1 + xf.origin.z * 3.7 + xf.basis.x.length() + xf.basis.y.length() * 1.7
    for xf in col_xf:
        cs_acc += xf.origin.x * 0.7 + xf.origin.y * 1.9 + xf.origin.z * 2.9
    print("DECOR контроль boxes=%d quads=%d cols=%d сумма=%.3f" % [box_xf.size(), quad_xf.size(), col_xf.size(), cs_acc])
    if not box_xf.is_empty():
        var mesh := BoxMesh.new()
        mesh.size = Vector3.ONE
        var gx: Dictionary = {}
        var gc: Dictionary = {}
        var mi: int = 0
        for bi in range(box_xf.size()):
            while mi + 1 < tag_marks.size() and int(tag_marks[mi + 1][0]) <= bi:
                mi += 1
            var tg: String = "untagged"
            if not tag_marks.is_empty() and int(tag_marks[0][0]) <= bi:
                tg = String(tag_marks[mi][1])
            if not gx.has(tg):
                var ax: Array[Transform3D] = []
                var ac: Array[Color] = []
                gx[tg] = ax
                gc[tg] = ac
            gx[tg].append(box_xf[bi])
            gc[tg].append(box_col[bi])
        for tg2 in gx.keys():
            make_instance(roots.get(String(tg2).get_slice("/", 0), parent), mesh, gx[tg2], gc[tg2], "Facade_" + String(tg2).replace("/", "_"))
    if not quad_xf.is_empty():
        var qm := QuadMesh.new()
        qm.size = Vector2.ONE
        if quad_root.size() != quad_xf.size():
            make_instance(parent, qm, quad_xf, quad_col, "Facade_Quad")
        else:
            var qx: Dictionary = {}
            var qc: Dictionary = {}
            for qi in range(quad_xf.size()):
                var rk: String = quad_root[qi] if roots.has(quad_root[qi]) else ""
                if not qx.has(rk):
                    var ax2: Array[Transform3D] = []
                    var ac2: Array[Color] = []
                    qx[rk] = ax2
                    qc[rk] = ac2
                qx[rk].append(quad_xf[qi])
                qc[rk].append(quad_col[qi])
            for rk2 in qx.keys():
                print("DECOR quads корень=%s шт=%d" % [rk2, qx[rk2].size()])
                make_instance(roots.get(rk2, parent), qm, qx[rk2], qc[rk2], "Facade_Quad")
    for cvi in range(3):
        if not curtain_xf[cvi].is_empty():
            var cq := QuadMesh.new()
            cq.size = Vector2.ONE
            var cn := make_curtain_node(cq, curtain_xf[cvi], curtain_col[cvi], cvi)
            cn.name = "Facade_window_curtain_%d" % cvi
            cn.set_meta("src", "facade_decor.gd:add_curtain (окна)")
            win_root.add_child(cn)
    if not glass_xf.is_empty():
        var gq := QuadMesh.new()
        gq.size = Vector2.ONE
        var gn := make_glass_node(gq, glass_xf, glass_col)
        gn.name = "Facade_window_glass"
        gn.set_meta("src", "facade_decor.gd:add_glass (окна)")
        win_root.add_child(gn)
    if not wedge_xf.is_empty():
        make_instance(roots["trim"], make_wedge(), wedge_xf, wedge_col, "Facade_Wedge")
    if not block_xf.is_empty():
        make_instance(roots["door"], make_arch_block(ARCH_W * 0.5 + RING, ARCH_W * 0.5, ARCH_H - ARCH_W * 0.5, LAYER), block_xf, block_col, "Facade_ArchBlock")
    if not arch_xf.is_empty():
        make_instance(roots["door"], make_arch(ARCH_W, ARCH_H), arch_xf, arch_col, "Facade_Arch")
    if not col_xf.is_empty():
        var body := StaticBody3D.new()
        body.name = "FacadeCollision"
        for ci in range(col_xf.size()):
            var cs := CollisionShape3D.new()
            var bs := BoxShape3D.new()
            bs.size = col_size[ci]
            cs.shape = bs
            cs.transform = col_xf[ci]
            body.add_child(cs)
        parent.add_child(body)


func make_instance(parent: Node, mesh: Mesh, xforms: Array[Transform3D], cols: Array[Color], node_name: String = "") -> void:
    var mm := MultiMesh.new()
    mm.transform_format = MultiMesh.TRANSFORM_3D
    mm.use_colors = true
    mm.mesh = mesh
    mm.instance_count = xforms.size()
    for i in range(xforms.size()):
        mm.set_instance_transform(i, xforms[i])
        mm.set_instance_color(i, cols[i])
    var inst := MultiMeshInstance3D.new()
    inst.multimesh = mm
    var mat := StandardMaterial3D.new()
    mat.vertex_color_use_as_albedo = true
    inst.material_override = mat
    inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    if node_name != "":
        inst.name = node_name
        if SRC_BY_NAME.has(node_name):
            inst.set_meta("src", SRC_BY_NAME[node_name])
    parent.add_child(inst)


func add_curtain(v: int, origin: Vector3, n: Vector3, along: float, yc: float, w: float, h: float, out: float, color: Color) -> void:
    var t := Vector3(n.z, 0.0, -n.x)
    var basis := Basis(t * w, Vector3.UP * h, n)
    curtain_xf[v].append(Transform3D(basis, origin + t * along + Vector3.UP * yc + n * out))
    curtain_col[v].append(color)


func add_glass(origin: Vector3, n: Vector3, along: float, yc: float, w: float, h: float, out: float) -> void:
    var t := Vector3(n.z, 0.0, -n.x)
    var basis := Basis(t * w, Vector3.UP * h, n)
    glass_xf.append(Transform3D(basis, origin + t * along + Vector3.UP * yc + n * out))
    glass_col.append(Color(0.55, 0.70, 0.80, 0.22))


func build_mm_node(mesh: Mesh, xforms: Array, cols: Array, mat: Material) -> MultiMeshInstance3D:
    var mm := MultiMesh.new()
    mm.transform_format = MultiMesh.TRANSFORM_3D
    mm.use_colors = true
    mm.mesh = mesh
    mm.instance_count = xforms.size()
    for i in range(xforms.size()):
        mm.set_instance_transform(i, xforms[i])
        mm.set_instance_color(i, cols[i])
    var inst := MultiMeshInstance3D.new()
    inst.multimesh = mm
    inst.material_override = mat
    inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    return inst


func make_glass_node(mesh: Mesh, xforms: Array, cols: Array) -> MultiMeshInstance3D:
    var mat := StandardMaterial3D.new()
    mat.vertex_color_use_as_albedo = true
    mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    mat.roughness = 0.1
    mat.metallic_specular = 0.8
    return build_mm_node(mesh, xforms, cols, mat)


func make_curtain_node(mesh: Mesh, xforms: Array, cols: Array, v: int) -> MultiMeshInstance3D:
    if curtain_tex.is_empty():
        for vi in range(3):
            var img := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
            for x in range(64):
                var fold: float = 0.80 + 0.20 * sin(float(x) * TAU / 8.0)
                var on: bool = true
                if vi == 1:
                    on = x < 20 or x >= 44
                elif vi == 2:
                    on = x < 40
                for y in range(64):
                    img.set_pixel(x, y, Color(fold, fold, fold, 1.0 if on else 0.0))
            curtain_tex.append(ImageTexture.create_from_image(img))
    var mat := StandardMaterial3D.new()
    mat.vertex_color_use_as_albedo = true
    mat.albedo_texture = curtain_tex[v]
    mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
    mat.alpha_scissor_threshold = 0.5
    return build_mm_node(mesh, xforms, cols, mat)
