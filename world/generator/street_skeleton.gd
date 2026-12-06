extends RefCounted

const W: int = 9
const D: int = 8
const ROW_K: int = 8
const START := Vector2i(4, 0)
const DIRS := {"N": Vector2i(0, 1), "E": Vector2i(1, 0), "S": Vector2i(0, -1), "W": Vector2i(-1, 0)}
const SIDES := ["N", "E", "S", "W"]
const WIDE_CHANCE: float = 0.45
const WIDE_CENTER_CHANCE: float = 0.8
const WIDE_SIDE_CHANCE: float = 0.4
const PLAZA_CHANCE: float = 0.7
const MAX_PLAZAS: int = 2
const PLAZA_CENTER_CHANCE: float = 0.8
const PLAZA_SIDE_CHANCE: float = 0.3
const WIDE_MIN_PER_LINE: int = 3
const TROPE_MIN: int = 3
const ATTEMPTS: int = 300
const TROPE_CLOSED_CHANCE: float = 0.3
const TROPE_EXTRA_MAX: int = 2
const TROPE_MIN_Y: int = 1
const TROPE_MAX_Y: int = 5
const STRAIGHT_FREE: int = 3
const STRAIGHT_PENALTY: float = 2.0
const MAX_RUN_WIDE: int = 2
const MAX_RUN_NARROW: int = 3

var rng := RandomNumberGenerator.new()
var seed_value: int = 0
var attempts: int = 0
var kind: Dictionary = {}
var links: Dictionary = {}
var branches: Array = []
var cell_branch: Dictionary = {}
var path_index: Dictionary = {}
var plaza_of: Dictionary = {}
var plaza_count: int = 0
var finals: Array = []
var guard: Dictionary = {}
var side_left := Vector2i(-1, -1)
var side_right := Vector2i(-1, -1)
var south_entry := Vector2i(-1, -1)
var reward := Vector2i(-1, -1)
var tropes: Array = []
var trope_fallbacks: int = 0


func generate(requested_seed: int = 0) -> bool:
    if requested_seed == 0:
        rng.randomize()
    else:
        rng.seed = requested_seed
    seed_value = rng.seed
    for attempt in range(ATTEMPTS):
        attempts = attempt + 1
        reset()
        place_start()
        place_finals()
        if not build_branches():
            continue
        place_plazas()
        if not ensure_wide_cells():
            continue
        if not place_tropes():
            continue
        place_reward()
        build_links()
        return true
    return false


func reset() -> void:
    kind.clear()
    links.clear()
    branches.clear()
    cell_branch.clear()
    path_index.clear()
    plaza_of.clear()
    guard.clear()
    finals.clear()
    plaza_count = 0
    tropes.clear()
    trope_fallbacks = 0
    reward = Vector2i(-1, -1)
    south_entry = Vector2i(-1, -1)
    side_left = Vector2i(-1, -1)
    side_right = Vector2i(-1, -1)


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


func place_start() -> void:
    kind[START] = "C"
    for c in [Vector2i(3, 0), Vector2i(5, 0), Vector2i(4, 1)]:
        kind[c] = "N"


func place_finals() -> void:
    var n: int = pick_index([55.0, 35.0, 10.0]) + 1
    var weights: Array = []
    var starts: Array = []
    for x0 in range(1, W - n):
        starts.append(x0)
        weights.append(1.0 / (1.0 + absf(float(x0) + float(n - 1) * 0.5 - 4.0)))
    var first: int = starts[pick_index(weights)]
    for i in range(n):
        var f := Vector2i(first + i, D - 1)
        finals.append(f)
        kind[f] = "F"
    side_left = Vector2i(first - 1, D - 1)
    side_right = Vector2i(first + n, D - 1)
    var mid: Vector2i = finals[rng.randi_range(0, n - 1)]
    south_entry = Vector2i(mid.x, D - 2)
    for f in finals:
        var fc: Vector2i = f
        for side in SIDES:
            var nb: Vector2i = fc + DIRS[side]
            if nb.x < 0 or nb.x >= W or nb.y < 0 or nb.y >= D:
                continue
            if kind.has(nb) or nb == side_left or nb == side_right or nb == south_entry:
                continue
            guard[nb] = true


