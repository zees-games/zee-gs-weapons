@tool
extends "zee_view_model_aim.gd"

## Reload-magazine layer of ZeeViewModel: where the separate magazine is drawn through a reload, split out for file size.

## GameSpice Sim's `GSSimZeeMagazine`, which places the separate magazine.
var _magazines: RefCounted = GSNativeHooks.make(&"GSSimZeeMagazine", "the magazine does not leave the gun in a reload")


## Draws a reload sequence's frame; ZeeViewModel overrides it (the sequence's props live there).
func _animate_sequence(_f: float) -> void:
	pass


## Drops the magazine out and slides a fresh one in, if there is one to animate.
func _animate_magazine(fraction: float) -> void:
	if _seq != null:
		_animate_sequence(clampf(fraction, 0.0, 1.0))
	elif _magazine != null and _art != null and _magazines != null:
		# perf-lint: allow dynamic_call optional native class, one call per frame of a reload
		_magazines.place(self, fraction, _art.magazine_transform(), _own_magazine())


## The gun model's own magazine node ([member ZeeWeaponArt.hide_during_reload]), or null.
func _own_magazine() -> Node3D:
	if _art == null or _art.hide_during_reload == &"" or _weapon == null:
		return null
	return _weapon.find_child(String(_art.hide_during_reload), true, false) as Node3D


## Whether the separate magazine is drawn seated at rest: not where the gun carries its own (it
## only stands in while that one is out), and not a loose round (in sight only while carried in).
func _magazine_at_rest() -> bool:
	return _art != null and not _art.magazine_loose and _own_magazine() == null
