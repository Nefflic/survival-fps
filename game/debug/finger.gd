extends Node

const SB = preload("res://world/generator/street_build.gd")
const CELL_SIZE := 12.0
const START_X := 4
const MAX_AREA := 16
const WEAPON_WORDS := ["pistol", "weapon", "gun", "viewmodel", "arms", "rifle", "shotgun", "carbine", "smg"]

var marks: Array = []
var nodes: Array = []
var hud: Label
var finger_mode: bool = false
var area_mode: bool = false
var area_has_a: bool = false
var area_a: Vector2i = Vector2i.ZERO
var area_pa: Vector3 = Vector3.ZERO
var area_nodes: Array = []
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
var log_prefix: String = ""
var fcross: CanvasLayer = null
var cross_hidden: bool = false
var tri_cache: Dictionary = {}
var wcross: Control = null
var wcross_hidden: bool = false
const AREA_PAD_Y := 0.5
const AREA_DIST := 1.0
var area_cursor: MeshInstance3D = null
var area_fill: MeshInstance3D = null
var area_tick: float = 0.0
var area_cur_pt: Vector3 = Vector3.ZERO
var area_cur_ok: bool = false
var quiet_ray: bool = false


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    process_priority = 1000
    var root_dir: String = ProjectSettings.globalize_path("res://")
    log_path = root_dir.path_join("finger_log.txt")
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


func find_weapon_cross() -> Control:
    var cam := get_viewport().get_camera_3d()
    if cam == null:
        return null
    var c: Vector2 = get_viewport().get_visible_rect().size * 0.5
    var stack: Array = [cam]
    while not stack.is_empty():
        var nd: Node = stack.pop_back()
        for ch in nd.get_children():
            stack.append(ch)
        if nd is Control:
            var ct: Control = nd
            var r: Rect2 = ct.get_global_rect()
            if r.size.x >= 4.0 and r.size.x <= 40.0 and r.size.y >= 4.0 and r.size.y <= 40.0 and ct.get_child_count() >= 2 and r.grow(30.0).has_point(c):
                return ct
    return null


func update_cross(on: bool) -> void:
    if fcross == null:
        fcross = CanvasLayer.new()
        fcross.name = "FingerCross"
        fcross.layer = 100
        add_child(fcross)
        var root := Control.new()
        root.set_anchors_preset(Control.PRESET_FULL_RECT)
        root.mouse_filter = Control.MOUSE_FILTER_IGNORE
        fcross.add_child(root)
        var specs: Array = [
            [Vector2(12, 4), Color(0, 0, 0, 0.9)],
            [Vector2(4, 12), Color(0, 0, 0, 0.9)],
            [Vector2(8, 2), Color(1.0, 0.9, 0.1)],
            [Vector2(2, 8), Color(1.0, 0.9, 0.1)],
        ]
        for sp in specs:
            var sz: Vector2 = sp[0]
            var r := ColorRect.new()
            r.color = sp[1]
            r.mouse_filter = Control.MOUSE_FILTER_IGNORE
            r.anchor_left = 0.5
            r.anchor_right = 0.5
            r.anchor_top = 0.5
            r.anchor_bottom = 0.5
            r.offset_left = -sz.x * 0.5
            r.offset_right = sz.x * 0.5
            r.offset_top = -sz.y * 0.5
            r.offset_bottom = sz.y * 0.5
            root.add_child(r)
    fcross.visible = on
    for gc in get_tree().get_nodes_in_group("crosshair"):
        if gc is CanvasItem:
            if on:
                gc.modulate.a = 0.15
                cross_hidden = true
            elif cross_hidden:
                gc.modulate.a = 1.0
    if on:
        if wcross == null or not is_instance_valid(wcross):
            wcross = find_weapon_cross()
        if wcross != null:
            wcross.modulate.a = 0.0
            wcross_hidden = true
    elif wcross_hidden:
        if wcross != null and is_instance_valid(wcross):
            wcross.modulate.a = 1.0
        wcross_hidden = false
    if not on:
        cross_hidden = false


