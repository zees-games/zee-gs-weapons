extends RefCounted

## gs-sim's `GSSimSightMesh`, the triangle maths of zee_own_sight.gd and zee_sight_cut.gd, found by name: a build without
## the class, or [member native_sights] off, runs the scripts' own loops, which give the same bits.

const CLASS := &"GSSimSightMesh"

## Off runs the script loops even where the library has the class.
static var native_sights: bool = true


## A new `GSSimSightMesh`, or null to run the script.
static func make() -> Object:
	return ClassDB.instantiate(CLASS) if native_sights and ClassDB.class_exists(CLASS) else null


## [param planes] (`[normal, d]` each) as four floats a plane.
static func plane_rows(planes: Array) -> PackedFloat64Array:
	var rows := PackedFloat64Array()
	for plane: Array in planes:
		var n: Vector3 = plane[0]
		rows.append_array(PackedFloat64Array([n.x, n.y, n.z, plane[1]]))
	return rows
