class_name ZeeHeldFigure
extends GSPlayerFigure

## Somebody else's person ([GSPlayerFigure], gs-player-char API 53) with the Zee weapon they hold drawn in the right
## hand: [method hold] every frame, [method fired] when their counter moves. A game extends it, sets [member channel]
## and [member held_scale] in `_init`, and adds its extras through the hooks ([method _art_for],
## [method _held_shown], [method _held_updated], [method _forced_hold], [method _kicked]).

## [method _forced_hold]'s answer for "no opinion": the held weapon picks the arms.
const HOLD_FROM_WEAPON := -1

## The weapon this figure is drawn holding, by id; empty for empty hands. Read by the suites.
var holding: StringName = &""

## Whether the held gun is being reloaded, as [method hold] was last told (never for empty hands).
var reloading_now: bool = false

## The gun in the hand. Built the first time this figure holds anything; see [method hold].
var held: ZeeWorldModel = null


## The gun hung off the old person's hand and went with it; [method hold] builds it again on the next frame, from
## [member holding], which outlives a rebuild. An override calls `super`.
func _built(_look_used: GSHumanoidLook) -> void:
	held = null


## Draws [param id] in the right hand, or nothing for an empty id. [param switching] hides it mid-switch, as
## [ZeeWorldModel] does; [param reloading] is kept in [member reloading_now] for a game's [method _held_updated].
## Asked every frame and cheap: the model is only re-equipped when the id differs from what is drawn.
# hot-script: hook the native view or weapon tick owns the frame; the script is for an override or a state change. Per-tick work here: WRITE IT IN RUST.
func hold(id: StringName, switching: bool, reloading: bool = false) -> void:
	GSSimRigHooks.zee_hold(self, id, switching, reloading)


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
	GSSimRigHooks.zee_hold_arms(self)


## [param id]'s pose in the art table, a rifle's for an id it does not have.
static func pose_of(id: StringName) -> StringName:
	return GSSimRigHooks.zee_hold_pose(id)


## The weapon in this figure's hand was used [param times] times, as a [ZeeWeaponNet] kind. One kick however many,
## as `ZeeWeaponNet.apply` does: a burst's recoil in one frame reads as the gun jumping out of the hand.
func fired(times: int, kind: int) -> void:
	GSSimRigHooks.zee_hold_fired(self, times, kind)


## After [method fired] kicked the held weapon with a [param _kind] of use: a game's own reaction.
func _kicked(_kind: int) -> void:
	pass


func describe() -> Dictionary:
	var out := super()
	out["holding"] = String(holding)
	out["swinging"] = person != null and person.overlay != &""
	return out
