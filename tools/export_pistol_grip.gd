extends SceneTree

const PATH := "res://scenes/models/pistol/grip.tscn"
const DARK := Color(0.1, 0.1, 0.11)
const METAL := Color(0.3, 0.3, 0.32)


func _init() -> void:
    if FileAccess.file_exists(PATH):
        print("Пропуск, файл уже есть: ", PATH)
        quit()
        return

    var root := Node3D.new()
    root.name = "Grip"
    add_box(root, "Frame", Vector3(0.038, 0.04, 0.28), Vector3(0.0, 0.005, 0.0), DARK)
    add_box(root, "GripBody", Vector3(0.045, 0.13, 0.06),
        Vector3(0.0, -0.075, 0.1), Color(0.25, 0.17, 0.1), -12.0)
    add_box(root, "TriggerGuard", Vector3(0.008, 0.006, 0.07),
        Vector3(0.0, -0.035, -0.005), DARK)
    add_box(root, "Trigger", Vector3(0.008, 0.022, 0.01),
        Vector3(0.0, -0.026, 0.005), METAL)
    add_box(root, "Hammer", Vector3(0.012, 0.014, 0.02),
        Vector3(0.0, 0.03, 0.15), METAL)

    for child in root.get_children():
        child.owner = root
    var packed := PackedScene.new()
    if packed.pack(root) == OK:
        print("Сохранено: ", PATH, " | код ", ResourceSaver.save(packed, PATH))
    root.free()
    quit()


func add_box(parent: Node, node_name: String, size: Vector3, at: Vector3,
        color: Color, tilt_degrees: float = 0.0) -> void:
    var node := MeshInstance3D.new()
    node.name = node_name
    var box := BoxMesh.new()
    box.size = size
    node.mesh = box
    node.position = at
    node.rotation_degrees.x = tilt_degrees
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    node.material_override = material
    parent.add_child(node)
