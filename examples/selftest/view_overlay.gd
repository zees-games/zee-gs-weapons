extends RefCounted

## The suite's wall-pass section: [ZeeViewOverlay] draws its first live frame itself and samples textures as the screen does.
## Reports through `_begin`/`_check`/`_end`.

const CHECKS := 9

var suite: Node


func _init(host: Node) -> void:
	suite = host


func run() -> void:
	suite._begin("the wall pass draws its first live frame, as sharp as the screen")
	var host := SubViewport.new()
	host.size = Vector2i(320, 200)
	host.texture_mipmap_bias = 0.75
	host.anisotropic_filtering_level = Viewport.ANISOTROPY_8X
	host.msaa_3d = Viewport.MSAA_4X
	suite.add_child(host)
	var camera := Camera3D.new()
	host.add_child(camera)
	camera.current = true
	var port := ZeeViewOverlay.new()
	suite.add_child(port)
	port.setup(suite, 2)
	suite._check("never shown, it draws nothing", not port.is_active() and _mode(port) == SubViewport.UPDATE_DISABLED)
	port.update(true, camera)
	suite._check("the first live frame is drawn whether or not the last one used it", port.is_active() and _mode(port) == SubViewport.UPDATE_ALWAYS)
	port.update(true, camera)
	suite._check("a second update before that frame is drawn keeps it so", _mode(port) == SubViewport.UPDATE_ALWAYS)
	# A headless run draws no frames, so the count of drawn frames is moved by hand.
	port._fresh_from -= 1
	port.update(true, camera)
	suite._check("once drawn, it stops with whatever hides its picture", _mode(port) == SubViewport.UPDATE_WHEN_VISIBLE)
	port.update(false, null)
	var off := not port.is_active() and _mode(port) == SubViewport.UPDATE_DISABLED
	port.update(true, camera)
	suite._check("off and live again, its first frame is drawn too", off and _mode(port) == SubViewport.UPDATE_ALWAYS)
	port._fresh_from -= 1
	port.update(true, camera)
	host.size = Vector2i(400, 250)
	port.update(true, camera)
	suite._check("a resized pass is drawn at once", port._viewport.size == host.size and _mode(port) == SubViewport.UPDATE_ALWAYS)
	suite._check("it takes the screen's mip bias (%.2f)" % port._viewport.texture_mipmap_bias, is_equal_approx(port._viewport.texture_mipmap_bias, 0.75))
	suite._check("and its anisotropic filtering", port._viewport.anisotropic_filtering_level == Viewport.ANISOTROPY_8X)
	suite._check("and its anti-aliasing", port._viewport.msaa_3d == Viewport.MSAA_4X)
	port._canvas.queue_free()
	port.queue_free()
	host.queue_free()
	suite._end()


func _mode(port: ZeeViewOverlay) -> SubViewport.UpdateMode:
	return port._viewport.render_target_update_mode