func lane_penalty(c: Vector2i, lane: String) -> float:
    if lane == "L":
        return maxf(0.0, float(c.x - 4)) * 1.2
    if lane == "R":
        return maxf(0.0, float(4 - c.x)) * 1.2
    return maxf(0.0, float(absi(c.x - 4) - 1)) * 0.8


func state_key(c: Vector2i, d: int, run: int) -> String:
    return "%d,%d,%d,%d" % [c.x, c.y, d, run]


func find_path(start: Vector2i, goal: Vector2i, blocked: Dictionary, lane: String, max_run: int = 3, init_dir: int = -1, init_run: int = 0) -> Array:
    if blocked.has(start) or blocked.has(goal):
        return []
    var cost := {}
    var dist := {}
    var came := {}
    var info := {}
    var first_key: String = state_key(start, init_dir, init_run)
    dist[first_key] = 0.0
    info[first_key] = [start, init_dir, init_run]
    var open: Array = [first_key]
    var closed := {}
    var goal_key: String = ""
    while not open.is_empty():
        var best_i: int = 0
        for i in range(1, open.size()):
            if float(dist[open[i]]) < float(dist[open[best_i]]):
                best_i = i
        var cur_key: String = open[best_i]
        open.remove_at(best_i)
        if closed.has(cur_key):
            continue
        closed[cur_key] = true
        var cur_info: Array = info[cur_key]
        var cur: Vector2i = cur_info[0]
        var cur_dir: int = cur_info[1]
        var cur_run: int = cur_info[2]
        if cur == goal:
            goal_key = cur_key
            break
        for d in range(4):
            if cur_dir >= 0 and d == (cur_dir + 2) % 4:
                continue
            var n: Vector2i = cur + DIRS[SIDES[d]]
            if n.x < 0 or n.x >= W or n.y < 0 or n.y >= D or blocked.has(n):
                continue
            var run: int = 1
            if d == cur_dir:
                run = cur_run + 1
                if run > max_run:
                    continue
            if not cost.has(n):
                cost[n] = rng.randf_range(1.0, 2.0) + lane_penalty(n, lane)
            var nk: String = state_key(n, d, run)
            if closed.has(nk):
                continue
            var nd: float = float(dist[cur_key]) + float(cost[n])
            if not dist.has(nk) or nd < float(dist[nk]):
                dist[nk] = nd
                came[nk] = cur_key
                info[nk] = [n, d, run]
                open.append(nk)
    if goal_key == "":
        return []
    var path: Array = []
    var key: String = goal_key
    while true:
        var step: Array = info[key]
        path.push_front(step[0])
        if not came.has(key):
            break
        key = came[key]
    return path


func path_ok(path: Array) -> bool:
    for i in range(path.size()):
        for j in range(i + 1, path.size()):
            var a: Vector2i = path[i]
            var b: Vector2i = path[j]
            if a == b:
                return false
            if j - i >= 2 and absi(a.x - b.x) + absi(a.y - b.y) == 1:
                return false
    return true


func blocked_now() -> Dictionary:
    var blocked := {}
    for c in kind.keys():
        blocked[c] = true
    for c in guard.keys():
        blocked[c] = true
    for b in branches:
        for c in b["path"]:
            var cc: Vector2i = c
            for side in SIDES:
                blocked[cc + DIRS[side]] = true
    return blocked


