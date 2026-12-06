extends Node

const SB = preload("res://world/generator/street_build.gd")
const CELL_SIZE := 12.0
const START_X := 4
const WEAPON_WORDS := ["pistol", "weapon", "gun", "viewmodel", "arms", "rifle", "shotgun", "carbine", "smg"]

var marks: Array = []
var nodes: Array = []
var hud: Label
var finger_mode: bool = false
var hand: Node3D = null
var hidden_nodes: Array = []
var last_toggle: int = 0
var pts: Array = []
var trash: Array = []
var saved_fov: float = 75.0
var mouse_actions: Array = []
var wrote_once: bool = false
var gen_cache: Object = null
var note_edit: LineEdit = null
var note_idx: int = -1
var session_id: String = Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
var log_path: String = ""
var shot_dir: String = ""
var log_prefix: String = ""


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    process_priority = 1000
    var root_dir: String = ProjectSettings.globalize_path("res://")
    log_path = root_dir.path_join("finger_log.txt")
    shot_dir = root_dir.path_join("finger_shots")
    if FileAccess.file_exists(log_path):
        log_prefix = ""
    var layer := CanvasLayer.new()
    layer.layer = 100
    add_child(layer)
    hud = Label.new()
    hud.position = Vector2(8, 8)
    hud.add_theme_color_override("font_color", Color(1, 0.2, 0.2))
    hud.visible = false
    layer.add_child(hud)
    note_edit = LineEdit.new()
    note_edit.placeholder_text = "Что не так в этой точке? Enter - сохранить, Esc - пропустить"
    note_edit.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
    note_edit.offset_left = -380.0
    note_edit.offset_right = 380.0
    note_edit.offset_top = -130.0
    note_edit.offset_bottom = -90.0
    note_edit.visible = false
    note_edit.text_submitted.connect(finish_note)
    layer.add_child(note_edit)
    refresh_hud()


func _exit_tree() -> void:
    write_out()


func refresh_hud() -> void:
    hud.text = "ПАЛЕЦ: меток %d | ЛКМ - поставить, ПКМ - убрать, СКМ - вернуть, 0 - выйти" % marks.size()


func _input(event: InputEvent) -> void:
    if note_edit != null and note_edit.visible:
        if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
            finish_note("")
            get_viewport().set_input_as_handled()
        return
    if finger_mode and is_weapon_switch(event):
        finger_mode = false
        hud.visible = false
        print("FINGER off (weapon)")
        exit_for_weapon_switch()
        return
    if event is InputEventKey and event.pressed and not event.echo:
        if event.keycode == KEY_0 or event.keycode == KEY_KP_0:
            var now: int = Time.get_ticks_msec()
            if now - last_toggle > 250:
                last_toggle = now
                toggle()
            get_viewport().set_input_as_handled()
            return
    if not finger_mode or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
        return
    if event is InputEventMouseButton:
        if event.button_index == MOUSE_BUTTON_LEFT:
            if event.pressed:
                mark()
            get_viewport().set_input_as_handled()
        elif event.button_index == MOUSE_BUTTON_RIGHT:
            if event.pressed:
                undo()
            get_viewport().set_input_as_handled()
        elif event.button_index == MOUSE_BUTTON_MIDDLE:
            if event.pressed:
                restore_mark()
            get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
    var cam := get_viewport().get_camera_3d()
    var captured: bool = Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
    if is_instance_valid(hand):
        hand.visible = captured
        if cam != null:
            hand.global_transform = cam.global_transform * hand_local()
    if finger_mode:
        if cam != null:
            cam.fov = saved_fov
        for a in mouse_actions:
            Input.action_release(a)


func hand_local() -> Transform3D:
    var b := Basis.from_euler(Vector3(deg_to_rad(4.0), deg_to_rad(-6.0), deg_to_rad(-8.0)))
    return Transform3D(b, Vector3(0.20, -0.20, -0.50))


func lock_view() -> void:
    var cam := get_viewport().get_camera_3d()
    if cam != null:
        saved_fov = cam.fov
    mouse_actions.clear()
    for a in InputMap.get_actions():
        var an: String = String(a)
        if an.begins_with("ui_"):
            continue
        for ev in InputMap.action_get_events(a):
            if ev is InputEventMouseButton and (ev.button_index == MOUSE_BUTTON_LEFT or ev.button_index == MOUSE_BUTTON_RIGHT):
                mouse_actions.append(a)
                break


func toggle() -> void:
    finger_mode = not finger_mode
    print("FINGER ", "on" if finger_mode else "off")
    hud.visible = finger_mode
    if finger_mode:
        lock_view()
        build_hand()
        hide_weapons()
    else:
        leave_finger(true)


