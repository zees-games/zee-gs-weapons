extends RefCounted

## The suite's parity checks for gs-sim's `GSSimSightMesh`: the own-sight sweep and the sight cut give the same bits
## natively as in script. Without the class both sides are the script, which fails anywhere but on CI.

const Native := preload("res://addons/zee_weapons/view/zee_sight_native.gd")
const OwnSight := preload("res://addons/zee_weapons/view/zee_own_sight.gd")
const SightCut := preload("res://addons/zee_weapons/view/zee_sight_cut.gd")

var suite: Node


func _init(host: Node) -> void:
	suite = host


## Only a build server may run without the library, and never when GS_SIM_REQUIRE_NATIVE=1 or --require-native asks.
func _waived(native_class: StringName) -> bool:
	if OS.get_environment("GS_SIM_REQUIRE_NATIVE") == "1" or "--require-native" in OS.get_cmdline_user_args():
		return false
	return OS.has_environment("CI") and not ClassDB.class_exists(native_class)


func run() -> void:
	var round_mesh := SphereMesh.new()
	round_mesh.radius = 0.05
	round_mesh.height = 0.1
	# An imported gun is an ArrayMesh; a primitive has no surface type to ask, and its corners came back empty.
	# The front ball stands highest, so the sweep finds a post.
	var ball := ArrayMesh.new()
	ball.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, round_mesh.get_mesh_arrays())
	var gun := Node3D.new()
	for at: Vector3 in [Vector3(0.0, 0.1, -0.1), Vector3(0.004, 0.17, -0.4), Vector3(0.02, 0.0, 0.2)]:
		var part := MeshInstance3D.new()
		part.mesh = ball
		part.transform = Transform3D(Basis(Vector3(1.0, 2.0, 3.0).normalized(), 0.7), at)
		gun.add_child(part)
	suite.add_child(gun)
	var was: bool = Native.native_sights
	Native.native_sights = false
	var off := Native.make() == null
	Native.native_sights = true
	suite._check("sight maths: %s runs one side and the script the other" % Native.CLASS,
		off and (Native.make() != null or _waived(Native.CLASS)))
	var script_side := _measure(gun, false)
	var native_side := _measure(gun, true)
	Native.native_sights = was
	for what: String in script_side:
		suite._check("sight maths: native and script agree on the %s" % what,
			var_to_bytes(script_side[what]) == var_to_bytes(native_side[what]))
	suite._check("sight maths: the parity gun is really cut", int((script_side["cut"] as Array)[1]) > 0)
	suite._check("sight maths: the parity gun has corners and a profile to compare",
		(script_side["corners"] as PackedVector3Array).size() > 100 and not (script_side["profile"] as Dictionary).is_empty())
	gun.queue_free()


func _measure(gun: Node3D, native: bool) -> Dictionary:
	Native.native_sights = native
	SightCut._spans.clear()
	var corners: PackedVector3Array = OwnSight._corners(gun, gun)
	var cone: Dictionary = SightCut.cone(Transform3D(Basis.IDENTITY, Vector3(0.0, -0.1, -0.2)), 4.0)
	var planes: Array = SightCut._planes(cone)
	var mi := gun.get_child(0) as MeshInstance3D
	var arrays: Array = mi.mesh.surface_get_arrays(0)
	var colors := PackedColorArray()
	for v: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
		colors.append(Color(absf(v.x), absf(v.y), absf(v.z), 0.5))
	arrays[Mesh.ARRAY_COLOR] = colors
	return {
		"corners": corners,
		"sweep": OwnSight._scan(corners, Vector3.FORWARD, Vector3.UP.cross(Vector3.FORWARD)),
		"profile": OwnSight._profile(gun, gun, Vector3.FORWARD),
		"span": SightCut._span(mi.mesh, Vector3(0.3, 0.5, -0.8)),
		"nearest": SightCut._nearest_inside(mi.mesh, mi.transform, planes, cone.eye, cone.axis, 0.0),
		"cut": _flat(SightCut._cut_surface(arrays, mi.transform, planes)),
	}


## A cut with its removed points packed, whichever side made them.
func _flat(cut: Array) -> Array:
	return [] if cut.is_empty() else [cut[0], cut[1], PackedVector3Array(cut[2])]
