class_name PledsTexturePersistanceWithShaderExperimentAIV001
extends Node

signal on_updated_texture(texture: Texture2D)

@export var _debug_texture_rect: TextureRect
@export var _debug_quad: MeshInstance3D
@export_range(0.01, 2.0, 0.01) var persistence_time_seconds: float = 0.18
@export_range(0.0, 1.0, 0.001) var black_color_cutoff: float = 0.05

const HISTORY_FRAME_COUNT: int = 20
const HISTORY_MAX_DIMENSION: int = 128
const PERSISTENCE_SHADER_CODE = """
shader_type canvas_item;

uniform sampler2D history_atlas : source_color, filter_linear;
uniform vec2 frame_size = vec2(128.0, 128.0);
uniform int newest_index = 0;
uniform int history_count = 0;
uniform float history_ages[20];
uniform float history_durations[20];
uniform float persistence_time_seconds = 0.35;
uniform float black_color_cutoff = 0.05;

void fragment() {
	vec3 color_history = vec3(0.0);
	float color_weight = 0.0;
	float light_history = 0.0;
	vec2 local_uv = (vec2(0.5) + UV * (frame_size - vec2(1.0))) / frame_size;
	for (int age = 0; age < 20; age++) {
		if (age < history_count) {
			int frame_index = (newest_index - age + 20) % 20;
			vec2 atlas_uv = vec2((float(frame_index) + local_uv.x) / 20.0, local_uv.y);
			vec4 frame_color = texture(history_atlas, atlas_uv);
			float brightness = max(max(frame_color.r, frame_color.g), frame_color.b);
			if (frame_color.a > 0.001 && brightness > 0.001) {
				float light_mask = smoothstep(
					black_color_cutoff,
					black_color_cutoff + 0.04,
					brightness
				);
				if (light_mask > 0.0) {
					float persistence = max(persistence_time_seconds, 0.001);
					float decay = exp(-history_ages[age] / persistence);
					float exposure = 1.0 - exp(-history_durations[age] / persistence);
					float contribution = decay * exposure * light_mask * frame_color.a;
					color_history += (frame_color.rgb / brightness) * contribution;
					color_weight += contribution;
					light_history += contribution;
				}
			}
		}
	}
	vec3 output_color = color_history / max(color_weight, 0.0001);
	COLOR = vec4(output_color, clamp(light_history, 0.0, 1.0));
}
"""

var _history_image: Image
var _history_texture: ImageTexture
var _history_size: Vector2i = Vector2i.ZERO
var _output_viewport: SubViewport
var _output_material: ShaderMaterial
var _newest_index: int = -1
var _history_count: int = 0
var _history_timestamps_usec: PackedInt64Array = PackedInt64Array()
var _history_durations_seconds: PackedFloat32Array = PackedFloat32Array()
var _last_update_usec: int = 0
var _display_material: StandardMaterial3D


func _ready() -> void:
	if _debug_quad:
		var source_material := _debug_quad.material_override as StandardMaterial3D
		if source_material:
			_display_material = source_material.duplicate() as StandardMaterial3D
			_display_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_display_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_debug_quad.material_override = _display_material


func update_with_last_texture(texture: Texture2D) -> void:
	if not texture:
		return

	var texture_size := texture.get_size()
	if texture_size.x <= 0 or texture_size.y <= 0:
		return

	_ensure_history(texture_size)
	var frame_image := texture.get_image()
	if frame_image.is_empty():
		return
	frame_image.convert(Image.FORMAT_RGBA8)
	frame_image.resize(_history_size.x, _history_size.y, Image.INTERPOLATE_LANCZOS)
	var atlas_position := Vector2i((_newest_index + 1) % HISTORY_FRAME_COUNT * _history_size.x, 0)
	_history_image.blit_rect(
		frame_image,
		Rect2i(Vector2i.ZERO, _history_size),
		atlas_position
	)
	_newest_index = (_newest_index + 1) % HISTORY_FRAME_COUNT
	_history_count = mini(_history_count + 1, HISTORY_FRAME_COUNT)
	if _history_texture:
		_history_texture.update(_history_image)
	else:
		_history_texture = ImageTexture.create_from_image(_history_image)

	var now_usec := Time.get_ticks_usec()
	var elapsed_seconds := 1.0 / 60.0
	if _last_update_usec > 0:
		elapsed_seconds = float(now_usec - _last_update_usec) / 1000000.0
	_last_update_usec = now_usec
	_history_timestamps_usec[_newest_index] = now_usec
	_history_durations_seconds[_newest_index] = elapsed_seconds
	var history_ages := PackedFloat32Array()
	var history_durations := PackedFloat32Array()
	history_ages.resize(HISTORY_FRAME_COUNT)
	history_durations.resize(HISTORY_FRAME_COUNT)
	for age in range(HISTORY_FRAME_COUNT):
		var frame_index := (_newest_index - age + HISTORY_FRAME_COUNT) % HISTORY_FRAME_COUNT
		if age < _history_count:
			history_ages[age] = float(now_usec - _history_timestamps_usec[frame_index]) / 1000000.0
			history_durations[age] = _history_durations_seconds[frame_index]
	_output_material.set_shader_parameter("history_atlas", _history_texture)
	_output_material.set_shader_parameter("frame_size", Vector2(_history_size))
	_output_material.set_shader_parameter("newest_index", _newest_index)
	_output_material.set_shader_parameter("history_count", _history_count)
	_output_material.set_shader_parameter("history_ages", history_ages)
	_output_material.set_shader_parameter("history_durations", history_durations)
	_output_material.set_shader_parameter("persistence_time_seconds", persistence_time_seconds)
	_output_material.set_shader_parameter("black_color_cutoff", black_color_cutoff)

	var persistent_texture := _output_viewport.get_texture()
	if _debug_texture_rect:
		_debug_texture_rect.texture = persistent_texture
	if _display_material:
		_display_material.albedo_texture = persistent_texture
	on_updated_texture.emit(persistent_texture)


func _ensure_history(texture_size: Vector2i) -> void:
	if _output_viewport and _output_viewport.size == texture_size:
		return

	if _output_viewport:
		_output_viewport.queue_free()
	var scale := minf(
		1.0,
		float(HISTORY_MAX_DIMENSION) / float(maxi(texture_size.x, texture_size.y))
	)
	_history_size = Vector2i(
		maxi(1, roundi(texture_size.x * scale)),
		maxi(1, roundi(texture_size.y * scale))
	)
	_history_image = Image.create(
		_history_size.x * HISTORY_FRAME_COUNT,
		_history_size.y,
		false,
		Image.FORMAT_RGBA8
	)
	_history_image.fill(Color.TRANSPARENT)
	_history_texture = null
	_newest_index = -1
	_history_count = 0
	_history_timestamps_usec.resize(HISTORY_FRAME_COUNT)
	_history_timestamps_usec.fill(0)
	_history_durations_seconds.resize(HISTORY_FRAME_COUNT)
	_history_durations_seconds.fill(0.0)
	_last_update_usec = 0

	var persistence_shader := Shader.new()
	persistence_shader.code = PERSISTENCE_SHADER_CODE
	_output_viewport = SubViewport.new()
	_output_viewport.name = "PersistenceOutput"
	_output_viewport.size = texture_size
	_output_viewport.transparent_bg = true
	_output_viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	_output_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_output_viewport)

	var output_rect := ColorRect.new()
	output_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	output_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_output_material = ShaderMaterial.new()
	_output_material.shader = persistence_shader
	output_rect.material = _output_material
	_output_viewport.add_child(output_rect)