func leave_finger(restore: bool) -> void:
    if is_instance_valid(hand):
        hand.queue_free()
    hand = null
    if restore:
        for nd in hidden_nodes:
            if is_instance_valid(nd):
                nd.visible = true
    hidden_nodes.clear()


func is_weapon_switch(event: InputEvent) -> bool:
    if event is InputEventKey and event.pressed and not event.echo:
        var k: int = event.keycode
        if (k >= KEY_1 and k <= KEY_9) or (k >= KEY_KP_1 and k <= KEY_KP_9):
            return true
    if event is InputEventMouseButton and event.pressed:
        if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
            return true
    for a in InputMap.get_actions():
        var an: String = String(a).to_lower()
        if an.begins_with("ui_"):
            continue
        for w in ["weapon", "slot", "switch", "pistol", "rifle", "shotgun"]:
            if an.contains(w) and event.is_action_pressed(a):
                return true
    return false


func exit_for_weapon_switch() -> void:
    var saved: Array = hidden_nodes.duplicate()
    var parents: Array = []
    for nd in saved:
        if is_instance_valid(nd) and not parents.has(nd.get_parent()):
            parents.append(nd.get_parent())
    leave_finger(false)
    await get_tree().process_frame
    await get_tree().process_frame
    for par in parents:
        if not is_instance_valid(par):
            continue
        var any_visible: bool = false
        for ch in par.get_children():
            if ch is Node3D and ch.visible and not String(ch.name).begins_with("finger"):
                any_visible = true
        if any_visible:
            continue
        for nd in saved:
            if is_instance_valid(nd) and nd.get_parent() == par:
                nd.visible = true


func weapon_like(nm: String) -> bool:
    var low: String = nm.to_lower()
    for w in WEAPON_WORDS:
        if low.contains(w):
            return true
    return false


func hide_weapons() -> void:
    var cam := get_viewport().get_camera_3d()
    if cam == null:
        return
    var root: Node = cam.get_parent()
    if root == null:
        root = cam
    scan_hide(root)


func scan_hide(node: Node) -> void:
    for ch in node.get_children():
        if ch == hand:
            continue
        if ch is Node3D and ch.visible and weapon_like(String(ch.name)):
            ch.visible = false
            hidden_nodes.append(ch)
        else:
            scan_hide(ch)


func hand_box(parent: Node3D, size: Vector3, pos: Vector3, rot: Vector3, color: Color) -> void:
    var mi := MeshInstance3D.new()
    var bm := BoxMesh.new()
    bm.size = size
    mi.mesh = bm
    var mt := StandardMaterial3D.new()
    mt.albedo_color = color
    mt.roughness = 0.8
    mi.material_override = mt
    mi.position = pos
    mi.rotation_degrees = rot
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    parent.add_child(mi)


func build_hand() -> void:
    var cam := get_viewport().get_camera_3d()
    if cam == null:
        return
    var skin := Color(0.86, 0.66, 0.52)
    var sleeve := Color(0.20, 0.28, 0.36)
    hand = Node3D.new()
    hand.name = "finger_hand"
    hand.position = Vector3(0.20, -0.20, -0.50)
    hand.rotation_degrees = Vector3(4.0, -6.0, -8.0)
    cam.add_child(hand)
    hand.top_level = true
    hand_box(hand, Vector3(0.09, 0.09, 0.12), Vector3(0.0, 0.0, 0.0), Vector3.ZERO, skin)
    hand_box(hand, Vector3(0.024, 0.024, 0.20), Vector3(-0.02, 0.026, -0.16), Vector3.ZERO, skin)
    hand_box(hand, Vector3(0.024, 0.07, 0.024), Vector3(-0.035, 0.075, -0.02), Vector3(0.0, 0.0, 12.0), skin)
    hand_box(hand, Vector3(0.085, 0.03, 0.045), Vector3(0.005, -0.03, -0.07), Vector3.ZERO, skin)
    hand_box(hand, Vector3(0.095, 0.10, 0.40), Vector3(0.03, -0.05, 0.26), Vector3(-8.0, 0.0, 0.0), sleeve)


func seed_info() -> String:
    var parts: Array = []
    parts.append("cmdline=%s" % [OS.get_cmdline_user_args()])
    var main: Node = get_tree().root.get_node_or_null("Main")
    var targets: Array = []
    if main != null:
        targets.append(main)
        var mr: Node = main.get_node_or_null("MapRoot")
        if mr != null:
            targets.append(mr)
    for t in targets:
        for pr in t.get_property_list():
            var nm: String = String(pr["name"])
            if nm.to_lower().contains("seed"):
                parts.append("%s.%s=%s" % [t.name, nm, str(t.get(nm))])
        for mk in t.get_meta_list():
            if String(mk).to_lower().contains("seed"):
                parts.append("%s meta %s=%s" % [t.name, mk, str(t.get_meta(mk))])
    return "СИД: " + " | ".join(parts)


