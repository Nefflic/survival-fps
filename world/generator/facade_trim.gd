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


func orient_box(c: Vector3, ex: Vector3, ez: Vector3, hgt: float) -> Transform3D:
    var bx: Vector3 = ex
    var bz: Vector3 = ez
    if bx.dot(Vector3.UP.cross(bz)) < 0.0:
        var tmp: Vector3 = bx
        bx = bz
        bz = tmp
    return Transform3D(Basis(bx, Vector3.UP * hgt, bz), c)


func corner_box2(e: Vector3, na: Vector3, nb: Vector3, sza: float, szb: float, y0: float, hgt: float) -> Transform3D:
    var c: Vector3 = e + na * (sza * 0.5) + nb * (szb * 0.5) + Vector3.UP * (y0 + hgt * 0.5)
    return orient_box(c, na * sza, nb * szb, hgt)


func add_post(e: Vector3, na: Vector3, nb: Vector3, da: Vector3, db: Vector3, ida: int, idb: int, h: float, col: Color) -> void:
    var sa: float = dec.LAYER + dec.slab_eps(ida)
    var sb: float = dec.LAYER + dec.slab_eps(idb)
    var d: float = na.dot(nb)
    if absf(d) < 0.02:
        dec.box_xf.append(corner_box2(e, na, nb, sa, sb, 0.0, h))
        dec.box_col.append(col)
        return
    var den: float = 1.0 - d * d
    var al: float = (sa - d * sb) / den
    var be: float = (sb - d * sa) / den
    var la: float = be * nb.dot(da)
    var lb: float = al * na.dot(db)
    dec.box_xf.append(orient_box(e + na * (sa * 0.5) + da * (la * 0.5) + Vector3.UP * (h * 0.5), da * la, na * sa, h))
    dec.box_col.append(col)
    dec.box_xf.append(orient_box(e + nb * (sb * 0.5) + db * (lb * 0.5) + Vector3.UP * (h * 0.5), db * lb, nb * sb, h))
    dec.box_col.append(col)


