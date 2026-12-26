class_name ZeeViewOverlay
extends Node

## Draws the view model's layer a second time, from a camera of its own in a transparent SubViewport, composited under the HUD.
## That pass has no world in it, so a wall the player stands against cannot hide the gun; only a SubViewport has a depth buffer of its own. Desktop only: see [method supported].

## Seconds the pass stays off before its render target is given back (0 = never): a full-screen colour and depth buffer otherwise
## held for every view model that ever touched a wall.
static var release_idle_sec: float = 4.0

## Draw the pass without the world's glow and screen-space effects: it holds the gun alone, and each of them costs a full-screen pass.
static var strip_post_fx: bool = true

## The pass's width and height as a share of the screen's (0.25 to 1).
var size_scale: float = 1.0

## Draw the pass at the screen's 3D resolution scale, so a player who lowered it does not pay full size for the gun alone.
var size_to_picture: bool = true

var _canvas: CanvasLayer
var _rect: TextureRect
var _viewport: SubViewport
var _camera: Camera3D
var _layer_mask: int = 0
## The drawn-frame count the pass went live (or changed size) on, and that size; see [method _go_live].
var _fresh_from: int = -1
var _fresh_size := Vector2i.ZERO
var _idle_since_ms: int = -1
var _env_source: Environment = null
var _env_stripped: Environment = null
var _source: Camera3D = null

## False turns the pass off on every platform, so the web's fallback can be looked at and tested on a desktop.
static var allowed: bool = true

## False on the web. There (Godot 4.7, WebGL2) the SubViewport pass draws the view layer with no directional light and
## no linear-to-sRGB step, so arms come out flat white and the gun black (measured in Fatal Contact's copy of this pass).
## The gun is then drawn once, in the world, and a wall can cut it.
static func supported() -> bool:
	return allowed and not OS.has_feature("web")


## Builds the nodes under [param host], showing render layer [param layer] (1 to 20).
func setup(host: Node, layer: int) -> void:
	_layer_mask = 1 << (layer - 1)
	_canvas = CanvasLayer.new()
	_canvas.name = "ViewOverlay"
	# Below the default layer, so the HUD draws over the gun.
	_canvas.layer = -1
	_canvas.visible = false
	_viewport = SubViewport.new()
	# No buffer to speak of until the pass is first wanted.
	_viewport.size = Vector2i.ONE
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
	RenderingServer.frame_pre_draw.connect(_follow)

## True while the second pass is drawn.
func is_active() -> bool:
	return _canvas != null and _canvas.visible

## Turns the pass on or off and, while on, copies [param source]'s view into it. Only the camera the screen is drawn from gets one.
func update(active: bool, source: Camera3D) -> void:
	if _canvas == null:
		return
	if not active or source == null or not source.is_inside_tree() or not source.current:
		_canvas.visible = false
		_set_mode(SubViewport.UPDATE_DISABLED)
		_release_when_idle()
		return
	_idle_since_ms = -1
	var vp := source.get_viewport()
	var size := _picture_size(vp)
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
	_camera.environment = _environment_for(source.environment, vp)
	_camera.attributes = source.attributes
	_source = source
	_camera.global_transform = source.global_transform
	_camera.current = true
	_canvas.visible = true
	_go_live()

## Puts the pass's camera where the screen's is drawn from. Again just before the frame: a camera moved after [method update]
## (a body pushed by physics) left the pass looking from the old spot, at nothing, and the wall cut the gun.
# hot-script: engine getters and setters
func _follow() -> void:
	if _source != null and is_instance_valid(_source) and _source.is_inside_tree() and is_active():
		_camera.global_transform = _source.get_global_transform_interpolated()
		_camera.force_update_transform()

## Gives the render target back once the pass has been off for [member release_idle_sec].
# hot-script: a clock read and one engine setter
func _release_when_idle() -> void:
	if release_idle_sec <= 0.0 or _viewport.size.x <= 2:
		return
	var now := Time.get_ticks_msec()
	if _idle_since_ms < 0:
		_idle_since_ms = now
	elif now - _idle_since_ms >= int(release_idle_sec * 1000.0):
		_viewport.size = Vector2i.ONE

## The pass's size in pixels for the screen [param vp].
# hot-script: engine getters and one multiply
func _picture_size(vp: Viewport) -> Vector2i:
	var factor := clampf(size_scale, 0.25, 1.0)
	if size_to_picture:
		factor *= clampf(vp.scaling_3d_scale, 0.25, 1.0)
	var full := vp.get_visible_rect().size
	return Vector2i(full) if factor >= 1.0 else Vector2i((full * factor).round())

## The camera's environment for this pass: [param own] (the source camera's) as it is, unless the environment in force has post effects
## to strip, then a copy without them, made again only when the source changes or the pass goes live.
# hot-script: engine property reads, the copy is cached
func _environment_for(own: Environment, vp: Viewport) -> Environment:
	var used := own
	if used == null:
		var world := vp.find_world_3d()
		used = world.environment if world != null else null
	if not strip_post_fx or used == null or not (used.glow_enabled or used.ssao_enabled or used.ssil_enabled or used.ssr_enabled):
		return own
	if used != _env_source or not is_active():
		_env_source = used
		_env_stripped = used.duplicate() as Environment  # perf-lint: allow alloc cached per source environment, made again only when it changes
		_env_stripped.glow_enabled = false
		_env_stripped.ssao_enabled = false
		_env_stripped.ssil_enabled = false
		_env_stripped.ssr_enabled = false
	return _env_stripped

## Draws the pass on the very frame it goes live or changes size. UPDATE_WHEN_VISIBLE only draws a viewport whose texture the last frame
## used, so the first frame showed whatever was in that GPU memory. After it the viewport stops with whatever hides its picture.
func _go_live() -> void:
	if _viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED or _viewport.size != _fresh_size:
		_fresh_from = Engine.get_frames_drawn()
		_fresh_size = _viewport.size
	_set_mode(SubViewport.UPDATE_ALWAYS if Engine.get_frames_drawn() == _fresh_from else SubViewport.UPDATE_WHEN_VISIBLE)

## Samples the gun's textures as [param vp] does, or a gun that touches a wall turns sharper or softer. Drawn at the screen's 3D scale,
## the pass takes the bias that scale adds on the screen too.
# hot-script: engine getters copied to engine setters, nothing to compute natively
func _follow_sharpness(vp: Viewport) -> void:
	_viewport.msaa_3d = vp.msaa_3d
	var bias := vp.texture_mipmap_bias
	if size_to_picture and vp.scaling_3d_scale < 1.0:
		bias += log(clampf(vp.scaling_3d_scale, 0.25, 1.0)) / log(2.0)
	if not is_equal_approx(_viewport.texture_mipmap_bias, bias):
		_viewport.texture_mipmap_bias = bias
	if _viewport.anisotropic_filtering_level != vp.anisotropic_filtering_level:
		_viewport.anisotropic_filtering_level = vp.anisotropic_filtering_level

## Sets the update mode only when it changes (the setter calls the rendering server every time).
func _set_mode(mode: SubViewport.UpdateMode) -> void:
	if _viewport.render_target_update_mode != mode:
		_viewport.render_target_update_mode = mode
