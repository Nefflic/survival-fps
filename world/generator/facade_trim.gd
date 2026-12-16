extends RefCounted

var dec


func _init(decor) -> void:
    dec = decor


func corner_box(e: Vector3, na: Vector3, nb: Vector3, size: float, y0: float, hgt: float, from_off: float) -> Transform3D:
    var bx: Vector3 = na * size
    var bz: Vector3 = nb * size
    if bx.dot(Vector3.UP.cross(bz)) < 0.0:
        var tmp: Vector3 = bx
        bx = bz
        bz = tmp
    var c: Vector3 = e + (na + nb) * (size * 0.5 + from_off) + Vector3.UP * (y0 + hgt * 0.5)
    return Transform3D(Basis(bx, Vector3.UP * hgt, bz), c)


func add_corner_posts() -> void:
    var cnt: int = dec.face_rec.size()
    var sc: float = dec.LAYER + 0.02
    var sk: float = dec.LAYER + dec.CORNICE_OUT
    var sp: float = dec.LAYER + dec.PLINTH_OUT - 0.02
    for i in range(cnt):
        var a: Dictionary = dec.face_rec[i]
        var na: Vector3 = a["n"]
        var ta := Vector3(na.z, 0.0, -na.x)
        var wa: float = float(a["w"])
        for j in range(i + 1, cnt):
            var b: Dictionary = dec.face_rec[j]
            var nb: Vector3 = b["n"]
            if absf(na.dot(nb)) > 0.2:
                continue
            var tb := Vector3(nb.z, 0.0, -nb.x)
            var wb: float = float(b["w"])
            for sa in [-1.0, 1.0]:
                var da: Vector3 = ta * float(sa)
                var ea: Vector3 = (a["o"] as Vector3) + da * (wa * 0.5)
                for sb in [-1.0, 1.0]:
                    var db: Vector3 = tb * float(sb)
                    var eb: Vector3 = (b["o"] as Vector3) + db * (wb * 0.5)
                    if Vector2(ea.x - eb.x, ea.z - eb.z).length() > 0.2:
                        continue
                    if absf(ea.y - eb.y) > 0.5:
                        continue
                    if da.dot(nb) < 0.5 or db.dot(na) < 0.5:
                        continue
                    if absf(float(a["h"]) - float(b["h"])) > 0.05:
                        continue
                    var h: float = minf(float(a["h"]), float(b["h"]))
                    var e: Vector3 = (ea + eb) * 0.5
                    var base_c: Color = a["c"]
                    if not OS.has_environment("NOPOST"):
                        dec.box_xf.append(corner_box(e, na, nb, sc - 0.02, 0.0, h, 0.0))
                        dec.box_col.append(base_c)
                    dec.box_xf.append(corner_box(e, na, nb, sk - 0.02, h - dec.CORNICE_H + 0.05, dec.CORNICE_H, 0.0))
                    dec.box_col.append(base_c.lightened(0.18))
                    dec.box_xf.append(corner_box(e, na, nb, sp, 0.0, dec.PLINTH_H, 0.0))
                    dec.box_col.append(base_c.darkened(0.35))
                    var c_post: Vector3 = e + (na + nb) * (sc * 0.5 - 0.02) + Vector3.UP * (h * 0.5)
                    dec.col_xf.append(Transform3D(Basis(ta, Vector3.UP, na), c_post))
                    dec.col_size.append(Vector3(sc, h, sc))


func bridge_box(mid: Vector3, u_in: Vector3, nm: Vector3, blen: float, y0: float, hgt: float, depth: float, color: Color) -> void:
    var u: Vector3 = u_in
    var z: Vector3 = u.cross(Vector3.UP)
    if z.dot(nm) < 0.0:
        u = -u
        z = -z
    var c: Vector3 = mid + Vector3.UP * (y0 + hgt * 0.5) + z * (depth * 0.5 - 0.02)
    dec.box_xf.append(Transform3D(Basis(u * blen, Vector3.UP * hgt, z * depth), c))
    dec.box_col.append(color)


