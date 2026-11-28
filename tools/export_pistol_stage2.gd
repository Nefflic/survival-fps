extends SceneTree

const DIR := "res://scenes/models/pistol"
const RX: float = 0.024
const RY: float = 0.024 * 1.4
const CUT: float = -0.19
const SLIDE_LENGTH: float = 0.29
const WALL: float = 0.004
const SLIDE_COLOR := Color(0.18, 0.19, 0.21)
const DARK := Color(0.1, 0.1, 0.11)
const METAL := Color(0.3, 0.3, 0.32)


func _init() -> void:
    DirAccess.make_dir_recursive_absolute(DIR)
    build_slide()
    build_casing()
    quit()


func make_material(color: Color) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    return material


func add_box(parent: Node, node_name: String, size: Vector3, at: Vector3, color: Color) -> void:
    var node := MeshInstance3D.new()
    node.name = node_name
    var box := BoxMesh.new()
    box.size = size
    node.mesh = box
    node.position = at
    node.material_override = make_material(color)
    parent.add_child(node)


func set_owners(node: Node, root: Node) -> void:
    for child in node.get_children():
        child.owner = root
        set_owners(child, root)


func save_part(root: Node, path: String) -> void:
    set_owners(root, root)
    var packed := PackedScene.new()
    if packed.pack(root) != OK:
        push_error("Не удалось упаковать: " + path)
        return
    var error := ResourceSaver.save(packed, path)
    print("Сохранено: ", path, " | код ", error)
    root.free()


func profile(rx: float, ry: float, cut_y: float) -> PackedVector2Array:
    var points: Array[Vector2] = []
    for k in range(16):
        var angle := deg_to_rad(11.25 + 22.5 * float(k))
        points.append(Vector2(rx * cos(angle), ry * sin(angle)))

    var result := PackedVector2Array()
    for i in range(points.size()):
        var a: Vector2 = points[i]
        var b: Vector2 = points[(i + 1) % points.size()]
        var a_in: bool = a.y >= cut_y
        var b_in: bool = b.y >= cut_y
        if a_in:
            result.append(a)
        if a_in != b_in:
            result.append(a.lerp(b, (cut_y - a.y) / (b.y - a.y)))
    return result


func build_slide() -> void:
    var path := DIR + "/slide.tscn"
    if FileAccess.file_exists(path):
        print("Пропуск, файл уже есть: ", path)
        return

    var root := Node3D.new()
    root.name = "Slide"

    var body := CSGPolygon3D.new()
    body.name = "Body"
    body.polygon = profile(RX, RY, CUT * RY)
    body.mode = CSGPolygon3D.MODE_DEPTH
    body.depth = SLIDE_LENGTH
    body.position = Vector3(0.0, 0.0, SLIDE_LENGTH * 0.5)
    body.material = make_material(SLIDE_COLOR)
    root.add_child(body)

    var cavity := CSGPolygon3D.new()
    cavity.name = "Cavity"
    cavity.operation = CSGShape3D.OPERATION_SUBTRACTION
    cavity.polygon = profile(RX - WALL, RY - WALL, CUT * RY - 0.005)
    cavity.mode = CSGPolygon3D.MODE_DEPTH
    cavity.depth = SLIDE_LENGTH - 0.02
    cavity.position = Vector3(0.0, 0.0, -0.01)
    body.add_child(cavity)

    var window := CSGBox3D.new()
    window.name = "EjectionWindow"
    window.operation = CSGShape3D.OPERATION_SUBTRACTION
    window.size = Vector3(0.03, 0.016, 0.08)
    window.position = Vector3(RX - 0.002, 0.012, 0.01 - SLIDE_LENGTH * 0.5)
    body.add_child(window)

    var hammer_slot := CSGBox3D.new()
    hammer_slot.name = "HammerSlot"
    hammer_slot.operation = CSGShape3D.OPERATION_SUBTRACTION
    hammer_slot.size = Vector3(0.016, 0.026, 0.03)
    hammer_slot.position = Vector3(0.0, 0.005, -0.005)
    body.add_child(hammer_slot)

    var top: float = RY * cos(deg_to_rad(11.25))
    add_box(root, "FrontSight", Vector3(0.006, 0.015, 0.012),
        Vector3(0.0, top - 0.0025, -0.12), DARK)
    add_box(root, "RearSightBase", Vector3(0.03, 0.012, 0.014),
        Vector3(0.0, top - 0.004, 0.115), DARK)
    add_box(root, "RearSightLeft", Vector3(0.01, 0.018, 0.014),
        Vector3(-0.01, top - 0.001, 0.115), DARK)
    add_box(root, "RearSightRight", Vector3(0.01, 0.018, 0.014),
        Vector3(0.01, top - 0.001, 0.115), DARK)
    add_box(root, "Extractor", Vector3(0.004, 0.012, 0.02),
        Vector3(RX + 0.001, 0.008, -0.045), METAL)

    var port := Marker3D.new()
    port.name = "EjectionPort"
    port.position = Vector3(RX, 0.012, 0.01)
    root.add_child(port)

    save_part(root, path)


func build_casing() -> void:
    var path := DIR + "/casing.tscn"
    if FileAccess.file_exists(path):
        print("Пропуск, файл уже есть: ", path)
        return

    var root := Node3D.new()
    root.name = "Casing"
    root.set_script(load("res://scripts/casing.gd"))

    var brass := MeshInstance3D.new()
    brass.name = "Brass"
    var cylinder := CylinderMesh.new()
    cylinder.top_radius = 0.0045
    cylinder.bottom_radius = 0.0045
    cylinder.height = 0.018
    cylinder.radial_segments = 8
    cylinder.rings = 1
    brass.mesh = cylinder

    var material := StandardMaterial3D.new()
    material.albedo_color = Color(0.8, 0.6, 0.2)
    material.metallic = 0.6
    material.roughness = 0.4
    brass.material_override = material
    root.add_child(brass)

    save_part(root, path)
