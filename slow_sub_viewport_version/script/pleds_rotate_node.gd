class_name PledsRotateNode
extends Node


@export var _target_node: Node3D
@export var _rotation_speed_in_degrees: float = 720
@export var _z_zero_value_in_degree:float =90

func reset_rotation_to_zero():
	if _target_node:
		_target_node.rotation.z = deg_to_rad(_z_zero_value_in_degree)

var _last_rotation_timestamp_usec: int

func _ready() -> void:
	_last_rotation_timestamp_usec = Time.get_ticks_usec()

func set_speed_rotation_in_degree_float(degree:float):
	_rotation_speed_in_degrees =degree
	
func set_speed_rotation_in_degree_integer(degree:int):
	_rotation_speed_in_degrees =degree




func _process(delta: float) -> void:
	var current_timestamp_usec := Time.get_ticks_usec()
	var elapsed_seconds := float(current_timestamp_usec - _last_rotation_timestamp_usec) / 1_000_000.0
	_last_rotation_timestamp_usec = current_timestamp_usec
	if _target_node:
		_target_node.rotate_z(deg_to_rad(_rotation_speed_in_degrees * elapsed_seconds))
