extends RefCounted

## Equips a weapon again whose model was still downloading: a web client's first overlay holds only the download groups it was
## told about, and the rest is mounted in play (gs-cloud's GSCloudAddonSet.late_pack).

const CHECK_SECONDS := 0.5


## Once the download is over, gives [param view] (a view or world model) [param art] again, if it still holds that weapon undrawn.
## Returns at once when nothing is on its way.
static func again(view: Node3D, art: ZeeWeaponArt) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null or not ZeeModelCache.late_pending():
		return
	var id := view.get_instance_id()
	while ZeeModelCache.late_pending():
		await tree.create_timer(CHECK_SECONDS).timeout
	var still := instance_from_id(id) as Node3D
	if still != null and not still.is_queued_for_deletion() and still.get(&"_weapon") == null and still.call(&"equipped") == art.id:
		still.call(&"equip", art)
