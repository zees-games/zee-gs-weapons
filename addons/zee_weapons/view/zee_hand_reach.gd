extends RefCounted

## Where a weapon's hands go, measured from its own mesh. No `class_name`: [ZeeViewModel] preloads it by path.

const IronSight := preload("res://addons/gs_weapon/view/gs_weapon_iron_sight.gd")

## How far above the body's underside a hand's centre may sit, as a fraction of the gun's length.
const REACH := 0.06

# The two ray-cast spans cost a triangle walk of the whole mesh each; a weapon's art does not change, so a re-equip reuses them.
static var _span_cache: Dictionary = {}


## Grip, fore-end, their axes and the grip radius for [param art] on [param weapon], in [param holder]'s space (grip and fore before the holder's transform).
static func measure(art: ZeeWeaponArt, weapon: Node3D, holder: Node3D) -> Dictionary:
	return GSSimRigHooks.hand_measure(art, weapon, holder, true)


## The bounds of every mesh under [param node], in [param space]'s own coordinates.
static func bounds_in(space: Node3D, node: Node) -> AABB:
	var out := AABB()
	var seeded := false
	for mi: MeshInstance3D in meshes(node):
		if mi.mesh == null:
			continue
		var to_space := Transform3D.IDENTITY
		var walk: Node = mi
		while walk != null and walk != space:
			if walk is Node3D:
				to_space = (walk as Node3D).transform * to_space
			walk = walk.get_parent()
		var b := to_space * mi.mesh.get_aabb()
		out = b if not seeded else out.merge(b)
		seeded = true
	return out


## Every mesh under [param node].
static func meshes(node: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []

	if node is MeshInstance3D:
		out.append(node)

	for child in node.get_children():
		out.append_array(meshes(child))

	return out


static func spans_for(art: ZeeWeaponArt, weapon: Node3D, holder: Node3D, forward: Vector3) -> Array:
	# Not the art's instance id: `HipHold.sized` makes a new art per equip, and that id is reused.
	var key := "%s|%s|%s|%s|%s" % [art.id, art.model_path, holder.transform, forward, art.fore_along]
	if not _span_cache.has(key):
		_span_cache[key] = IronSight.spans(IronSight.faces_of(weapon, holder), forward, [art.fore_along, 0.30])
	return _span_cache[key]