func add_quoins(e: Vector3, na: Vector3, nb: Vector3, da: Vector3, db: Vector3, ida: int, idb: int, h: float, base_a: Color, base_b: Color) -> void:
    var kk: String = "%d_%d_%d_%d_%d_%d" % [roundi(e.x * 10.0), roundi(e.z * 10.0), roundi(na.x * 10.0), roundi(na.z * 10.0), roundi(nb.x * 10.0), roundi(nb.z * 10.0)]
    var kr: String = "%d_%d_%d_%d_%d_%d" % [roundi(e.x * 10.0), roundi(e.z * 10.0), roundi(nb.x * 10.0), roundi(nb.z * 10.0), roundi(na.x * 10.0), roundi(na.z * 10.0)]
    if dec.quoin_done.has(kk) or dec.quoin_done.has(kr):
        return
    dec.quoin_done[kk] = true
    var pr: float = 0.05
    var sa: float = dec.LAYER + dec.slab_eps(ida)
    var sb: float = dec.LAYER + dec.slab_eps(idb)
    var d: float = na.dot(nb)
    var den: float = 1.0 - d * d
    if den < 0.05:
        return
    var spa: float = sa + pr
    var spb: float = sb + pr
    var al: float = (spa - d * spb) / den
    var be: float = (spb - d * spa) / den
    var la: float = be * nb.dot(da) - 0.004
    var lb: float = al * na.dot(db) - 0.004
    var top: float = h - dec.CORNICE_H - 0.03
    var bounds: Array = []
    var belt_ys: Array = []
    var cur: float = dec.PLINTH_H + 0.04
    for bi in range(dec.floors_of(h) - 1):
        var yb: float = dec.PLINTH_H + dec.GROUND_H + dec.UPPER_H * float(bi)
        belt_ys.append(yb)
        if yb - 0.11 > cur:
            bounds.append([cur, minf(yb - 0.11, top)])
        cur = yb + 0.11
    if top > cur:
        bounds.append([cur, top])
    var ta := Vector3(na.z, 0.0, -na.x)
    var tb := Vector3(nb.z, 0.0, -nb.x)
    var hv: int = int(absf(e.x * 7.3 + e.z * 13.1) * 10.0)
    var ch: Dictionary = dec.quoin_chunk(e)
    var bxa: Array[Transform3D] = ch["bx"]
    var bca: Array[Color] = ch["bc"]
    var qxa: Array[Transform3D] = ch["qx"]
    var qca: Array[Color] = ch["qc"]
    var txa: Array[Transform3D] = ch["tx"]
    var tca: Array[Color] = ch["tc"]
    var up := Vector3.UP
    var k: int = 0
    for sg in bounds:
        var s0: float = float(sg[0])
        var s1: float = float(sg[1])
        if s1 - s0 < 0.25:
            continue
        var cnt: int = maxi(1, roundi((s1 - s0) / 0.38))
        var hc: float = (s1 - s0) / float(cnt)
        for j in range(cnt):
            var yc: float = e.y + s0 + hc * (float(j) + 0.5)
            var len_a: float = 0.66 if k % 2 == 0 else 0.36
            var len_b: float = 0.36 if k % 2 == 0 else 0.66
            var vr: float = float((hv + k * 7) % 10) / 10.0
            var col_a: Color = base_a.lightened(0.20 + 0.08 * vr)
            var col_b: Color = base_b.lightened(0.20 + 0.08 * vr)
            var bh: float = hc - 0.04
            bxa.append(orient_box(e + da * (la - len_a * 0.5) + na * (spa * 0.5 - 0.01) + up * yc, ta * len_a, na * (spa + 0.02), bh))
            bca.append(col_a)
            bxa.append(orient_box(e + db * (lb - len_b * 0.5) + nb * (spb * 0.5 - 0.01) + up * yc, tb * len_b, nb * (spb + 0.02), bh - 0.006))
            bca.append(col_b)
            qxa.append(Transform3D(Basis(ta * len_a, up * bh, na), e + da * (la - len_a * 0.5) + na * (spa + 0.002) + up * yc))
            qca.append(col_a)
            qxa.append(Transform3D(Basis(tb * len_b, up * bh, nb), e + db * (lb - len_b * 0.5) + nb * (spb + 0.002) + up * yc))
            qca.append(col_b)
            k += 1
    var pb: float = 0.08
    var spa_b: float = sa + pb
    var spb_b: float = sb + pb
    var la_b: float = (spb_b - d * spa_b) / den * nb.dot(da) - 0.012
    var lb_b: float = (spa_b - d * spb_b) / den * na.dot(db) - 0.012
    var arm: float = 0.5
    var arm_h: float = 0.134
    for yb2 in belt_ys:
        var yc2: float = e.y + float(yb2)
        txa.append(orient_box(e + da * (la_b - arm * 0.5) + na * ((spa_b - 0.003) * 0.5 - 0.01) + up * yc2, ta * arm, na * (spa_b - 0.003 + 0.02), arm_h))
        tca.append(base_a.lightened(0.18))
        txa.append(orient_box(e + db * (lb_b - arm * 0.5) + nb * ((spb_b - 0.003) * 0.5 - 0.01) + up * yc2, tb * arm, nb * (spb_b - 0.003 + 0.02), arm_h))
        tca.append(base_b.lightened(0.18))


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
                    var hdiff: bool = false
                    var h: float = maxf(float(a["h"]), float(b["h"]))
                    var e: Vector3 = (ea + eb) * 0.5
                    var base_c: Color = a["c"]
                    if not hdiff:
                        if not OS.has_environment("NOPOST"):
                            dec.set_tag("trim/corner")
                            add_post(e, na, nb, da, db, int(a["id"]), int(b["id"]), h, base_c)
                            add_quoins(e, na, nb, da, db, int(a["id"]), int(b["id"]), h, base_c, b["c"] as Color)
                        dec.set_tag("trim/corner_cornice")
                        dec.box_xf.append(corner_box(e, na, nb, sk - 0.02, h - dec.CORNICE_H + 0.05, dec.CORNICE_H, 0.0))
                        dec.box_col.append(base_c.lightened(0.18))
                    dec.set_tag("trim/corner_plinth")
                    dec.box_xf.append(corner_box(e, na, nb, sp, 0.0, dec.PLINTH_H, 0.0))
                    dec.box_col.append(base_c.darkened(0.35))
                    if not hdiff:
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
            var hd: bool = absf(float(a["h"]) - float(b["h"])) > 0.05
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
                    if not hd:
                        dec.set_tag("trim/bridge_wall")
                        bridge_box(mid, u, nm, lw, 0.0, h, dw, base_c)
                        dec.set_tag("trim/bridge_cornice")
                        bridge_box(mid, u, nm, lc, h - dec.CORNICE_H + 0.05, dec.CORNICE_H, dc, base_c.lightened(0.18))
                    dec.set_tag("trim/bridge_plinth")
                    bridge_box(mid, u, nm, lp, 0.0, dec.PLINTH_H, dp, base_c.darkened(0.35))
                    made += 1
    print("DECOR мостов=", made)


func face_trim(origin: Vector3, n: Vector3, top: Vector3, t: Vector3, width: float, height: float, building_id: int, has_door: bool, dx0: float, dx1: float, dark: Color, trim_c: Color, notrim: bool = false) -> void:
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
    if notrim:
        return
    var fl: int = dec.floors_of(height)
    if fl > 1 and height >= dec.PLINTH_H + dec.CORNICE_H + 1.5:
        var fk: float = 1.0
        var yb: float = dec.PLINTH_H + dec.GROUND_H * fk
        for k in range(fl - 1):
            dec.set_tag("trim/belt")
            dec.add_box(origin, n, 0.0, yb, Vector3(width + 0.16, 0.14, dec.LAYER + 0.1), trim_c)
            yb += dec.UPPER_H * fk
    dec.set_tag("trim/cornice")
    dec.add_box(origin, n, 0.0, height - dec.CORNICE_H * 0.5 + 0.05, Vector3(width + 0.04, dec.CORNICE_H, dec.LAYER + dec.CORNICE_OUT), trim_c)
    if building_id < 0:
        var wdepth: float = dec.LAYER + dec.CORNICE_OUT
        var wbas := Basis(t * (width + 0.04), Vector3.UP * dec.WEDGE_RISE, n * wdepth)
        dec.wedge_xf.append(Transform3D(wbas, origin + Vector3.UP * (height + 0.05) - n * 0.02))
        dec.wedge_col.append(dec.ROOF_TINT)
