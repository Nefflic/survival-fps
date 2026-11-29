extends Node3D

# Тип: start, side, normal, dead_end, plaza
@export var kind: String = "normal"
@export var weight: float = 1.0
# Открытые проёмы: сторона (N, E, S, W) + номер трети стороны (0, 1, 2).
# N и S считаются слева направо (по X), E и W спереди назад (по Z).
@export var doors: PackedStringArray = PackedStringArray()
