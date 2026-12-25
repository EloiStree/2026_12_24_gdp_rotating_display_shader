class_name PledsDefaultLedsBarTexture
extends Node


signal on_texture_updated(texture: Texture2D)


@export var _mesh_to_affect: MeshInstance3D
@export var _albedo_material_index: int = 0

@export_range(1, 4096, 1) var _leds_count: int = 100

var _texture_builder_color: Array[Color]
var _leds_image: Image
var _leds_texture: ImageTexture
var _leds_material: BaseMaterial3D
var _material_target: MeshInstance3D
var _material_surface: int = -1

@export var _lerp_max_color: Color = Color(1,0,0)
@export var _lerp_min_color: Color = Color(0.1, 0,0)
@export var _off_color: Color = Color(0, 0, 0)

@export var _use_random_at_ready:bool=true


func _ready() -> void:
	_reset_builder()
	if _use_random_at_ready:
		for i in range(_leds_count):
			_texture_builder_color[i] = Color(randf(), randf(), randf())
	refresh_texture_from_texture_builder()


func set_leds_from_packed_byte_array(pack: PackedByteArray) -> void:
	var bit_pack_size :int= ceili(float(_leds_count) / 8.0)
	if pack.size() <= bit_pack_size:
		set_leds_with_pack_of_bits(pack)
	elif pack.size() <= _leds_count:
		set_leds_with_pack_of_bytes(pack)
	else:
		set_leds_with_pack_of_rgb_triplets(pack)


func set_leds_with_pack_of_bits(pack: PackedByteArray) -> void:
	_reset_builder()
	for i in range(mini(_leds_count, pack.size() * 8)):
		var byte_index := i / 8
		var bit_index := i % 8
		var bit := (pack[byte_index] >> (7 - bit_index)) & 1
		_texture_builder_color[i] = _lerp_max_color if bit == 1 else _lerp_min_color
	refresh_texture_from_texture_builder()


func set_leds_with_pack_of_bytes(pack: PackedByteArray) -> void:
	_reset_builder()
	for i in range(mini(_leds_count, pack.size())):
		var percent := float(pack[i]) / 255.0
		_texture_builder_color[i] = _lerp_min_color.lerp(_lerp_max_color, percent)
	refresh_texture_from_texture_builder()


func set_leds_with_pack_of_rgb_triplets(pack: PackedByteArray) -> void:
	_reset_builder()
	for i in range(mini(_leds_count, pack.size() / 3)):
		var byte_index := i * 3
		var r := float(pack[byte_index]) / 255.0
		var g := float(pack[byte_index + 1]) / 255.0
		var b := float(pack[byte_index + 2]) / 255.0
		_texture_builder_color[i] = Color(r, g, b)
	refresh_texture_from_texture_builder()


func set_leds_to(color_array: Array[Color]) -> void:
	_reset_builder()
	for i in range(mini(_leds_count, color_array.size())):
		_texture_builder_color[i] = color_array[i]
	refresh_texture_from_texture_builder()


func refresh_texture_from_texture_builder() -> void:
	if _texture_builder_color.size() != _leds_count:
		_reset_builder()
	if not _leds_image or _leds_image.get_width() != _leds_count:
		_leds_image = Image.create(_leds_count, 1, false, Image.FORMAT_RGBA8)

	for i in range(_leds_count):
		_leds_image.set_pixel(i, 0, _texture_builder_color[i])

	if _leds_texture and _leds_texture.get_width() == _leds_count:
		_leds_texture.update(_leds_image)
	else:
		_leds_texture = ImageTexture.create_from_image(_leds_image)
	_apply_texture_to_mesh()
	on_texture_updated.emit(_leds_texture)


func _reset_builder() -> void:
	_texture_builder_color.resize(_leds_count)
	for i in range(_leds_count):
		_texture_builder_color[i] = _off_color


func _apply_texture_to_mesh() -> void:
	if not _mesh_to_affect or not _mesh_to_affect.mesh:
		return
	if (
		_albedo_material_index < 0
		or _albedo_material_index >= _mesh_to_affect.mesh.get_surface_count()
	):
		return

	if (
		_mesh_to_affect != _material_target
		or _albedo_material_index != _material_surface
		or not _leds_material
	):
		var source_material := (
			_mesh_to_affect.get_surface_override_material(_albedo_material_index)
			as BaseMaterial3D
		)
		if not source_material:
			source_material = (
				_mesh_to_affect.mesh.surface_get_material(_albedo_material_index)
				as BaseMaterial3D
			)
		if not source_material:
			source_material = _mesh_to_affect.material_override as BaseMaterial3D
		if not source_material:
			return

		_leds_material = source_material.duplicate() as BaseMaterial3D
		_leds_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_material_target = _mesh_to_affect
		_material_surface = _albedo_material_index

	_leds_material.albedo_texture = _leds_texture
	_mesh_to_affect.set_surface_override_material(_albedo_material_index, _leds_material)
