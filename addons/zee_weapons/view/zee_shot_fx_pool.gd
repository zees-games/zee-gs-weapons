extends RefCounted
## Finished shot-effect meshes and flash lights for [code]zee_shot_fx.gd[/code], hidden under their
## host for the next shot instead of freed: built and freed per shot, they were a few nodes in and
## out of the scene on every trigger pull. Each node is made once, under the host, top level.

var _host: Node3D
var _meshes: Array[MeshInstance3D] = []
var _lights: Array[OmniLight3D] = []


func _init(host: Node3D) -> void:
	_host = host


## An idle mesh shown again at the origin and opaque, else a new one under the host, drawing
## [param shape] in [param material].
func mesh(shape: Mesh, material: Material) -> MeshInstance3D:
	var node: MeshInstance3D = null
	if not _meshes.is_empty():
		node = _meshes.pop_back()
		node.transform = Transform3D.IDENTITY
		node.transparency = 0.0
		node.visible = true
	else:
		node = MeshInstance3D.new()
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.top_level = true
		_host.add_child(node)
	node.mesh = shape
	node.material_override = material
	return node


## An idle flash light shown again, else a new one under the host.
func light() -> OmniLight3D:
	if not _lights.is_empty():
		var node: OmniLight3D = _lights.pop_back()
		node.visible = true
		return node
	var made := OmniLight3D.new()
	_host.add_child(made)
	made.top_level = true
	return made


## A finished effect: its node, and a flash's light beside it, retired.
func retire_fx(fx: Dictionary, keep: bool, max_idle: int) -> void:
	var node: Variant = fx["node"]
	var light_node: Variant = fx.get("light")
	if light_node != null and is_instance_valid(light_node) and light_node != node:
		retire(light_node as Node3D, keep, max_idle)
	if is_instance_valid(node):
		retire(node as Node3D, keep, max_idle)


## Hides [param node] for reuse when [param keep] (one of the host's, and the pool under
## [param max_idle], 0 = unlimited), else frees it.
func retire(node: Node3D, keep: bool, max_idle: int) -> void:
	if keep and node.get_parent() == _host:
		if node is MeshInstance3D and (max_idle <= 0 or _meshes.size() < max_idle):
			node.visible = false
			_meshes.append(node as MeshInstance3D)
			return
		if node is OmniLight3D and (max_idle <= 0 or _lights.size() < max_idle):
			node.visible = false
			_lights.append(node as OmniLight3D)
			return
	node.queue_free()


## Idle meshes and lights.
func count() -> int:
	return _meshes.size() + _lights.size()