func build_branches() -> bool:
    var count: int = finals.size()
    var turn_east: bool = rng.randf() < 0.5
    var c_start := Vector2i(5, 1) if turn_east else Vector2i(3, 1)
    var c_dir: int = 1 if turn_east else 3
    var specs: Array = [
        {"name": "C", "dir": c_dir, "run": 1, "start": c_start, "anchor": Vector2i(4, 1), "goal": south_entry, "final": Vector2i(south_entry.x, D - 1)},
        {"name": "L", "dir": 3, "run": 1, "start": Vector2i(2, 0), "anchor": Vector2i(3, 0), "goal": side_left, "final": finals[0]},
        {"name": "R", "dir": 1, "run": 1, "start": Vector2i(6, 0), "anchor": Vector2i(5, 0), "goal": side_right, "final": finals[count - 1]},
    ]
    var planned: Dictionary = pick_branch_kinds()
    for spec in specs:
        var path: Array = []
        for t in range(25):
            var blocked: Dictionary = blocked_now()
            if String(spec["name"]) == "C":
                blocked[Vector2i(2, 1)] = true
                blocked[Vector2i(6, 1)] = true
            var max_run: int = MAX_RUN_WIDE if String(planned[String(spec["name"])]) == "o" else MAX_RUN_NARROW
            var candidate: Array = find_path(spec["start"], spec["goal"], blocked, String(spec["name"]), max_run, int(spec["dir"]), int(spec["run"]))
            if candidate.is_empty():
                continue
            if path_ok(candidate):
                path = candidate
                break
        if path.is_empty():
            return false
        var id: int = branches.size()
        var bkind: String = String(planned[String(spec["name"])])
        var width: float = 12.0
        if bkind == "u":
            width = float(rng.randi_range(10, 16)) * 0.5
        branches.append({"id": id, "name": spec["name"], "kind": bkind, "width": width, "path": path, "anchor": spec["anchor"], "final": spec["final"]})
        for i in range(path.size()):
            var c: Vector2i = path[i]
            kind[c] = bkind
            cell_branch[c] = id
            path_index[c] = i
        kind[path[0]] = "o"
    return true


func pick_branch_kinds() -> Dictionary:
    var c_kind: String = "o" if rng.randf() < WIDE_CENTER_CHANCE else "u"
    var l_kind: String = "o" if rng.randf() < WIDE_SIDE_CHANCE else "u"
    var r_kind: String = "o" if rng.randf() < WIDE_SIDE_CHANCE else "u"
    if c_kind == "u":
        l_kind = "o"
        r_kind = "o"
    return {"C": c_kind, "L": l_kind, "R": r_kind}


func adjacency_ok() -> bool:
    for key in cell_branch.keys():
        var a: Vector2i = key
        for side in ["E", "N"]:
            var b: Vector2i = a + DIRS[side]
            if not cell_branch.has(b):
                continue
            if int(cell_branch[a]) != int(cell_branch[b]):
                return false
            var consecutive: bool = path_index.has(a) and path_index.has(b) and absi(int(path_index[a]) - int(path_index[b])) == 1
            var same_plaza: bool = plaza_of.has(a) and plaza_of.has(b) and int(plaza_of[a]) == int(plaza_of[b])
            if not (consecutive or same_plaza):
                return false
    return true


func place_plazas() -> void:
    plaza_count = 0
    for b in branches:
        if String(b["name"]) == "C" and rng.randf() < PLAZA_CENTER_CHANCE:
            try_plaza(b, true)
    var wide_list: Array = []
    for b in branches:
        if String(b["name"]) != "C" and String(b["kind"]) == "o":
            wide_list.append(b)
    for b in shuffled(wide_list):
        if plaza_count >= MAX_PLAZAS:
            break
        if rng.randf() < PLAZA_SIDE_CHANCE:
            try_plaza(b, false)


func try_plaza(b: Dictionary, central: bool) -> bool:
    var path: Array = b["path"]
    if path.size() < 5:
        return false
    var shapes: Array = shuffled([[3, 3], [3, 4], [4, 3]])
    var keyed: Array = []
    for i in range(1, path.size() - 1):
        var cc: Vector2i = path[i]
        var weight: float = rng.randf() * 1.5
        if central:
            weight += float(absi(cc.x - 4)) * 2.0 + absf(float(cc.y) - 3.5)
        keyed.append([weight, i])
    keyed.sort_custom(func(x, y): return x[0] < y[0])
    var limit: int = keyed.size() if central else mini(keyed.size(), 8)
    for k in range(limit):
        var c: Vector2i = path[keyed[k][1]]
        for shape in shapes:
            var w: int = shape[0]
            var h: int = shape[1]
            for x0 in range(c.x - w + 1, c.x + 1):
                for y0 in range(c.y - h + 1, c.y + 1):
                    if apply_plaza(b, x0, y0, w, h):
                        return true
    return false


