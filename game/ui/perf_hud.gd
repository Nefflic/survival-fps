extends CanvasLayer

const HudUtil = preload("res://game/ui/hud_util.gd")
const REFRESH: float = 0.25
const EnemyScript = preload("res://entities/zombie/enemy.gd")

var label: Label
var combat: Node
var elapsed: float = 0.0
var worst_ms: float = 0.0
var shown_worst: float = 0.0
var last_phys: int = 0
var last_drawn: int = 0
var steps_per_frame: float = 0.0
var prof_last_phys: int = 0
var phys_sum: float = 0.0
var script_sum: float = 0.0
var samples: int = 0
var avg_phys_ms: float = 0.0
var avg_script_ms: float = 0.0


func _ready() -> void:
    layer = 5
    process_mode = Node.PROCESS_MODE_ALWAYS
    label = Label.new()
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(label)
    HudUtil.place(label, "top_center", 0.0, 88.0, 12, Color(1.0, 1.0, 1.0, 0.75))
    label.add_theme_constant_override("outline_size", 3)
    label.anchor_left = 0.0
    label.anchor_right = 0.0
    label.anchor_top = 0.0
    label.anchor_bottom = 0.0
    label.grow_horizontal = Control.GROW_DIRECTION_END
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
    label.size = Vector2.ZERO
    label.position = Vector2(12.0, 44.0)
    var box := StyleBoxFlat.new()
    box.bg_color = Color(0.0, 0.0, 0.0, 0.6)
    box.set_corner_radius_all(6)
    box.content_margin_left = 10.0
    box.content_margin_right = 10.0
    box.content_margin_top = 6.0
    box.content_margin_bottom = 6.0
    label.add_theme_stylebox_override("normal", box)
    label.visible = false
    last_phys = Engine.get_physics_frames()
    last_drawn = Engine.get_frames_drawn()


func _process(delta: float) -> void:
    if not label.visible:
        worst_ms = 0.0
        phys_sum = 0.0
        script_sum = 0.0
        samples = 0
        elapsed = 0.0
        last_phys = Engine.get_physics_frames()
        last_drawn = Engine.get_frames_drawn()
        prof_last_phys = last_phys
        EnemyScript.prof.clear()
        return
    worst_ms = maxf(worst_ms, delta * 1000.0)
    phys_sum += float(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS))
    script_sum += float(Performance.get_monitor(Performance.TIME_PROCESS))
    samples += 1
    elapsed += delta
    if elapsed < REFRESH:
        return
    elapsed = 0.0
    shown_worst = worst_ms
    avg_phys_ms = phys_sum / maxf(1.0, float(samples)) * 1000.0
    avg_script_ms = script_sum / maxf(1.0, float(samples)) * 1000.0
    phys_sum = 0.0
    script_sum = 0.0
    samples = 0
    worst_ms = 0.0
    var phys: int = Engine.get_physics_frames()
    var drawn: int = Engine.get_frames_drawn()
    steps_per_frame = float(phys - last_phys) / maxf(1.0, float(drawn - last_drawn))
    last_phys = phys
    last_drawn = drawn
    label.text = build_text() + "\n" + prof_line()


func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == KEY_K or event.physical_keycode == KEY_F10):
        label.visible = not label.visible


func count_zombies() -> int:
    if combat == null:
        combat = get_parent().get_node_or_null("Combat")
    if combat == null:
        return 0
    var count: int = 0
    for e in combat.get("enemies"):
        if is_instance_valid(e):
            count += 1
    return count


func prof_line() -> String:
    var phys: int = Engine.get_physics_frames()
    var steps: float = maxf(1.0, float(phys - prof_last_phys))
    prof_last_phys = phys
    var prof: Dictionary = EnemyScript.prof
    var keys: Array = prof.keys()
    keys.sort_custom(func(a, b): return int(prof[a]) > int(prof[b]))
    var parts: Array = []
    var sum_ms: float = 0.0
    for k in keys:
        var ms: float = float(prof[k]) / 1000.0 / steps
        sum_ms += ms
        parts.append("%s %.1f" % [String(k), ms])
    prof.clear()
    return "скрипты зомби %.1f мс/шаг: %s" % [sum_ms, " | ".join(PackedStringArray(parts))]


func build_text() -> String:
    var fps: int = int(Engine.get_frames_per_second())
    var frame_ms: float = 1000.0 / maxf(1.0, float(fps))
    var script_ms: float = avg_script_ms
    var physics_ms: float = avg_phys_ms
    var nav_ms: float = float(Performance.get_monitor(Performance.TIME_NAVIGATION_PROCESS)) * 1000.0
    var calls: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
    var objects: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
    var tris: float = float(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)) / 1000.0
    var nodes: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
    var bodies: int = int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS))
    var pairs: int = int(Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS))
    var ram: float = float(Performance.get_monitor(Performance.MEMORY_STATIC)) / 1048576.0
    var vram: float = float(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)) / 1048576.0
    var line1: String = "FPS %d | кадр %.1f мс (худший %.0f) | скрипты %.1f мс | физика %.1f мс/шаг" % [fps, frame_ms, shown_worst, script_ms, physics_ms]
    var line2: String = "шагов физики на кадр %.1f (норма 1) | тел %d | пар %d | навигация %.1f мс" % [steps_per_frame, bodies, pairs, nav_ms]
    var line3: String = "вызовы %d | объекты %d | треуг. %.0fk | узлы %d | зомби %d" % [calls, objects, tris, nodes, count_zombies()]
    var line4: String = "ОЗУ %.0f МБ | видео %.0f МБ" % [ram, vram]
    return line1 + "\n" + line2 + "\n" + line3 + "\n" + line4
