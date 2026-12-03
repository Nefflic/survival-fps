extends Node3D

var velocity: Vector3 = Vector3.ZERO
var age: float = 0.0
var resting: bool = false
var rest_height: float = 0.005


func launch(initial: Vector3) -> void:
    velocity = initial
    rotation = Vector3(0.0, randf() * TAU, PI * 0.5)


func _physics_process(delta: float) -> void:
    age += delta
    if age > 5.0:
        queue_free()
        return
    if resting:
        return

    velocity.y -= 9.8 * delta
    global_position += velocity * delta

    if global_position.y <= rest_height and velocity.y < 0.0:
        global_position.y = rest_height
        if absf(velocity.y) < 0.6:
            resting = true
            rotation = Vector3(0.0, rotation.y, PI * 0.5)
        else:
            velocity.y = -velocity.y * 0.35
            velocity.x *= 0.5
            velocity.z *= 0.5
