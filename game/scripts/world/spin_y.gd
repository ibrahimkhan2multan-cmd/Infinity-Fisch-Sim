class_name SpinY
extends Node3D
## Slowly turns its node around the vertical axis (floating rings above Starfall Isle).

var speed := 0.25


func _process(delta: float) -> void:
	rotate_y(speed * delta)
