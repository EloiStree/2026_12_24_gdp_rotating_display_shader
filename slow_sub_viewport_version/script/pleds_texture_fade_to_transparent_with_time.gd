class_name PledsTextureFadeToTransparentWithTime
extends Node

signal on_updated_texture(texture: Texture2D)

@export var _debug_texture_rect: TextureRect

@export var _debug_quad: MeshInstance3D
@export_range(0.0, 1.0, 0.001) var black_color_cutoff: float = 0.05
@export_range(0.0, 1.0, 0.001) var pixel_difference_threshold: float = 0.012
@export_range(0.0, 1.0, 0.001) var mask_fade_rate: float = 0.003
@export_range(0.0, 1.0, 0.001) var mask_min_value_for_lerp: float = 0.2

const MASK_SHADER_CODE = """
shader_type canvas_item;

uniform sampler2D source_texture : filter_nearest;
uniform sampler2D previous_texture : filter_nearest;
uniform sampler2D previous_mask : filter_nearest;
uniform float pixel_difference_threshold = 0.012;
uniform float mask_fade_rate = 0.003;
uniform float mask_min_value_for_lerp = 0.2;
uniform bool has_previous_frame = false;

void fragment() {
	vec4 current_color = texture(source_texture, UV);
	vec4 previous_color = texture(previous_texture, UV);
	vec4 color_difference = abs(current_color - previous_color);
	float difference = max(
		max(max(color_difference.r, color_difference.g), color_difference.b),
		color_difference.a
	);
	float previous_mask_value = texture(previous_mask, UV).r;
	float mask_value = !has_previous_frame || difference > pixel_difference_threshold
		? 1.0
		: mix(previous_mask_value, mask_min_value_for_lerp, mask_fade_rate);
	COLOR = vec4(vec3(mask_value), 1.0);
}
"""

const FILTER_SHADER_CODE = """
shader_type canvas_item;

uniform sampler2D source_texture : source_color, filter_nearest;
uniform sampler2D change_mask : filter_nearest;
uniform float black_color_cutoff = 0.05;

void fragment() {
	vec4 sampled_color = texture(source_texture, UV);
	float mask_value = texture(change_mask, UV).r;
	float brightness = max(max(sampled_color.r, sampled_color.g), sampled_color.b);
	sampled_color.a *= mask_value;
	if (sampled_color.a <= 0.001 || brightness <= black_color_cutoff) {
		COLOR = vec4(0.0);
	} else {
		COLOR = sampled_color;
	}
}
"""

const COPY_SHADER_CODE = """
shader_type canvas_item;

uniform sampler2D source_texture : filter_nearest;

void fragment() {
	COLOR = texture(source_texture, UV);
}
"""

var _output_viewport: SubViewport
var _output_material: ShaderMaterial
var _mask_viewports: Array[SubViewport] = []
var _mask_materials: Array[ShaderMaterial] = []
var _previous_mask_index: int = 0
var _write_mask_index: int = 1
var _history_viewports: Array[SubViewport] = []
var _history_materials: Array[ShaderMaterial] = []
var _previous_history_index: int = 0
var _write_history_index: int = 1
var _has_previous_frame: bool = false
var _display_material: StandardMaterial3D


func _ready() -> void:
	if _debug_quad:
		var source_material := _debug_quad.material_override as StandardMaterial3D
		if source_material:
			_display_material = source_material.duplicate() as StandardMaterial3D
			_display_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_debug_quad.material_override = _display_material


func update_with_last_texture(texture: Texture2D) -> void:
	if not texture:
		return

	var texture_size := Vector2i(texture.get_size())
	if texture_size.x <= 0 or texture_size.y <= 0:
		return

	_ensure_output(texture_size)
	var previous_texture := _history_viewports[_previous_history_index].get_texture()
	var previous_mask := _mask_viewports[_previous_mask_index].get_texture()
	var write_mask_material := _mask_materials[_write_mask_index]
	write_mask_material.set_shader_parameter("source_texture", texture)
	write_mask_material.set_shader_parameter("previous_texture", previous_texture)
	write_mask_material.set_shader_parameter("previous_mask", previous_mask)
	write_mask_material.set_shader_parameter("mask_min_value_for_lerp", mask_min_value_for_lerp)
	write_mask_material.set_shader_parameter(
		"pixel_difference_threshold",
		pixel_difference_threshold
	)
	write_mask_material.set_shader_parameter("mask_fade_rate", mask_fade_rate)
	write_mask_material.set_shader_parameter("has_previous_frame", _has_previous_frame)
	_mask_viewports[_write_mask_index].render_target_update_mode = SubViewport.UPDATE_ONCE

	_output_material.set_shader_parameter("source_texture", texture)
	_output_material.set_shader_parameter(
		"change_mask",
		_mask_viewports[_write_mask_index].get_texture()
	)
	_output_material.set_shader_parameter("black_color_cutoff", black_color_cutoff)
	_output_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

	var write_material := _history_materials[_write_history_index]
	write_material.set_shader_parameter("source_texture", texture)
	_history_viewports[_write_history_index].render_target_update_mode = SubViewport.UPDATE_ONCE
	_previous_history_index = _write_history_index
	_write_history_index = 1 - _write_history_index
	_previous_mask_index = _write_mask_index
	_write_mask_index = 1 - _write_mask_index
	_has_previous_frame = true

	var filtered_texture := _output_viewport.get_texture()
	if _debug_texture_rect:
		_debug_texture_rect.texture = filtered_texture
	if _display_material:
		_display_material.albedo_texture = filtered_texture
	on_updated_texture.emit(filtered_texture)


func _ensure_output(texture_size: Vector2i) -> void:
	if _output_viewport and _output_viewport.size == texture_size:
		return

	if _output_viewport:
		_output_viewport.queue_free()
	for mask_viewport in _mask_viewports:
		mask_viewport.queue_free()
	for history_viewport in _history_viewports:
		history_viewport.queue_free()

	_mask_viewports.clear()
	_mask_materials.clear()
	for index in range(2):
		var mask_viewport := _create_shader_viewport(
			"TransparencyMask%d" % index,
			texture_size,
			MASK_SHADER_CODE
		)
		_mask_viewports.append(mask_viewport)
		_mask_materials.append(_get_viewport_material(mask_viewport))
	_output_viewport = _create_shader_viewport(
		"FilteredTextureOutput",
		texture_size,
		FILTER_SHADER_CODE
	)
	_output_material = _get_viewport_material(_output_viewport)
	_history_viewports.clear()
	_history_materials.clear()
	for index in range(2):
		var history_viewport := _create_shader_viewport(
			"FrameHistory%d" % index,
			texture_size,
			COPY_SHADER_CODE
		)
		_history_viewports.append(history_viewport)
		_history_materials.append(_get_viewport_material(history_viewport))
	_previous_history_index = 0
	_write_history_index = 1
	_previous_mask_index = 0
	_write_mask_index = 1
	_has_previous_frame = false


func _create_shader_viewport(
	viewport_name: String,
	texture_size: Vector2i,
	shader_code: String
) -> SubViewport:
	var shader := Shader.new()
	shader.code = shader_code
	var viewport := SubViewport.new()
	viewport.name = viewport_name
	viewport.size = texture_size
	viewport.transparent_bg = true
	viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(viewport)

	var output_rect := ColorRect.new()
	output_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	output_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = shader
	output_rect.material = material
	viewport.add_child(output_rect)
	return viewport


func _get_viewport_material(viewport: SubViewport) -> ShaderMaterial:
	var output_rect := viewport.get_child(0) as ColorRect
	return output_rect.material as ShaderMaterial
