class_name ZeeWallSlam
extends RefCounted

## The view model against a wall: a spring that settles on how far the gun's real reach is inside the surface, pushed back
## by approach speed and nudged up or sideways by a slow, angled approach. Presentation only; a shot still leaves the eye.

## Strafe speed (m/s, view space, right positive) of the last frame: a sideways approach shoves the gun round the wall.
var lateral: float = 0.0
## Smoothed depth in metres (0 in open air).
var amount: float = 0.0
var velocity: float = 0.0
## Surface normal in view space of the last hit, and how squarely the gun faces it (1 head-on).
var normal_local := Vector3.ZERO
var facing: float = 1.0
var closing: float = 0.0
var _closing_target: float = 0.0
var _lateral_target: float = 0.0
## Eased lean: x is positive when the barrel turns left, y positive when it tips up; each is -1 to 1.
var lean := Vector2(0.0, 1.0)
var _lean_target := Vector2(0.0, 1.0)
var _lean_gain: float = 1.0


## The drawn gun is [param view_scale] times life size: the reach that counts is the muzzle distance over it, times [code]wall_reach[/code].
static func reach_of(muzzle_distance: float, view_scale: float, reach_share: float) -> float:
	return muzzle_distance / maxf(view_scale, 0.1) * maxf(reach_share, 0.0)


## gs-sim's [code]GSSimGunWall[/code], for [method barrel_turn], the wall push and the view model's world share; null without the library.
static var prober: RefCounted = ClassDB.instantiate(&"GSSimGunWall") if ClassDB.class_exists(&"GSSimGunWall") else null
## [method barrel_turn]'s numbers for the native call, reused.
static var _barrel_pose := PackedFloat64Array([1.0, 1.0, 1.0, 0.0, 0.0, 0.0])


## gs-sim's [code]GSSimGunSpring[/code], which settles and draws the push; null without the library, and the gun then stays put.
static var spring: Object = ClassDB.instantiate(&"GSSimGunSpring") if ClassDB.class_exists(&"GSSimGunSpring") else null
## The probe's row for open air: depth, normal, and the four sides' depths.
const NO_HIT: PackedFloat64Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]

var _row := PackedFloat64Array()


## The spring's state as the row GSSimGunSpring reads; [method unpack] is its inverse.
# hot-script: packs the fields the native spring reads
func packed() -> PackedFloat64Array:
	if _row.size() != 15:
		_row.resize(15)
	_row[0] = lateral
	_row[1] = amount
	_row[2] = velocity
	_row[3] = normal_local.x
	_row[4] = normal_local.y
	_row[5] = normal_local.z
	_row[6] = facing
	_row[7] = closing
	_row[8] = _closing_target
	_row[9] = _lateral_target
	_row[10] = lean.x
	_row[11] = lean.y
	_row[12] = _lean_target.x
	_row[13] = _lean_target.y
	_row[14] = _lean_gain
	return _row


# hot-script: stores the native spring's answer in the script's fields
func unpack(row: PackedFloat64Array) -> void:
	if row.size() != 15:
		return
	lateral = row[0]
	amount = row[1]
	velocity = row[2]
	normal_local = Vector3(row[3], row[4], row[5])
	facing = row[6]
	closing = row[7]
	_closing_target = row[8]
	_lateral_target = row[9]
	lean = Vector2(row[10], row[11])
	_lean_target = Vector2(row[12], row[13])
	_lean_gain = row[14]


func reset() -> void:
	amount = 0.0
	velocity = 0.0
	facing = 1.0
	closing = 0.0
	lateral = 0.0
	_closing_target = 0.0
	_lateral_target = 0.0
	lean = Vector2(0.0, 1.0)
	_lean_target = lean
	_lean_gain = 1.0
	normal_local = Vector3.ZERO


## Where the barrel points against a wall, a pure function of the carrier's state: the rotation (view space, on the forward axis) the settled spring would hold. Shot and picture share gs-sim's probe and spring,
## so a server with no view model gets the client's answer. [param muzzle]: hip muzzle in view space; [param aim]: fraction aimed (push fades); [param w]: the gun's `wall_*`.
# native-twin: GSSimGunWall.barrel_turn
static func barrel_turn(space: PhysicsDirectSpaceState3D, eye: Transform3D, muzzle: Vector3, view_scale: float, w: Dictionary,
		retract_scale: float, tilt_scale: float, speed: float, aim: float, mask: int, ignore_characters: bool, exclude: Array[RID], strafe: float = 0.0) -> Basis:
	var dist := muzzle.length()
	if space == null or dist < 0.01 or retract_scale <= 0.0:
		return Basis.IDENTITY
	var native := prober
	if native == null:
		return Basis.IDENTITY
	_barrel_pose[0] = view_scale
	_barrel_pose[1] = retract_scale
	_barrel_pose[2] = tilt_scale
	_barrel_pose[3] = speed
	_barrel_pose[4] = aim
	_barrel_pose[5] = strafe
	# perf-lint: allow dynamic_call optional native class, one call per shot or frame
	return native.barrel_turn(space, eye, muzzle, w, _barrel_pose, mask, ignore_characters, exclude, true)


## Drops the kept native objects, for [code]ZeeWeaponsStatics[/code].
static func release_statics() -> void:
	prober = null
	spring = null
