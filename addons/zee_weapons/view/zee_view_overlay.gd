class_name ZeeViewOverlay
extends Node

## Draws the view model's layer a second time, from a camera of its own in a transparent SubViewport, composited under the HUD.
## That pass has no world in it, so a wall the player stands against cannot hide the gun; only a SubViewport has a depth buffer of its own on every renderer, the web build included.

var _canvas: CanvasLayer
var _rect: TextureRect
var _viewport: SubViewport
var _camera: Camera3D
var _layer_mask: int = 0
## The drawn-frame count the pass went live (or changed size) on, and that size; see [method _go_live].
var _fresh_from: int = -1
var _fresh_size := Vector2i.ZERO

## Builds the nodes under [param host], showing render layer [param layer] (1 to 20).
func setup(host: Node, layer: int) -> void:
	_layer_mask = 1 << (layer - 1)
	_canvas = CanvasLayer.new()
	_canvas.name = "ViewOverlay"
	# Below the default layer, so the HUD draws over the gun.
	_canvas.layer = -1
	_canvas.visible = false
	_viewport = SubViewport.new()
	_viewport.transparent_bg = true
	_viewport.disable_3d = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_camera = Camera3D.new()
	_camera.cull_mask = _layer_mask
	_viewport.add_child(_camera)
	_rect = TextureRect.new()
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_rect.texture = _viewport.get_texture()
	_canvas.add_child(_rect)
	_canvas.add_child(_viewport)
	host.add_child(_canvas)

## True while the second pass is drawn.
func is_active() -> bool:
	return _canvas != null and _canvas.visible

## Turns the pass on or off and, while on, copies [param source]'s view into it.
func update(active: bool, source: Camera3D) -> void:
	if _canvas == null:
		return
	if not active or source == null or not source.is_inside_tree():
		_canvas.visible = false
		_set_mode(SubViewport.UPDATE_DISABLED)
		return
	var vp := source.get_viewport()
	var size := Vector2i(vp.get_visible_rect().size)
	if size.x > 0 and size.y > 0 and _viewport.size != size:
		_viewport.size = size
	_follow_sharpness(vp)
	_camera.projection = source.projection
	_camera.fov = source.fov
	_camera.size = source.size
	_camera.near = source.near
	_camera.far = source.far
	_camera.keep_aspect = source.keep_aspect
	_camera.h_offset = source.h_offset
	_camera.v_offset = source.v_offset
	_camera.environment = source.environment
	_camera.attributes = source.attributes
	_camera.global_transform = source.global_transform
	_camera.current = true
	_canvas.visible = true
	_go_live()

## Draws the pass on the very frame it goes live or changes size. UPDATE_WHEN_VISIBLE only draws a viewport whose texture the last frame
## used, so the first frame showed whatever was in that GPU memory. After it the viewport stops with whatever hides its picture.
func _go_live() -> void:
	if _viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED or _viewport.size != _fresh_size:
		_fresh_from = Engine.get_frames_drawn()
		_fresh_size = _viewport.size
	_set_mode(SubViewport.UPDATE_ALWAYS if Engine.get_frames_drawn() == _fresh_from else SubViewport.UPDATE_WHEN_VISIBLE)

## Samples the gun's textures as [param vp] does, or a gun that touches a wall turns sharper or softer. This pass is drawn at the full
## picture size, so the bias a 3D scale under 1 adds on the screen does not belong here.
# hot-script: engine getters copied to engine setters, nothing to compute natively
func _follow_sharpness(vp: Viewport) -> void:
	_viewport.msaa_3d = vp.msaa_3d
	if not is_equal_approx(_viewport.texture_mipmap_bias, vp.texture_mipmap_bias):
		_viewport.texture_mipmap_bias = vp.texture_mipmap_bias
	if _viewport.anisotropic_filtering_level != vp.anisotropic_filtering_level:
		_viewport.anisotropic_filtering_level = vp.anisotropic_filtering_level

## Sets the update mode only when it changes (the setter calls the rendering server every time).
func _set_mode(mode: SubViewport.UpdateMode) -> void:
	if _viewport.render_target_update_mode != mode:
		_viewport.render_target_update_mode = mode
