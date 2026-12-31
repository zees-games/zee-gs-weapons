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
	GSSimRigHooks.belt_feed(self, from, to, true)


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