func write_out() -> void:
    if marks.is_empty() and not wrote_once:
        return
    wrote_once = true
    var section: String = "######## СЕССИЯ %s ########\n%s\n\n%s\n" % [session_id, seed_info(), "\n\n".join(marks)]
    var full: String = section
    if log_prefix != "":
        full = log_prefix.rstrip("\n") + "\n\n" + section
    var f := FileAccess.open(log_path, FileAccess.WRITE)
    if f != null:
        f.store_string(full)
        f.close()
    var t := FileAccess.open("/tmp/finger.txt", FileAccess.WRITE)
    if t != null:
        t.store_string(section)
        t.close()
    DisplayServer.clipboard_set(section)


func undo() -> void:
    if marks.is_empty():
        return
    var txt: String = String(marks.pop_back())
    var pp: Vector3 = pts.pop_back()
    trash.append({"text": txt, "pt": pp})
    var pair: Array = nodes.pop_back()
    for nd in pair:
        if is_instance_valid(nd):
            nd.queue_free()
    refresh_hud()
    write_out()


func restore_mark() -> void:
    if trash.is_empty():
        return
    var d: Dictionary = trash.pop_back()
    var n: int = marks.size() + 1
    var txt: String = String(d["text"])
    var nl: int = txt.find("\n")
    if nl >= 0:
        txt = "=== МЕТКА %d ===" % n + txt.substr(nl)
    txt += "\n(метка восстановлена после удаления)"
    marks.append(txt)
    pts.append(d["pt"])
    nodes.append(make_marker(d["pt"], n))
    refresh_hud()
    write_out()


func make_marker(pt: Vector3, n: int) -> Array:
    var sph := MeshInstance3D.new()
    var sm := SphereMesh.new()
    sm.radius = 0.1
    sm.height = 0.2
    var mt := StandardMaterial3D.new()
    mt.albedo_color = Color(1, 0, 0)
    mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mt.no_depth_test = true
    sph.mesh = sm
    sph.material_override = mt
    sph.name = "finger_marker"
    sph.top_level = true
    add_child(sph)
    sph.global_position = pt
    var lb := Label3D.new()
    lb.text = str(n)
    lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    lb.no_depth_test = true
    lb.pixel_size = 0.004
    lb.font_size = 96
    lb.modulate = Color(1, 0.1, 0.1)
    lb.name = "finger_label"
    lb.top_level = true
    add_child(lb)
    lb.global_position = pt + Vector3(0.0, 0.3, 0.0)
    return [sph, lb]


func mark() -> void:
    var vp := get_viewport()
    var cam := vp.get_camera_3d()
    if cam == null:
        return
    var center := vp.get_visible_rect().size * 0.5
    var origin := cam.project_ray_origin(center)
    var dir := cam.project_ray_normal(center)
    var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * 200.0)
    var hit: Dictionary = cam.get_world_3d().direct_space_state.intersect_ray(q)
    var n: int = marks.size() + 1
    var shot_name: String = "%s_%d.png" % [session_id, n]
    var L: Array = []
    L.append("=== МЕТКА %d ===" % n)
    L.append("КАМЕРА: pos=%s dir=%s" % [origin, dir])
    L.append("СКРИНШОТ: finger_shots/%s" % shot_name)
    var pt: Vector3 = origin + dir * 3.0
    if hit.is_empty():
        L.append("ЛУЧ: ничего не задел")
    else:
        pt = hit["position"]
        var col: Node = hit["collider"]
        var cx: int = roundi(pt.x / CELL_SIZE) + START_X
        var cy: int = roundi(-pt.z / CELL_SIZE)
        var lx: float = pt.x - float(cx - START_X) * CELL_SIZE
        var lz: float = pt.z + float(cy) * CELL_SIZE
        L.append("МЕСТО: точка=%s нормаль=%s" % [pt, hit["normal"]])
        L.append("МЕСТО: клетка сетки=(%d,%d) локально x=%.2f z=%.2f (края +-6)" % [cx, cy, lx, lz])
        cell_info(L, pt, hit["normal"])
        L.append("ОБЪЕКТ: коллайдер=%s класс=%s" % [col.get_path(), col.get_class()])
        if col is CollisionObject3D:
            L.append("  layer=%d mask=%d" % [col.collision_layer, col.collision_mask])
        for ch in col.get_children():
            if ch is CollisionShape3D and ch.shape != null:
                if ch.shape is BoxShape3D:
                    var bx: BoxShape3D = ch.shape
                    var lp: Vector3 = ch.global_transform.affine_inverse() * pt
                    var h: Vector3 = bx.size * 0.5 + Vector3(0.15, 0.15, 0.15)
                    if absf(lp.x) <= h.x and absf(lp.y) <= h.y and absf(lp.z) <= h.z:
                        L.append("  shape Box size=%s центр=%s" % [bx.size, ch.global_position])
                else:
                    L.append("  shape %s центр=%s" % [ch.shape.get_class(), ch.global_position])
        L.append("ВИДИМЫЕ МЕШИ в точке:")
        scan(get_tree().root, pt, L)
    marks.append("\n".join(L))
    pts.append(pt)

    nodes.append(make_marker(pt, n))
    refresh_hud()
    write_out()
    await RenderingServer.frame_post_draw
    DirAccess.make_dir_recursive_absolute(shot_dir)
    var img: Image = vp.get_texture().get_image()
    img.save_png(shot_dir.path_join(shot_name))
    begin_note(n - 1)


