extends Node

## Keeps the world's sun off the view layer and lets the map's lamps reach it, in the frame and in the wall-free pass. No
## `class_name`: [ZeeViewModel] preloads it by path.

## The render layer the view model is drawn on, and the group its own lights are in: set both before adding it to the tree.
var layer: int = 20
var view_group: StringName


func _ready() -> void:
	var tree := get_tree()
	if not tree.node_added.is_connected(_on_node_added):
		tree.node_added.connect(_on_node_added)
	for light in tree.root.find_children("*", "Light3D", true, false):  # perf-lint: allow all walked once when the view model is built
		_keep_off(light.get_instance_id())


# hot-script: one type test per added node
func _on_node_added(node: Node) -> void:
	if node is Light3D:
		# Deferred: a map sets its light up after adding it.
		_keep_off.call_deferred(node.get_instance_id())


## A sun loses the view layer (the view model's own lights light it instead); a lamp is made visible to the camera that draws only
## that layer, or the wall-free pass would lose it.
# hot-script: two property writes per light
func _keep_off(id: int) -> void:
	var light := instance_from_id(id) as Light3D
	var bit := 1 << (layer - 1)
	if light == null or (light.light_cull_mask & bit) == 0 or light.is_in_group(view_group):
		return
	if light is DirectionalLight3D:
		light.light_cull_mask &= ~bit
	else:
		light.layers |= bit
