extends SceneTree

const Skeleton = preload("res://world/generator/street_skeleton.gd")
const Passages = preload("res://world/generator/passage_plan.gd")


func _initialize() -> void:
    for run_seed in [1000, 1001, 1002]:
        var sk = Skeleton.new()
        if not sk.generate(run_seed):
            continue
        var plan = Passages.new()
        plan.build(sk, run_seed ^ 0x2F6B3A1D)
        print("seed ", run_seed)
        for run in plan.runs:
            var offs: Array = run["offsets"]
            var txt: Array = []
            for v in offs:
                txt.append("%.2f" % float(v))
            print("  ", run["axis"], " клеток ", run["cells"].size(), " от ", run["cells"][0], " смещения [", ", ".join(PackedStringArray(txt)), "] наклон %.1f излом %s" % [rad_to_deg(float(run["angle"])), str(run["kink"])])
    quit()