func refresh_hud() -> void:
    if area_mode:
        var which: String = "B" if area_has_a else "A"
        hud.text = "ОБЛАСТЬ: ЛКМ - угол %s, ПКМ - отмена угла/метки, V/M - обычный режим, 0 - выйти" % which
    else:
        hud.text = "ПАЛЕЦ: меток %d | ЛКМ - поставить, ПКМ - убрать, СКМ - вернуть, V/M - область, 0 - выйти" % marks.size()


func flash(msg: String) -> void:
    hud.text = "ПАЛЕЦ: " + msg
    await get_tree().create_timer(1.5, true).timeout
    refresh_hud()


func make_cursor() -> void:
    if is_instance_valid(area_cursor):
        return
    var sph := MeshInstance3D.new()
    var sm := SphereMesh.new()
    sm.radius = 0.06
    sm.height = 0.12
    var mt := StandardMaterial3D.new()
    mt.albedo_color = Color(1.0, 0.9, 0.1)
    mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mt.no_depth_test = true
    sph.mesh = sm
    sph.material_override = mt
    sph.name = "finger_cursor"
    sph.top_level = true
    sph.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(sph)
    area_cursor = sph


func drop_cursor() -> void:
    if is_instance_valid(area_cursor):
        area_cursor.queue_free()
    area_cursor = null


func make_fill() -> MeshInstance3D:
    var bm := BoxMesh.new()
    bm.size = Vector3.ONE
    var mt := StandardMaterial3D.new()
    mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mt.albedo_color = Color(1.0, 0.9, 0.1, 0.25)
    mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    mt.cull_mode = BaseMaterial3D.CULL_DISABLED
    var mi := MeshInstance3D.new()
    mi.mesh = bm
    mi.material_override = mt
    mi.name = "finger_area_fill"
    mi.top_level = true
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(mi)
    area_fill = mi
    return mi


func area_box(a: Vector3, b: Vector3) -> AABB:
    var lo := Vector3(minf(a.x, b.x), minf(a.y, b.y) - AREA_PAD_Y, minf(a.z, b.z))
    var hi := Vector3(maxf(a.x, b.x), maxf(a.y, b.y) + AREA_PAD_Y, maxf(a.z, b.z))
    return AABB(lo, hi - lo)


func update_area_live(delta: float) -> void:
    var cam := get_viewport().get_camera_3d()
    area_cur_pt = cam.global_position - cam.global_transform.basis.z * AREA_DIST
    area_cur_ok = true
    make_cursor()
    area_cursor.visible = area_cur_ok
    if area_cur_ok:
        area_cursor.global_position = area_cur_pt
    if area_has_a and area_cur_ok and is_instance_valid(area_fill):
        var bx: AABB = area_box(area_pa, area_cur_pt)
        var sz: Vector3 = bx.size.max(Vector3(0.05, 0.05, 0.05))
        area_fill.global_transform = Transform3D(Basis.from_scale(sz), bx.get_center())


func append_inside(L: Array, a: Vector3, b: Vector3) -> void:
    var box: AABB = area_box(a, b)
    var cam := get_viewport().get_camera_3d()
    var found: Array = []
    var stack: Array = [get_tree().root]
    while not stack.is_empty():
        var nd: Node = stack.pop_back()
        if nd == self or (cam != null and nd == cam):
            continue
        for ch in nd.get_children():
            stack.append(ch)
        if nd is MeshInstance3D:
            var mi: MeshInstance3D = nd
            if mi.mesh == null or mi.mesh is ImmediateMesh or not mi.is_visible_in_tree():
                continue
            var wb: AABB = mi.global_transform * mi.mesh.get_aabb()
            if box.encloses(wb):
                var col: String = ""
                if mi.material_override is StandardMaterial3D:
                    col = str((mi.material_override as StandardMaterial3D).albedo_color)
                found.append("  MESH %s aabb=%s цвет=%s" % [mi.get_path(), wb, col])
        elif nd is MultiMeshInstance3D:
            var mm: MultiMesh = (nd as MultiMeshInstance3D).multimesh
            if mm == null or mm.mesh == null or not (nd as Node3D).is_visible_in_tree():
                continue
            var gt: Transform3D = (nd as Node3D).global_transform
            var ma: AABB = mm.mesh.get_aabb()
            var cnt: int = 0
            for i in range(mm.instance_count):
                var ib: AABB = gt * mm.get_instance_transform(i) * ma
                if box.encloses(ib):
                    cnt += 1
            if cnt > 0:
                var src: String = String(nd.get_meta("src")) if nd.has_meta("src") else ""
                found.append("  MULTI %s внутри=%d из %d ИСТОЧНИК=%s" % [nd.get_path(), cnt, mm.instance_count, src])
    L.append("ОБЪЕКТЫ ЦЕЛИКОМ В БОКСЕ: %d, бокс=%s" % [found.size(), box])
    for i in range(mini(found.size(), 60)):
        L.append(found[i])
    if found.size() > 60:
        L.append("  ... ещё %d" % (found.size() - 60))


