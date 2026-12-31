@tool
extends "zee_view_model_aim.gd"

## Reload-magazine layer of ZeeViewModel: where the separate magazine is drawn through a reload, split out for file size.

## GameSpice Sim's `GSSimZeeMagazine`, which places the separate magazine.
var _magazines: RefCounted = GSNativeHooks.make(&"GSSimZeeMagazine", "the magazine does not leave the gun in a reload")


## The gun model's own magazine node ([member ZeeWeaponArt.hide_during_reload]), or null.
func _own_magazine() -> Node3D:
	if _art == null or _art.hide_during_reload == &"" or _weapon == null:
		return null
	return _weapon.find_child(String(_art.hide_during_reload), true, false) as Node3D
