@tool
extends "zee_view_model_hands.gd"

## Wall-retract layer of ZeeViewModel, split out for file size.

## Physics layers the wall probe stops on (the world and bodies; the carrier is skipped). The rig copies its shot effects' mask.
@export_flags_3d_physics var wall_mask: int = 0xFFFFFFFF

## When on, the probe passes through character bodies: a person crossing the muzzle is not a wall and must not slam the weapon.
@export var wall_ignore_characters: bool = true

var _strafe_now: float = 0.0

## gs-sim's wall step, which holds the probe's queries; null without the library, and the gun then does not answer a wall.
var _wall_view: RefCounted = GSNativeHooks.make(&"GSSimZeeWallView", "the first-person gun does not answer a wall")

var _overlay: ZeeViewOverlay = null

const ViewZClip := preload("zee_view_zclip.gd")

## Set where the wall pass cannot be drawn ([method ZeeViewOverlay.supported]): the depth squash stands in for it.
var _zclip: bool = false

## The wall-free pass goes off the moment this view model stops being drawn or run: its CanvasLayer ignores a hidden Node3D parent and
## a stopped process, and its camera shares the world, so left on it keeps the player's gun on the screen. Not on a pause, which freezes
## the screen with the gun on it.
func _notification(what: int) -> void:
	match what:
		NOTIFICATION_DISABLED, NOTIFICATION_EXIT_TREE, NOTIFICATION_PARENTED, NOTIFICATION_UNPARENTED:
			_drop_wall_pass()
		NOTIFICATION_VISIBILITY_CHANGED:
			if not is_visible_in_tree():
				_drop_wall_pass()

## Turns the wall-free pass off now; the next drawn frame turns it on again if it is wanted.
func _drop_wall_pass() -> void:
	if _overlay != null:
		_overlay.update(false, null)

## The wall response's numbers for a weapon with no aim rules: the defaults. gs-sim asks when it finds none.
func _wall_numbers() -> Dictionary:
	var out := {}
	for key: String in ["reach", "margin", "stiffness", "damping", "push", "nudge", "max", "floor_look", "lean", "spread", "lean_rate", "cast", "impulse"]:
		out[key] = float(ZeeAdsRules.SPECS["wall_" + key]["default"])
	return out

## The retract and pitch the wall asks of the weapon now, for a suite and a tool.
func wall_amount() -> float:
	return _wall.amount

## The wall's eased lean for a suite and a tool: x positive turns the barrel left, y positive tips it up.
func wall_lean() -> Vector2:
	return _wall.lean