func begin_note(idx: int) -> void:
    if idx < 0 or idx >= marks.size():
        return
    note_idx = idx
    note_edit.text = ""
    note_edit.visible = true
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    get_tree().paused = true
    note_edit.grab_focus()


func finish_note(text: String) -> void:
    if note_idx >= 0 and note_idx < marks.size() and text.strip_edges() != "":
        marks[note_idx] = String(marks[note_idx]) + "\nКОММЕНТАРИЙ: " + text.strip_edges()
        write_out()
    note_idx = -1
    note_edit.visible = false
    note_edit.release_focus()
    get_tree().paused = false
    Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func cell_of(p: Vector3) -> Vector2i:
    return Vector2i(roundi(p.x / CELL_SIZE) + START_X, roundi(-p.z / CELL_SIZE))


func describe_cell(g: Object, c: Vector2i) -> String:
    var sk: Dictionary = g.get("skind")
    var txt: String = "(%d,%d) вид=%s" % [c.x, c.y, String(sk.get(c, "-"))]
    if SB.has_building(g, c):
        var lk: Dictionary = SB.building_look(g, c)
        txt += " здание: высота=%s цвет=%s id=%s" % [lk["height"], lk["color"], SB.building_id_of(g, c)]
    return txt


func cell_info(L: Array, pt: Vector3, nrm: Vector3) -> void:
    var g: Object = find_gen()
    if g == null or g.get("skind") == null:
        L.append("КЛЕТКИ: генератор с skind не найден")
        return
    L.append("КЛЕТКА перед гранью: " + describe_cell(g, cell_of(pt + nrm * 0.3)))
    L.append("КЛЕТКА за гранью: " + describe_cell(g, cell_of(pt - nrm * 0.3)))


func scan(node: Node, pt: Vector3, L: Array) -> void:
    if node.name.begins_with("finger"):
        return
    if node is MeshInstance3D:
        var mi: MeshInstance3D = node
        if mi.is_visible_in_tree() and mi.mesh != null:
            var ab: AABB = mi.global_transform * mi.mesh.get_aabb()
            if ab.grow(0.08).has_point(pt):
                var mat: Material = mi.material_override
                if mat == null:
                    mat = mi.get_active_material(0)
                var cs: String = "-"
                if mat is StandardMaterial3D:
                    cs = str(mat.albedo_color)
                L.append("  MESH %s cls=%s aabb=%s цвет=%s" % [mi.get_path(), mi.mesh.get_class(), ab, cs])
    elif node is MultiMeshInstance3D:
        var mm: MultiMeshInstance3D = node
        if mm.is_visible_in_tree() and mm.multimesh != null and mm.multimesh.mesh != null:
            var mab: AABB = mm.multimesh.mesh.get_aabb()
            var found: int = 0
            for i in range(mm.multimesh.instance_count):
                var xf: Transform3D = mm.global_transform * mm.multimesh.get_instance_transform(i)
                var ib: AABB = xf * mab
                if ib.grow(0.08).has_point(pt):
                    found += 1
                    if found <= 8:
                        var ic: String = "-"
                        if mm.multimesh.use_colors:
                            ic = str(mm.multimesh.get_instance_color(i))
                        L.append("  MULTI %s #%d aabb=%s цвет=%s" % [mm.get_path(), i, ib, ic])
    for ch in node.get_children():
        scan(ch, pt, L)


func find_gen() -> Object:
    if gen_cache != null and is_instance_valid(gen_cache):
        return gen_cache
    var main: Node = get_tree().root.get_node_or_null("Main")
    if main == null:
        return null
    var cands: Array = [main]
    cands.append_array(main.get_children())
    for o in cands:
        if o.get("skind") != null:
            gen_cache = o
            return o
        for pr in o.get_property_list():
            if int(pr["type"]) == TYPE_OBJECT:
                var v: Variant = o.get(String(pr["name"]))
                if v is Object and is_instance_valid(v) and v.get("skind") != null:
                    gen_cache = v
                    return v
    return null
