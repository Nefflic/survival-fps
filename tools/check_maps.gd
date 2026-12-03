extends SceneTree

const Generator = preload("res://world/generator/grid_generator.gd")
const Rules = preload("res://world/generator/street_rules.gd")
const RUNS: int = 100
const FIRST_SEED: int = 1000


func _initialize() -> void:
    var problems: Array = []
    var totals := {}
    var bridge_total: int = 0
    var closed_total: int = 0
    for i in range(RUNS):
        var run_seed: int = FIRST_SEED + i
        var holder := Node3D.new()
        get_root().add_child(holder)
        var g = Generator.new()
        g.generate(holder, run_seed)

        for key in g.cells.keys():
            var glyph_char: String = g.glyph(key)
            totals[glyph_char] = int(totals.get(glyph_char, 0)) + 1

        var seen := {g.START_CELL: true}
        var stack: Array = [g.START_CELL]
        while not stack.is_empty():
            var cur: Vector2i = stack.pop_back()
            for side in g.links[cur]:
                var n: Vector2i = cur + g.DIRS[side]
                if not seen.has(n):
                    seen[n] = true
                    stack.append(n)
        var issues: Array = []
        if seen.size() != g.links.size():
            issues.append("карта несвязна")
        for goal in g.goals:
            if not seen.has(goal):
                issues.append("K недостижима")
        if g.dead_ends().size() > 0:
            issues.append("тупиков: %d" % g.dead_ends().size())

        var left_center := false
        var center_right := false
        for b in g.bridges:
            var ga: int = Rules.lane_group(b["a"].x)
            var gb: int = Rules.lane_group(b["b"].x)
            if ga == 0 and gb == 1:
                left_center = true
            if ga == 1 and gb == 2:
                center_right = true
            bridge_total += 1
            if b["closed"]:
                closed_total += 1
        if not left_center:
            issues.append("нет перемычки лево-центр")
        if not center_right:
            issues.append("нет перемычки центр-право")
        if not issues.is_empty():
            problems.append("seed %d: %s" % [run_seed, ", ".join(PackedStringArray(issues))])

        holder.free()

    print("=== Проверка карт: %d seed ===" % RUNS)
    print("В среднем на карту: o=%.1f, П=%.1f, п=%.1f, P=%.1f, K=%.1f" % [
        float(totals.get("o", 0)) / RUNS, float(totals.get("П", 0)) / RUNS,
        float(totals.get("п", 0)) / RUNS, float(totals.get("P", 0)) / RUNS,
        float(totals.get("K", 0)) / RUNS])
    print("Перемычек всего: %d, закрытых: %d" % [bridge_total, closed_total])
    print("Карт с проблемами: %d из %d" % [problems.size(), RUNS])
    for line in problems.slice(0, 25):
        print("  ", line)
    quit(1 if not problems.is_empty() else 0)
