extends RefCounted

## groups.json against the art table: each weapon's group holds every model its art draws, so a web client that
## fetched only that group is not left with an invisible gun or an empty hand on a reload.

const Groups := preload("res://addons/zee_weapons/zee_weapon_groups.gd")
const FILE := "res://groups.json"


var suite: Node


func _init(host: Node) -> void:
	suite = host


func run() -> void:
	var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	var rules: Dictionary = doc if doc is Dictionary else {}
	var missing := PackedStringArray()
	for id: StringName in ZeeWeaponIds.all():
		var group := Groups.group_of(id)
		if group == "":
			continue
		var art: ZeeWeaponArt = ZeeWeaponArtTable.get_art(id)
		var held: Array = rules.get(group, [])
		for path: String in _models(art):
			if not held.has(_rule(path)):
				missing.append("%s: %s" % [id, path.get_file()])
	suite._check("every weapon's download group holds the models it draws %s" % missing, missing.is_empty() and not rules.is_empty())

	var kit: Array = rules.get(Groups.ATTACHMENTS, [])
	var kit_missing := PackedStringArray()
	for id: StringName in [ZeeWeaponIds.ATT_RED_DOT, ZeeWeaponIds.ATT_SCOPE, ZeeWeaponIds.ATT_SUPPRESSOR]:
		if not kit.has(_rule(str(ZeeWeaponArtTable.attachment_art(id).get("path", "")))):
			kit_missing.append(String(id))
	suite._check("the attachments group holds the kit's attachments %s" % kit_missing, kit_missing.is_empty())

	var dead := PackedStringArray()
	for group: String in rules:
		for rule: String in rules[group]:
			var file := rule.trim_prefix("_imported/").trim_suffix("-*")
			if not _has_import(file):
				dead.append(rule)
	suite._check("and no rule names a model that is gone %s" % dead, dead.is_empty())

	suite._check("a pool names one group a weapon, the fists none",
		Groups.join_groups([ZeeWeaponIds.FISTS, ZeeWeaponIds.SMG, ZeeWeaponIds.SMG, ZeeWeaponIds.HATCHET]) == ["zee-smg", "zee-hatchet"])
	suite._check("a pool with another pack's weapon in it, or nothing, asks for the whole pack",
		Groups.join_groups([ZeeWeaponIds.SMG, &"somebody_elses"]) == ["*"] and Groups.join_groups([]) == ["*"])

	var named := Groups.every_group()
	suite._check("every_group names each group of the file, and no other",
		named.size() == rules.size() and rules.keys().all(func(group: String) -> bool: return named.has(group)))

	var path := "res://assets/low-poly-guns/not_fetched.glb"
	ZeeModelCache.bounds(path)
	suite._check("a model that is not there yet is measured again when it has come", not ZeeModelCache._bounds.has(path))
	ZeeModelCache._complained.erase(path)


func _models(art: ZeeWeaponArt) -> PackedStringArray:
	var out := PackedStringArray()
	for path: String in [art.model_path, art.magazine_path]:
		if path != "":
			out.append(path)
	for part: Dictionary in art.attachments:
		out.append(str(part.get("path", "")))
	return out


func _rule(path: String) -> String:
	return "_imported/%s-*" % path.get_file()


func _has_import(file: String) -> bool:
	for dir in DirAccess.get_directories_at("res://assets"):
		if FileAccess.file_exists("res://assets/%s/%s.import" % [dir, file]):
			return true
	return false
