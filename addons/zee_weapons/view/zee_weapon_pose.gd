class_name ZeeWeaponPose
extends "zee_weapon_pose_keys.gd"

## Where a first-person weapon sits this frame: sway, bob, recoil, deploy, reload and charge, as one transform.
## The arithmetic is GameSpice Sim's `GSSimZeePose` ([member _motion]); this holds the settings and postures it reads. No Node, viewport or clock, so a headless suite can assert it settles, never makes a NaN and returns to where it started.
## Not part of the netcode contract: it runs on render frames and never writes to anything the simulation reads.

## How the springs behave: [ZeeWeaponPoseTunables], kept under this name for the scripts that read it here.
const Tunables := preload("zee_weapon_pose_tunables.gd")

## Samples [param keys] at [param t]: returns [position, rotation in degrees]. Nothing it is
## handed can make it return a non-finite value; empty or malformed keys sample as rest.
##
## [b]Catmull-Rom with the tangents scaled to each span[/b] (keys are not evenly spaced), and
## zero at the two ends, so a motion starts and finishes at rest and runs through the keys
## in between rather than stopping at each, which is what made eased-per-segment curves read
## as a robot.
static func sample_keys(keys: Array, t: float) -> Array:
	var rest := [Vector3.ZERO, Vector3.ZERO]
	if keys.size() < 2 or not is_finite(t):
		return rest

	var f := clampf(t, 0.0, 1.0)
	var i := 0
	while i < keys.size() - 2 and f > float(keys[i + 1][0]):
		i += 1

	var k0: Array = keys[maxi(i - 1, 0)]
	var k1: Array = keys[i]
	var k2: Array = keys[i + 1]
	var k3: Array = keys[mini(i + 2, keys.size() - 1)]
	var t1 := float(k1[0])
	var t2 := float(k2[0])
	var span := t2 - t1
	if span <= 0.0001:
		return [k2[1], k2[2]]
	var u := clampf((f - t1) / span, 0.0, 1.0)

	var out := []
	for field in [1, 2]:
		var p1: Vector3 = k1[field]
		var p2: Vector3 = k2[field]
		var m1 := Vector3.ZERO
		var m2 := Vector3.ZERO
		if i > 0:
			m1 = (p2 - (k0[field] as Vector3)) / maxf(t2 - float(k0[0]), 0.0001) * span
		if i + 2 < keys.size():
			m2 = ((k3[field] as Vector3) - p1) / maxf(float(k3[0]) - t1, 0.0001) * span
		var u2 := u * u
		var u3 := u2 * u
		var v := p1 * (2.0 * u3 - 3.0 * u2 + 1.0) + m1 * (u3 - 2.0 * u2 + u) \
			+ p2 * (-2.0 * u3 + 3.0 * u2) + m2 * (u3 - u2)
		out.append(v if v.is_finite() else Vector3.ZERO)
	return out


# --- Configuration ----------------------------------------------------------

var tunables := Tunables.new()

## GameSpice Sim's `GSSimZeePose`: the sway, bob, springs and motions, and every frame's arithmetic. It reads this object's settings and postures by name.
## Null without the library: the weapon then stays at rest.
var _motion: RefCounted = GSNativeHooks.make(
	&"GSSimZeePose", "the first-person weapon does not sway, kick, reload or draw"
)

## Multiplies sway and bob, and slows the recoil spring. A heavy weapon moves more and
## settles more slowly.
##
## [b]It does not multiply the kick[/b], and it did. A weapon's recoil already says how
## hard it kicks; scaling that by weight again counted the sniper's size twice.
var weight: float = 1.0

## Seconds between the weapon's shots, or 0 when unknown. A faster weapon gets a stiffer kick spring (up to 1.8x) so the kick settles between shots; a slow one keeps the base spring.
var fire_interval: float = 0.0

## Scales sway, bob and kick together: what a "weapon motion" setting turns down.
var feel: float = 1.0

## The server's amounts for each motion (the `mp_vm_*` cvars), read every frame so a change
## applies at once. [ZeeViewModel] hands it in; a pose made alone gets the defaults.
var rules := ZeeViewFeel.new()

## Where the weapon pivots when it kicks, in the space this pose's transform is applied
## in. [ZeeViewModel] sets it to the grip.
##
## [b]The grip, not the eye.[/b] A rotation about the origin of the view model is a
## rotation about the camera, which does not tip the muzzle up: it carries the whole gun
## up the screen. That was what every shot did before this existed.
var pivot := Vector3.ZERO

# --- State ------------------------------------------------------------------

## Which way the next sideways kick goes. Presentation only, so a plain generator.
var _rng := RandomNumberGenerator.new()

## 0 fully holstered, 1 fully deployed.
var _deploy: float = 1.0

## How far through a reload, 0 to 1. 0 and 1 are both at rest.
var _reload: float = 0.0

