extends RefCounted

## The suite's wall-exclude section: the wall probes step over the bodies they mean to skip and find the wall behind
## (a query's `exclude` getter returns a copy, so appending to it changes nothing). Reports through `_begin`/`_check`/`_end`.

const MASK := 1

var suite: Node
var _bodies: Array[CollisionObject3D] = []


func _init(host: Node) -> void:
	suite = host


## A thin wide slab, its face toward the eye, at [param z] in [param parent].
func _slab(parent: Node3D, body: CollisionObject3D, z: float) -> CollisionObject3D:
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 2.0, 0.1)
	var shape := CollisionShape3D.new()
	shape.shape = box
	body.add_child(shape)
	body.collision_layer = MASK
	body.position = Vector3(0.0, 0.0, z)
	parent.add_child(body)
	_bodies.append(body)
	return body


func _settle() -> void:
	for _i in 2:
		await suite.get_tree().physics_frame


func _clear() -> void:
	for body in _bodies:
		body.get_parent().remove_child(body)
		body.free()
	_bodies.clear()


func run() -> void:
	suite._begin("wall probes skip the bodies they exclude")
	var room := Node3D.new()
	suite.add_child(room)
	await _slam_probes(room)
	_clear()
	room.queue_free()
	suite._end()


## [ZeeWallSlam]'s muzzle and side probes with a character 0.35 m ahead and a wall 0.9 m ahead.
func _slam_probes(room: Node3D) -> void:
	_slab(room, CharacterBody3D.new(), -0.4)
	_slab(room, StaticBody3D.new(), -0.95)
	await _settle()
	var space := room.get_world_3d().direct_space_state
	var ahead := Vector3(0.0, 0.0, -1.0)
	var none: Array[RID] = []
	var row := {"margin": 0.05, "max": 0.5, "floor_look": 30.0, "cast": 0.0}
	var prober := ZeeWallSlam.prober
	var hit: PackedFloat64Array = prober.probe(space, Transform3D.IDENTITY, 1.2, MASK, true, none, ahead, row, 0.1, false)
	suite._check("the muzzle ray steps over a character to the wall behind it (depth %.3f)" % hit[0], absf(hit[0] - 0.35) < 0.02)
	suite._check("the side rays step over a character to the wall behind it (up %.3f)" % hit[4], hit[4] > 0.2)
	var away := Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 5.0))
	var clear: PackedFloat64Array = prober.probe(space, away, 1.2, MASK, true, none, ahead, row, 0.1, true)
	var full: PackedFloat64Array = prober.probe(space, away, 1.2, MASK, true, none, ahead, row, 0.1, false)
	suite._check("the bounding sphere on a clear view gives depth 0 as the full probe does", clear[0] == 0.0 and full[0] == 0.0)
	var keep: PackedFloat64Array = prober.probe(space, Transform3D.IDENTITY, 1.2, MASK, false, none, ahead, row, 0.1, false)
	suite._check("with characters counted the ray stops on the character (depth %.3f)" % keep[0], keep[0] > hit[0])
	var after: PackedFloat64Array = prober.probe(space, Transform3D.IDENTITY, 1.2, MASK, true, none, ahead, row, 0.1, true)
	suite._check("a skipped character does not leak into the caller's list or the next probe",
			none.is_empty() and is_equal_approx(after[0], hit[0]))
