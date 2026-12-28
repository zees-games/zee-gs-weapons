@tool
extends "zee_view_model_state.gd"

## Hands, feed and muzzle layer of ZeeViewModel, split out for file size.

## By path, not by class_name: see the file's own header.
const SightFit := preload("zee_sight_fit.gd")

const HandReach := preload("zee_hand_reach.gd")

## The server's amounts for sway, strafe tilt, bob and the landing (the `mp_vm_*` cvars). One
## object per view model, shared with its pose; assign a game's own to share it between rigs.
var feel_rules := ZeeViewFeel.new():
	set(value):
		feel_rules = value if value != null else ZeeViewFeel.new()
		if _pose != null:
			_pose.rules = feel_rules

## The server's aiming rules (enabled, time, zoom, sway, hold or toggle); null aims by the art alone.
var ads_rules: ZeeAdsRules = null:
	set(value):
		ads_rules = value
		if _source_art != null and _art != null:
			call(&"equip", _source_art)

## Every frame, where the hands belong: [param grip] and [param fore] in [param anchor]'s space, for a game that draws its own arms (with [member show_arms] off).
## With [member hands_scale] or [member hands_min_distance] set, the anchor is the drawn weapon scaled about the eye to
## that share of life size, so a game's own arms reach it; otherwise the drawn weapon itself.
signal hands_reached(anchor: Node3D, grip: Vector3, fore: Vector3, pose: StringName)

const ReloadSequence := preload("zee_reload_sequence.gd")

## The reload being played as phases (zee_reload_sequence.gd), or null for the generic one.
var _seq: ReloadSequence = null

## GameSpice Sim's `GSSimZeeHands`: where the hands are, each frame.
var _hand_places: RefCounted = GSNativeHooks.make(&"GSSimZeeHands", "the hands are not put on the gun")

var _hands_frame: Node3D = null

## The size of a game's own arms against life size: [signal hands_reached]'s anchor shrinks the weapon to match, about the eye.
@export var hands_scale: float = 1.0

## The nearest the hands frame brings the grip to the eye, metres (0 = no limit): a weapon drawn close, a pistol, would
## otherwise put a life-size hand over the whole view.
@export var hands_min_distance: float = 0.0

## Every frame, the arms onto the hands: the hands follow the gun while the built arms' shoulders stay
## put in the view, so neither a wall's pull-back nor a reload swings them up into view or past the near plane.
func _place_hands() -> void:
	if _hand_places != null:
		_hand_places.place(self)  # perf-lint: allow dynamic_call optional native class, one call per frame


## Where the support hand is at reload fraction [param f]: on the fore-end, or, through a reload, to the well, down with
## the old magazine, back up with the next one and home; with the keys below, or a composed reload's own.
func _support_hand_at(f: float) -> Vector3:
	return _hand_places.support_hand(self, f) if _hand_places != null else _fore_at


## The support hand's keys for a gun fed by hand ([member ZeeWeaponArt.load_from]): bolt back, each round fetched, carried and pushed home, bolt closed. Built once per weapon.
## The round is drawn at the hand ([constant FEED_CARRY] above it) for the whole trip, because the round is placed from the hand and the two must not part.
func _build_feed_keys(art: ZeeWeaponArt) -> PackedFloat64Array:
	var carry := FEED_CARRY
	var keys: Array = [[0.0, _fore_at, Vector3.ZERO], [0.06, _fore_at, Vector3.ZERO]]
	var start := FEED_START
	if _bolted:
		keys.append([0.12, _bolt, Vector3.ZERO])
		keys.append([0.20, _bolt_back, Vector3.ZERO])
	# Fetched from below the gun, out of frame the first time and from a pouch nearer for the
	# next, so a round at a time does not send the hand off screen between each.
	var far := _well + Vector3(0.0, -0.26, 0.06)
	var near := _entry - carry + Vector3(0.0, -0.13, 0.05)
	var count := maxi(1, art.load_count)
	var span := (FEED_END - start) / float(count)
	for i in count:
		var a := start + span * float(i)
		keys.append([a, far if i == 0 else near, Vector3.ZERO])
		keys.append([a + span * FEED_AT_ENTRY, _entry - carry, Vector3.ZERO])
		keys.append([a + span * FEED_AT_SEAT, _well - carry, Vector3.ZERO])
	if _bolted:
		keys.append([0.75, _bolt_back, Vector3.ZERO])
		keys.append([0.82, _bolt, Vector3.ZERO])
		keys.append([0.92, _fore_at, Vector3.ZERO])
	else:
		keys.append([0.84, _fore_at, Vector3.ZERO])
	keys.append([1.0, _fore_at, Vector3.ZERO])
	return ReloadSequence.key_rows(keys)

## Where the muzzle is right now in world space, for a flash, a tracer and a shell; the simulation never reads it.
func muzzle_transform() -> Transform3D:
	if _weapon == null:
		return global_transform

	return _weapon.global_transform * Transform3D(Basis.IDENTITY, _muzzle)

## 0 at the hip to 1 at full aim.
func aim_fraction() -> float:
	return _aim_fraction