## A reload cut short (fired, switched, ran dry): where its keys were cut, and how much of that pose is left, 1 to 0.
## Read only while [member _reload] is 0, so the gun eases home instead of jumping from mid-reload to rest in one frame.
var _release_at: float = 0.0
var _release: float = 0.0

## 0 to 1, a charged weapon's draw.
var _charge: float = 0.0

## How far into aiming down the weapon, 0 at the hip to 1 at full aim. See [method set_aim].
var _aim: float = 0.0

## How far the sprint carry is blended in, 0 to 1 (see [method set_sprint]).
var _sprint: float = 0.0

## Where full aim moves the weapon to, relative to where it rests. Set by the view model
## from the art, because the resting place is the art's and so is the sight line.
var aim_shift := Vector3.ZERO

## How much of the kick's turn full aim takes away. The kick still happens (the front sight
## climbs and settles: a shot has to be seen), but a hip kick at the sight is several degrees,
## which threw the front sight a ring's width off the crosshair on every shot. The kick's push
## back is left alone; it does not move the sight on the screen.
var aim_kick_steadiness: float = 0.6

## What is left of the sway and bob at full aim, on top of the feel rules' steadiness (1 leaves them).
var aim_sway_scale: float = 1.0

## This gun's own strafe sway (keys tilt, yaw, aimed, response; from its ads profile). An absent key uses the server's rules.
var gun_strafe: Dictionary = {}

## Metres-scale of the slow idle breathing drift (0 = none, the default, so a suite sees a still gun). The view turns it on.
var idle_breath: float = 0.0


static func make(p_weight: float = 1.0) -> ZeeWeaponPose:
	var pose := ZeeWeaponPose.new()
	pose.weight = p_weight
	# Seeded, so a suite that fires twice sees the same two kicks. Nothing reads it but
	# the picture, so the seed being known costs nothing.
	pose._rng.seed = 0x2EE
	return pose


# --- Driving ----------------------------------------------------------------

## One render frame.
##
## [param look_delta] is degrees of yaw and pitch this frame, [param speed] is ground
## speed in metres a second, and the rest is posture. Everything is clamped and
## sanitised on the way in, because a single NaN reaching a [Transform3D] makes the
## weapon vanish with no error anywhere — which presents as "the view model broke" and
## takes an hour to trace back to one frame with a zero delta in it.
func advance(
	delta: float,
	look_delta: Vector2,
	speed: float,
	on_floor: bool,
	crouched: bool = false,
	strafe: float = 0.0
) -> void:
	if _motion != null:
		_motion.advance(self, delta, look_delta, speed, on_floor, crouched, strafe)  # perf-lint: allow dynamic_call optional native class, one call a frame


## Looks the weapon over (the inspect keys). False when it is not resting in the hand: mid-switch,
## reloading, aiming, sprinting, swinging, or already inspecting.
func inspect() -> bool:
	if _motion == null or tunables.inspect_keys.size() < 2:
		return false
	return _motion.start_inspect(self)  # perf-lint: allow dynamic_call optional native class, on a key press


## Eases a playing inspect back into the hand. A shot, an aim, a reload, a sprint, a swing or a switch call it.
func cancel_inspect() -> void:
	if _motion != null:
		_motion.cancel_inspect()  # perf-lint: allow dynamic_call optional native class, on an event


## Whether an inspect is playing (not cancelled and not finished).
func inspecting() -> bool:
	return _motion != null and _motion.inspecting()  # perf-lint: allow dynamic_call optional native class, a getter


## How far through the inspect, 0 to 1; 1 when none is playing or easing out.
func inspect_fraction() -> float:
	return _motion.inspect_fraction() if _motion != null else 1.0  # perf-lint: allow dynamic_call optional native class, a getter


## Adds recoil. [param recoil] is the pitch and yaw in degrees a behaviour asked for.
##
## [b]An impulse into a spring, not a position.[/b] Setting the offset directly makes
## every shot look identical however fast they come; pushing a spring means a second
## shot arriving before the first has settled stacks on it, which is what makes holding
## the trigger down feel different from tapping it.
##
## [b]The impulse is sized from the peak it should reach.[/b] A critically damped spring
## kicked with velocity v peaks at v / (w e), so asking for a peak and deriving v keeps
## the climb the same whatever the stiffness — and a heavier weapon's slower spring then
## reads as heavier rather than as kicking further.
##
## [b]The sideways kick picks a side each shot.[/b] The behaviours hand over a magnitude
## and it was applied as given, so every shot of every weapon pushed the gun the same way
## and a held trigger walked it steadily off to one side.
## With [param signed_yaw] (the outcome's `recoil_signed`, from gs-weapon's recoil rules) the sign of [code]recoil.y[/code] is the side, so the view agrees with the server's bullet.
func punch(recoil: Vector2, signed_yaw: bool = false) -> void:
	if _motion == null or not is_finite(recoil.x) or not is_finite(recoil.y):
		return
	var side := -1.0 if (recoil.y < 0.0 if signed_yaw else _rng.randf() < 0.5) else 1.0
	_motion.punch(self, recoil, side)  # perf-lint: allow dynamic_call optional native class, once a shot


