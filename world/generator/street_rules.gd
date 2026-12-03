extends RefCounted

const CLOSED_CHANCE: float = 0.3
const EXTRA_MAX: int = 3
const WIDE_GAP: int = 2


static func lane_group(x: int) -> int:
    if x < 3:
        return 0
    if x > 5:
        return 2
    return 1


static func gap_candidates(g, max_gap: int) -> Array:
    var out: Array = []
    for key in g.links.keys():
        var a: Vector2i = key
        if a == g.START_CELL or a.y < 1 or a.y > g.GRID_D - 2:
            continue
        for gap in range(1, max_gap + 1):
            var b: Vector2i = a + Vector2i(gap + 1, 0)
            if not g.in_bounds(b) or not g.links.has(b) or b == g.START_CELL:
                continue
            if int(g.route_of.get(a, -1)) == int(g.route_of.get(b, -2)):
                continue
            var mids: Array = []
            var path_clear: bool = true
            for i in range(1, gap + 1):
                var m: Vector2i = a + Vector2i(i, 0)
                if g.links.has(m) or m == g.START_CELL:
                    path_clear = false
                mids.append(m)
            if not path_clear:
                continue
            out.append({"a": a, "b": b, "mids": mids, "gap": gap})
    return out


static func is_valid(g, c: Dictionary) -> bool:
    var a: Vector2i = c["a"]
    var b: Vector2i = c["b"]
    if not g.links.has(a) or not g.links.has(b):
        return false
    for m in c["mids"]:
        var cell: Vector2i = m
        if g.links.has(cell):
            return false
        if g.bridge_cells.has(cell + Vector2i(0, 1)) or g.bridge_cells.has(cell + Vector2i(0, -1)):
            return false
    if int(c["gap"]) == 1 and (g.has_link(a, "W") or g.has_link(b, "E")):
        return false
    return true


static func pick_pool(g, list: Array, want_a: int, want_b: int) -> Array:
    return list.filter(func(c): return lane_group(c["a"].x) == want_a and lane_group(c["b"].x) == want_b and is_valid(g, c))


static func place(g, c: Dictionary) -> void:
    var a: Vector2i = c["a"]
    var chain: Array = [a]
    for m in c["mids"]:
        chain.append(m)
    chain.append(c["b"])
    for i in range(chain.size() - 1):
        var from_cell: Vector2i = chain[i]
        g.link(from_cell, "E")
    for m in c["mids"]:
        g.bridge_cells[m] = true
    g.bridges.append({"a": a, "b": c["b"], "cells": c["mids"], "closed": g.rng.randf() < CLOSED_CHANCE})


static func add_bridges(g) -> void:
    g.bridges.clear()
    g.bridge_cells.clear()
    var singles: Array = gap_candidates(g, 1)
    var wide: Array = gap_candidates(g, WIDE_GAP).filter(func(c): return int(c["gap"]) == WIDE_GAP)

    for pair in [[0, 1], [1, 2]]:
        var want_a: int = pair[0]
        var want_b: int = pair[1]
        var must_pool: Array = pick_pool(g, singles, want_a, want_b)
        if must_pool.is_empty():
            must_pool = pick_pool(g, wide, want_a, want_b)
            if not must_pool.is_empty():
                push_warning("Перемычка между направлениями %d и %d шире одной клетки (seed %d)" % [want_a, want_b, g.seed_value])
        if must_pool.is_empty():
            push_warning("Нет перемычки между направлениями %d и %d (seed %d)" % [want_a, want_b, g.seed_value])
            continue
        place(g, must_pool[g.rng.randi_range(0, must_pool.size() - 1)])

    var extra: int = g.rng.randi_range(0, EXTRA_MAX)
    for i in range(extra):
        var free_pool: Array = singles.filter(func(c): return is_valid(g, c))
        if free_pool.is_empty():
            break
        place(g, free_pool[g.rng.randi_range(0, free_pool.size() - 1)])


static func add_visual_box(g, at: Vector3, size: Vector3, color: Color) -> void:
    var visual := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
    visual.mesh = mesh
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    visual.material_override = material
    visual.position = at
    g.root.add_child(visual)


static func build_bridge_visuals(g) -> void:
    var h: float = g.CELL * 0.5
    var k: float = g.DOOR * 0.5
    var quad: float = h - k
    for key in g.bridge_cells.keys():
        var c: Vector2i = key
        var closed: bool = false
        for bridge in g.bridges:
            if bridge["closed"] and bridge["cells"].has(c):
                closed = true
        var base: Vector3 = g.cell_world(c)
        var height: float = g.rng.randf_range(5.5, 9.0)
        var shade: float = g.rng.randf_range(0.28, 0.4)
        var color := Color(shade, shade, shade + 0.03)
        for sz in [-1.0, 1.0]:
            var at: Vector3 = base + Vector3(0.0, height * 0.5, float(sz) * (k + quad * 0.5))
            add_visual_box(g, at, Vector3(g.CELL - 0.05, height, quad - 0.05), color)
        if closed:
            var roof: float = height - g.WALL_H
            var roof_at: Vector3 = base + Vector3(0.0, g.WALL_H + roof * 0.5, 0.0)
            add_visual_box(g, roof_at, Vector3(g.CELL - 0.05, roof, g.DOOR), color)
