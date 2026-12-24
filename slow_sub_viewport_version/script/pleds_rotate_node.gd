class_name PledsRotateNode
extends Node


@export var _target_node: Node3D
@export var _rotation_speed_in_degrees: float = 720


func set_speed_rotation_in_degree(degree:float):
	_rotation_speed_in_degrees =degree


func _process(delta: float) -> void:
	if _target_node:
		_target_node.rotate_z(deg_to_rad((_rotation_speed_in_degrees) * delta))
