extends RefCounted
## Finished shot-effect meshes and flash lights for [code]zee_shot_fx.gd[/code], hidden under their
## host for the next shot instead of freed: built and freed per shot, they were a few nodes in and
## out of the scene on every trigger pull. gs-sim fills and empties the lists; each node is made once,
## under the host, top level.

var _host: Node3D
var _meshes: Array[MeshInstance3D] = []
var _lights: Array[OmniLight3D] = []


func _init(host: Node3D) -> void:
	_host = host


## Idle meshes and lights.
# hot-script: rules a readout for tests and reports. Per-tick work here: WRITE IT IN RUST.
func count() -> int:
	return _meshes.size() + _lights.size()
