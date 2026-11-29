class_name Spinner
extends Node3D
## Rotates its node around its local Z axis (windmill sails).

var speed := 0.6


func _process(delta: float) -> void:
	rotate_object_local(Vector3.BACK, speed * delta)