func reset_area() -> void:
    for nd in area_nodes:
        if is_instance_valid(nd):
            nd.queue_free()
    area_nodes.clear()
    area_fill = null
    area_has_a = false


func _input(event: InputEvent) -> void:
    if note_edit != null and note_edit.visible:
        if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
            finish_note("")
            get_viewport().set_input_as_handled()
        return
    if finger_mode and is_weapon_switch(event):
        finger_mode = false
        area_mode = false
        reset_area()
        hud.visible = false
        print("FINGER off (weapon)")
        exit_for_weapon_switch()
        return
    if event is InputEventKey and event.pressed and not event.echo:
        if finger_mode and (event.keycode == KEY_V or event.keycode == KEY_M):
            area_mode = not area_mode
            reset_area()
            refresh_hud()
            get_viewport().set_input_as_handled()
            return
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
                if area_mode:
                    area_click()
                else:
                    mark()
            get_viewport().set_input_as_handled()
        elif event.button_index == MOUSE_BUTTON_RIGHT:
            if event.pressed:
                if area_has_a:
                    reset_area()
                    refresh_hud()
                else:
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
    update_cross(finger_mode and captured)
    if finger_mode and area_mode and captured and cam != null:
        update_area_live(_delta)
    elif area_cursor != null:
        drop_cursor()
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
        refresh_hud()
    else:
        area_mode = false
        reset_area()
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
    var gg: Object = find_gen()
    if gg != null:
        for pr2 in gg.get_property_list():
            var nm2: String = String(pr2["name"])
            if nm2.to_lower().contains("seed"):
                parts.append("gen.%s=%s" % [nm2, str(gg.get(nm2))])
        var rr: Variant = gg.get("rng")
        if rr is RandomNumberGenerator:
            parts.append("gen.rng.seed=%s" % [str((rr as RandomNumberGenerator).seed)])
        for mk2 in gg.get_meta_list():
            if String(mk2).to_lower().contains("seed"):
                parts.append("gen meta %s=%s" % [mk2, str(gg.get_meta(mk2))])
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
    var group: Array = nodes.pop_back()
    for nd in group:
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
    var word: String = "ОБЛАСТЬ" if txt.begins_with("=== ОБЛАСТЬ") else "МЕТКА"
    var nl: int = txt.find("\n")
    if nl >= 0:
        txt = "=== %s %d ===" % [word, n] + txt.substr(nl)
    txt += "\n(метка восстановлена после удаления, без обводки)"
    marks.append(txt)
    pts.append(d["pt"])
    nodes.append(make_marker(d["pt"], n))
    refresh_hud()
    write_out()


func make_label(pos: Vector3, text: String) -> Label3D:
    var lb := Label3D.new()
    lb.text = text
    lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    lb.no_depth_test = true
    lb.pixel_size = 0.004
    lb.font_size = 96
    lb.modulate = Color(1, 0.1, 0.1)
    lb.name = "finger_label"
    lb.top_level = true
    add_child(lb)
    lb.global_position = pos
    return lb


func make_marker(pt: Vector3, n: int, label_text: String = "") -> Array:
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
    var txt: String = label_text if label_text != "" else str(n)
    var lb: Label3D = make_label(pt + Vector3(0.0, 0.3, 0.0), txt)
    return [sph, lb]


