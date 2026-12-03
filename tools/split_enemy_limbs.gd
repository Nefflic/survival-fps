extends SceneTree

const MODEL_PATH := "res://entities/zombie/enemy_model.tscn"

# сустав (пусто у первого), меш, длина, ширина, глубина, сдвиг вперёд
const ARM_CHAIN := [
    ["", "Shoulder", 0.18, 0.14, 0.14, 0.0],
    ["Elbow", "Forearm", 0.16, 0.14, 0.14, 0.0],
    ["Wrist", "Hand", 0.16, 0.14, 0.14, 0.0],
]
const LEG_CHAIN := [
    ["", "Thigh", 0.29, 0.17, 0.19, 0.0],
    ["Knee", "Shin", 0.31, 0.17, 0.19, 0.0],
    ["Ankle", "Foot", 0.15, 0.17, 0.3, -0.05],
]


func _init() -> void:
    var packed := load(MODEL_PATH) as PackedScene
    if packed == null:
        push_error("Не удалось загрузить " + MODEL_PATH)
        quit(1)
        return

    var root := packed.instantiate() as Node3D

    for limb_name in ["ArmL", "ArmR", "LegL", "LegR"]:
        var limb := root.get_node_or_null(String(limb_name)) as Node3D
        if limb == null:
            push_error("Нет узла " + String(limb_name))
            root.free()
            quit(1)
            return

        var color := Color(0.7, 0.78, 0.5)
        var stack: Array[Node] = [limb]
        while not stack.is_empty():
            var current: Node = stack.pop_back()
            if current is MeshInstance3D:
                var found := (current as MeshInstance3D).material_override as StandardMaterial3D
                if found != null:
                    color = found.albedo_color
                    break
            stack.append_array(current.get_children())

        for child in limb.get_children():
            limb.remove_child(child)
            child.free()

        var chain: Array = ARM_CHAIN if String(limb_name).begins_with("Arm") else LEG_CHAIN
        var parent: Node3D = limb
        var previous_length := 0.0
        var previous_width := 0.14
        var previous_depth := 0.14

        for entry in chain:
            var joint_name := String(entry[0])
            if joint_name != "":
                var joint := Node3D.new()
                joint.name = joint_name
                joint.position = Vector3(0.0, -previous_length, 0.0)
                parent.add_child(joint)
                joint.owner = root
                parent = joint

                var cube := MeshInstance3D.new()
                cube.name = joint_name + "Joint"
                var cube_mesh := BoxMesh.new()
                cube_mesh.size = Vector3(previous_width, previous_width, previous_depth)
                cube.mesh = cube_mesh
                var cube_material := StandardMaterial3D.new()
                cube_material.albedo_color = color
                cube.material_override = cube_material
                joint.add_child(cube)
                cube.owner = root

            var length := float(entry[2])
            var mesh := BoxMesh.new()
            mesh.size = Vector3(float(entry[3]), length, float(entry[4]))

            var material := StandardMaterial3D.new()
            material.albedo_color = color

            var node := MeshInstance3D.new()
            node.name = String(entry[1])
            node.mesh = mesh
            node.material_override = material
            node.position = Vector3(0.0, -length * 0.5, float(entry[5]))
            parent.add_child(node)
            node.owner = root

            previous_length = length
            previous_width = float(entry[3])
            previous_depth = float(entry[4])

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
