@tool
extends "zee_weapon_rig_state.gd"

## Reload, fire-mode and switch callbacks of ZeeWeaponRig, and the reload, charge and switch timing they keep.

## A reload sound played (RELOAD_OUT at the start, RELOAD_IN at the end); never on a server or in a replay.
signal reload_sound(stage: StringName)

## The fire-mode selector clicked (the sound id); never on a server or in a replay.
signal mode_click(sound: StringName)


## Ticks the reload motion spans: the arsenal's own timeline. A per-round reload lands its first round as the start ends
## and one more every round time, so it is over at the start plus a round time per missing round after the first. A motion
## one round longer ran to about 60% and was cut there: the gun jumped from the shell push to the hold in one frame.
func reload_motion_ticks(def: GSWeaponDef, space: int) -> int:
	return GSSimRigHooks.motion_ticks(self, def, space)


## How much of a per-round reload's motion the opening (the roll to the loading port) takes: the start's part of the start
## plus a round time per round, so a one-shell top-up still has room for its fetch and push.
func reload_start_share(def: GSWeaponDef, space: int) -> float:
	if not def.reload_per_round:
		return 0.0
	var whole := def.reload_start_ticks + def.reload_ticks * maxi(space, 1)
	return float(def.reload_start_ticks) / float(maxi(whole, 1))


func _listen_at() -> Vector3:
	return (_player as Node3D).global_position if _player is Node3D else Vector3.ZERO


## How far the running reload is, 0 to 1; 0 with none.
func _reload_fraction(tick: int) -> float:
	return _picture.reload_fraction(self, tick) if _picture != null else 0.0  # perf-lint: allow dynamic_call optional native class, one call per frame


## Tracks a charged weapon's draw, so the view model can pull the weapon back.
##
## The arsenal has this number and does not publish it, for the reason above.
func _advance_charge(command: GSWeaponCommand, tick: int) -> void:
	var def := arsenal.current_def()

	if def == null or not def.is_charged():
		_charge_started = -1
		return

	var down := command.is_pressed(GSWeaponCommand.BUTTON_ATTACK)

	if down and _charge_started < 0:
		_charge_started = tick
	elif not down:
		_charge_started = -1


## Catches the start of a switch, which no signal announces.
## [signal GSWeaponArsenal.switched] fires between holster and deploy, so the holster half is noticed by watching
## [method GSWeaponArsenal.is_switching] go true on the tick before the arsenal runs.
func _notice_holster(tick: int) -> void:
	var switching := arsenal.is_switching()

	if switching and not _was_switching:
		var carried := arsenal.current()
		_switch_started = tick
		_switch_deploying = false
		_switch_ticks = maxi(1, arsenal.ticks_for(carried.def, carried.def.holster_ticks) if carried != null else 1)

	_was_switching = switching


## Puts the switch animation away once the arsenal says the switch is over.
## Otherwise the deploy fraction stays pinned at 1.0 from a stale start tick, and a rollback animates the weapon back down.
func _notice_switch_end() -> void:
	if _switch_started >= 0 and not arsenal.is_switching():
		_switch_started = -1
		_was_switching = false
