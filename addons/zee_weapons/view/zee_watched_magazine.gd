extends RefCounted

## The magazine a watcher sees change in the support hand during a reload; split out of ZeeWorldModel for file size.
## Built on the first reload, a child of the world model.

var _mag: Node3D = null
## The registered part [member _mag] is, "" for the built-in box.
var _part: StringName = &""
## The scale it is shown at.
var size: float = 1.0


## [param art]'s magazine, built hidden under [param parent] on first use and again for another part; null for a part
## with no model. The library shows it at the support hand.
func update(parent: Node3D, art: ZeeWeaponArt = null) -> Node3D:
	return GSSimRigHooks.zee_watched_magazine(self, parent, art)


func hide() -> void:
	if _mag != null:
		_mag.visible = false
