extends RefCounted

## A weapon equipped while its download group is still on its way: undrawn at first, drawn once the group is mounted, and
## left alone when the player has changed weapon by then.

const CHECKS := 7
const PATH := "res://assets/low-poly-guns/still_coming.glb"
## A `.import` written for the run, naming an import that is not there and with no glb beside it: what a pack narrowed by
## groups.json leaves on disk, and the engine takes it for a resource that exists.
const UNFETCHED := "res://examples/unfetched_probe.glb"

var suite: Node


func _init(host: Node) -> void:
	suite = host


func run() -> void:
	suite._begin("a model that comes after the join")
	var art := ZeeWeaponArt.new()
	art.id = &"still_coming"
	art.model_path = PATH
	var view := ZeeViewModel.new()
	var world := ZeeWorldModel.new()
	var changed := ZeeWorldModel.new()
	for node: Node3D in [view, world, changed]:
		suite.add_child(node)

	ProjectSettings.set_setting(ZeeModelCache.LATE_PENDING, true)
	suite._check("a missing model is reported as not drawn", not view.equip(art).ok and not world.equip(art).ok and not changed.equip(art).ok)
	suite._check("and not as a broken install while it is on its way", not ZeeModelCache._complained.has(PATH))
	var other: ZeeWeaponArt = ZeeWeaponArtTable.get_art(ZeeWeaponIds.SMG)
	changed.equip(other)

	ZeeModelCache._scenes[PATH] = ZeeModelCache.scene(other.model_path).value
	ProjectSettings.set_setting(ZeeModelCache.LATE_PENDING, null)
	await suite.get_tree().create_timer(1.2).timeout
	suite._check("the view model draws it once it has come", view._weapon != null)
	suite._check("the world model too", world._weapon != null)
	suite._check("a weapon changed in the meantime stays", changed.equipped() == ZeeWeaponIds.SMG)

	ZeeModelCache._scenes.erase(PATH)
	suite._check("without a download on its way it is reported as missing", not world.equip(art).ok and ZeeModelCache._complained.has(PATH))
	ZeeModelCache._complained.erase(PATH)
	for node: Node3D in [view, world, changed]:
		node.queue_free()
	_unfetched()
	suite._end()


func _unfetched() -> void:
	var marker := FileAccess.open(UNFETCHED + ".import", FileAccess.WRITE)
	marker.store_string('[remap]\n\nimporter="scene"\ntype="PackedScene"\npath="res://.godot/imported/unfetched_probe.scn"\n')
	marker.close()
	var res := ZeeModelCache.scene(UNFETCHED)
	DirAccess.remove_absolute(UNFETCHED + ".import")
	suite._check("a model whose .import came without it is named as not fetched, not read from the glb the pack never carries",
		not res.ok and res.error.message.contains("download group"))