func wire_box(xf: Transform3D, size: Vector3, color: Color) -> MeshInstance3D:
    var im := ImmediateMesh.new()
    var h: Vector3 = size * 0.5
    var corners: Array = []
    for i in range(8):
        corners.append(Vector3(h.x if (i & 1) != 0 else -h.x, h.y if (i & 2) != 0 else -h.y, h.z if (i & 4) != 0 else -h.z))
    im.surface_begin(Mesh.PRIMITIVE_LINES)
    for i in range(8):
        for b in [1, 2, 4]:
            if (i & b) == 0:
                im.surface_add_vertex(corners[i])
                im.surface_add_vertex(corners[i | b])
    im.surface_end()
    var mt := StandardMaterial3D.new()
    mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mt.albedo_color = color
    mt.no_depth_test = true
    var mi := MeshInstance3D.new()
    mi.mesh = im
    mi.material_override = mt
    mi.name = "finger_outline"
    mi.top_level = true
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(mi)
    mi.global_transform = xf
    return mi


func cell_height(g: Object, c: Vector2i) -> float:
    if g != null and SB.has_building(g, c):
        return maxf(float(SB.building_look(g, c)["height"]), 0.3)
    return 0.3


func cell_wire(g: Object, c: Vector2i, color: Color) -> MeshInstance3D:
    var h: float = cell_height(g, c)
    var ctr := Vector3(float(c.x - START_X) * CELL_SIZE, h * 0.5, -float(c.y) * CELL_SIZE)
    return wire_box(Transform3D(Basis.IDENTITY, ctr), Vector3(CELL_SIZE, h, CELL_SIZE), color)


func shape_wire(shp: CollisionShape3D, color: Color) -> MeshInstance3D:
    var sh: Shape3D = shp.shape
    if sh == null:
        return null
    var ab := AABB(Vector3(-0.5, -0.5, -0.5), Vector3.ONE)
    if sh is BoxShape3D:
        var s: Vector3 = (sh as BoxShape3D).size
        ab = AABB(-s * 0.5, s)
    else:
        var dm: Mesh = sh.get_debug_mesh()
        if dm == null:
            return null
        ab = dm.get_aabb()
    var xf: Transform3D = shp.global_transform * Transform3D(Basis.IDENTITY, ab.get_center())
    return wire_box(xf, ab.size, color)


func ignore_collider(col: Object) -> bool:
    if col is CharacterBody3D:
        return true
    if col is Node:
        var nm: String = String((col as Node).name)
        if nm.begins_with("finger") or weapon_like(nm):
            return true
    return false


func marker_ids() -> Dictionary:
    var ids: Dictionary = {}
    var src: Array = []
    src.append_array(nodes)
    src.append(area_nodes)
    for e in src:
        if e is Array:
            for x in e:
                if is_instance_valid(x) and x is Object:
                    ids[(x as Object).get_instance_id()] = true
        elif is_instance_valid(e) and e is Object:
            ids[(e as Object).get_instance_id()] = true
    return ids


func mesh_ray_hit(origin: Vector3, dir: Vector3) -> Dictionary:
    var cam := get_viewport().get_camera_3d()
    var best: Dictionary = {}
    var best_d: float = 400.0
    var n_mesh: int = 0
    var n_aabb: int = 0
    var classes: Dictionary = {}
    var skip: Dictionary = marker_ids()
    var stack: Array = [get_tree().root]
    while not stack.is_empty():
        var nd: Node = stack.pop_back()
        if nd == self or (cam != null and nd == cam) or skip.has(nd.get_instance_id()):
            continue
        for ch in nd.get_children():
            stack.append(ch)
        if not (nd is MeshInstance3D):
            continue
        var mi: MeshInstance3D = nd
        if mi.mesh == null or mi.mesh is ImmediateMesh or not mi.is_visible_in_tree():
            continue
        n_mesh += 1
        var cn: String = mi.mesh.get_class()
        classes[cn] = int(classes.get(cn, 0)) + 1
        var inv: Transform3D = mi.global_transform.affine_inverse()
        var from_l: Vector3 = inv * origin
        var dir_l: Vector3 = (inv.basis * dir).normalized()
        var box: AABB = mi.mesh.get_aabb().grow(0.05)
        if not box.has_point(from_l) and box.intersects_ray(from_l, dir_l) == null:
            continue
        n_aabb += 1
        var iid: int = mi.get_instance_id()
        if not tri_cache.has(iid):
            tri_cache[iid] = mi.mesh.generate_triangle_mesh()
        var tm: TriangleMesh = tri_cache[iid]
        if tm == null:
            continue
        var r: Dictionary = tm.intersect_ray(from_l, dir_l)
        if r.is_empty():
            continue
        var pos_g: Vector3 = mi.global_transform * (r["position"] as Vector3)
        var d: float = origin.distance_to(pos_g)
        if d < best_d:
            var nrm_g: Vector3 = (mi.global_transform.basis * (r["normal"] as Vector3)).normalized()
            if nrm_g.dot(dir) > 0.0:
                nrm_g = -nrm_g
            best_d = d
            best = {"position": pos_g, "normal": nrm_g, "collider": mi, "shape": 0, "rid": RID()}
    if not quiet_ray: print("RAYMESH мешей=", n_mesh, " по AABB=", n_aabb, " классы=", classes, " попадание=", (best["collider"] as Node).get_path() if not best.is_empty() else "нет")
    return best


