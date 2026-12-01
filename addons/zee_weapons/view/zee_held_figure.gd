class_name ZeeHeldFigure
extends GSPlayerFigure

## Somebody else's person ([GSPlayerFigure], gs-player-char API 53) with the Zee weapon they hold drawn in the right
## hand: [method hold] every frame, [method fired] when their counter moves. A game extends it, sets [member channel]
## and [member held_scale] in `_init`, and adds its extras through the hooks ([method _art_for],
## [method _held_shown], [method _held_updated], [method _forced_hold], [method _kicked]).

## How far a watched gun kicks per kind of use, in the recoil's own degrees. The real recoil is on an outcome that
## does not travel, so a watcher's is approximate on purpose; game-fatal-contact's numbers.
const WATCHED_RECOIL := {
	ZeeWeaponNet.KIND_SWING: Vector2(1.2, 0.0),
	ZeeWeaponNet.KIND_SPAWN: Vector2(2.0, 0.0),
	ZeeWeaponNet.KIND_THROW: Vector2(2.0, 0.0),
	ZeeWeaponNet.KIND_BEAM: Vector2(0.05, 0.0),
}

## The kick of a kind [constant WATCHED_RECOIL] does not name.
const WATCHED_RECOIL_DEFAULT := Vector2(0.6, 0.1)

## [method _forced_hold]'s answer for "no opinion": the held weapon picks the arms.
const HOLD_FROM_WEAPON := -1

## The weapon this figure is drawn holding, by id; empty for empty hands. Read by the suites.
var holding: StringName = &""

## Whether the held gun is being reloaded, as [method hold] was last told (never for empty hands).
var reloading_now: bool = false

## The gun in the hand. Built the first time this figure holds anything; see [method hold].
var held: ZeeWorldModel = null

## Weapon id -> pose, looked up once per id the art table has: this runs per figure per frame, and asking the table
## each time was 8 of 10.5 ms of script a frame with sixteen bodies (zz-solo-loot-lag-1).
static var _poses: Dictionary = {}


## The gun hung off the old person's hand and went with it; [method hold] builds it again on the next frame, from
## [member holding], which outlives a rebuild. An override calls `super`.
func _built(_look_used: GSHumanoidLook) -> void:
	held = null


## Draws [param id] in the right hand, or nothing for an empty id. [param switching] hides it mid-switch, as
## [ZeeWorldModel] does; [param reloading] is kept in [member reloading_now] for a game's [method _held_updated].
## Asked every frame and cheap: the model is only re-equipped when the id differs from what is drawn.
func hold(id: StringName, switching: bool, reloading: bool = false) -> void:
	holding = id
	reloading_now = reloading and id != &""

	if id == &"":
		if held != null:
			held.visible = false
		_set_hold_kind()
		return

	if held == null:
		held = ZeeWorldModel.new()
		held.name = "Held"
		# The games play somebody else's shot from their own counter, by kind; the hand draws the flash and the
		# tracer. By name, for a shell older than the property.
		held.set(&"sounds", false)

		if not held.attach_to(self):
			held.free()
			held = null
			return

	if held.equipped() != id:
		var art: Variant = ZeeWeaponArtTable.table().get(id)

		if art is ZeeWeaponArt:
			var _drawn := held.equip(_art_for(id, art as ZeeWeaponArt))
		else:
			held.clear()

	held.visible = _held_shown()
	held.on_switching(switching)
	_set_hold_kind()
	_held_updated(switching)


## The art [method hold] equips for [param id]: the table's [param art] unless a game lays its own over it.
func _art_for(_id: StringName, art: ZeeWeaponArt) -> ZeeWeaponArt:
	return art


## Whether the held weapon is drawn at all (a game whose hands can hold something else says no).
func _held_shown() -> bool:
	return true


## After [method hold] drew the held weapon and set the arms: a game's own per-frame extras.
func _held_updated(_switching: bool) -> void:
	pass


## The arms ([enum GSHumanoidFigure.Hold]) whatever is held is overruled with, or [constant HOLD_FROM_WEAPON].
func _forced_hold() -> int:
	return HOLD_FROM_WEAPON


## The arms the person holds this weapon with: a gun's (the kit's gun clips), a melee weapon's (ordinary arms, a
## slash to swing) or empty hands.
func _set_hold_kind() -> void:
	if person == null:
		return
	var forced := _forced_hold()
	if forced != HOLD_FROM_WEAPON:
		person.set_hold(forced)
		return
	if holding == &"" or held == null or not held.visible:
		person.set_hold(GSHumanoidFigure.Hold.NONE)
		return
	var grip := pose_of(holding)
	if grip == ZeeWeaponArtTable.POSE_MELEE:
		person.set_hold(GSHumanoidFigure.Hold.MELEE)
	elif grip == ZeeWeaponArtTable.POSE_THROWN:
		person.set_hold(GSHumanoidFigure.Hold.NONE)
	else:
		person.set_hold(GSHumanoidFigure.Hold.GUN)


## [param id]'s pose in the art table, a rifle's for an id it does not have.
static func pose_of(id: StringName) -> StringName:
	var known: Variant = _poses.get(id)
	if known != null:
		return known
	var art: Variant = ZeeWeaponArtTable.table().get(id)
	if not art is ZeeWeaponArt:
		return ZeeWeaponArtTable.POSE_RIFLE
	var pose: StringName = (art as ZeeWeaponArt).pose
	_poses[id] = pose
	return pose


## The weapon in this figure's hand was used [param times] times, as a [ZeeWeaponNet] kind. One kick however many,
## as `ZeeWeaponNet.apply` does: a burst's recoil in one frame reads as the gun jumping out of the hand.
func fired(times: int, kind: int) -> void:
	if times <= 0 or held == null or not held.visible:
		return

	held.on_fired(WATCHED_RECOIL.get(kind, WATCHED_RECOIL_DEFAULT), kind)
	_kicked(kind)

	# A swing is the arm, not a kick: the person's slash, over whatever the legs do.
	if kind == ZeeWeaponNet.KIND_SWING and person != null:
		person.swing(GSHumanoidClips.SLASH)


## After [method fired] kicked the held weapon with a [param _kind] of use: a game's own reaction.
func _kicked(_kind: int) -> void:
	pass


func describe() -> Dictionary:
	var out := super()
	out["holding"] = String(holding)
	out["swinging"] = person != null and person.overlay != &""
	return out
