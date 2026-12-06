extends SceneTree

const Skeleton = preload("res://world/generator/street_skeleton.gd")
const Passages = preload("res://world/generator/passage_plan.gd")
const Geo = preload("res://world/generator/passage_geometry.gd")
const OPP := {"N": "S", "S": "N", "E": "W", "W": "E"}
const RUNS: int = 300
const FIRST_SEED: int = 1000
const REPORT_PATH := "user://passages_report.txt"


func _initialize() -> void:
    var fails: int = 0
    var bad: int = 0
    var run_total: int = 0
    var kinks: int = 0
    var edges: int = 0
    var shifted: int = 0
    var longest: int = 0
    var cells_checked: int = 0
    var seg_total: int = 0
    var min_seg: float = INF
    var max_angle: float = 0.0
    var max_off: float = 0.0
    var issue_counts := {}
    for i in range(RUNS):
        var run_seed: int = FIRST_SEED + i
        var sk = Skeleton.new()
        if not sk.generate(run_seed):
            fails += 1
            continue
        var plan = Passages.new()
        plan.build(sk, run_seed ^ 0x2F6B3A1D)
        var geo = Geo.new()
        geo.setup(sk, plan)
        run_total += plan.runs.size()
        kinks += plan.kinks
        for run in plan.runs:
            longest = maxi(longest, run["cells"].size())
            max_angle = maxf(max_angle, float(run["angle"]))
        for key in plan.edge_off.keys():
            edges += 1
            var v: float = absf(float(plan.edge_off[key]))
            max_off = maxf(max_off, v)
            if v > 0.01:
                shifted += 1
        var issues: Array = plan.validate()
        for key in sk.kind.keys():
            var c: Vector2i = key
            if not plan.is_narrow(c) or not sk.links.has(c):
                continue
            cells_checked += 1
            var poly: PackedVector2Array = geo.walkable(c)
            if poly.size() < 3:
                issues.append("нет проходимой зоны")
                continue
            var area: float = Geo.poly_area(poly)
            if area < 10.0 or area > 144.0:
                issues.append("странная площадь прохода")
            var solid: float = 0.0
            for piece in geo.solid_pieces(c):
                solid += Geo.poly_area(piece)
            if absf(area + solid - 144.0) > 0.6:
                issues.append("зона и застройка не дают клетку")
            var segs: Array = geo.wall_segments(c)
            if segs.size() < 2:
                issues.append("мало стен")
            seg_total += segs.size()
            for s in segs:
                min_seg = minf(min_seg, Vector2(s[0]).distance_to(Vector2(s[1])))
            for side in sk.links[c].keys():
                var nb: Vector2i = c + sk.DIRS[side]
                if plan.is_narrow(nb):
                    var s1: Vector2 = geo.border_span(c, String(side))
                    var s2: Vector2 = geo.border_span(nb, String(OPP[side]))
                    if s1.distance_to(s2) > 0.06:
                        issues.append("проём не совпадает у соседей")
        if not issues.is_empty():
            bad += 1
            for issue in issues:
                var k: String = String(issue)
                issue_counts[k] = int(issue_counts.get(k, 0)) + 1
    var head: Array = []
    head.append("=== Проверка проходов: %d seed ===" % RUNS)
    head.append("Не построено скелетов: %d, карт с замечаниями: %d" % [fails, bad])
    head.append("Прямых участков: %d (на карту %.1f), самый длинный: %d клеток, изломов: %d" % [run_total, float(run_total) / RUNS, longest, kinks])
    head.append("Рёбер с положением: %d, со сдвигом: %d (%.0f%%), максимальный сдвиг %.2f м" % [edges, shifted, 100.0 * float(shifted) / maxf(1.0, float(edges)), max_off])
    head.append("Максимальный наклон: %.1f градусов (предел %.0f)" % [rad_to_deg(max_angle), Passages.MAX_ANGLE_DEG])
    head.append("Узких клеток проверено: %d, стен всего: %d, самая короткая стена %.2f м" % [cells_checked, seg_total, min_seg])
    for key in issue_counts:
        head.append("  %s: %d" % [key, int(issue_counts[key])])
    var text: String = "\n".join(PackedStringArray(head))
    var file := FileAccess.open(REPORT_PATH, FileAccess.WRITE)
    if file != null:
        file.store_string(text)
        file.close()
    print(text)
    quit(1 if (fails > 0 or bad > 0) else 0)
