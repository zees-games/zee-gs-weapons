extends RefCounted

## The download group of each weapon (groups.json), for a web client that fetches only the weapons its game hands out.
## A game loads this by path and names [method join_groups] of its pool in its module's `addon_groups()`; a client told
## nothing, and every native one, gets the whole pack.

## Its own prefix: an overlay is asked for one list of groups across all its packs, and fc-weapons' are `weapon-<id>`.
const PREFIX := "zee-"
## The kit optics and suppressor of [ZeeAttachmentPack], for a game that offers them.
const ATTACHMENTS := "zee-attachments"
## The firing range's crate and targets, and loose parts no weapon draws.
const EXTRAS: Array[String] = ["zee-range", "zee-spare"]
## Every download group there is.
const ALL := "*"


## The groups that hold [param ids]' models: one per weapon, each once. The fists have no model and add nothing;
## an id that is not this pack's own is skipped.
static func groups_for(ids: Array) -> Array[String]:
	var out: Array[String] = []
	for id: Variant in ids:
		var group := group_of(StringName(id))
		if group != "" and not out.has(group):
			out.append(group)
	return out


## The group that holds this weapon's model, or "" for one that has none here.
static func group_of(id: StringName) -> String:
	return PREFIX + String(id) if id != ZeeWeaponIds.FISTS and ZeeWeaponIds.all().has(id) else ""


## [method groups_for] a whole pool, or every group when an id in it is not this pack's (its model could then be
## any file here) or the pool is empty.
static func join_groups(ids: Array) -> Array[String]:
	var all: Array[String] = [ALL]
	for id: Variant in ids:
		if not ZeeWeaponIds.all().has(StringName(id)):
			return all
	var out := groups_for(ids)
	return all if out.is_empty() else out


## Every group by name, for a game that narrows another pack and wants this one whole: [constant ALL] would widen both.
static func every_group() -> Array[String]:
	var out := groups_for(ZeeWeaponIds.all())
	out.append(ATTACHMENTS)
	out.append_array(EXTRAS)
	return out
