extends RefCounted

## The ray behind ZeeWorldModel's wall response; split out for file size.

## The carrier's body as the exclude list the probe takes, and the carrier it was made for.
var _exclude: Array[RID] = []
var _carrier := RID()


## Whether a hand at [param hand] is within [param range_m] of [param camera] (0 = any distance) and, unless
## [param offscreen], inside its view: where a wall probe's answer can be seen.
static func wanted(camera: Camera3D, hand: Vector3, range_m: float, offscreen: bool) -> bool:
	if range_m > 0.0 and camera.global_position.distance_squared_to(hand) > range_m * range_m:
		return false
	return offscreen or camera.is_position_in_frustum(hand)


## Distance from the ray's start (WALL_ARM behind [param hand], flat along [param forward]) to the first wall, or -1.0 for none.
## Characters are looked through; [param carrier] is excluded.
## The ray is gs-sim's [code]GSSimGunWall.world_share[/code]; without the library there is never a wall.
func hit_distance(world: World3D, forward: Vector3, hand: Vector3, length: float, mask: int, carrier: RID) -> float:
	var prober := ZeeWallSlam.prober
	if world == null or prober == null:
		return -1.0
	forward.y = 0.0
	if forward.length_squared() < 0.0001:
		return -1.0
	forward = forward.normalized()
	var arm: float = ZeeWorldModel.WALL_ARM
	var from := hand - forward * arm
	var reach := arm + length + ZeeWorldModel.WALL_MARGIN
	if carrier != _carrier:
		_carrier = carrier
		_exclude.clear()
		if carrier.is_valid():
			_exclude.append(carrier)
	# perf-lint: allow dynamic_call optional native class, one call per probe
	var share: float = prober.world_share(world.direct_space_state, from, PackedVector3Array([from + forward * reach]), mask, true, _exclude)
	return share * reach if share < 1.0 else -1.0
