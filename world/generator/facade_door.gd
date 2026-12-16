extends RefCounted

var dec


func _init(decor) -> void:
    dec = decor


func build(origin: Vector3, n: Vector3, t: Vector3, top2: Vector3, base: Color, wood: Color, trim_c: Color, dark: Color, door_a: float, door_d: float, door_arch: bool, rng: RandomNumberGenerator) -> void:
    var back_d: float = dec.LAYER - door_d
    var bas := Basis(t, Vector3.UP, n)
    if door_arch:
        var rr: float = dec.ARCH_W * 0.5
        var ysp: float = dec.ARCH_H - rr
        var brick: Color = dec.BRICKS[rng.randi_range(0, dec.BRICKS.size() - 1)]
        dec.block_xf.append(Transform3D(bas, origin + t * door_a))
        dec.block_col.append(base)
        dec.arch_xf.append(Transform3D(bas, origin + t * door_a + n * (back_d + 0.03)))
        dec.arch_col.append(wood)
        dec.set_tag("door/arch_bricks")
        for bi in range(11):
            var th: float = PI * (float(bi) + 0.5) / 11.0
            var rad: Vector3 = t * cos(th) + Vector3.UP * sin(th)
            var tang: Vector3 = t * (-sin(th)) + Vector3.UP * cos(th)
            var rm: float = rr + dec.RING * 0.5
            var bw: float = PI * (rr + dec.RING * 0.25) / 11.0 * 0.95
            var bpos: Vector3 = origin + t * door_a + Vector3.UP * ysp + rad * rm + n * (dec.LAYER + 0.035)
            dec.box_xf.append(Transform3D(Basis(rad * dec.RING, tang * bw, n * (0.11 - 0.01 * float(dec.box_xf.size() % 2))), bpos))
            var bc: Color = dec.BRICKS[bi % dec.BRICKS.size()]
            dec.box_col.append(bc.lightened(0.12 if bi % 2 == 0 else 0.0))
        dec.set_tag("door/ring")
        dec.add_box(top2, n, door_a - (rr + dec.RING * 0.5), ysp * 0.5, Vector3(dec.RING, ysp, 0.07), brick)
        dec.set_tag("door/ring")
        dec.add_box(top2, n, door_a + (rr + dec.RING * 0.5), ysp * 0.5, Vector3(dec.RING, ysp, 0.07), brick)
    else:
        dec.add_quad(origin, n, door_a, dec.DOOR_H * 0.5, dec.DOOR_W, dec.DOOR_H, back_d + 0.03, wood)
        dec.set_tag("door/jamb")
        dec.add_box(top2, n, door_a - (dec.DOOR_W * 0.5 + 0.06), dec.DOOR_H * 0.5, Vector3(0.12, dec.DOOR_H, 0.07), trim_c)
        dec.set_tag("door/jamb")
        dec.add_box(top2, n, door_a + (dec.DOOR_W * 0.5 + 0.06), dec.DOOR_H * 0.5, Vector3(0.12, dec.DOOR_H, 0.07), trim_c)
        dec.set_tag("door/jamb")
        dec.add_box(top2, n, door_a, dec.DOOR_H + 0.06, Vector3(dec.DOOR_W + 0.24, 0.12, 0.07), trim_c)
    var tw: float = dec.ARCH_W if door_arch else dec.DOOR_W
    dec.set_tag("door/threshold")
    dec.add_box(origin + n * back_d, n, door_a, 0.05, Vector3(tw, 0.1, dec.LAYER + 0.05 - back_d), dark.lightened(0.1))
