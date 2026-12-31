extends RefCounted

## The sight a model was made with, read off its mesh, so the eye looks over the model's own notch or through its own aperture onto its own post.
## No `class_name`: preloaded by path, as gs_weapon_iron_sight.gd is. The slicing and the sweep are gs-sim's (`GSSimSightMesh`).

static var _cache: Dictionary = {}


## [param weapon]'s own sight in [param space]: `{rear, front, back, kind, post, own: true}` on a line along [param forward] at the post's tip
## or the aperture's middle, with `rear` at [param rear_t] along forward; `{}` when the mesh shows no notch, aperture or post.
## [param key] (the model path) caches the measurement, which walks every triangle.
static func measure(weapon: Node, space: Node3D, forward: Vector3, rear_t: float, key: String = "") -> Dictionary:
	return GSSimRigHooks.sight_own(weapon, space, forward, rear_t, key, true)
