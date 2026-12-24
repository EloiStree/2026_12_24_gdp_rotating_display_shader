class_name PledsSubviewToTexture2D
extends Node


signal on_updated_texture(texture: Texture2D)


@export var _subviewport: SubViewport
@export var _rect_2d_for_debug: TextureRect
@export var _quad_for_debug: MeshInstance3D


func _ready() -> void:
	# make sure subviewport is in always rendering
	if _subviewport:
		_subviewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if _quad_for_debug:
		var source_material := _quad_for_debug.material_override as StandardMaterial3D
		if source_material:
			_quad_for_debug.material_override = source_material.duplicate()

func _process(_delta: float) -> void:
	if _subviewport:
		var texture: Texture2D = _subviewport.get_texture() as Texture2D
		on_updated_texture.emit(texture)
		if _rect_2d_for_debug:
			_rect_2d_for_debug.set_texture(texture)
		if _quad_for_debug:
			var material := _quad_for_debug.material_override as StandardMaterial3D
			if material:
				material.albedo_texture = texture
