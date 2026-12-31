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