## Plays a melee swing ([member Tunables.swing_keys]) from its start. A swing pressed during a
## swing starts again from the top, which is what a second press looks like.
func swing() -> void:
	if _motion != null:
		_motion.act(tunables.swing_keys, tunables.swing_seconds)  # perf-lint: allow dynamic_call optional native class, on an event


## Plays a throw ([member Tunables.throw_keys]).
func throw() -> void:
	if _motion != null:
		_motion.act(tunables.throw_keys, tunables.throw_seconds)  # perf-lint: allow dynamic_call optional native class, on an event


## How far through the swing or throw playing, 0 to 1; 1 when none is.
func action_fraction() -> float:
	return _motion.action_fraction() if _motion != null else 1.0  # perf-lint: allow dynamic_call optional native class, a getter


## The muzzle climb, in degrees, a recoil of [param pitch] produces before [member feel].
func kick_degrees(pitch: float) -> float:
	return _compress(maxf(0.0, pitch)) * tunables.kick_pitch


## How far the camera should be turned this frame by recoil, in degrees: x pitch up, y yaw.
##
## [b]Presentation, and the caller must keep it that way.[/b] Add it to the camera after
## the controller has written the view; never to the command's angles. It is the same
## spring as the weapon's own kick, so the two can never disagree about when a shot went
## off.
func view_punch() -> Vector2:
	return _motion.view_punch(self) if _motion != null else Vector2.ZERO  # perf-lint: allow dynamic_call optional native class, one call a frame


## A landing, with [param impact] the downward speed in metres a second.
func land(impact: float) -> void:
	if _motion != null:
		_motion.land(self, impact)  # perf-lint: allow dynamic_call optional native class, on an event


## Where the switch is: 1 fully in hand, 0 fully out of frame.
func set_deploy(fraction: float) -> void:
	_deploy = clampf(fraction, 0.0, 1.0) if is_finite(fraction) else _deploy
	if _deploy < 1.0:
		cancel_inspect()


## How far into aiming, 0 to 1. The view model eases it; the pose only applies it.
## The sprint carry's blend, 0 (hip) to 1 (lowered, barrel to the side). Eased by the caller.
func set_sprint(fraction: float) -> void:
	_sprint = clampf(fraction, 0.0, 1.0) if is_finite(fraction) else 0.0


func set_aim(fraction: float) -> void:
	_aim = clampf(fraction, 0.0, 1.0) if is_finite(fraction) else 0.0


## How far through a reload, 0 to 1: the raw fraction, which the reload keys shape.
func set_reload(fraction: float) -> void:
	_reload = clampf(fraction, 0.0, 1.0) if is_finite(fraction) else _reload


## A reload cut at [param at] (0 to 1) whose pose is still [param weight] (1 just cut, 0 home) in the gun.
func set_reload_release(at: float, weight: float) -> void:
	_release_at = clampf(at, 0.0, 1.0) if is_finite(at) else 0.0
	_release = clampf(weight, 0.0, 1.0) if is_finite(weight) else 0.0


## A charged weapon's draw, 0 to 1.
func set_charge(fraction: float) -> void:
	_charge = clampf(fraction, 0.0, 1.0) if is_finite(fraction) else _charge


## Drops every spring to rest. For a respawn, a teleport and a correction.
##
## [b]Called on a teleport, and it matters.[/b] Sway is driven by how far the view moved
## this frame; a teleport moves it a hundred and eighty degrees in one frame, and
## without this the weapon swings right across the screen on arrival.
func reset() -> void:
	_aim = 0.0
	if _motion != null:
		_motion.reset()  # perf-lint: allow dynamic_call optional native class, on an event


# --- The result -------------------------------------------------------------

## Everything above, as one transform to apply on top of the weapon's resting place.
# native-twin: GSSimZeePose.offset
func offset() -> Transform3D:
	return _motion.offset(self) if _motion != null else Transform3D.IDENTITY  # perf-lint: allow dynamic_call optional native class, one call a frame


## The deploy fraction, for a caller that wants to hide the model entirely at zero.
func deploy_fraction() -> float:
	return _deploy


# --- Internals --------------------------------------------------------------


## The recoil curve: linear for small recoil, flattening for large.
func _compress(r: float) -> float:
	return r / (1.0 + r * maxf(0.0, tunables.kick_knee))


func describe() -> Dictionary:
	var out := {
		"sway": Vector2.ZERO,
		"roll": 0.0,
		"strafe": 0.0,
		"bob": 0.0,
		"kick": 0.0,
		"kick_rotation": Vector3.ZERO,
		"landing": 0.0,
		"action": 1.0,
		"inspect": 1.0,
		"deploy": _deploy,
		"reload": _reload,
		"charge": _charge,
		"weight": weight,
		"feel": feel,
	}
	if _motion != null:
		out.merge(_motion.describe(), true)  # perf-lint: allow dynamic_call optional native class, for a debug panel
	return out
