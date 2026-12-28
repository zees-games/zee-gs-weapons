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
## Follows the screen's camera; without the library there is no pass.
var _drawn: RefCounted = GSNativeHooks.make(&"GSSimViewOverlay", "a wall can cut the first-person gun")

## False turns the pass off on every platform, so the web's fallback can be looked at and tested on a desktop.
static var allowed: bool = true

## False on the web. There (Godot 4.7, WebGL2) the SubViewport pass draws the view layer with no directional light and
## no linear-to-sRGB step, so arms come out flat white and the gun black (measured in Fatal Contact's copy of this pass).
## The gun is then drawn once, in the world, and a wall can cut it.
static func supported() -> bool:
	return allowed and not OS.has_feature("web") and ClassDB.class_exists(&"GSSimViewOverlay")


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
	if _drawn != null:
		_drawn.from_world = true
		_drawn.hold(_canvas, _viewport, _camera)
		# Again just before the frame: a camera moved after [method update] left the pass looking from the old spot.
		RenderingServer.frame_pre_draw.connect(Callable(_drawn, &"follow"))

## True while the second pass is drawn.
func is_active() -> bool:
	return _canvas != null and _canvas.visible

## Turns the pass on or off and, while on, copies [param source]'s view into it. Only the camera the screen is drawn from gets one.
# native-twin: GSSimViewOverlay.update
func update(active: bool, source: Camera3D) -> void:
	if _drawn != null:
		_drawn.update(active, source, size_scale, size_to_picture, strip_post_fx, release_idle_sec)  # perf-lint: allow dynamic_call optional native class, one call per frame