func ray_hit(cam: Camera3D) -> Dictionary:
    var vp := get_viewport()
    var center := vp.get_visible_rect().size * 0.5
    var origin := cam.project_ray_origin(center)
    var dir := cam.project_ray_normal(center)
    var space := cam.get_world_3d().direct_space_state
    var excl: Array[RID] = []
    for k in range(16):
        var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * 200.0)
        q.collide_with_areas = false
        q.collide_with_bodies = true
        q.exclude = excl
        var hit: Dictionary = space.intersect_ray(q)
        if hit.is_empty():
            return mesh_ray_hit(origin, dir)
        if ignore_collider(hit["collider"]):
            excl.append(hit["rid"])
            continue
        return hit
    return {}


func cross_debug() -> void:
    var c: Vector2 = get_viewport().get_visible_rect().size * 0.5
    var stack: Array = [get_tree().root]
    while not stack.is_empty():
        var nd: Node = stack.pop_back()
        for ch in nd.get_children():
            stack.append(ch)
        if nd is Control:
            var ct: Control = nd
            if not ct.is_visible_in_tree():
                continue
            var r: Rect2 = ct.get_global_rect()
            if r.size.x > 200.0 or r.size.y > 200.0:
                continue
            if r.grow(40.0).has_point(c):
                print("CROSSDBG ", ct.get_path(), " cls=", ct.get_class(), " rect=", r, " mod=", ct.modulate, " groups=", ct.get_groups())
        elif nd is Sprite3D or nd is Label3D:
            var n3: Node3D = nd
            if n3.is_visible_in_tree():
                print("CROSS3D ", n3.get_path(), " pos=", n3.global_position)


func ray_hit_full(cam: Camera3D) -> Dictionary:
    var phys: Dictionary = ray_hit(cam)
    var center := get_viewport().get_visible_rect().size * 0.5
    var origin := cam.project_ray_origin(center)
    var dir := cam.project_ray_normal(center)
    var mh: Dictionary = mesh_ray_hit(origin, dir)
    if mh.is_empty():
        return phys
    if phys.is_empty():
        return mh
    var dp: float = origin.distance_to(phys["position"])
    var dm: float = origin.distance_to(mh["position"])
    if dm < dp - 0.03:
        return mh
    return phys


func ray_debug(cam: Camera3D) -> void:
    var center := get_viewport().get_visible_rect().size * 0.5
    var o := cam.project_ray_origin(center)
    var d := cam.project_ray_normal(center)
    var space := cam.get_world_3d().direct_space_state
    var q1 := PhysicsRayQueryParameters3D.create(o, o + d * 400.0)
    var h1: Dictionary = space.intersect_ray(q1)
    var q2 := PhysicsRayQueryParameters3D.create(o, o + d * 400.0)
    q2.hit_from_inside = true
    q2.hit_back_faces = true
    q2.collide_with_areas = true
    var h2: Dictionary = space.intersect_ray(q2)
    print("RAYDBG o=", o, " d=", d, " vp=", get_viewport().get_visible_rect().size, " fov=", cam.fov)
    print("RAYDBG обычный: ", str(h1.get("collider", null)), " pos=", h1.get("position", null), " норм=", h1.get("normal", null))
    print("RAYDBG с внутренними/задними: ", str(h2.get("collider", null)), " pos=", h2.get("position", null), " норм=", h2.get("normal", null))


