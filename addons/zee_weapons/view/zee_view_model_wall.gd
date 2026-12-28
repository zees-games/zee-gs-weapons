@tool
extends "zee_view_model_hands.gd"

## Wall-retract layer of ZeeViewModel, split out for file size.

## Physics layers the wall probe stops on (the world and bodies; the carrier is skipped). The rig copies its shot effects' mask.
@export_flags_3d_physics var wall_mask: int = 0xFFFFFFFF

## When on, the probe passes through character bodies: a person crossing the muzzle is not a wall and must not slam the weapon.
@export var wall_ignore_characters: bool = true

var _strafe_now: float = 0.0

## The numbers one call of [code]GSSimGunSpring[/code] reads ([code]settle[/code] and [code]carry[/code]), reused.
var _wall_settle := PackedFloat64Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
var _wall_carry := PackedFloat64Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 1.0])

## gs-sim's posed box maths behind [method weapon_cut_depth]; null without the library.
static var _boxer: Object = ClassDB.instantiate(&"GSSimPosedBox") if ClassDB.class_exists(&"GSSimPosedBox") else null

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

## Whether this frame wants the wall-free pass. Hysteresis: it must not flicker at the edge of contact.
# hot-script: two comparisons on the wall spring, engine visibility query
func _overlay_wanted() -> bool:
	return is_visible_in_tree() and _wall.amount > (0.002 if _overlay.is_active() else 0.02)

## Pulls the weapon back and up when its muzzle would be inside a wall. The probe is cast against the un-retracted pose, so the answer does not
## feed back into itself. The probe and the spring are gs-sim's; without the library the gun does not answer a wall.
func _advance_wall(delta: float) -> void:
	var spring := ZeeWallSlam.spring
	var prober := ZeeWallSlam.prober
	if spring == null or prober == null:
		return
	var w := _wall_numbers()
	var hit := ZeeWallSlam.NO_HIT
	var eye := Transform3D.IDENTITY
	var to_muzzle := Vector3.ZERO
	var seen := 0.0
	if feel_rules.wall_retract > 0.0 and _weapon != null and is_inside_tree():
		var parent := get_parent() as Node3D
		eye = parent.global_transform if parent != null else global_transform
		to_muzzle = muzzle_transform().origin - eye.origin
		var dist := to_muzzle.length()
		if dist > 0.01:
			var scale_now: float = ads_rules.view_scale_for(_art.id) if ads_rules != null and _art != null else 2.0
			# perf-lint: allow dynamic_call optional native class, one call per frame
			hit = prober.probe(get_world_3d().direct_space_state, eye, ZeeWallSlam.reach_of(dist, scale_now, w["reach"]), wall_mask,
				wall_ignore_characters, _wall_exclude(), to_muzzle / dist, w, w["spread"] / maxf(scale_now, 0.1), true)
			seen = 1.0
	_wall_settle[0] = seen
	_wall_settle[1] = _speed
	_wall_settle[2] = _strafe_now
	_wall_settle[3] = w["impulse"]
	_wall_settle[4] = w["max"]
	_wall_settle[5] = w["lean"]
	_wall_settle[6] = w["stiffness"]
	_wall_settle[7] = w["damping"]
	_wall_settle[8] = w["lean_rate"]
	_wall_settle[9] = delta
	# perf-lint: allow dynamic_call optional native class, one call per frame
	_wall.unpack(spring.settle(_wall.packed(), hit, eye, to_muzzle, _wall_settle))
	if _wall.amount > 0.0:
		var rest := _animated.global_position
		_wall_carry[0] = feel_rules.wall_retract
		_wall_carry[1] = feel_rules.wall_tilt
		_wall_carry[2] = w["push"]
		_wall_carry[3] = w["nudge"]
		# The sprint carry already holds the gun off the wall; the push on top of it swings the gun into the eye.
		_wall_carry[4] = maxf(aim_fraction(), smoothstep(0.0, 1.0, _sprint))
		_wall_carry[5] = w["impulse"]
		# perf-lint: allow dynamic_call optional native class, one call per frame
		_animated.transform = spring.carry(_wall.packed(), _wall_carry, _animated.transform, Vector3.ZERO)
		_keep_off_near_plane(rest)

## Slides the view model away from the eye until no part of the hands is nearer than the near plane plus a margin, and no shown part of the weapon is cut
## by it (a sliced hand or shroud shows flat white or blue-grey insides, viewmodel-white-blue-1); a stock passing the plane out of view does not count. The weapon's
## slide is capped at what the wall pulled it back ([param rest] is where it was), so this only undoes retraction; the overlay draws it over the wall.
func _keep_off_near_plane(rest: Vector3 = Vector3.INF) -> void:
	var camera := get_parent() as Camera3D
	if camera == null:
		return
	var eye := camera.global_transform
	var clear := camera.near + NEAR_CLEAR
	var deficit := 0.0
	if _arms != null and _arms.has_method(&"nearest_hand_depth"):
		var hand: float = clear - _arms.nearest_hand_depth(eye)
		if hand < 1.0:
			deficit = hand
	if rest != Vector3.INF:
		var pulled := (eye.affine_inverse() * rest).z - (eye.affine_inverse() * _animated.global_position).z
		var gun := minf(weapon_cut_depth(camera, clear), -pulled)
		deficit = maxf(deficit, gun)
	if deficit > 0.0:
		_animated.global_position -= camera.global_basis.z * deficit

## How far (metres) the weapon must move away from [param camera] so no drawn mesh's bounds cross the plane [param clear] in front of
## the eye inside the view (with a margin); 0 when none does.
func weapon_cut_depth(camera: Camera3D, clear: float) -> float:
	if _holder == null or _boxer == null:
		return 0.0
	var half_h := clear * tan(deg_to_rad(camera.fov) * 0.5) * 1.25
	var size := camera.get_viewport().get_visible_rect().size if camera.get_viewport() != null else Vector2(16.0, 9.0)
	var half := Vector2(half_h * size.x / maxf(size.y, 1.0), half_h)
	var view_rect := PackedVector2Array([-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)])
	# perf-lint: allow dynamic_call optional native class, one call per frame
	return _boxer.cut_depth(HandReach.meshes(_holder), camera.global_transform.affine_inverse(), clear, view_rect)

## The wall response's numbers for the held weapon (the profile's, or the defaults).
func _wall_numbers() -> Dictionary:
	if ads_rules != null and _art != null:
		return ads_rules.wall_for(_art.id)
	var out := {}
	for key: String in ["reach", "margin", "stiffness", "damping", "push", "nudge", "max", "floor_look", "lean", "spread", "lean_rate", "cast", "impulse"]:
		out[key] = float(ZeeAdsRules.SPECS["wall_" + key]["default"])
	return out

## The carrier's own body, so the probe never stops on the player it hangs from.
func _wall_exclude() -> Array[RID]:
	if _wall_excluded.is_empty():
		var node: Node = get_parent()
		while node != null and not (node is CollisionObject3D):
			node = node.get_parent()
		if node != null:
			_wall_excluded.append((node as CollisionObject3D).get_rid())
	return _wall_excluded

## The retract and pitch the wall asks of the weapon now, for a suite and a tool.
func wall_amount() -> float:
	return _wall.amount

## The wall's eased lean for a suite and a tool: x positive turns the barrel left, y positive tips it up.
func wall_lean() -> Vector2:
	return _wall.lean
