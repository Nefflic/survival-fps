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
