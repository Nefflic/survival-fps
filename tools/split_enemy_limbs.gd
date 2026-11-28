extends SceneTree

const MODEL_PATH := "res://scenes/models/enemy_model.tscn"

# имя, верх, низ (от сустава вниз), ширина, глубина, сдвиг вперёд
const ARM_PARTS := [
    ["Shoulder", 0.0, 0.18, 0.15, 0.15, 0.0],
    ["Forearm", 0.18, 0.34, 0.13, 0.13, 0.0],
    ["Hand", 0.34, 0.5, 0.12, 0.12, 0.0],
]
const LEG_PARTS := [
    ["Thigh", 0.0, 0.29, 0.18, 0.2, 0.0],
    ["Shin", 0.29, 0.6, 0.16, 0.18, 0.0],
    ["Foot", 0.6, 0.75, 0.16, 0.3, -0.05],
]


func _init() -> void:
    var packed := load(MODEL_PATH) as PackedScene
    if packed == null:
        push_error("Не удалось загрузить " + MODEL_PATH)
        quit(1)
        return

    var root := packed.instantiate() as Node3D
    var changed := 0

    for limb_name in ["ArmL", "ArmR", "LegL", "LegR"]:
        var limb := root.get_node_or_null(String(limb_name)) as Node3D
        if limb == null:
            push_error("Нет узла " + String(limb_name))
            root.free()
            quit(1)
            return

        if limb.get_node_or_null("Hand") != null or limb.get_node_or_null("Foot") != null:
            print("Уже разделено: ", limb_name)
            continue

        var old_mesh := limb.get_node_or_null("Mesh") as MeshInstance3D
        if old_mesh == null:
            push_error("В " + String(limb_name) + " нет узла Mesh")
            root.free()
            quit(1)
            return

        var color := Color(0.7, 0.78, 0.5)
        var old_material := old_mesh.material_override as StandardMaterial3D
        if old_material != null:
            color = old_material.albedo_color
        limb.remove_child(old_mesh)
        old_mesh.free()

        var parts: Array = ARM_PARTS if String(limb_name).begins_with("Arm") else LEG_PARTS
        for part in parts:
            var top := float(part[1])
            var bottom := float(part[2])

            var mesh := BoxMesh.new()
            mesh.size = Vector3(float(part[3]), bottom - top, float(part[4]))

            var material := StandardMaterial3D.new()
            material.albedo_color = color

            var node := MeshInstance3D.new()
            node.name = String(part[0])
            node.mesh = mesh
            node.material_override = material
            node.position = Vector3(0.0, -(top + bottom) * 0.5, float(part[5]))
            limb.add_child(node)
            node.owner = root

        changed += 1

    if changed == 0:
        print("Нечего менять.")
        root.free()
        quit()
        return

    var new_scene := PackedScene.new()
    var pack_error := new_scene.pack(root)
    if pack_error != OK:
        push_error("Не удалось упаковать сцену.")
        root.free()
        quit(1)
        return

    var save_error := ResourceSaver.save(new_scene, MODEL_PATH)
    print("Сохранено: ", MODEL_PATH, " | код ", save_error)
    root.free()
    quit()
