@tool
extends "zee_weapon_rig_state.gd"

## Reload, fire-mode and switch callbacks of ZeeWeaponRig, and the reload, charge and switch timing they keep.

## A reload sound played (RELOAD_OUT at the start, RELOAD_IN at the end); never on a server or in a replay.
signal reload_sound(stage: StringName)

## The fire-mode selector clicked (the sound id); never on a server or in a replay.
signal mode_click(sound: StringName)


func _on_reload_started(slot: int) -> void:
	var carried := arsenal.slot_at(slot)

	if carried == null:
		return

	# A tube magazine has no magazine to drop: its shells are heard one by one.
	if not carried.def.reload_per_round:
		_reload_sound(ZeeWeaponSound.RELOAD_OUT, carried.def.id)

	_reload_started = _last_tick
	_reload_ticks = reload_motion_ticks(carried.def, carried.magazine_space())
	if _view != null and not _replaying:
		_view.on_reload_begin(carried.magazine, carried.def.magazine, reload_start_share(carried.def, carried.magazine_space()))


## Ticks the reload motion spans: the arsenal's own timeline. A per-round reload lands its first round as the start ends
## and one more every round time, so it is over at the start plus a round time per missing round after the first. A motion
## one round longer ran to about 60% and was cut there: the gun jumped from the shell push to the hold in one frame.
func reload_motion_ticks(def: GSWeaponDef, space: int) -> int:
	var ticks := def.reload_ticks
	if def.reload_per_round:
		ticks = def.reload_start_ticks + def.reload_ticks * maxi(space - 1, 0)
	return maxi(1, arsenal.ticks_for(def, ticks))


## How much of a per-round reload's motion the opening (the roll to the loading port) takes: the start's part of the start
## plus a round time per round, so a one-shell top-up still has room for its fetch and push.
func reload_start_share(def: GSWeaponDef, space: int) -> float:
	if not def.reload_per_round:
		return 0.0
	var whole := def.reload_start_ticks + def.reload_ticks * maxi(space, 1)
	return float(def.reload_start_ticks) / float(maxi(whole, 1))


func _on_fire_mode_changed(slot: int, _mode: int) -> void:
	if _replaying or role == Role.SERVER:
		return
	var carried := arsenal.slot_at(slot)
	if carried == null:
		return
	var click := ZeeWeaponSound.mode_click_for(carried.def.id)
	mode_click.emit(click)
	if _fx != null:
		_fx.play_mode_click(_listen_at(), carried.def.id)


func _on_dry_used(slot: int) -> void:
	if _replaying or role == Role.SERVER or _fx == null:
		return
	var carried := arsenal.slot_at(slot)
	_fx.play_dry(_listen_at(), carried.def.id if carried != null else &"")


func _listen_at() -> Vector3:
	return (_player as Node3D).global_position if _player is Node3D else Vector3.ZERO


func _on_reload_finished(slot: int, _rounds: int) -> void:
	_reload_started = -1
	var finished := arsenal.slot_at(slot)
	_reload_sound(ZeeWeaponSound.RELOAD_IN, finished.def.id if finished != null else &"")


## Plays one half of a reload's sound, under the same rule as a shot's report: never on a
## server and never on a replayed tick — a correction that replayed across a reload would
## otherwise click the magazine out twice.
func _reload_sound(stage: StringName, weapon_id: StringName = &"") -> void:
	if _replaying or role == Role.SERVER:
		return

	reload_sound.emit(stage)

	if _fx != null:
		var at: Vector3 = (_player as Node3D).global_position if _player is Node3D else Vector3.ZERO
		_fx.play_reload(stage, at, weapon_id)


## The holster half finished and the deploy half began.
## The arsenal emits this mid-switch, not at its end; treating it as the end leaves the weapon at the screen bottom.
func _on_switched(_from: int, to: int) -> void:
	var carried := arsenal.slot_at(to)
	if _fx != null:
		_fx.stop_flashes()

	_switch_started = _last_tick
	_switch_deploying = true
	_switch_ticks = maxi(1, arsenal.ticks_for(carried.def, carried.def.deploy_ticks) if carried != null else 1)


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
