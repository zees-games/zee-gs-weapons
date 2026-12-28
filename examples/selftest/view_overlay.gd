extends RefCounted

## The suite's wall-pass section: [ZeeViewOverlay] draws its first live frame itself and samples textures as the screen does.
## Reports through `_begin`/`_check`/`_end`.

const CHECKS := 20
const ViewZClip := preload("res://addons/zee_weapons/view/zee_view_zclip.gd")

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
	port._drawn.fresh_from -= 1
	port.update(true, camera)
	suite._check("once drawn, it stops with whatever hides its picture", _mode(port) == SubViewport.UPDATE_WHEN_VISIBLE)
	port.update(false, null)
	var off := not port.is_active() and _mode(port) == SubViewport.UPDATE_DISABLED
	port.update(true, camera)
	suite._check("off and live again, its first frame is drawn too", off and _mode(port) == SubViewport.UPDATE_ALWAYS)
	port._drawn.fresh_from -= 1
	port.update(true, camera)
	host.size = Vector2i(400, 250)
	port.update(true, camera)
	suite._check("a resized pass is drawn at once", port._viewport.size == host.size and _mode(port) == SubViewport.UPDATE_ALWAYS)
	suite._check("it takes the screen's mip bias (%.2f)" % port._viewport.texture_mipmap_bias, is_equal_approx(port._viewport.texture_mipmap_bias, 0.75))
	suite._check("and its anisotropic filtering", port._viewport.anisotropic_filtering_level == Viewport.ANISOTROPY_8X)
	suite._check("and its anti-aliasing", port._viewport.msaa_3d == Viewport.MSAA_4X)
	camera.position = Vector3(0.0, 0.0, 3.0)
	port._drawn.follow()
	suite._check("a camera moved after the update is followed before the frame is drawn",
		port._camera.global_position.is_equal_approx(camera.get_global_transform_interpolated().origin))
	ZeeViewOverlay.allowed = false
	suite._check("a game can turn the pass off", not ZeeViewOverlay.supported())
	ZeeViewOverlay.allowed = true
	camera.current = false
	port.update(true, camera)
	suite._check("a camera that is not the screen's gets no pass", not port.is_active())
	port._canvas.queue_free()
	port.queue_free()
	host.queue_free()
	suite._end()
	_undrawn()
	_zclip()


## Without the pass (the web) the view materials squash their depth, so a wall cannot hide them.
func _zclip() -> void:
	suite._begin("the web's stand-in draws the gun in front of a wall")
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	var material := StandardMaterial3D.new()
	mesh.material_override = material
	var dot := MeshInstance3D.new()
	dot.mesh = BoxMesh.new()
	var dot_material := StandardMaterial3D.new()
	dot_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dot.material_override = dot_material
	mesh.add_child(dot)
	ViewZClip.apply(mesh)
	suite._check("an opaque part has its depth squashed, still depth tested",
		material.use_z_clip_scale and is_equal_approx(material.z_clip_scale, ViewZClip.SCALE) and not material.no_depth_test)
	suite._check("so has a part under it, glass and dots too", dot_material.use_z_clip_scale)
	suite._check("no second pass", material.next_pass == null)
	mesh.free()
	suite._end()


## A view model that stops being drawn or run takes its wall pass with it: the pass is a CanvasLayer with a camera of its own, so a
## hidden or stopped model would otherwise leave its gun on the screen.
func _undrawn() -> void:
	suite._begin("a view model that is not drawn leaves no wall pass behind")
	var camera := Camera3D.new()
	suite.add_child(camera)
	camera.current = true
	var view := ZeeViewModel.new()
	view.show_arms = false
	camera.add_child(view)
	view.equip(ZeeWeaponArtTable.get_art(ZeeWeaponIds.RIFLE))
	var port: ZeeViewOverlay = view._overlay

	port.update(true, camera)
	view.visible = false
	suite._check("hidden, the pass is off", not port.is_active())
	view._wall.amount = 0.2
	view.advance(0.016)
	suite._check("and a frame run while hidden does not bring it back", not port.is_active())
	view.visible = true
	port.update(true, camera)
	camera.visible = false
	suite._check("hidden with its camera", not port.is_active())
	camera.visible = true
	port.update(true, camera)
	view.process_mode = Node.PROCESS_MODE_DISABLED
	suite._check("stopped, the pass is off", not port.is_active())
	view.process_mode = Node.PROCESS_MODE_INHERIT
	port.update(true, camera)
	camera.remove_child(view)
	suite._check("out of the tree, the pass is off", not port.is_active())
	view.free()
	camera.queue_free()
	suite._end()


func _mode(port: ZeeViewOverlay) -> SubViewport.UpdateMode:
	return port._viewport.render_target_update_mode
