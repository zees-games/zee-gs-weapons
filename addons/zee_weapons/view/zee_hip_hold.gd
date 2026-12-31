extends RefCounted

## The hip hold a view model draws a weapon at under the ADS rules: its size, its place, and the turn that
## points the barrel at the screen's centre. By path, like the iron sight: no global name for a helper.


## A copy of [param art] at [param rules]' size and place (the table's own is never changed); [param depth] is the
## view model's own Z, the lens's pull-in. Null rules keep the art's size and place but still turn the barrel.
static func sized(art: ZeeWeaponArt, rules: ZeeAdsRules, depth: float) -> ZeeWeaponArt:
	return ClassDB.class_call_static(&"GSSimRigHooks", &"hip_hold", art, rules, depth, 90.0, true)
