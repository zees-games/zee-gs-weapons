class_name ZeeWeaponsStatics
extends RefCounted

## Releases the static caches the weapon views hold (models, baked sounds, shared materials and meshes, measured
## sight parts, the wall-slam sweep shapes), for a process about to quit or a game unmounting the weapons for good.
## Static vars are not cleared before Godot's exit check, so a cache that held a gun's meshes otherwise ends a suite
## with "resources still in use at exit" for every script and import it reaches. Registered sources, dressers and
## pack config stay: they are what a game set up, not what a view built. Every cache refills on the next use.

const ShotFxMaterials := preload("../view/zee_shot_fx_materials.gd")
const ViewModelMaterials := preload("../view/zee_view_model_materials.gd")
const HandReach := preload("../view/zee_hand_reach.gd")
const AttachmentDress := preload("../view/zee_attachment_dress.gd")
const SightFit := preload("../view/zee_sight_fit.gd")
const GloveMesh := preload("../view/zee_glove_mesh.gd")
const OwnSight := preload("../view/zee_own_sight.gd")
const SightCut := preload("../view/zee_sight_cut.gd")


static func release() -> void:
	ZeeModelCache.clear()
	ZeeWeaponSound.clear_cache()
	ZeeWeaponArtTable._table = {}
	ZeeRiggedArm._noise_cache.clear()
	ZeeViewModel._parts_warmed = false
	ZeeWallSlam._sweep_q = null
	ZeeWallSlam._sweep_probe = null
	ZeeWallSlam._sweep_sphere = null
	ZeeWallSlam._skipped.clear()
	ShotFxMaterials._tracer_material = null
	ShotFxMaterials._beam_material = null
	ShotFxMaterials._flash_material = null
	ShotFxMaterials._spark_material = null
	ShotFxMaterials._puff_material = null
	ShotFxMaterials._hit_material = null
	ShotFxMaterials._petal_material = null
	ShotFxMaterials._mist_material = null
	ShotFxMaterials._mark_material = null
	ShotFxMaterials._brass_material = null
	ShotFxMaterials._hull_material = null
	ShotFxMaterials._shell_mesh = null
	ShotFxMaterials._streak = null
	ShotFxMaterials._quad = null
	ShotFxMaterials._soft = null
	ViewModelMaterials._view_materials.clear()
	ViewModelMaterials._view_sources.clear()
	HandReach._span_cache.clear()
	AttachmentDress._reach_cache.clear()
	SightFit._parts.clear()
	SightFit._measured.clear()
	GloveMesh._glove_cache = null
	OwnSight._cache.clear()
	SightCut._cache.clear()
	SightCut._tree.clear()
	SightCut._spans.clear()