func apply_plaza(b: Dictionary, x0: int, y0: int, w: int, h: int) -> bool:
    if x0 < 0 or x0 + w > W or y0 < 1 or y0 + h > D - 1:
        return false
    var bid: int = int(b["id"])
    var area: Array = []
    for x in range(x0, x0 + w):
        for y in range(y0, y0 + h):
            var c := Vector2i(x, y)
            if guard.has(c):
                return false
            if int(path_index.get(c, -1)) == 0:
                return false
            if kind.has(c) and int(cell_branch.get(c, -1)) != bid:
                return false
            area.append(c)
    var saved: Array = []
    for c in area:
        var cc: Vector2i = c
        saved.append([cc, String(kind.get(cc, ""))])
        kind[cc] = "P"
        cell_branch[cc] = bid
        plaza_of[cc] = plaza_count
    if adjacency_ok():
        plaza_count += 1
        return true
    for entry in saved:
        var rc: Vector2i = entry[0]
        plaza_of.erase(rc)
        if String(entry[1]) == "":
            kind.erase(rc)
            cell_branch.erase(rc)
        else:
            kind[rc] = entry[1]
    return false


func ensure_wide_cells() -> bool:
    for b in branches:
        var path: Array = b["path"]
        var have: int = 0
        for c in path:
            if String(kind.get(c, "")) == "o":
                have += 1
        while have < WIDE_MIN_PER_LINE:
            var options: Array = []
            var spread: Array = []
            for i in range(1, path.size() - 1):
                if String(kind.get(path[i], "")) != "u":
                    continue
                options.append(i)
                var prev_wide: bool = String(kind.get(path[i - 1], "")) == "o"
                var next_wide: bool = String(kind.get(path[i + 1], "")) == "o"
                if not prev_wide and not next_wide:
                    spread.append(i)
            var pool: Array = spread if not spread.is_empty() else options
            if pool.is_empty():
                return false
            var pick: int = pool[rng.randi_range(0, pool.size() - 1)]
            kind[path[pick]] = "o"
            have += 1
    return true


func place_reward() -> void:
    var cols: Array = [side_left.x]
    for f in finals:
        var fc: Vector2i = f
        cols.append(fc.x)
    cols.append(side_right.x)
    var x: int = cols[rng.randi_range(0, cols.size() - 1)]
    reward = Vector2i(x, ROW_K)
    kind[reward] = "K"


func link(a: Vector2i, side: String) -> void:
    var b: Vector2i = a + DIRS[side]
    var opposite: String = {"N": "S", "E": "W", "S": "N", "W": "E"}[side]
    if not links.has(a):
        links[a] = {}
    if not links.has(b):
        links[b] = {}
    links[a][side] = true
    links[b][opposite] = true


func has_link(a: Vector2i, side: String) -> bool:
    return links.has(a) and links[a].has(side)


func side_between(a: Vector2i, b: Vector2i) -> String:
    for side in SIDES:
        if a + DIRS[side] == b:
            return side
    return ""


func build_links() -> void:
    links.clear()
    link(START, "W")
    link(START, "E")
    link(START, "N")
    for b in branches:
        var path: Array = b["path"]
        var first: Vector2i = path[0]
        var last: Vector2i = path[path.size() - 1]
        link(b["anchor"], side_between(b["anchor"], first))
        for i in range(path.size() - 1):
            var p: Vector2i = path[i]
            var q: Vector2i = path[i + 1]
            link(p, side_between(p, q))
        link(last, side_between(last, b["final"]))
    for key in plaza_of.keys():
        var a: Vector2i = key
        for side in ["E", "N"]:
            var n: Vector2i = a + DIRS[side]
            if plaza_of.has(n) and int(plaza_of[n]) == int(plaza_of[a]):
                link(a, side)
    for t in tropes:
        var tg: Vector2i = t["cell"]
        link(tg, side_between(tg, t["a"]))
        link(tg, side_between(tg, t["b"]))
    link(Vector2i(reward.x, D - 1), "N")
    for i in range(finals.size() - 1):
        var fa: Vector2i = finals[i]
        link(fa, "E")


