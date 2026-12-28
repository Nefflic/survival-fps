extends RefCounted


var dec


func _init(decor) -> void:
    dec = decor


func build(origin: Vector3, n: Vector3, top2: Vector3, wins: Array, frame: Color, shutter: Color) -> void:
    for w in wins:
        var wa: float = w[0]
        var wyc: float = w[1]
        var wwid: float = w[2]
        var whei: float = w[3]
        var wdep: float = w[4]
        var wsh: bool = w[5]
        var wtone: float = w[6]
        var back: float = dec.LAYER - wdep
        var hv: int = int(absf(wa * 7.3 + wyc * 13.1 + origin.x * 3.7 + origin.z * 5.9) * 10.0)
        var kk: int = hv % 12
        dec.add_quad(origin, n, wa, wyc, wwid, whei, back + 0.02, Color(0.05, 0.045, 0.045))
        dec.add_curtain(kk % 3, origin, n, wa, wyc, wwid, whei, back + 0.05, dec.CURTAIN_COLS[kk % 4])
        dec.add_glass(origin, n, wa, wyc, wwid, whei, dec.LAYER - 0.04)
        var fw: float = 0.1
        dec.set_tag("window/frame")
        dec.add_box(top2, n, wa, wyc + whei * 0.5 + fw * 0.5, Vector3(wwid + fw * 2.0, fw, 0.07), frame)
        dec.set_tag("window/frame")
        dec.add_box(top2, n, wa - (wwid * 0.5 + fw * 0.5), wyc, Vector3(fw, whei, 0.07), frame)
        dec.set_tag("window/frame")
        dec.add_box(top2, n, wa + (wwid * 0.5 + fw * 0.5), wyc, Vector3(fw, whei, 0.07), frame)
        dec.set_tag("window/frame")
        dec.add_box(top2, n, wa, wyc - whei * 0.5 - 0.05, Vector3(wwid + 0.35, 0.1, 0.16), frame)
        if wsh:
            dec.add_quad(origin, n, wa - (wwid * 0.5 + fw + 0.25), wyc, 0.5, whei + 0.1, dec.LAYER + 0.08, shutter)
            dec.add_quad(origin, n, wa + (wwid * 0.5 + fw + 0.25), wyc, 0.5, whei + 0.1, dec.LAYER + 0.08, shutter)



func build_blind(origin: Vector3, n: Vector3, top2: Vector3, blinds: Array, base: Color, frame: Color) -> void:
    for bl in blinds:
        var wa: float = float(bl[0])
        var wyc: float = float(bl[1])
        var wwid: float = float(bl[2])
        var whei: float = float(bl[3])
        dec.add_blind(origin, n, wa, wyc, wwid, whei, dec.LAYER + 0.02, base.lightened(0.05))
        build_blind_frame(origin, n, wa, wyc, wwid, whei, frame)


func build_blind_frame(origin: Vector3, n: Vector3, wa: float, wyc: float, wwid: float, whei: float, frame: Color) -> void:
    var t := Vector3(n.z, 0.0, -n.x)
    var up := Vector3.UP
    var b: float = 0.08
    var wp: float = dec.LAYER + 0.02
    var rp: float = dec.LAYER + 0.06
    var w2: float = wwid + 2.0 * b
    var h2: float = whei + 2.0 * b
    var out_c: Color = frame.darkened(0.12)
    var in_c: Color = frame.darkened(0.25)
    dec.set_tag("window/frame")
    dec.add_quad(origin, n, wa, wyc + whei * 0.5 + b * 0.5, w2, b, rp, frame)
    dec.add_quad(origin, n, wa, wyc - whei * 0.5 - b * 0.5, w2, b, rp, frame)
    dec.add_quad(origin, n, wa - (wwid * 0.5 + b * 0.5), wyc, b, whei, rp, frame)
    dec.add_quad(origin, n, wa + (wwid * 0.5 + b * 0.5), wyc, b, whei, rp, frame)
    var d_o: float = rp - dec.LAYER
    var mo: float = dec.LAYER + d_o * 0.5
    dec.add_flat(origin + t * (wa - w2 * 0.5) + up * wyc + n * mo, Basis(n * d_o, up * h2, -t), out_c)
    dec.add_flat(origin + t * (wa + w2 * 0.5) + up * wyc + n * mo, Basis(-n * d_o, up * h2, t), out_c)
    dec.add_flat(origin + t * wa + up * (wyc - h2 * 0.5) + n * mo, Basis(t * w2, n * d_o, -up), out_c)
    dec.add_flat(origin + t * wa + up * (wyc + h2 * 0.5) + n * mo, Basis(t * w2, -n * d_o, up), out_c)
    var d_i: float = rp - wp
    var mi: float = wp + d_i * 0.5
    dec.add_flat(origin + t * (wa - wwid * 0.5) + up * wyc + n * mi, Basis(-n * d_i, up * whei, t), in_c)
    dec.add_flat(origin + t * (wa + wwid * 0.5) + up * wyc + n * mi, Basis(n * d_i, up * whei, -t), in_c)
    dec.add_flat(origin + t * wa + up * (wyc - whei * 0.5) + n * mi, Basis(t * wwid, -n * d_i, up), in_c)
    dec.add_flat(origin + t * wa + up * (wyc + whei * 0.5) + n * mi, Basis(t * wwid, n * d_i, -up), in_c)
