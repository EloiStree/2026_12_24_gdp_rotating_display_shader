extends Node3D

@export_range(-10.0, 10.0, 0.1) var rotation_speed: float = 2.0

@onready var led_bar: MeshInstance3D = $SubViewport/LEDBar
@onready var display_viewport: SubViewport = $SubViewport
@onready var display_material: StandardMaterial3D = (
	$DisplayQuad.material_override as StandardMaterial3D
)


func _ready() -> void:
	display_material.albedo_texture = display_viewport.get_texture()


func _process(delta: float) -> void:
	led_bar.rotate_z(rotation_speed * delta)
