extends SceneTree

const Skeleton = preload("res://world/generator/street_skeleton.gd")
const RUNS: int = 300
const FIRST_SEED: int = 1000
const REPORT_PATH := "user://skeleton_report.txt"


func _initialize() -> void:
    var details: Array = []
    var maps: Array = []
    var fails: int = 0
    var bad: int = 0
    var issue_counts := {}
    var plazas: int = 0
    var narrow: int = 0
    var wide: int = 0
    var attempts_sum: int = 0
    var trope_total: int = 0
    var closed_total: int = 0
    var vertical_total: int = 0
    var fallback_maps: int = 0
    var kinds := {"0т0": 0, "0тУ": 0, "УтУ": 0}
    for i in range(RUNS):
        var run_seed: int = FIRST_SEED + i
        var s = Skeleton.new()
        var good: bool = s.generate(run_seed)
        attempts_sum += int(s.attempts)
        if not good:
            fails += 1
            details.append("seed %d: не удалось построить за %d попыток" % [run_seed, int(s.attempts)])
            continue
        var issues: Array = s.validate()
        plazas += int(s.plaza_count)
        for b in s.branches:
            if b["kind"] == "u":
                narrow += 1
            else:
                wide += 1
        for t in s.tropes:
            trope_total += 1
            if t["closed"]:
                closed_total += 1
            if int(t["axis"]) == 1:
                vertical_total += 1
            var key_kind: String = ["УтУ", "0тУ", "0т0"][int(t["wide"])]
            kinds[key_kind] = int(kinds[key_kind]) + 1
        if int(s.trope_fallbacks) > 0:
            fallback_maps += 1
        if not issues.is_empty():
            bad += 1
            for issue in issues:
                var key: String = String(issue)
                issue_counts[key] = int(issue_counts.get(key, 0)) + 1
            details.append("seed %d: %s" % [run_seed, ", ".join(PackedStringArray(issues))])
            if maps.size() < 6:
                maps.append(s.ascii_map())
        elif maps.size() < 5:
            maps.append(s.ascii_map())

    var head: Array = []
    head.append("=== Проверка скелета: %d seed ===" % RUNS)
    head.append("Не построено: %d, с нарушениями: %d" % [fails, bad])
    head.append("Среднее число попыток: %.1f" % (float(attempts_sum) / RUNS))
    head.append("Площадей: %d (на карту %.2f), ветвей У: %d, ветвей 0: %d" % [plazas, float(plazas) / RUNS, narrow, wide])
    head.append("Троп: %d (на карту %.2f), закрытых: %d, вертикальных: %d" % [trope_total, float(trope_total) / RUNS, closed_total, vertical_total])
    head.append("Типы троп: 0т0=%d, 0тУ=%d, УтУ(запасной)=%d, карт с запасным вариантом: %d" % [int(kinds["0т0"]), int(kinds["0тУ"]), int(kinds["УтУ"]), fallback_maps])
    for key in issue_counts:
        head.append("  %s: %d" % [key, int(issue_counts[key])])
    var text: String = "\n".join(PackedStringArray(head)) + "\n\n" + "\n".join(PackedStringArray(details.slice(0, 30))) + "\n\n" + "\n".join(PackedStringArray(maps))
    var file := FileAccess.open(REPORT_PATH, FileAccess.WRITE)
    if file != null:
        file.store_string(text)
        file.close()
    print("\n".join(PackedStringArray(head)))
    print("Отчёт: ", ProjectSettings.globalize_path(REPORT_PATH))
    quit(1 if (fails > 0 or bad > 0) else 0)
