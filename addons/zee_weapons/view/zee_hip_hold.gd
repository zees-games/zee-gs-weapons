extends RefCounted

## The hip hold a view model draws a weapon at under the ADS rules: its size, its place, and the turn that
## points the barrel at the screen's centre. By path, like the iron sight: no global name for a helper.


## A copy of [param art] at [param rules]' size and place (the table's own is never changed); [param depth] is the
## view model's own Z, the lens's pull-in. Null rules keep the art's size and place but still turn the barrel.
static func sized(art: ZeeWeaponArt, rules: ZeeAdsRules, depth: float) -> ZeeWeaponArt:
	return ClassDB.class_call_static(&"GSSimRigHooks", &"hip_hold", art, rules, depth, 90.0, true)


## A grenade drawn so its longest side is the rules' `thrown_span`, whatever model the table or a pack gives it.
static func sized_thrown(art: ZeeWeaponArt, rules: ZeeAdsRules) -> ZeeWeaponArt:
	if rules == null or art.model_path == "":
		return art
	var size := ZeeModelCache.bounds(art.model_path).size
	var extent := maxf(size.x, maxf(size.y, size.z))
	if extent <= 0.0:
		return art
	var out := art.duplicate() as ZeeWeaponArt
	out.view_scale = rules.thrown_span_for(art.id) / extent
	return out


## The hip rotation (degrees: pitch, yaw muzzle-in, [param roll]) whose bore, from [param art]'s muzzle, passes through
## the point [param zero] metres down the view axis. The lens scales X and Y about that axis, so the point is lens-free.
static func converged(art: ZeeWeaponArt, roll: float, zero: float, depth: float = 0.0) -> Vector3:
	var reach := art.muzzle_distance
	if reach <= 0.0 and art.model_path != "":
		reach = ZeeModelCache.muzzle_distance(art.model_path, art.model_forward)
	var muzzle := art.model_forward.normalized() * reach + art.muzzle_offset
	var target := Vector3(0.0, 0.0, -zero - depth)
	var orient := art.orientation()
	var back := art.model_forward.z > 0.0
	var rot := Vector3(0.0, 0.0, roll)
	# The muzzle moves as the gun turns about the grip; ten rounds settle it even for a near zero.
	for _i in 10:
		var basis := orient * Basis.from_euler(rot * (PI / 180.0)).scaled(Vector3.ONE * art.view_scale)
		var to := orient.inverse() * (target - (art.view_offset + basis * muzzle)).normalized()
		# The rotation is the model's own, turned by orientation() after: a +Z model's pitch and yaw swap sign.
		if back:
			rot.x = rad_to_deg(-asin(clampf(to.y, -1.0, 1.0)))
			rot.y = rad_to_deg(atan2(to.x, to.z))
		else:
			rot.x = rad_to_deg(asin(clampf(to.y, -1.0, 1.0)))
			rot.y = rad_to_deg(atan2(-to.x, -to.z))
	return rot


## Whether [param forward] lies along the Z axis, either way: the models whose bore roll leaves alone.
static func _along_z(forward: Vector3) -> bool:
	var f := forward.normalized()
	return absf(f.z) > 0.9999



## The hip yaw (degrees, positive muzzle-in) that draws a barrel held at [param hold] leaning [param lean] degrees
## toward the screen's middle: the `hip_zero` 0 hold, which stands the barrel up instead of pointing it at the centre.
static func hip_yaw(hold: Vector3, lean: float) -> float:
	var depth := maxf(-hold.z, 0.05)
	var below := maxf(-hold.y, 0.0)
	return -rad_to_deg(atan((hold.x - below * tan(deg_to_rad(lean))) / depth))
