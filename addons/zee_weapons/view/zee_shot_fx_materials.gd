extends GSSimZeeShotNode

## Shared meshes and materials of ZeeShotFx, built once; split out for file size.

## A watcher sees the flash from metres away on a world-sized gun, not half a metre from the eye:
## at full size it was four to five times the gun's own length in the visual judge's clips.
const REMOTE_FLASH_SIZE := 0.3

## Materials shared by every carrier's effects, built once.
static var _tracer_material: StandardMaterial3D = null
static var _beam_material: StandardMaterial3D = null
static var _flash_material: StandardMaterial3D = null
static var _spark_material: StandardMaterial3D = null
static var _puff_material: StandardMaterial3D = null
static var _hit_material: StandardMaterial3D = null
static var _petal_material: StandardMaterial3D = null
static var _mist_material: StandardMaterial3D = null
static var _mark_material: StandardMaterial3D = null
static var _brass_material: StandardMaterial3D = null
static var _hull_material: StandardMaterial3D = null
static var _shell_mesh: CylinderMesh = null
static var _streak: BoxMesh = null
static var _quad: QuadMesh = null
static var _soft: GradientTexture2D = null


static func _streak_mesh() -> BoxMesh:
	return GSSimRigHooks.zee_shot_asset("_streak")


static func _quad_mesh() -> QuadMesh:
	return GSSimRigHooks.zee_shot_asset("_quad")


## A white disc fading to nothing at its edge, made once.
static func _soft_disc() -> GradientTexture2D:
	return GSSimRigHooks.zee_shot_asset("_soft")


static func _glow(colour: Color, billboard: bool, additive: bool) -> StandardMaterial3D:
	return GSSimRigHooks.zee_shot_glow(colour, billboard, additive)


static func _tracer_mat() -> StandardMaterial3D:
	return GSSimRigHooks.zee_shot_asset("_tracer_material")


static func _shell_mesh_unit() -> CylinderMesh:
	return GSSimRigHooks.zee_shot_asset("_shell_mesh")


## Brass: lit, a little metallic, and a touch emissive so it still reads in shade.
static func _brass_mat() -> StandardMaterial3D:
	return GSSimRigHooks.zee_shot_asset("_brass_material")


static func _hull_mat() -> StandardMaterial3D:
	return GSSimRigHooks.zee_shot_asset("_hull_material")


static func _beam_mat() -> StandardMaterial3D:
	return GSSimRigHooks.zee_shot_asset("_beam_material")


static func _flash_mat() -> StandardMaterial3D:
	return GSSimRigHooks.zee_shot_asset("_flash_material")


static func _spark_mat() -> StandardMaterial3D:
	return GSSimRigHooks.zee_shot_asset("_spark_material")


static func _puff_mat() -> StandardMaterial3D:
	return GSSimRigHooks.zee_shot_asset("_puff_material")


## The flash's petals: additive like the flash and, like it, drawn over the barrel that made it.
static func _petal_mat() -> StandardMaterial3D:
	return GSSimRigHooks.zee_shot_asset("_petal_material")


static func _hit_mat() -> StandardMaterial3D:
	return GSSimRigHooks.zee_shot_asset("_hit_material")


static func _mist_mat() -> StandardMaterial3D:
	return GSSimRigHooks.zee_shot_asset("_mist_material")


## A soft dark disc laid on the surface, not a billboard. Mixed, not added: added black is
## nothing at all.
static func _mark_mat() -> StandardMaterial3D:
	return GSSimRigHooks.zee_shot_asset("_mark_material")


## How much larger an impact is drawn for being far away: 1 within six metres, rising to
## 4 at twenty-four. A tracer is held to a width on screen for the same reason; this is a gentler curve,
## because a spark the size of a door at range reads as an explosion.
func _distance_scale(at: Vector3) -> float:
	var camera := get_viewport().get_camera_3d() if get_viewport() != null else null
	if camera == null:
		return 1.0
	return clampf(camera.global_position.distance_to(at) / 6.0, 1.0, 4.0)


## Lays a unit box along [param along], centred on [param centre], [param span] long.
static func _place_along(
	node: Node3D, centre: Vector3, along: Vector3, span: float, width: float
) -> void:
	var z := along.normalized()
	if not z.is_finite() or z.is_zero_approx():
		return

	var up := Vector3.UP if absf(z.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	var x := up.cross(z).normalized()
	var y := z.cross(x).normalized()
	node.global_transform = Transform3D(
		Basis(x * width, y * width, z * maxf(0.001, span)), centre
	)


## Builds every shared mesh, texture and material now and returns them for a draw under the load
## gate (GSLoadGate.warm_up), so the first shot compiles nothing.
static func warm() -> Array:
	return [
		_streak_mesh(), _quad_mesh(), _shell_mesh_unit(), _soft_disc(),
		_tracer_mat(), _beam_mat(), _flash_mat(), _spark_mat(), _puff_mat(), _petal_mat(),
		_hit_mat(), _mist_mat(), _mark_mat(), _brass_mat(), _hull_mat(),
	]
