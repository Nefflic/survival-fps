extends RefCounted

const Skeleton = preload("res://world/generator/street_skeleton.gd")
const HEIGHT_MIN: float = 6.0
const FLOOR_WEIGHTS := [0.25, 0.75]
const HEIGHT_MAX: float = 12.1
const HEIGHT_STEP: float = 0.25
const HEIGHT_MIN_DIFF: float = 0.75
const PICK_TRIES: int = 40
const DIRS4 := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const DIAGS := [Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]
const PALETTE := [
    Color(0.80, 0.62, 0.38),
    Color(0.74, 0.43, 0.30),
    Color(0.86, 0.78, 0.60),
    Color(0.78, 0.55, 0.48),
    Color(0.84, 0.72, 0.42),
    Color(0.62, 0.66, 0.60),
]
const LETTERS: String = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"

var id_of: Dictionary = {}
var buildings: Array = []
var neighbors: Dictionary = {}


static func is_building_cell(kind: Dictionary, c: Vector2i) -> bool:
    if c.x < 0 or c.x >= Skeleton.W or c.y < 0 or c.y > Skeleton.ROW_K:
        return false
    var k: String = String(kind.get(c, ""))
    return k == "" or k == "T"


func build(kind: Dictionary, rng: RandomNumberGenerator) -> void:
    id_of.clear()
    buildings.clear()
    neighbors.clear()
    for y in range(Skeleton.ROW_K + 1):
        for x in range(Skeleton.W):
            var c := Vector2i(x, y)
            if id_of.has(c) or not is_building_cell(kind, c):
                continue
            flood(kind, c)
    link_neighbors(kind)
    assign_looks(rng)


func flood(kind: Dictionary, start: Vector2i) -> void:
    var id: int = buildings.size()
    var cells: Array = []
    var tunnels: int = 0
    var stack: Array = [start]
    id_of[start] = id
    while not stack.is_empty():
        var c: Vector2i = stack.pop_back()
        cells.append(c)
        if String(kind.get(c, "")) == "T":
            tunnels += 1
        for d in DIRS4:
            var n: Vector2i = c + d
            if id_of.has(n) or not is_building_cell(kind, n):
                continue
            id_of[n] = id
            stack.append(n)
    buildings.append({"id": id, "cells": cells, "tunnels": tunnels, "height": 0.0, "palette": 0, "color": Color.WHITE, "done": false})
    neighbors[id] = {}


func touch(a: int, other: Vector2i) -> void:
    if not id_of.has(other):
        return
    var b: int = int(id_of[other])
    if a == b:
        return
    neighbors[a][b] = true
    neighbors[b][a] = true


func link_neighbors(kind: Dictionary) -> void:
    for key in id_of.keys():
        var c: Vector2i = key
        var a: int = int(id_of[c])
        for d in DIAGS:
            touch(a, c + d)
        for d in DIRS4:
            var k: String = String(kind.get(c + d, ""))
            if k == "u" or k == "t":
                touch(a, c + d * 2)


static func floors_height(f: int) -> float:
    return 4.05 + 2.5 * float(f - 1)


func pick_floors(rng: RandomNumberGenerator) -> int:
    var r: float = rng.randf()
    if r < float(FLOOR_WEIGHTS[0]):
        return 2
    if r < float(FLOOR_WEIGHTS[1]):
        return 3
    return 4


func min_gap(idx: int, height: float) -> float:
    var gap: float = 1000.0
    for nid in neighbors[idx]:
        var nb: Dictionary = buildings[int(nid)]
        if bool(nb["done"]):
            gap = minf(gap, absf(float(nb["height"]) - height))
    return gap


func palette_free(idx: int, p: int) -> bool:
    for nid in neighbors[idx]:
        var nb: Dictionary = buildings[int(nid)]
        if bool(nb["done"]) and int(nb["palette"]) == p:
            return false
    return true


func assign_looks(rng: RandomNumberGenerator) -> void:
    var order: Array = []
    for i in range(buildings.size()):
        order.append(i)
    for i in range(order.size() - 1, 0, -1):
        var j: int = rng.randi_range(0, i)
        var tmp = order[i]
        order[i] = order[j]
        order[j] = tmp
    order.sort_custom(func(a, b): return neighbors[a].size() > neighbors[b].size())
    for idx in order:
        var i: int = int(idx)
        var b: Dictionary = buildings[i]
        var best_h: float = HEIGHT_MIN
        var best_gap: float = -1.0
        var best_f: int = 3
        for t in range(PICK_TRIES):
            var fl: int = pick_floors(rng)
            var h: float = floors_height(fl) + snappedf(rng.randf_range(-0.4, 0.4), HEIGHT_STEP)
            var gap: float = min_gap(i, h)
            if gap >= HEIGHT_MIN_DIFF:
                best_h = h
                best_f = fl
                break
            if gap > best_gap:
                best_gap = gap
                best_h = h
                best_f = fl
        var free: Array = []
        for p in range(PALETTE.size()):
            if palette_free(i, p):
                free.append(p)
        if free.is_empty():
            for p in range(PALETTE.size()):
                free.append(p)
        var pal: int = int(free[rng.randi_range(0, free.size() - 1)])
        b["height"] = best_h
        b["floors"] = best_f
        b["palette"] = pal
        b["color"] = PALETTE[pal]
        b["done"] = true


func validate(kind: Dictionary) -> Array:
    var issues: Array = []
    for y in range(Skeleton.ROW_K + 1):
        for x in range(Skeleton.W):
            var c := Vector2i(x, y)
            if is_building_cell(kind, c) and not id_of.has(c):
                issues.append("клетка здания без номера")
    for key in id_of.keys():
        var c: Vector2i = key
        for d in DIRS4:
            var n: Vector2i = c + d
            if id_of.has(n) and int(id_of[n]) != int(id_of[c]):
                issues.append("клетки одного блока в разных домах")
    for b in buildings:
        var h: float = float(b["height"])
        if h < HEIGHT_MIN - 0.001 or h > HEIGHT_MAX + 0.001:
            issues.append("высота вне диапазона")
    for key in neighbors.keys():
        var ia: int = int(key)
        for nid in neighbors[ia]:
            var ib: int = int(nid)
            if ib < ia:
                continue
            var ba: Dictionary = buildings[ia]
            var bb: Dictionary = buildings[ib]
            if absf(float(ba["height"]) - float(bb["height"])) < HEIGHT_MIN_DIFF:
                issues.append("соседние дома близки по высоте")
            if int(ba["palette"]) == int(bb["palette"]):
                issues.append("соседние дома одного цвета")
    return issues


func ascii_ids(sk) -> String:
    var text: String = ""
    for y in range(Skeleton.ROW_K, -1, -1):
        var row: String = ""
        for x in range(Skeleton.W):
            var c := Vector2i(x, y)
            var ch: String = sk.glyph(c)
            if id_of.has(c) and String(sk.kind.get(c, "")) != "T":
                ch = LETTERS[int(id_of[c]) % LETTERS.length()]
            row += ch + " "
        text += row + "\n"
    return text
