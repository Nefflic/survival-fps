extends RefCounted

const CELL: float = 12.0
const TROPE_WIDTH: float = 5.0
const MARGIN_MIN: float = 1.0
const MAX_ANGLE_DEG: float = 28.0
const KINK_CHANCE: float = 0.35
const KINK_MIN_LEN: int = 5
const KINK_MIN_DEV: float = 1.0
const POS_FRACTIONS := [0.0, -0.5, 0.5, -1.0, 1.0]
const POS_WEIGHTS := [60.0, 15.0, 15.0, 5.0, 5.0]
const NARROW := ["u", "t", "T"]
const FREE_KINDS := ["u", "t", "T", "o", "P", "N"]

var sk
var rng := RandomNumberGenerator.new()
var edge_off: Dictionary = {}
var edge_half: Dictionary = {}
var edge_angle: Dictionary = {}
var runs: Array = []
var kinks: int = 0


func build(skeleton, run_seed: int) -> void:
    sk = skeleton
    rng.seed = run_seed
    edge_off.clear()
    edge_half.clear()
    edge_angle.clear()
    runs.clear()
    kinks = 0
    find_runs()
    for run in shuffled(runs):
        plan_run(run)
    plan_free_edges()


static func edge_key(a: Vector2i, side: String) -> Vector3i:
    match side:
        "E":
            return Vector3i(a.x, a.y, 0)
        "N":
            return Vector3i(a.x, a.y, 1)
        "W":
            return Vector3i(a.x - 1, a.y, 0)
    return Vector3i(a.x, a.y - 1, 1)


func offset_at(c: Vector2i, side: String) -> float:
    return float(edge_off.get(edge_key(c, side), 0.0))


func half_at(c: Vector2i, side: String) -> float:
    return float(edge_half.get(edge_key(c, side), width_of(c) * 0.5))


func kind_of(c: Vector2i) -> String:
    return String(sk.kind.get(c, ""))


func is_narrow(c: Vector2i) -> bool:
    return NARROW.has(kind_of(c))


func width_of(c: Vector2i) -> float:
    if kind_of(c) == "u":
        if sk.cell_branch.has(c):
            return float(sk.branches[int(sk.cell_branch[c])]["width"])
        return 5.0
    return TROPE_WIDTH


func allow_for(w: float) -> float:
    var cos_max: float = cos(deg_to_rad(MAX_ANGLE_DEG))
    return maxf(0.0, (CELL - w / cos_max) * 0.5 - MARGIN_MIN)


func edge_info(a: Vector2i, side: String) -> Dictionary:
    var b: Vector2i = a + sk.DIRS[side]
    var allow: float = INF
    var width: float = INF
    for cell in [a, b]:
        var cc: Vector2i = cell
        if is_narrow(cc):
            allow = minf(allow, allow_for(width_of(cc)))
            width = minf(width, width_of(cc))
    var zero: bool = not FREE_KINDS.has(kind_of(a)) or not FREE_KINDS.has(kind_of(b))
    return {"key": edge_key(a, side), "allow": allow, "width": width, "zero": zero}


func pick_index(weights: Array) -> int:
    var total: float = 0.0
    for w in weights:
        total += float(w)
    var roll: float = rng.randf() * total
    for i in range(weights.size()):
        roll -= float(weights[i])
        if roll <= 0.0:
            return i
    return weights.size() - 1


func shuffled(source: Array) -> Array:
    var out: Array = source.duplicate()
    for i in range(out.size() - 1, 0, -1):
        var j: int = rng.randi_range(0, i)
        var tmp = out[i]
        out[i] = out[j]
        out[j] = tmp
    return out


func is_straight(c: Vector2i) -> bool:
    if not is_narrow(c) or not sk.links.has(c):
        return false
    var ls: Dictionary = sk.links[c]
    if ls.size() != 2:
        return false
    return (ls.has("N") and ls.has("S")) or (ls.has("E") and ls.has("W"))


func axis_of(c: Vector2i) -> String:
    return "NS" if sk.links[c].has("N") else "EW"


func find_runs() -> void:
    var seen := {}
    for key in sk.kind.keys():
        var c: Vector2i = key
        if seen.has(c) or not is_straight(c):
            continue
        var axis: String = axis_of(c)
        var fwd: String = "N" if axis == "NS" else "E"
        var back: String = "S" if axis == "NS" else "W"
        var start: Vector2i = c
        while true:
            var p: Vector2i = start + sk.DIRS[back]
            if is_straight(p) and axis_of(p) == axis:
                start = p
            else:
                break
        var cells: Array = []
        var cur: Vector2i = start
        while is_straight(cur) and axis_of(cur) == axis:
            cells.append(cur)
            seen[cur] = true
            cur += sk.DIRS[fwd]
        runs.append({"cells": cells, "axis": axis, "fwd": fwd, "back": back, "kink": false, "angle": 0.0})


func pick_free(allow: float) -> float:
    return float(POS_FRACTIONS[pick_index(POS_WEIGHTS)]) * allow