func mark() -> void:
    var cam := get_viewport().get_camera_3d()
    if cam == null:
        return
    var hit: Dictionary = ray_hit_full(cam)
    if hit.is_empty():
        ray_debug(cam)
        cross_debug()
        flash("нет попадания в объект, метка не поставлена")
        return
    var pt: Vector3 = hit["position"]
    var nrm: Vector3 = hit["normal"]
    var col: Node = hit["collider"]
    var n: int = marks.size() + 1
    var g: Object = find_gen()
    var cx: int = roundi(pt.x / CELL_SIZE) + START_X
    var cy: int = roundi(-pt.z / CELL_SIZE)
    var lx: float = pt.x - float(cx - START_X) * CELL_SIZE
    var lz: float = pt.z + float(cy) * CELL_SIZE
    var L: Array = []
    L.append("=== МЕТКА %d ===" % n)
    L.append("МЕСТО: точка=%s нормаль=%s" % [pt, nrm])
    L.append("МЕСТО: клетка сетки=(%d,%d) локально x=%.2f z=%.2f (края +-6)" % [cx, cy, lx, lz])
    cell_info(L, pt, nrm)
    L.append("ОБЪЕКТ: коллайдер=%s класс=%s" % [col.get_path(), col.get_class()])
    var shp_node: CollisionShape3D = null
    if col is CollisionObject3D:
        var co: CollisionObject3D = col
        L.append("  layer=%d mask=%d" % [co.collision_layer, co.collision_mask])
        var oid: int = co.shape_find_owner(int(hit["shape"]))
        if oid >= 0:
            shp_node = co.shape_owner_get_owner(oid) as CollisionShape3D
    if shp_node != null and shp_node.shape != null:
        if shp_node.shape is BoxShape3D:
            L.append("  форма Box size=%s центр=%s" % [(shp_node.shape as BoxShape3D).size, shp_node.global_position])
        else:
            L.append("  форма %s центр=%s" % [shp_node.shape.get_class(), shp_node.global_position])
    L.append("ВИДИМЫЕ МЕШИ в точке:")
    scan(get_tree().root, pt, L)
    var oc: Vector2i = cell_of(pt - nrm * 0.8)
    var is_roof: bool = false
    var wall_h: float = 0.0
    if g != null and g.get("skind") != null and SB.has_building(g, oc):
        wall_h = float(SB.building_look(g, oc)["height"])
        is_roof = pt.y > wall_h - 0.05 and absf(nrm.y) > 0.1
    var bcells: Array = []
    if is_roof:
        bcells = building_cells(g, oc)
        var cs_txt: Array = []
        for bc in bcells:
            cs_txt.append("(%d,%d)" % [bc.x, bc.y])
        L.append("ЧАСТЬ: крыша/карниз здания id=%s, верх стены=%.2f, y попадания=%.2f, клетки здания=%s" % [SB.building_id_of(g, oc), wall_h, pt.y, ", ".join(cs_txt)])
    marks.append("\n".join(L))
    pts.append(pt)
    var group: Array = make_marker(pt, n)
    if is_roof:
        var ro: MeshInstance3D = roof_outline(g, oc, wall_h, bcells)
        if ro != null:
            group.append(ro)
    else:
        group.append(cell_wire(g, oc, Color(1.0, 0.9, 0.1)))
        if shp_node != null and not (shp_node.shape is ConcavePolygonShape3D):
            var sw: MeshInstance3D = shape_wire(shp_node, Color(0.1, 0.9, 1.0))
            if sw != null:
                group.append(sw)
    nodes.append(group)
    refresh_hud()
    write_out()
    begin_note(n - 1)


func building_cells(g: Object, oc: Vector2i) -> Array:
    var out: Array = []
    var id: int = SB.building_id_of(g, oc)
    for dx in range(-8, 9):
        for dy in range(-8, 9):
            var c: Vector2i = oc + Vector2i(dx, dy)
            if SB.has_building(g, c) and SB.building_id_of(g, c) == id:
                out.append(c)
    return out


