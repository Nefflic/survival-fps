extends RefCounted

var dec

const WOODS: Array = [
    Color(0.26, 0.17, 0.10), Color(0.42, 0.24, 0.13), Color(0.56, 0.38, 0.20), Color(0.38, 0.33, 0.28),
    Color(0.14, 0.09, 0.06), Color(0.22, 0.32, 0.27), Color(0.25, 0.32, 0.40), Color(0.45, 0.18, 0.14),
]


func _init(decor) -> void:
    dec = decor


func dull(c: Color, k: float) -> Color:
    var g: float = c.get_luminance()
    return c.lerp(Color(g, g, g), k).darkened(0.06)


func shade(c: Color, h: int, k: int) -> Color:
    var f: float = float((h * 7 + k * 13) % 9 - 4) * 0.012
    return dull(c.lightened(f) if f >= 0.0 else c.darkened(-f), 0.25)


func build(origin: Vector3, n: Vector3, t: Vector3, top2: Vector3, base: Color, wood: Color, trim_c: Color, dark: Color, door_a: float, door_d: float, door_arch: bool, rng: RandomNumberGenerator) -> void:
    var back_d: float = dec.LAYER - door_d
    var bas := Basis(t, Vector3.UP, n)
    var hs: int = int(absf(origin.x * 13.7 + origin.z * 7.9) * 10.0)
    var wc: Color = WOODS[hs % WOODS.size()]
    var jit: float = float((hs >> 3) % 5 - 2) * 0.025
    wc = wc.lightened(jit) if jit >= 0.0 else wc.darkened(-jit)
    if door_arch:
        var rr: float = dec.ARCH_W * 0.5
        var ysp: float = dec.ARCH_H - rr
        var brick: Color = dull(dec.BRICKS[rng.randi_range(0, dec.BRICKS.size() - 1)], 0.35)
        dec.block_xf.append(Transform3D(bas, origin + t * door_a))
        dec.block_col.append(base)
        dec.arch_xf.append(Transform3D(bas, origin + t * door_a + n * (back_d + 0.03)))
        dec.arch_col.append(wc)
        for bi in range(11):
            var th: float = PI * (float(bi) + 0.5) / 11.0
            var rad: Vector3 = t * cos(th) + Vector3.UP * sin(th)
            var tang: Vector3 = t * (-sin(th)) + Vector3.UP * cos(th)
            var rm: float = rr + dec.RING * 0.5
            var bw: float = PI * (rr + dec.RING * 0.5) / 11.0 * 0.985
            var bpos: Vector3 = origin + t * door_a + Vector3.UP * ysp + rad * rm + n * (dec.LAYER + 0.035)
            dec.arch_wedge_xf.append(Transform3D(Basis(rad * dec.RING, tang * bw, n * (0.11 - 0.01 * float(bi % 2))), bpos))
            var bc: Color = dec.BRICKS[bi % dec.BRICKS.size()]
            dec.arch_wedge_col.append(dull(bc.lightened(0.12 if bi % 2 == 0 else 0.0), 0.35))
        dec.set_tag("door/ring")
        dec.add_box(top2, n, door_a - (rr + dec.RING * 0.5), ysp * 0.5, Vector3(dec.RING - 0.004, ysp - 0.003, 0.07), brick)
        dec.set_tag("door/ring")
        dec.add_box(top2, n, door_a + (rr + dec.RING * 0.5), ysp * 0.5, Vector3(dec.RING - 0.004, ysp - 0.003, 0.07), brick)
    else:
        dec.door_xf.append(Transform3D(Basis(t * dec.DOOR_W, Vector3.UP * dec.DOOR_H, n), origin + t * door_a + Vector3.UP * (dec.DOOR_H * 0.5) + n * (back_d + 0.03)))
        dec.door_col.append(wc)
        dec.set_tag("door/jamb")
        dec.add_box(top2, n, door_a - (dec.DOOR_W * 0.5 + 0.06), dec.DOOR_H * 0.5, Vector3(0.116, dec.DOOR_H - 0.003, 0.07), shade(trim_c, hs, 1))
        dec.set_tag("door/jamb")
        dec.add_box(top2, n, door_a + (dec.DOOR_W * 0.5 + 0.06), dec.DOOR_H * 0.5, Vector3(0.116, dec.DOOR_H - 0.003, 0.07), shade(trim_c, hs, 2))
        dec.set_tag("door/jamb")
        dec.add_box(top2, n, door_a, dec.DOOR_H + 0.06, Vector3(dec.DOOR_W + 0.24, 0.12, 0.07), shade(trim_c, hs, 3))
    var tw: float = dec.ARCH_W if door_arch else dec.DOOR_W
    dec.set_tag("door/threshold")
    dec.add_box(origin + n * back_d, n, door_a, 0.05, Vector3(tw, 0.1, dec.LAYER + 0.05 - back_d), dark.lightened(0.1))
    var hsd: float = 1.0 if (hs & 1) == 0 else -1.0
    var hx: float = door_a + hsd * (tw * 0.5 - 0.2)
    var d0: float = back_d + 0.03
    var hcol: Color = Color(0.12, 0.11, 0.10) if hs % 3 != 0 else Color(0.55, 0.42, 0.18)
    var hp: Vector3 = origin + t * hx + Vector3.UP * 1.34
    dec.set_tag("door/handle")
    dec.box_xf.append(Transform3D(Basis(t * 0.06, Vector3.UP * 0.2, n * 0.012), hp + n * (d0 + 0.006)))
    dec.box_col.append(hcol.darkened(0.15))
    dec.box_xf.append(Transform3D(Basis(t * 0.02, Vector3.UP * 0.02, n * 0.03), hp + Vector3.UP * 0.07 + n * (d0 + 0.027)))
    dec.box_col.append(hcol)
    dec.box_xf.append(Transform3D(Basis(t * 0.02, Vector3.UP * 0.02, n * 0.03), hp - Vector3.UP * 0.07 + n * (d0 + 0.027)))
    dec.box_col.append(hcol)
    dec.box_xf.append(Transform3D(Basis(t * 0.025, Vector3.UP * 0.2, n * 0.025), hp + n * (d0 + 0.054)))
    dec.box_col.append(hcol.lightened(0.1))