func pick_near(allow: float, ref: float, length: float) -> float:
    var cands: Array = []
    var weights: Array = []
    var best: float = 0.0
    var best_d: float = INF
    var max_a: float = deg_to_rad(MAX_ANGLE_DEG)
    for i in range(POS_FRACTIONS.size()):
        var v: float = float(POS_FRACTIONS[i]) * allow
        var d: float = absf(v - ref)
        if d < best_d:
            best_d = d
            best = v
        if atan2(d, length) <= max_a:
            cands.append(v)
            weights.append(POS_WEIGHTS[i])
    if cands.is_empty():
        return best
    return float(cands[pick_index(weights)])


func pick_kink(allow: float, v0: float, v1: float, m: int, n: int) -> Variant:
    var cands: Array = []
    var weights: Array = []
    var max_a: float = deg_to_rad(MAX_ANGLE_DEG)
    var straight: float = lerpf(v0, v1, float(m) / float(n))
    for i in range(POS_FRACTIONS.size()):
        var p: float = float(POS_FRACTIONS[i]) * allow
        if absf(p - straight) < KINK_MIN_DEV:
            continue
        if atan2(absf(p - v0), float(m) * CELL) > max_a:
            continue
        if atan2(absf(v1 - p), float(n - m) * CELL) > max_a:
            continue
        cands.append(p)
        weights.append(POS_WEIGHTS[i])
    if cands.is_empty():
        return null
    return cands[pick_index(weights)]


func plan_run(run: Dictionary) -> void:
    var cells: Array = run["cells"]
    var n: int = cells.size()
    var fwd: String = run["fwd"]
    var back: String = run["back"]
    var first: Vector2i = cells[0]
    var last: Vector2i = cells[n - 1]
    var e0: Dictionary = edge_info(first, back)
    var e1: Dictionary = edge_info(last, fwd)
    var length: float = float(n) * CELL
    var v0: float = 0.0
    var v1: float = 0.0
    if not bool(e0["zero"]):
        v0 = pick_free(float(e0["allow"]))
    if not bool(e1["zero"]):
        v1 = pick_near(float(e1["allow"]), v0, length)
    elif not bool(e0["zero"]):
        v0 = pick_near(float(e0["allow"]), v1, length)
    var width: float = width_of(first)
    var offs: Array = []
    for k in range(n + 1):
        offs.append(lerpf(v0, v1, float(k) / float(n)))
    var mid: int = n / 2
    var spread: float = 0.75 * maxf(float(e0["allow"]), float(e1["allow"]))
    if n >= KINK_MIN_LEN and absf(v1 - v0) >= spread and rng.randf() < KINK_CHANCE:
        var p: Variant = pick_kink(allow_for(width), v0, v1, mid, n)
        if p != null:
            for k in range(n + 1):
                if k <= mid:
                    offs[k] = lerpf(v0, float(p), float(k) / float(mid))
                else:
                    offs[k] = lerpf(float(p), v1, float(k - mid) / float(n - mid))
            run["kink"] = true
            kinks += 1
    var worst: float = 0.0
    for k in range(n + 1):
        var a_prev: float = 0.0
        var a_next: float = 0.0
        if k > 0:
            a_prev = atan2(absf(float(offs[k]) - float(offs[k - 1])), CELL)
        if k < n:
            a_next = atan2(absf(float(offs[k + 1]) - float(offs[k])), CELL)
        var ang: float = maxf(a_prev, a_next)
        worst = maxf(worst, ang)
        var key: Vector3i = e0["key"] if k == 0 else edge_key(cells[k - 1], fwd)
        edge_off[key] = float(offs[k])
        edge_angle[key] = ang
        edge_half[key] = width * 0.5 / cos(ang)
    run["angle"] = worst
    run["offsets"] = offs


func plan_free_edges() -> void:
    for key in sk.kind.keys():
        var c: Vector2i = key
        if not is_narrow(c) or not sk.links.has(c):
            continue
        for side in sk.links[c].keys():
            var info: Dictionary = edge_info(c, String(side))
            var ek: Vector3i = info["key"]
            if edge_off.has(ek):
                continue
            var v: float = 0.0
            if not bool(info["zero"]):
                v = pick_free(float(info["allow"]))
            edge_off[ek] = v
            edge_angle[ek] = 0.0
            edge_half[ek] = float(info["width"]) * 0.5


func validate() -> Array:
    var issues: Array = []
    var max_a: float = deg_to_rad(MAX_ANGLE_DEG) + 0.001
    for run in runs:
        if float(run["angle"]) > max_a:
            issues.append("угол больше предела")
    for key in sk.kind.keys():
        var c: Vector2i = key
        if not is_narrow(c) or not sk.links.has(c):
            continue
        for side in sk.links[c].keys():
            var ek: Vector3i = edge_key(c, String(side))
            if not edge_off.has(ek) or not edge_half.has(ek):
                issues.append("ребро без положения")
                continue
            var reach: float = absf(float(edge_off[ek])) + float(edge_half[ek])
            if reach > CELL * 0.5 - MARGIN_MIN + 0.001:
                issues.append("проход ближе 1 м к краю клетки")
    return issues