func qkey(p: Vector3) -> String:
    return "%d,%d,%d" % [roundi(p.x * 100.0), roundi(p.y * 100.0), roundi(p.z * 100.0)]


func roof_outline(g: Object, oc: Vector2i, wall_h: float, bcells: Array) -> MeshInstance3D:
    var bset: Dictionary = {}
    for bc0 in bcells:
        bset[bc0] = true
    var y_lo: float = wall_h - 0.05
    var y_hi: float = wall_h + SB.ROOF_CAP + 0.1
    var edges: Dictionary = {}
    for body in get_tree().root.find_children("PrismCollision", "StaticBody3D", true, false):
        for ch in body.get_children():
            if not (ch is CollisionShape3D):
                continue
            var cs: CollisionShape3D = ch
            if not (cs.shape is ConcavePolygonShape3D):
                continue
            var faces: PackedVector3Array = (cs.shape as ConcavePolygonShape3D).get_faces()
            var xf: Transform3D = cs.global_transform
            var i: int = 0
            while i + 2 < faces.size():
                var a: Vector3 = xf * faces[i]
                var b: Vector3 = xf * faces[i + 1]
                var c3: Vector3 = xf * faces[i + 2]
                i += 3
                var ymin: float = minf(a.y, minf(b.y, c3.y))
                var ymax: float = maxf(a.y, maxf(b.y, c3.y))
                if ymin < y_lo or ymax > y_hi:
                    continue
                var cen: Vector3 = (a + b + c3) / 3.0
                var cc: Vector2i = cell_of(cen)
                if not bset.has(cc):
                    if SB.has_building(g, cc):
                        continue
                    var near: bool = false
                    for bc in bcells:
                        var dxx: float = absf(cen.x - float(bc.x - START_X) * CELL_SIZE)
                        var dzz: float = absf(cen.z + float(bc.y) * CELL_SIZE)
                        if dxx <= 7.3 and dzz <= 7.3:
                            near = true
                            break
                    if not near:
                        continue
                var nn: Vector3 = (b - a).cross(c3 - a)
                if nn.length_squared() < 0.0000001:
                    continue
                nn = nn.normalized()
                if nn.y < 0.0:
                    nn = -nn
                var pairs: Array = [[a, b], [b, c3], [c3, a]]
                for pr in pairs:
                    var p0: Vector3 = pr[0]
                    var p1: Vector3 = pr[1]
                    var k0: String = qkey(p0)
                    var k1: String = qkey(p1)
                    var ekey: String = (k0 + "|" + k1) if k0 < k1 else (k1 + "|" + k0)
                    if not edges.has(ekey):
                        edges[ekey] = {"a": p0, "b": p1, "ns": []}
                    (edges[ekey]["ns"] as Array).append(nn)
    var segs: Array = []
    for skey in edges.keys():
        var e: Dictionary = edges[skey]
        var ns: Array = e["ns"]
        var show: bool = ns.size() == 1
        if not show:
            for u in range(ns.size()):
                for w in range(u + 1, ns.size()):
                    if (ns[u] as Vector3).dot(ns[w] as Vector3) < 0.99:
                        show = true
        if show:
            segs.append(e)
    if segs.is_empty():
        return null
    var im := ImmediateMesh.new()
    im.surface_begin(Mesh.PRIMITIVE_LINES)
    for sg in segs:
        im.surface_add_vertex((sg["a"] as Vector3) + Vector3(0.0, 0.03, 0.0))
        im.surface_add_vertex((sg["b"] as Vector3) + Vector3(0.0, 0.03, 0.0))
    im.surface_end()
    var mt := StandardMaterial3D.new()
    mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mt.albedo_color = Color(1.0, 0.5, 0.1)
    mt.no_depth_test = true
    var mi := MeshInstance3D.new()
    mi.mesh = im
    mi.material_override = mt
    mi.name = "finger_outline"
    mi.top_level = true
    mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    add_child(mi)
    mi.global_transform = Transform3D.IDENTITY
    return mi


