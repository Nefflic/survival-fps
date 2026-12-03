extends SceneTree

const CELL: float = 12.0
const WALL_H: float = 4.5
const OUT_DIR := "res://world/prefabs/rooms/"
const PROTOS := [
    {"name": "shop", "kind": "start", "weight": 1.0, "doors": ["W1", "E1", "N1"]},
    {"name": "side_corner", "kind": "side", "weight": 1.0, "doors": ["E1", "N1"]},
    {"name": "side_tee", "kind": "side", "weight": 0.7, "doors": ["E1", "N1", "W1"]},
    {"name": "straight", "kind": "normal", "weight": 1.0, "doors": ["N1", "S1"]},
    {"name": "straight_left", "kind": "normal", "weight": 0.7, "doors": ["N0", "S0"]},
    {"name": "straight_right", "kind": "normal", "weight": 0.7, "doors": ["N2", "S2"]},
    {"name": "jog_left", "kind": "normal", "weight": 0.8, "doors": ["S1", "N0"]},
    {"name": "jog_right", "kind": "normal", "weight": 0.8, "doors": ["S1", "N2"]},
    {"name": "jog_in_left", "kind": "normal", "weight": 0.8, "doors": ["S0", "N1"]},
    {"name": "jog_in_right", "kind": "normal", "weight": 0.8, "doors": ["S2", "N1"]},
    {"name": "corner", "kind": "normal", "weight": 1.0, "doors": ["N1", "E1"]},
    {"name": "corner_left", "kind": "normal", "weight": 0.6, "doors": ["N0", "E1"]},
    {"name": "tee", "kind": "normal", "weight": 0.8, "doors": ["N1", "E1", "W1"]},
    {"name": "cross", "kind": "normal", "weight": 0.5, "doors": ["N1", "E1", "S1", "W1"]},
    {"name": "dead_end", "kind": "dead_end", "weight": 0.6, "doors": ["S1"]},
    {"name": "plaza", "kind": "plaza", "weight": 2.0, "doors": ["N1", "E1", "S1", "W1"]},
]


func _init() -> void:
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
    for proto in PROTOS:
        var path := OUT_DIR + String(proto["name"]) + ".tscn"
        if FileAccess.file_exists(path):
            print("Пропуск (уже есть): ", path)
            continue
        var root := build_room(proto)
        var packed := PackedScene.new()
        packed.pack(root)
        var error := ResourceSaver.save(packed, path)
        print("Создан: ", path, " | код: ", error)
        root.free()
    quit()


func build_room(proto: Dictionary) -> Node3D:
    var root := Node3D.new()
    root.name = String(proto["name"]).to_pascal_case()
    root.set_script(load("res://world/generator/room_tile.gd"))
    root.set("kind", String(proto["kind"]))
    root.set("weight", float(proto["weight"]))
    root.set("doors", PackedStringArray(proto["doors"]))

    add_box(root, "Floor", Vector3(0.0, -0.25, 0.0), Vector3(CELL, 0.5, CELL), Color(0.32, 0.34, 0.36))

    for side in ["N", "E", "S", "W"]:
        for idx in range(3):
            if proto["doors"].has("%s%d" % [side, idx]):
                continue
            var t := float(idx - 1) * 4.0
            var h := CELL * 0.5 - 0.1
            var at := Vector3.ZERO
            var size := Vector3(4.0, WALL_H, 0.2)
            match side:
                "N":
                    at = Vector3(t, WALL_H * 0.5, -h)
                "S":
                    at = Vector3(t, WALL_H * 0.5, h)
                "E":
                    at = Vector3(h, WALL_H * 0.5, t)
                    size = Vector3(0.2, WALL_H, 4.0)
                "W":
                    at = Vector3(-h, WALL_H * 0.5, t)
                    size = Vector3(0.2, WALL_H, 4.0)
            add_box(root, "Wall_%s%d" % [side, idx], at, size, Color(0.46, 0.43, 0.39))

    var kind := String(proto["kind"])
    if kind != "start":
        add_marker(root, "Spawn_1", Vector3(-3.0, 0.1, -3.0))
        add_marker(root, "Spawn_2", Vector3(3.0, 0.1, 3.0))
        if kind != "dead_end":
            add_marker(root, "Spawn_3", Vector3(3.0, 0.1, -3.0))
        add_marker(root, "Poi_loot_1", Vector3(-3.0, 0.1, 3.0))
        if kind == "dead_end":
            add_marker(root, "Poi_terminal_1", Vector3(0.0, 0.1, -2.0))

    if kind == "plaza":
        add_box(root, "LandmarkBase", Vector3(0.0, 0.5, 0.0), Vector3(2.5, 1.0, 2.5), Color(0.48, 0.5, 0.53))
        add_box(root, "LandmarkPillar", Vector3(0.0, 2.0, 0.0), Vector3(0.65, 2.0, 0.65), Color(0.62, 0.61, 0.56))
    return root


func add_box(root: Node3D, node_name: String, at: Vector3, size: Vector3, color: Color) -> void:
    var body := StaticBody3D.new()
    body.name = node_name
    body.position = at
    root.add_child(body)
    body.owner = root

    var visual := MeshInstance3D.new()
    visual.name = "Mesh"
    var mesh := BoxMesh.new()
    mesh.size = size
    visual.mesh = mesh
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    visual.material_override = material
    body.add_child(visual)
    visual.owner = root

    var collision := CollisionShape3D.new()
    collision.name = "Shape"
    var shape := BoxShape3D.new()
    shape.size = size
    collision.shape = shape
    body.add_child(collision)
    collision.owner = root


func add_marker(root: Node3D, node_name: String, at: Vector3) -> void:
    var marker := Marker3D.new()
    marker.name = node_name
    marker.position = at
    root.add_child(marker)
    marker.owner = root
