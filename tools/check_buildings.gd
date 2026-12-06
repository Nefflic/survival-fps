extends SceneTree

const Skeleton = preload("res://world/generator/street_skeleton.gd")
const Plan = preload("res://world/generator/building_plan.gd")
const RUNS: int = 300
const FIRST_SEED: int = 1000
const REPORT_PATH := "user://buildings_report.txt"


func _initialize() -> void:
    var fails: int = 0
    var bad: int = 0
    var total: int = 0
    var biggest: int = 0
    var singles: int = 0
    var with_tunnel: int = 0
    var h_min: float = 1000.0
    var h_max: float = 0.0
    var issue_counts := {}
    var details: Array = []
    var maps: Array = []
    for i in range(RUNS):
        var run_seed: int = FIRST_SEED + i
        var sk = Skeleton.new()
        if not sk.generate(run_seed):
            fails += 1
            continue
        var rng := RandomNumberGenerator.new()
        rng.seed = run_seed
        var plan = Plan.new()
        plan.build(sk.kind, rng)
        total += plan.buildings.size()
        for b in plan.buildings:
            var n: int = b["cells"].size()
            biggest = maxi(biggest, n)
            if n == 1:
                singles += 1
            if int(b["tunnels"]) > 0:
                with_tunnel += 1
            h_min = minf(h_min, float(b["height"]))
            h_max = maxf(h_max, float(b["height"]))
        var issues: Array = plan.validate(sk.kind)
        if not issues.is_empty():
            bad += 1
            for issue in issues:
                var key: String = String(issue)
                issue_counts[key] = int(issue_counts.get(key, 0)) + 1
            if details.size() < 30:
                details.append("seed %d: %d замечаний" % [run_seed, issues.size()])
        if maps.size() < 4:
            maps.append("seed %d\n%s" % [run_seed, plan.ascii_ids(sk)])
    var head: Array = []
    head.append("=== Проверка зданий: %d seed ===" % RUNS)
    head.append("Не построено скелетов: %d, карт с замечаниями: %d" % [fails, bad])
    head.append("Домов всего: %d (на карту %.1f), самый большой: %d клеток, из одной клетки: %d" % [total, float(total) / RUNS, biggest, singles])
    head.append("Домов с тоннелем Т: %d, высоты от %.2f до %.2f м" % [with_tunnel, h_min, h_max])
    for key in issue_counts:
        head.append("  %s: %d" % [key, int(issue_counts[key])])
    var text: String = "\n".join(PackedStringArray(head)) + "\n\n" + "\n".join(PackedStringArray(details)) + "\n\n" + "\n".join(PackedStringArray(maps))
    var file := FileAccess.open(REPORT_PATH, FileAccess.WRITE)
    if file != null:
        file.store_string(text)
        file.close()
    print("\n".join(PackedStringArray(head)))
    print("Отчёт: ", ProjectSettings.globalize_path(REPORT_PATH))
    quit(1 if (fails > 0 or bad > 0) else 0)