func area_click() -> void:
    var cam := get_viewport().get_camera_3d()
    if cam == null:
        return
    var pt: Vector3 = cam.global_position - cam.global_transform.basis.z * AREA_DIST
    var cell: Vector2i = cell_of(pt)
    if not area_has_a:
        area_a = cell
        area_pa = pt
        area_has_a = true
        area_nodes = make_marker(pt, 0, "A")
        area_nodes.append(make_fill())
        refresh_hud()
        return
    var x0: int = mini(area_a.x, cell.x)
    var x1: int = maxi(area_a.x, cell.x)
    var y0: int = mini(area_a.y, cell.y)
    var y1: int = maxi(area_a.y, cell.y)
    if x1 - x0 + 1 > MAX_AREA or y1 - y0 + 1 > MAX_AREA:
        flash("область больше %dx%d клеток, выбери второй угол ближе" % [MAX_AREA, MAX_AREA])
        return
    var g: Object = find_gen()
    var n: int = marks.size() + 1
    var L: Array = []
    L.append("=== ОБЛАСТЬ %d ===" % n)
    L.append("УГЛЫ: A=%s клетка=(%d,%d) | B=%s клетка=(%d,%d)" % [area_pa, area_a.x, area_a.y, pt, cell.x, cell.y])
    L.append("КЛЕТКИ: x=%d..%d y=%d..%d (%dx%d)" % [x0, x1, y0, y1, x1 - x0 + 1, y1 - y0 + 1])
    var hmax: float = 1.0
    if g == null or g.get("skind") == null:
        L.append("КЛЕТКИ: генератор с skind не найден")
    else:
        L.append("КАРТА (строки: y от большего к меньшему, столбцы: x слева направо):")
        for y in range(y1, y0 - 1, -1):
            var row: String = ""
            for x in range(x0, x1 + 1):
                var gl: String = SB.glyph_of(g, Vector2i(x, y))
                row += gl if gl != "" else "."
            L.append("  y=%d  %s" % [y, row])
        var bmap: Dictionary = {}
        L.append("КЛЕТКИ ПОДРОБНО:")
        for y in range(y1, y0 - 1, -1):
            for x in range(x0, x1 + 1):
                var c := Vector2i(x, y)
                var skind: String = String((g.get("skind") as Dictionary).get(c, ""))
                if skind == "" and not SB.has_building(g, c):
                    continue
                L.append("  " + describe_cell(g, c))
                if SB.has_building(g, c):
                    var bid: int = SB.building_id_of(g, c)
                    var lk: Dictionary = SB.building_look(g, c)
                    hmax = maxf(hmax, float(lk["height"]))
                    if not bmap.has(bid):
                        bmap[bid] = {"cells": [], "h": lk["height"], "col": lk["color"]}
                    (bmap[bid]["cells"] as Array).append("(%d,%d)" % [x, y])
        L.append("ЗДАНИЯ В ОБЛАСТИ:")
        for bid in bmap.keys():
            L.append("  id=%s высота=%s цвет=%s клетки=%s" % [bid, bmap[bid]["h"], bmap[bid]["col"], ", ".join(bmap[bid]["cells"])])
    append_inside(L, area_pa, pt)
    marks.append("\n".join(L))
    var wcx: float = (float(x0 + x1) * 0.5 - float(START_X)) * CELL_SIZE
    var wcz: float = -(float(y0 + y1) * 0.5) * CELL_SIZE
    var center := Vector3(wcx, hmax * 0.5, wcz)
    pts.append(Vector3(wcx, hmax, wcz))
    var size := Vector3(float(x1 - x0 + 1) * CELL_SIZE, hmax, float(y1 - y0 + 1) * CELL_SIZE)
    var wire: MeshInstance3D = wire_box(Transform3D(Basis.IDENTITY, center), size, Color(1.0, 0.9, 0.1))
    var lb: Label3D = make_label(Vector3(wcx, hmax + 1.0, wcz), "область %d" % n)
    reset_area()
    nodes.append([wire, lb])
    refresh_hud()
    write_out()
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
    L.append("КЛЕТКА за гранью: " + describe_cell(g, cell_of(pt - nrm * 0.8)))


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
                        L.append("  MULTI %s #%d aabb=%s цвет=%s%s" % [mm.get_path(), i, ib, ic, ("  ИСТОЧНИК=" + String(mm.get_meta("src"))) if mm.has_meta("src") else ""])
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
