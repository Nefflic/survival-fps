extends SceneTree

const DIR := "res://scenes/models/pistol"
const MODEL := "res://scenes/models/pistol_model.tscn"
const RX: float = 0.024
const RY: float = 0.024 * 1.4
const CUT: float = -0.19
const SLIDE_LENGTH: float = 0.28
const SLIDE_COLOR := Color(0.18, 0.19, 0.21)
const DARK := Color(0.1, 0.1, 0.11)
const METAL := Color(0.3, 0.3, 0.32)


func _init() -> void:
    DirAccess.make_dir_recursive_absolute(DIR)
    build_slide()
    build_barrel()
    build_grip()
    build_magazine()
    build_model()
    quit()


func make_material(color: Color) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    return material


func add_box(parent: Node, node_name: String, size: Vector3, at: Vector3,
        color: Color, tilt_degrees: float = 0.0) -> void:
    var node := MeshInstance3D.new()
    node.name = node_name
    var box := BoxMesh.new()
    box.size = size
    node.mesh = box
    node.position = at
    node.rotation_degrees.x = tilt_degrees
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


func exists(path: String) -> bool:
    if FileAccess.file_exists(path):
        print("Пропуск, файл уже есть: ", path)
        return true
    return false


func slide_profile() -> PackedVector2Array:
    var points: Array[Vector2] = []
    for k in range(16):
        var angle := deg_to_rad(11.25 + 22.5 * float(k))
        points.append(Vector2(RX * cos(angle), RY * sin(angle)))

    var cut_y: float = CUT * RY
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
    if exists(path):
        return

    var root := Node3D.new()
    root.name = "Slide"

    var body := CSGPolygon3D.new()
    body.name = "Body"
    body.polygon = slide_profile()
    body.mode = CSGPolygon3D.MODE_DEPTH
    body.depth = SLIDE_LENGTH
    body.position = Vector3(0.0, 0.0, SLIDE_LENGTH * 0.5)
    body.material = make_material(SLIDE_COLOR)
    root.add_child(body)

    var top: float = RY * cos(deg_to_rad(11.25))
    add_box(root, "FrontSight", Vector3(0.008, 0.012, 0.012),
        Vector3(0.0, top + 0.004, -0.12), Color(0.9, 0.9, 0.9))
    add_box(root, "RearSight", Vector3(0.03, 0.012, 0.014),
        Vector3(0.0, top + 0.004, 0.115), DARK)
    add_box(root, "Extractor", Vector3(0.004, 0.012, 0.05),
        Vector3(RX + 0.001, 0.008, -0.02), METAL)

    var port := Marker3D.new()
    port.name = "EjectionPort"
    port.position = Vector3(RX, 0.012, 0.03)
    root.add_child(port)

    save_part(root, path)


func build_barrel() -> void:
    var path := DIR + "/barrel.tscn"
    if exists(path):
        return

    var root := Node3D.new()
    root.name = "Barrel"

    var tube := MeshInstance3D.new()
    tube.name = "Tube"
    var cylinder := CylinderMesh.new()
    cylinder.top_radius = 0.011
    cylinder.bottom_radius = 0.011
    cylinder.height = 0.07
    cylinder.radial_segments = 6
    cylinder.rings = 1
    tube.mesh = cylinder
    tube.rotation_degrees.x = 90.0
    tube.position = Vector3(0.0, 0.03, -0.16)
    tube.material_override = make_material(Color(0.08, 0.08, 0.09))
    root.add_child(tube)

    var muzzle := Marker3D.new()
    muzzle.name = "Muzzle"
    muzzle.position = Vector3(0.0, 0.03, -0.195)
    root.add_child(muzzle)

    save_part(root, path)


func build_grip() -> void:
    var path := DIR + "/grip.tscn"
    if exists(path):
        return

    var root := Node3D.new()
    root.name = "Grip"
    add_box(root, "Frame", Vector3(0.04, 0.03, 0.22), Vector3(0.0, 0.0, 0.03), DARK)
    add_box(root, "GripBody", Vector3(0.045, 0.13, 0.06),
        Vector3(0.0, -0.075, 0.1), Color(0.25, 0.17, 0.1), -12.0)
    add_box(root, "TriggerGuard", Vector3(0.008, 0.006, 0.07),
        Vector3(0.0, -0.035, -0.005), DARK)
    add_box(root, "Trigger", Vector3(0.008, 0.022, 0.01),
        Vector3(0.0, -0.026, 0.005), METAL)
    add_box(root, "Hammer", Vector3(0.012, 0.014, 0.02),
        Vector3(0.0, 0.03, 0.15), METAL)
    save_part(root, path)


func build_magazine() -> void:
    var path := DIR + "/magazine.tscn"
    if exists(path):
        return

    var root := Node3D.new()
    root.name = "Magazine"
    add_box(root, "Body", Vector3(0.036, 0.15, 0.05),
        Vector3(0.0, -0.01, 0.0), Color(0.12, 0.12, 0.13))
    add_box(root, "FloorPlate", Vector3(0.04, 0.012, 0.056),
        Vector3(0.0, -0.091, 0.0), Color(0.2, 0.2, 0.22))
    save_part(root, path)


func build_model() -> void:
    if exists(MODEL):
        return

    var root := Node3D.new()
    root.name = "PistolModel"

    var slide := add_part(root, "slide")
    slide.position = Vector3(0.0, 0.015 - CUT * RY, 0.0)
    add_part(root, "barrel")
    add_part(root, "grip")
    var magazine := add_part(root, "magazine")
    magazine.position = Vector3(0.0, -0.075, 0.1)
    magazine.rotation_degrees.x = -12.0

    var packed := PackedScene.new()
    if packed.pack(root) != OK:
        push_error("Не удалось упаковать модель пистолета.")
        return
    var error := ResourceSaver.save(packed, MODEL)
    print("Сохранено: ", MODEL, " | код ", error)
    root.free()


func add_part(root: Node3D, part_name: String) -> Node3D:
    var scene := load(DIR + "/" + part_name + ".tscn") as PackedScene
    var instance := scene.instantiate() as Node3D
    root.add_child(instance)
    instance.owner = root
    return instance