func validate() -> Array:
    var issues: Array = []
    var seen := {START: true}
    var stack: Array = [START]
    while not stack.is_empty():
        var cur: Vector2i = stack.pop_back()
        if not links.has(cur):
            continue
        for side in links[cur]:
            var n: Vector2i = cur + DIRS[side]
            if not seen.has(n):
                seen[n] = true
                stack.append(n)
    for c in kind.keys():
        if not seen.has(c):
            issues.append("недостижимая клетка")
            break
    if branches.size() != 3:
        issues.append("ветвей не три")
    if not adjacency_ok():
        issues.append("соседние улицы не связаны")
    for x in range(W - 1):
        for y in range(D - 1):
            var four: Array = [Vector2i(x, y), Vector2i(x + 1, y), Vector2i(x, y + 1), Vector2i(x + 1, y + 1)]
            var all_street: bool = true
            var all_plaza: bool = true
            for c in four:
                var k: String = String(kind.get(c, ""))
                if not (k == "u" or k == "o" or k == "P"):
                    all_street = false
                if k != "P":
                    all_plaza = false
            if all_street and not all_plaza:
                issues.append("блок 2x2 вне площади")
    var groups := {}
    for c in plaza_of.keys():
        var id: int = int(plaza_of[c])
        if not groups.has(id):
            groups[id] = []
        groups[id].append(c)
    for id in groups:
        var min_x: int = 99
        var max_x: int = -1
        var min_y: int = 99
        var max_y: int = -1
        for c in groups[id]:
            var cc: Vector2i = c
            min_x = mini(min_x, cc.x)
            max_x = maxi(max_x, cc.x)
            min_y = mini(min_y, cc.y)
            max_y = maxi(max_y, cc.y)
        var pw: int = max_x - min_x + 1
        var ph: int = max_y - min_y + 1
        if pw < 3 or ph < 3 or pw * ph != groups[id].size():
            issues.append("площадь не прямоугольник 3x3+")
    var pairs_seen := {}
    for t in tropes:
        var tg: Vector2i = t["cell"]
        if tg.y < TROPE_MIN_Y or tg.y > TROPE_MAX_Y:
            issues.append("тропа рядом с Ф")
        if not is_street(t["a"]) or not is_street(t["b"]):
            issues.append("тропа не между улицами")
        elif int(cell_branch[t["a"]]) == int(cell_branch[t["b"]]):
            issues.append("тропа внутри одной ветви")
        else:
            pairs_seen[pair_name(t["a"], t["b"])] = true
        if not has_link(tg, side_between(tg, t["a"])) or not has_link(tg, side_between(tg, t["b"])):
            issues.append("тропа без связей")
    if not pairs_seen.has("CL") or not pairs_seen.has("CR"):
        issues.append("нет обязательной тропы")
    if reward.x < 0 or not has_link(reward, "S"):
        issues.append("К без входа")
    for b in branches:
        var wide_cells: int = 0
        for c in b["path"]:
            if String(kind.get(c, "")) == "o":
                wide_cells += 1
        if wide_cells < WIDE_MIN_PER_LINE:
            issues.append("на линии меньше трёх 0")
        var first_cell: Vector2i = b["path"][0]
        if String(kind.get(first_cell, "")) != "o":
            issues.append("после Н не 0")
    if branches.size() == 3:
        var center_first: Vector2i = branches[0]["path"][0]
        if center_first.y != 1 or center_first.x == 4:
            issues.append("центр идёт вверх от Н")
    if tropes.size() < TROPE_MIN:
        issues.append("троп меньше трёх")
    return issues


func is_street(c: Vector2i) -> bool:
    var k: String = String(kind.get(c, ""))
    return k == "u" or k == "o" or k == "P"


func is_wide(c: Vector2i) -> bool:
    var k: String = String(kind.get(c, ""))
    return k == "o" or k == "P"


func pair_name(a: Vector2i, b: Vector2i) -> String:
    var na: String = String(branches[int(cell_branch[a])]["name"])
    var nb: String = String(branches[int(cell_branch[b])]["name"])
    var names: Array = [na, nb]
    names.sort()
    return String(names[0]) + String(names[1])


