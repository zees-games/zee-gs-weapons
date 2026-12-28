class_name ZeeWallSlam
extends RefCounted

## The view model against a wall: a spring that settles on how far the gun's real reach is inside the surface, pushed back
## by approach speed and nudged up or sideways by a slow, angled approach. Presentation only; a shot still leaves the eye.

## At rest in open air.
const REST: PackedFloat64Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 1.0, 1.0]
const AMOUNT := 1
const LEAN := 10

## The spring's numbers as [code]GSSimGunSpring[/code] and [code]GSSimZeeWallView[/code] read and write them: sideways speed, depth, its
## speed, the surface normal (view space), how squarely the gun faces it, closing speed, the two speeds' targets, lean, lean target, lean gain.
var state := REST.duplicate()
## Smoothed depth in metres (0 in open air).
var amount: float:
	get:
		return state[AMOUNT]
	set(value):
		state[AMOUNT] = value
## Eased lean: x is positive when the barrel turns left, y positive when it tips up; each is -1 to 1.
var lean: Vector2:
	get:
		return Vector2(state[LEAN], state[LEAN + 1])


## The drawn gun is [param view_scale] times life size: the reach that counts is the muzzle distance over it, times [code]wall_reach[/code].
static func reach_of(muzzle_distance: float, view_scale: float, reach_share: float) -> float:
	return muzzle_distance / maxf(view_scale, 0.1) * maxf(reach_share, 0.0)


## gs-sim's [code]GSSimGunWall[/code], for [method barrel_turn], the wall push and the view model's world share; null without the library.
static var prober: RefCounted = ClassDB.instantiate(&"GSSimGunWall") if ClassDB.class_exists(&"GSSimGunWall") else null
## [method barrel_turn]'s numbers for the native call, reused.
static var _barrel_pose := PackedFloat64Array([1.0, 1.0, 1.0, 0.0, 0.0, 0.0])


## gs-sim's [code]GSSimGunSpring[/code], which settles and draws the push; null without the library, and the gun then stays put.
static var spring: Object = ClassDB.instantiate(&"GSSimGunSpring") if ClassDB.class_exists(&"GSSimGunSpring") else null


func reset() -> void:
	state = REST.duplicate()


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
