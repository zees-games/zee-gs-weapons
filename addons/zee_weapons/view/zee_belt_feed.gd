extends Node3D
## The belt of a belt-fed gun: rounds from the ammo box to the feed tray, one step per shot.
## Six instances of one mesh and material, a child of the weapon; nothing draws unless firing.

const COUNT := 6

var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _rounds: Array[MeshInstance3D] = []
var _phase := 0.0
var _target := 0.0
var _drawn: RefCounted = GSNativeHooks.make(&"GSSimZeeView", "a belt-fed gun's belt does not move")


## Builds the run from [param from] (at the box) to [param to] (at the feed tray), in the weapon's space.
func build(from: Vector3, to: Vector3) -> void:
	_from = from
	_to = to
	var prim := CylinderMesh.new()
	prim.top_radius = 0.0065
	prim.bottom_radius = 0.0065
	prim.height = 0.05
	prim.radial_segments = 6
	# An ArrayMesh: the sight cut walks every mesh under the gun and cannot read a primitive one.
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, prim.get_mesh_arrays())
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.65, 0.22)
	mat.metallic = 0.8
	mat.roughness = 0.35
	for i in COUNT:
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = mat
		node.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		_rounds.append(node)
	if _drawn != null:
		_drawn.belt_place(self)


## One round is drawn into the gun.
func step() -> void:
	_target += 1.0


## Where the belt is, in rounds of travel; the tests read it.
func travelled() -> float:
	return _phase


# native-twin: GSSimZeeView.belt_advance
func advance(delta: float) -> void:
	if _drawn != null:
		_drawn.belt_advance(self, delta)
