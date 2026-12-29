#!/usr/bin/env python3
import os, re, shutil, pathlib, sys

if not os.path.exists('project.godot'):
    sys.exit('Запусти из папки проекта (где лежит project.godot)')

def detect(src):
    return '\t' if '\n\t' in src else '    '

def fix(code, ind):
    return re.sub(r'(?m)^((?:    )+)', lambda m: ind * (len(m.group(1)) // 4), code)

tp = pathlib.Path('game/debug/test_mode.gd')
ts = tp.read_text()
if 'build_workshop' in ts:
    sys.exit('Мастерская уже добавлена, ничего не делаю')
for need in ('PlateScript', 'tuner_ready', 'toggle_panel', 'leave_gallery'):
    if need not in ts:
        sys.exit('Сначала нужны предыдущие патчи, не найдено: ' + need)
shutil.copy(tp, str(tp) + '.bak_workshop1')
tind = detect(ts)

pg = re.compile(r'(?m)^([ \t]*)add_action\(box, "Галерея моделей: выйти", leave_gallery\)\n')
if len(pg.findall(ts)) != 1:
    sys.exit('Не нашёл кнопку галереи в панели')
ts = pg.sub(lambda m: m.group(0)
    + m.group(1) + 'add_action(box, "Мастерская: войти", enter_workshop)\n'
    + m.group(1) + 'add_action(box, "Мастерская: выйти", leave_workshop)\n', ts)

code = r"""

const WorkshopModels = preload("res://weapons/core/weapon_models.gd")
const WorkshopBlanks = preload("res://weapons/core/weapon_blanks.gd")
const WS_ORIGIN := Vector3(1200.0, 0.0, 1200.0)
const WS_MODEL_AT := Vector3(0.0, 2.2, -4.0)
var ws_root: Node3D
var ws_holder: Node3D
var ws_id: String = ""
var ws_scale: float = 6.0
var ws_yaw: float = -90.0
var ws_return: Vector3 = Vector3.ZERO
var in_workshop: bool = false
var ws_scale_label: Label3D
var ws_yaw_label: Label3D
var ws_title: Label3D


func ws_box(at: Vector3, size: Vector3, color: Color) -> void:
    var body := StaticBody3D.new()
    body.position = WS_ORIGIN + at
    ws_root.add_child(body)
    var mesh_node := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
    mesh_node.mesh = mesh
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    mesh_node.material_override = material
    body.add_child(mesh_node)
    var shape := BoxShape3D.new()
    shape.size = size
    var collision := CollisionShape3D.new()
    collision.shape = shape
    body.add_child(collision)


func ws_plate(at: Vector3, size: Vector2, color: Color, text: String, callback: Callable) -> Label3D:
    var body := StaticBody3D.new()
    body.set_script(PlateScript)
    body.position = WS_ORIGIN + at
    body.set("on_hit", callback)
    ws_root.add_child(body)
    var mesh_node := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = Vector3(size.x, size.y, 0.1)
    mesh_node.mesh = mesh
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    mesh_node.material_override = material
    body.add_child(mesh_node)
    var shape := BoxShape3D.new()
    shape.size = Vector3(size.x, size.y, 0.1)
    var collision := CollisionShape3D.new()
    collision.shape = shape
    body.add_child(collision)
    var label := Label3D.new()
    label.text = text
    label.font_size = 48
    label.pixel_size = 0.006
    label.outline_size = 6
    label.position = Vector3(0.0, 0.0, 0.06)
    body.add_child(label)
    return label


func build_workshop() -> void:
    ws_root = Node3D.new()
    ws_root.name = "Workshop"
    get_parent().add_child(ws_root)
    ws_box(Vector3(0.0, -0.25, 0.0), Vector3(40.0, 0.5, 40.0), Color(0.3, 0.32, 0.3))
    ws_box(Vector3(-8.0, 2.4, -4.3), Vector3(5.0, 3.6, 0.2), Color(0.2, 0.22, 0.25))
    ws_box(Vector3(8.0, 2.4, -4.3), Vector3(5.0, 3.6, 0.2), Color(0.2, 0.22, 0.25))
    var dark := Color(0.12, 0.14, 0.18)
    var red := Color(0.55, 0.15, 0.15)
    var green := Color(0.15, 0.45, 0.2)
    var blue := Color(0.15, 0.3, 0.55)
    ws_plate(Vector3(-8.0, 2.7, -4.15), Vector2(2.4, 2.4), red, "МИШЕНЬ\nвыстрели из\nствола", func() -> void: workshop_spawn_current())
    ws_plate(Vector3(-8.0, 1.1, -4.15), Vector2(2.4, 0.5), dark, "ОЧИСТИТЬ", func() -> void: workshop_clear())
    ws_plate(Vector3(6.2, 3.6, -4.15), Vector2(0.5, 0.5), red, "-", func() -> void: workshop_scale(0.8))
    ws_scale_label = ws_plate(Vector3(8.0, 3.6, -4.15), Vector2(2.4, 0.5), dark, "", Callable())
    ws_plate(Vector3(9.8, 3.6, -4.15), Vector2(0.5, 0.5), green, "+", func() -> void: workshop_scale(1.25))
    ws_plate(Vector3(6.2, 2.8, -4.15), Vector2(0.5, 0.5), blue, "<", func() -> void: workshop_turn(-45.0))
    ws_yaw_label = ws_plate(Vector3(8.0, 2.8, -4.15), Vector2(2.4, 0.5), dark, "", Callable())
    ws_plate(Vector3(9.8, 2.8, -4.15), Vector2(0.5, 0.5), blue, ">", func() -> void: workshop_turn(45.0))
    ws_plate(Vector3(6.7, 2.0, -4.15), Vector2(1.5, 0.5), dark, "БОК", func() -> void: workshop_view(-90.0))
    ws_plate(Vector3(8.3, 2.0, -4.15), Vector2(1.5, 0.5), dark, "ЗАДИ", func() -> void: workshop_view(0.0))
    ws_plate(Vector3(9.9, 2.0, -4.15), Vector2(1.5, 0.5), dark, "ПЕРЕД", func() -> void: workshop_view(180.0))
    ws_title = Label3D.new()
    ws_title.font_size = 64
    ws_title.pixel_size = 0.01
    ws_title.outline_size = 8
    ws_title.position = WS_ORIGIN + Vector3(0.0, 6.0, -4.0)
    ws_root.add_child(ws_title)
    update_ws_labels()


func instance_scene(path: String) -> Node3D:
    if not ResourceLoader.exists(path):
        return null
    var scene := load(path) as PackedScene
    if scene == null:
        return null
    return scene.instantiate() as Node3D


func drop_holder() -> void:
    if is_instance_valid(ws_holder):
        if ws_holder.get_parent() != null:
            ws_holder.get_parent().remove_child(ws_holder)
        ws_holder.queue_free()
    ws_holder = null


func workshop_spawn(id: String) -> void:
    if not is_instance_valid(ws_root):
        return
    drop_holder()
    ws_id = id
    ws_holder = Node3D.new()
    ws_root.add_child(ws_holder)
    var kind: String = String(Weapons.DATA.get(id, {}).get("model", id))
    var model: Node3D = null
    if kind == "pistol":
        model = instance_scene("res://weapons/pm/pm_model.tscn")
    elif kind == "shotgun":
        model = instance_scene("res://weapons/double_barrel/double_barrel_model.tscn")
    if model != null:
        ws_holder.add_child(model)
    else:
        model = WorkshopModels.build(id, ws_holder)
        if model == null:
            model = WorkshopBlanks.build(id)
            ws_holder.add_child(model)
    workshop_apply()


func workshop_spawn_current() -> void:
    if not tuner_ready():
        return
    var weapon: Node = get_tree().get_first_node_in_group("weapons")
    if weapon != null:
        workshop_spawn(String(weapon.get("weapon_id")))


func workshop_clear() -> void:
    if not tuner_ready():
        return
    drop_holder()
    ws_id = ""
    update_ws_labels()


func workshop_scale(factor: float) -> void:
    if not tuner_ready():
        return
    ws_scale = clampf(ws_scale * factor, 1.0, 30.0)
    workshop_apply()


func workshop_turn(delta_deg: float) -> void:
    if not tuner_ready():
        return
    ws_yaw = wrapf(ws_yaw + delta_deg, -180.0, 180.0)
    workshop_apply()


func workshop_view(yaw_deg: float) -> void:
    if not tuner_ready():
        return
    ws_yaw = yaw_deg
    workshop_apply()


func workshop_apply() -> void:
    if is_instance_valid(ws_holder):
        ws_holder.position = WS_ORIGIN + WS_MODEL_AT
        ws_holder.scale = Vector3.ONE * ws_scale
        ws_holder.rotation_degrees = Vector3(0.0, ws_yaw, 0.0)
        ws_holder.name = "WS_%s_x%s_yaw%d" % [ws_id, ("%.2f" % ws_scale).replace(".", "_"), int(round(ws_yaw))]
    update_ws_labels()


func update_ws_labels() -> void:
    if ws_scale_label != null:
        ws_scale_label.text = "Масштаб x%.2f" % ws_scale
    if ws_yaw_label != null:
        ws_yaw_label.text = "Поворот %d" % int(round(ws_yaw))
    if ws_title != null:
        var data: Dictionary = Weapons.DATA.get(ws_id, {})
        if ws_id != "":
            ws_title.text = "%s (%s)" % [String(data.get("name", "")), ws_id]
        else:
            ws_title.text = "Выстрели в мишень"


func enter_workshop() -> void:
    if player == null:
        return
    if not is_instance_valid(ws_root):
        build_workshop()
    if not in_workshop:
        ws_return = player.global_position
    in_workshop = true
    player.global_position = WS_ORIGIN + Vector3(0.0, 0.2, 10.0)
    player.rotation.y = 0.0
    var cam: Camera3D = player.get("camera")
    if cam != null:
        cam.rotation.x = 0.0
    player.velocity = Vector3.ZERO
    if panel.visible:
        toggle_panel()
    if not is_instance_valid(ws_holder):
        workshop_spawn_current()


func leave_workshop() -> void:
    if not in_workshop or player == null:
        return
    in_workshop = false
    player.global_position = ws_return
    player.velocity = Vector3.ZERO
    if panel.visible:
        toggle_panel()
"""
ts = ts.rstrip() + '\n' + fix(code, tind)
tp.write_text(ts)
print('Готово: мастерская добавлена, копия в game/debug/test_mode.gd.bak_workshop1')