func trope_candidates() -> Array:
    var out: Array = []
    for x in range(W):
        for y in range(TROPE_MIN_Y, TROPE_MAX_Y + 1):
            var g := Vector2i(x, y)
            if kind.has(g):
                continue
            for axis in range(2):
                var a: Vector2i = g + DIRS["W"]
                var b: Vector2i = g + DIRS["E"]
                var side_a: Vector2i = g + DIRS["N"]
                var side_b: Vector2i = g + DIRS["S"]
                if axis == 1:
                    a = g + DIRS["S"]
                    b = g + DIRS["N"]
                    side_a = g + DIRS["W"]
                    side_b = g + DIRS["E"]
                if not is_street(a) or not is_street(b):
                    continue
                if int(cell_branch[a]) == int(cell_branch[b]):
                    continue
                if is_street(side_a) or is_street(side_b):
                    continue
                var wide_count: int = (1 if is_wide(a) else 0) + (1 if is_wide(b) else 0)
                out.append({"cell": g, "a": a, "b": b, "axis": axis, "wide": wide_count, "pair": pair_name(a, b)})
    return out


func trope_ok(c: Dictionary) -> bool:
    var g: Vector2i = c["cell"]
    if kind.has(g):
        return false
    for side in SIDES:
        var k: String = String(kind.get(g + DIRS[side], ""))
        if k == "t" or k == "T" or k == "N":
            return false
    return true


func pick_trope(pool: Array) -> Dictionary:
    var weights: Array = []
    for c in pool:
        weights.append([0.2, 0.35, 1.0][int(c["wide"])])
    return pool[pick_index(weights)]


func add_trope(c: Dictionary) -> void:
    var closed: bool = rng.randf() < TROPE_CLOSED_CHANCE
    var g: Vector2i = c["cell"]
    kind[g] = "T" if closed else "t"
    tropes.append({"cell": g, "a": c["a"], "b": c["b"], "axis": c["axis"], "wide": c["wide"], "closed": closed})


func place_tropes() -> bool:
    tropes.clear()
    trope_fallbacks = 0
    for pair in ["CL", "CR"]:
        var pool: Array = trope_candidates().filter(func(c): return c["pair"] == pair and int(c["wide"]) >= 1 and trope_ok(c))
        if pool.is_empty():
            pool = trope_candidates().filter(func(c): return c["pair"] == pair and trope_ok(c))
            if pool.is_empty():
                return false
            trope_fallbacks += 1
        add_trope(pick_trope(pool))
    var extra: int = rng.randi_range(maxi(TROPE_MIN - 2, 0), TROPE_EXTRA_MAX)
    for i in range(extra):
        var more: Array = trope_candidates().filter(func(c): return int(c["wide"]) >= 1 and trope_ok(c))
        if more.is_empty():
            break
        add_trope(pick_trope(more))
    return tropes.size() >= TROPE_MIN


func glyph(c: Vector2i) -> String:
    var k: String = String(kind.get(c, ""))
    match k:
        "C":
            return "С"
        "N":
            return "Н"
        "F":
            return "Ф"
        "u":
            return "У"
        "o":
            return "0"
        "P":
            return "P"
        "t":
            return "т"
        "T":
            return "Т"
        "K":
            return "К"
    return "#"


func ascii_map() -> String:
    var text: String = "seed: %d\n" % seed_value
    for y in range(ROW_K, -1, -1):
        var row: String = ""
        for x in range(W):
            var c := Vector2i(x, y)
            row += glyph(c)
            if x < W - 1:
                row += "-" if has_link(c, "E") else " "
        text += row + "\n"
        if y > 0:
            var gap: String = ""
            for x in range(W):
                gap += "|" if has_link(Vector2i(x, y), "S") else " "
                if x < W - 1:
                    gap += " "
            text += gap + "\n"
    var parts: Array = []
    for b in branches:
        var label: String = "%s=%s" % [b["name"], "0" if b["kind"] == "o" else "У %.1f м" % float(b["width"])]
        parts.append(label)
    text += "Ветви: " + ", ".join(PackedStringArray(parts)) + " | площадей: %d, троп: %d\n" % [plaza_count, tropes.size()]
    return text