func add_joint_bridges() -> void:
    var cnt: int = dec.face_rec.size()
    var made: int = 0
    for i in range(cnt):
        var a: Dictionary = dec.face_rec[i]
        var na: Vector3 = a["n"]
        var ta := Vector3(na.z, 0.0, -na.x)
        var wa: float = float(a["w"])
        for j in range(i + 1, cnt):
            var b: Dictionary = dec.face_rec[j]
            var nb: Vector3 = b["n"]
            var dotn: float = na.dot(nb)
            if dotn < 0.5:
                continue
            if absf(float(a["h"]) - float(b["h"])) > 0.05:
                continue
            var tb := Vector3(nb.z, 0.0, -nb.x)
            var wb: float = float(b["w"])
            for sa in [-1.0, 1.0]:
                var da: Vector3 = ta * float(sa)
                var ea: Vector3 = (a["o"] as Vector3) + da * (wa * 0.5)
                for sb in [-1.0, 1.0]:
                    var db: Vector3 = tb * float(sb)
                    var eb: Vector3 = (b["o"] as Vector3) + db * (wb * 0.5)
                    var d := Vector3(eb.x - ea.x, 0.0, eb.z - ea.z)
                    var gap: float = d.length()
                    if gap > 0.5:
                        continue
                    var kink: bool = gap < 0.004
                    if kink and dotn > 0.99995:
                        continue
                    if (not kink) and (d.dot(da) < -0.12 or (-d).dot(db) < -0.12):
                        continue
                    var nm: Vector3 = (na + nb).normalized()
                    var u: Vector3 = Vector3(nm.z, 0.0, -nm.x)
                    if not kink:
                        u = d / gap
                    var half_tan: float = tan(acos(clampf(dotn, -1.0, 1.0)) * 0.5)
                    var dw: float = dec.LAYER
                    var dc: float = dec.LAYER + dec.CORNICE_OUT
                    var dp: float = dec.LAYER + dec.PLINTH_OUT
                    var lw: float = gap + 0.04
                    var lc: float = gap + 0.04
                    var lp: float = gap + 0.04
                    if kink:
                        lw = 2.0 * dw * half_tan + 0.06
                        lc = 2.0 * dc * half_tan + 0.06
                        lp = 2.0 * dp * half_tan + 0.06
                    var h: float = minf(float(a["h"]), float(b["h"]))
                    var mid: Vector3 = (ea + eb) * 0.5
                    var base_c: Color = a["c"]
                    dec.set_tag("trim/bridge_wall")
                    bridge_box(mid, u, nm, lw, 0.0, h, dw, base_c)
                    dec.set_tag("trim/bridge_cornice")
                    bridge_box(mid, u, nm, lc, h - dec.CORNICE_H + 0.05, dec.CORNICE_H, dc, base_c.lightened(0.18))
                    dec.set_tag("trim/bridge_plinth")
                    bridge_box(mid, u, nm, lp, 0.0, dec.PLINTH_H, dp, base_c.darkened(0.35))
                    made += 1
    print("DECOR мостов=", made)


func face_trim(origin: Vector3, n: Vector3, top: Vector3, t: Vector3, width: float, height: float, building_id: int, has_door: bool, dx0: float, dx1: float, dark: Color, trim_c: Color) -> void:
    if has_door:
        var lw: float = dx0 - (-width * 0.5)
        var rw: float = width * 0.5 - dx1
        if lw > 0.02:
            dec.set_tag("trim/plinth")
            dec.add_box(top, n, (-width * 0.5 + dx0) * 0.5, dec.PLINTH_H * 0.5, Vector3(lw, dec.PLINTH_H, dec.PLINTH_OUT), dark)
        if rw > 0.02:
            dec.set_tag("trim/plinth")
            dec.add_box(top, n, (dx1 + width * 0.5) * 0.5, dec.PLINTH_H * 0.5, Vector3(rw, dec.PLINTH_H, dec.PLINTH_OUT), dark)
    else:
        dec.set_tag("trim/plinth")
        dec.add_box(top, n, 0.0, dec.PLINTH_H * 0.5, Vector3(width, dec.PLINTH_H, dec.PLINTH_OUT), dark)
    dec.set_tag("trim/cornice")
    dec.add_box(origin, n, 0.0, height - dec.CORNICE_H * 0.5 + 0.05, Vector3(width + 0.04, dec.CORNICE_H, dec.LAYER + dec.CORNICE_OUT), trim_c)
    if building_id < 0:
        var wdepth: float = dec.LAYER + dec.CORNICE_OUT
        var wbas := Basis(t * (width + 0.04), Vector3.UP * dec.WEDGE_RISE, n * wdepth)
        dec.wedge_xf.append(Transform3D(wbas, origin + Vector3.UP * (height + 0.05) - n * 0.02))
        dec.wedge_col.append(dec.ROOF_TINT)
