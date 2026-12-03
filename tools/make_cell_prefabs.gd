extends SceneTree

const CELL: float = 12.0
const OUT_DIR := "res://world/prefabs/cells/"
const PROTOS := [
    {"name": "shop", "kind": "start", "weight": 1.0},
    {"name": "room_empty", "kind": "normal", "weight": 1.0},
    {"name": "room_pillars", "kind": "normal", "weight": 0.8},
    {"name": "room_crates", "kind": "normal", "weight": 0.8},
    {"name": "dead_end_room", "kind": "dead_end", "weight": 1.0},
    {"name": "plaza", "kind": "plaza", "weight": 1.0},
    {"name": "boss_room", "kind": "boss", "weight": 1.0},
    {"name": "corridor", "kind": "corridor", "weight": 1.0},
]


func _init() -> void:
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
    for proto in PROTOS:
        var path := OUT_DIR + String(proto["name"]) + ".tscn"
        if FileAccess.file_exists(path):
            print("Пропуск (уже есть): ", path)
            continue
        var root := build_cell(proto)
        var packed := PackedScene.new()
        packed.pack(root)
        print("Создан: ", path, " | код: ", ResourceSaver.save(packed, path))
        root.free()
    quit()


func build_cell(proto: Dictionary) -> Node3D:
    var root := Node3D.new()
    var cell_name := String(proto["name"])
    var kind := String(proto["kind"])
    root.name = cell_name.to_pascal_case()
    root.set_script(load("res://world/generator/room_tile.gd"))
    root.set("kind", kind)
    root.set("weight", float(proto["weight"]))

    add_box(root, "Floor", Vector3(0.0, -0.25, 0.0), Vector3(CELL, 0.5, CELL), Color(0.32, 0.34, 0.36))

    if kind != "start" and kind != "corridor":
        add_marker(root, "Spawn_1", Vector3(-4.5, 0.1, -2.5))
        add_marker(root, "Spawn_2", Vector3(4.5, 0.1, 2.5))
        if kind != "dead_end":
            add_marker(root, "Spawn_3", Vector3(2.5, 0.1, -4.5))
        add_marker(root, "Poi_loot_1", Vector3(-2.5, 0.1, 4.5))

    match cell_name:
        "corridor":
            add_marker(root, "Spawn_1", Vector3(0.0, 0.1, 0.0))
        "room_pillars":
            var i := 0
            for p in [Vector2(-3.0, -3.0), Vector2(3.0, -3.0), Vector2(-3.0, 3.0), Vector2(3.0, 3.0)]:
                i += 1
                add_box(root, "Pillar_%d" % i, Vector3(p.x, 1.5, p.y), Vector3(1.0, 3.0, 1.0), Color(0.5, 0.5, 0.52))
        "room_crates":
            add_box(root, "Crate_1", Vector3(3.5, 0.6, 3.5), Vector3(1.6, 1.2, 1.6), Color(0.45, 0.32, 0.18))
            add_box(root, "Crate_2", Vector3(-3.5, 0.6, 3.5), Vector3(1.6, 1.2, 1.6), Color(0.45, 0.32, 0.18))
        "dead_end_room":
            add_marker(root, "Poi_terminal_1", Vector3(3.5, 0.1, -3.5))
        "boss_room":
            add_marker(root, "Boss_1", Vector3(0.0, 0.1, 0.0))
            add_marker(root, "Spawn_4", Vector3(4.5, 0.1, -2.5))
            add_marker(root, "Spawn_5", Vector3(-4.5, 0.1, 2.5))
        "plaza":
            add_box(root, "LandmarkBase", Vector3(0.0, 0.5, 0.0), Vector3(2.5, 1.0, 2.5), Color(0.48, 0.5, 0.53))
            add_box(root, "LandmarkPillar", Vector3(0.0, 2.0, 0.0), Vector3(0.65, 2.0, 0.65), Color(0.62, 0.61, 0.56))
            add_marker(root, "Spawn_4", Vector3(4.5, 0.1, -2.5))
            add_marker(root, "Poi_loot_2", Vector3(-4.5, 0.1, 2.5))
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
