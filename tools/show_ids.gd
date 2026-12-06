extends SceneTree

const Skeleton = preload("res://world/generator/street_skeleton.gd")
const Plan = preload("res://world/generator/building_plan.gd")


func _initialize() -> void:
    var args: PackedStringArray = OS.get_cmdline_user_args()
    var run_seed: int = int(args[0]) if args.size() > 0 else 1000
    var sk = Skeleton.new()
    if not sk.generate(run_seed):
        print("скелет не построен для сида ", run_seed)
        quit(1)
        return
    var rng := RandomNumberGenerator.new()
    rng.seed = run_seed ^ 0x5BD1E995
    var plan = Plan.new()
    plan.build(sk.kind, rng)
    var out: String = "seed %d\n=== виды (строка 8 сверху, 0 снизу; x слева направо 0..8) ===\n%s\n=== здания (буква = блок) ===\n%s\n" % [run_seed, sk.ascii_map(), plan.ascii_ids(sk)]
    out += "=== блоки: буква, клеток, высота, палитра, соседи ===\n"
    for b in plan.buildings:
        var idx: int = int(b["id"])
        var nb: Array = []
        for n in plan.neighbors[idx].keys():
            nb.append(Plan.LETTERS[int(n) % Plan.LETTERS.length()])
        out += "%s: %d кл, h=%.2f, pal=%d, соседи=%s\n" % [Plan.LETTERS[idx % Plan.LETTERS.length()], b["cells"].size(), float(b["height"]), int(b["palette"]), ",".join(PackedStringArray(nb))]
    print(out)
    quit(0)
