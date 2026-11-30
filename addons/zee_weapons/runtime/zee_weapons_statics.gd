class_name ZeeWeaponsStatics
extends RefCounted

## Releases the static caches the weapon views build (models, sounds, materials, meshes, sight parts, sweep shapes) before
## quit or a final unmount: Godot's exit check runs before statics clear, so a held cache leaks every resource it reaches.
## What a game set up (sources, dressers, pack config) stays; every cache refills on next use.

const ShotFxMaterials := preload("../view/zee_shot_fx_materials.gd")
const ViewModelMaterials := preload("../view/zee_view_model_materials.gd")
const HandReach := preload("../view/zee_hand_reach.gd")
const AttachmentDress := preload("../view/zee_attachment_dress.gd")
const SightFit := preload("../view/zee_sight_fit.gd")
const GloveMesh := preload("../view/zee_glove_mesh.gd")
const OwnSight := preload("../view/zee_own_sight.gd")
const SightCut := preload("../view/zee_sight_cut.gd")
const WallSlam := preload("../view/zee_wall_slam.gd")


static func release() -> void:
	ZeeModelCache.clear()
	ZeeWeaponSound.clear_cache()
	ZeeWeaponArtTable._table = {}
	ZeeRiggedArm._noise_cache.clear()
	ZeeViewModel._parts_warmed = false
	WallSlam.release_statics()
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
