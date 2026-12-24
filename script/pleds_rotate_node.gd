class_name PledsRotateNode
extends Node


@export var _target_node: Node3D
@export var _rotation_speed_in_degrees: float = 720


func set_rotation_speed_in_degree(value_in_degree:float):
	_rotation_speed_in_degrees =value_in_degree

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	if _target_node:
		_target_node.rotate_z(deg_to_rad((_rotation_speed_in_degrees) * delta))
