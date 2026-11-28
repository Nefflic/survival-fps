extends SceneTree

const MODELS_DIR := "res://scenes/models"


func _init() -> void:
    DirAccess.make_dir_recursive_absolute(MODELS_DIR)
    export_enemy()
    export_pistol()
    export_room()
    quit()


func should_write(path: String) -> bool:
    if FileAccess.file_exists(path):
        print("Пропуск, файл уже есть: ", path)
        return false
    return true


func set_owners(node: Node, root: Node) -> void:
    for child in node.get_children():
        child.owner = root
        set_owners(child, root)


func save_scene(root: Node, path: String) -> void:
    set_owners(root, root)
    var packed := PackedScene.new()
    var error := packed.pack(root)
    if error != OK:
        push_error("Не удалось упаковать сцену: " + path)
        return
    error = ResourceSaver.save(packed, path)
    print("Сохранено: ", path, " | код ", error)
    root.free()


func export_enemy() -> void:
    var path := MODELS_DIR + "/enemy_model.tscn"
    if not should_write(path):
        return

    var enemy: Node = load("res://scripts/enemy.gd").new()
    enemy.call("build_body")
    var body: Node3D = enemy.get("body_root")
    enemy.remove_child(body)
    enemy.free()

    var names := ["Torso", "Head", "LegL", "ArmL", "LegR", "ArmR"]
    if body.get_child_count() != names.size():
        push_error("Неожиданная структура врага.")
        return

    for i in names.size():
        var part := body.get_child(i)
        part.name = names[i]
        if part.get_child_count() > 0:
            part.get_child(0).name = "Mesh"

    body.name = "EnemyModel"
    save_scene(body, path)


func export_pistol() -> void:
    var path := MODELS_DIR + "/pistol_model.tscn"
    if not should_write(path):
        return

    var pistol: Node = load("res://scripts/pistol.gd").new()
    var holder := MeshInstance3D.new()
    pistol.set("weapon_mesh", holder)
    pistol.call("build_pistol_model")

    var names := [
        "Slide", "Frame", "Grip", "TriggerGuard",
        "FrontSight", "RearSight", "Barrel"
    ]
    if holder.get_child_count() != names.size():
        push_error("Неожиданная структура пистолета.")
        return

    var root := Node3D.new()
    root.name = "PistolModel"
    for i in names.size():
        var part := holder.get_child(0)
        holder.remove_child(part)
        part.name = names[i]
        root.add_child(part)

    holder.free()
    pistol.free()
    save_scene(root, path)


func export_room() -> void:
    var path := MODELS_DIR + "/room.tscn"
    if not should_write(path):
        return

    var main: Node3D = load("res://scripts/main.gd").new()
    var cells := {}
    for module in main.get("layout"):
        var bounds: Vector4i = module["bounds"]
        for x in range(bounds.x, bounds.z):
            for z in range(bounds.y, bounds.w):
                cells[Vector2i(x, z)] = true

    var room := Node3D.new()
    room.name = "Room"

    var floor_group := make_group(room, "Floor")
    var index := 0
    for z in range(-45, 10):
        var x: int = -26
        while x < 27:
            if not cells.has(Vector2i(x, z)):
                x += 1
                continue
            var first_x: int = x
            while x < 27 and cells.has(Vector2i(x, z)):
                x += 1
            var strip: Node = main.call(
                "make_box",
                Vector3((float(first_x) + float(x)) * 0.5, -0.25, float(z) + 0.5),
                Vector3(float(x - first_x), 0.5, 1.0),
                Color(0.32, 0.34, 0.36)
            )
            move_to_group(main, strip, floor_group, "Floor_%d" % index)
            index += 1

    var wall_group := make_group(room, "Walls")
    index = 0
    for direction in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
        var lines := {}
        for key in cells:
            var cell: Vector2i = key
            if cells.has(cell + direction):
                continue
            var line: int = cell.x if direction.x != 0 else cell.y
            var along: int = cell.y if direction.x != 0 else cell.x
            if not lines.has(line):
                lines[line] = []
            lines[line].append(along)

        for line in lines:
            var values: Array = lines[line]
            values.sort()
            var start: int = values[0]
            var previous: int = values[0]
            values.append(1000000)
            for i in range(1, values.size()):
                var value: int = values[i]
                if value == previous + 1:
                    previous = value
                    continue
                var length: int = previous - start + 1
                var center: float = (float(start) + float(previous) + 1.0) * 0.5
                var at: Vector3
                var size: Vector3
                if direction.x != 0:
                    at = Vector3(float(line) + 0.5 + float(direction.x) * 0.5, 2.25, center)
                    size = Vector3(0.2, 4.5, float(length))
                else:
                    at = Vector3(center, 2.25, float(line) + 0.5 + float(direction.y) * 0.5)
                    size = Vector3(float(length), 4.5, 0.2)
                var wall: Node = main.call("make_box", at, size, Color(0.46, 0.43, 0.39))
                move_to_group(main, wall, wall_group, "Wall_%d" % index)
                index += 1
                start = value
                previous = value

    main.call("build_shop")
    for gate in main.get("start_gates"):
        main.remove_child(gate)
        gate.free()
    var shop_group := make_group(room, "Shop")
    index = 0
    for child in main.get_children():
        move_to_group(main, child, shop_group, "Shop_%d" % index)
        index += 1

    main.call("build_square")
    var square_group := make_group(room, "Square")
    index = 0
    for child in main.get_children():
        move_to_group(main, child, square_group, "Square_%d" % index)
        index += 1

    main.free()
    save_scene(room, path)


func make_group(parent: Node, group_name: String) -> Node3D:
    var group := Node3D.new()
    group.name = group_name
    parent.add_child(group)
    return group


func move_to_group(from: Node, node: Node, group: Node, node_name: String) -> void:
    from.remove_child(node)
    node.name = node_name
    group.add_child(node)
