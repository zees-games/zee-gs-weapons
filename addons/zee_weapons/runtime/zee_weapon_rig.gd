@tool
class_name ZeeWeaponRig
extends "zee_weapon_rig_reload.gd"

## One player's weapons: the arsenal, the bash, the view model and the world model, driven from one command a tick.
## The one node a game adds. The same code runs in all three roles; [member role] only changes what is drawn.
## Order matters (arsenal before presentation, no drawing in a replay, the bash rolls back) and breaking it is silent.

const CHANNEL := "zee.rig"

const BASH_BEHAVIOUR := "res://addons/zee_weapons/behaviour/zee_weapon_bash.gd"

## Parts of the tick that gs-sim's [code]GSSimRigTurn[/code] runs; an override of one is never called.
const _MOVED: PackedStringArray = ["_simulate_aimed", "_can_aim", "_aim_along_sprint_barrel", "_aim_along_wall_barrel",
	"_advance_bash", "_idle_tick", "_idle_before", "_idle_after"]

## gs-sim's tick of a rig.
static var _turn: RefCounted = GSNativeHooks.make(&"GSSimRigTurn", "weapon rigs do not tick")

## Layers the wall probe stops on beyond the shot mask: set it to what stops the carrier (clip brushes and fences a shot passes), so the gun lowers at them.
@export_flags_3d_physics var wall_extra_mask: int = 0:
	set(v):
		wall_extra_mask = v
		if _view != null and _fx != null:
			_view.wall_mask = _fx.collision_mask | v

## Layers a wall-pushed barrel stops on when the rig draws no shots itself (a server): the shot effects' default, every layer.
@export_flags_3d_physics var wall_shot_mask: int = 0xFFFFFFFF

## A use happened. Carries the whole outcome, so a listener can tell a swing from a shot.
signal used(outcome: GSWeaponOutcome)

## A bash happened; separate from [signal used] (different animation, sound and statistic).
signal bashed(outcome: GSWeaponOutcome)

## The weapon in hand changed, once the deploy has finished.
signal equipped(id: StringName)


func _ready() -> void:
	if Engine.is_editor_hint():
		return

	if arsenal == null:
		setup()


## Builds everything and validates the catalogue. Safe to call twice.
func setup() -> GSResult:
	if _ready_for_use:
		return GSResult.success(null)

	var res := _resolve_arsenal()
	if not res.ok:
		return res.wrap("The rig could not find or build an arsenal.")

	arsenal.catalogue = catalogue if catalogue != null else ZeeWeaponPack.catalogue()
	arsenal.tick_rate = tick_rate
	GSNativeHooks.moved(self, GSNativeHooks.stock(self, "zee_weapon_rig.gd"), _MOVED, "weapon rig", "_record_use, _advance_charge or _update_presentation")
	arsenal.authority = authority

	var ready_res := arsenal.setup()
	if not ready_res.ok:
		return ready_res

	if allow_bash:
		var script: Variant = load(BASH_BEHAVIOUR)
		if script is Script:
			_bash = (script as Script).new()

	_resolve_carrier()
	if not arsenal.idle_posture.is_valid():
		arsenal.idle_posture = _posture_now
	_resolve_presentation()
	_connect_arsenal()

	_ready_for_use = true
	return GSResult.success(null)


func is_ready() -> bool:
	return _ready_for_use


func _resolve_arsenal() -> GSResult:
	if arsenal_ref != null:
		var found := arsenal_ref.resolve(self)
		if found.ok and found.value is GSWeaponArsenal:
			arsenal = found.value
			return GSResult.success(null)

	arsenal = GSWeaponArsenal.new()
	arsenal.name = "Arsenal"
	add_child(arsenal)
	return GSResult.success(null)


## Who is carrying this: not presentation, so it must not be skipped on a server.
## A null player makes [method GSWeaponPlayerBridge.context_for] return defaults, so every shot traces from the world origin.
## Nothing else reports it: the weapon fires and the counters move, but hit registration finds nothing.
func _resolve_carrier() -> void:
	if player_ref == null:
		return

	var player := player_ref.resolve(self)

	if player.ok:
		_player = player.value
		return

	# Loud, because a carrier that cannot be found is a carrier that shoots the map.
	GSLog.warn(CHANNEL, "the rig could not find the player carrying it", {
		"why": player.error.message,
		"consequence": "shots resolve from the world origin",
	})


func _resolve_presentation() -> void:
	if role == Role.SERVER:
		return

	if role == Role.LOCAL and view_model_ref != null:
		var view := view_model_ref.resolve(self)
		if view.ok and view.value is ZeeViewModel:
			_view = view.value
			_view.ads_rules = ads_rules
			# Cvars bound before the view model existed keep their object.
			if _standalone_feel != null:
				_view.feel_rules = _standalone_feel

	if world_model_ref != null:
		var world := world_model_ref.resolve(self)
		if world.ok and world.value is ZeeWorldModel:
			_world = world.value

	# Only a first-person rig draws its own shots. Without a view model there is no muzzle
	# this rig owns, and the world model draws them from the hand instead.
	if effects and _view != null:
		_fx = ZeeShotFx.new()
		_fx.name = "ShotFx"
		_fx.catalogue = catalogue
		add_child(_fx)
		_fx.exclude_carrier(_player)
		_view.wall_mask = _fx.collision_mask | wall_extra_mask


func _connect_arsenal() -> void:
	arsenal.reload_started.connect(_on_reload_started)
	arsenal.reload_finished.connect(_on_reload_finished)
	arsenal.switched.connect(_on_switched)
	arsenal.dry_used.connect(_on_dry_used)
	arsenal.fire_mode_changed.connect(_on_fire_mode_changed)


## Gives the carrier a weapon, by id.
func give(id: StringName, full: bool = true) -> GSResult:
	if not _ready_for_use:
		return GSResult.fail(GSError.CODE_STATE, "setup() has not been called.")

	return arsenal.give(id, full)


## Gives the carrier everything in the pack. For a test range and a sandbox mode.
func give_everything() -> int:
	var given := 0

	for id in ZeeWeaponIds.all():
		if arsenal.give(id).ok:
			given += 1

	return given


func current_def() -> GSWeaponDef:
	return arsenal.current_def() if arsenal != null else null


func current_art() -> ZeeWeaponArt:
	return _art_for(current_def())


static func _art_for(def: GSWeaponDef) -> ZeeWeaponArt:
	return ZeeWeaponArtTable.table().get(def.id, null) if def != null else null


## One tick of one command: the arsenal, then the bash, then the picture.
## [param ctx] is optional; left null, one is built from the player through [GSWeaponPlayerBridge].
## The order is load-bearing: presentation first shows the previous tick, and a bash first can fire through a weapon being holstered.
func simulate_tick(
	command: GSWeaponCommand,
	tick: int,
	ctx: GSWeaponContext = null
) -> GSWeaponOutcome:
	if not _ready_for_use:
		return GSWeaponOutcome.nothing("setup() has not been called.")
	if _turn == null:
		return GSWeaponOutcome.nothing("gs-sim is not loaded.")
	var out: GSWeaponOutcome = _turn.call(&"tick", self, command, tick, ctx, GSWeaponBehaviour.idle_gate != 0, true, false)  # perf-lint: allow dynamic_call one native call runs the whole step
	return out if out != null else GSWeaponOutcome.nothing("The tick did not run.")


## The sprint carry's rotation in degrees for art that sets none.
func _sprint_rotation(art: ZeeWeaponArt) -> Vector3:
	return ZeeWeaponArtTable.sprint_view(art.pose)[1]


## The accuracy class's aim spread, hip spread and aim recoil for [param b], for the values it leaves at -1.
func _class_preset(b: GSWeaponBallistics, def: GSWeaponDef) -> Vector3:
	var klass := GSWeaponAccuracyClass.resolve(b.accuracy_class, def.tags, def.id)
	return Vector3(GSWeaponAccuracyClass.preset(klass, "spread_aim"), GSWeaponAccuracyClass.preset(klass, "spread_hip"),
		GSWeaponAccuracyClass.preset(klass, "recoil_aim"))


## Tells the view model whether its carrier sprints, on a tick that builds no context.
func _show_sprint(tick: int) -> void:
	if _view != null and _player != null:
		_view.set_sprinting(GSWeaponPlayerBridge.posture_for(_player, tick).sprinting)


## Sideways speed last given to [method drive_view]; the wall shot tilts with it, as the drawn gun does. A server sets it from `context.extra[&"strafe"]` instead.
var _drive_strafe: float = 0.0


## The rotation (view space) a wall puts on the held gun's barrel for an eye at [param origin] looking along [param direction].
func wall_barrel(origin: Vector3, direction: Vector3, art: ZeeWeaponArt, speed: float, aim: float, strafe: float = 0.0) -> Basis:
	if _turn == null or art == null:
		return Basis.IDENTITY
	return _turn.call(&"wall_barrel", self, origin, direction, art, speed, aim, strafe, true)  # perf-lint: allow dynamic_call one native call runs the whole step


## Whether [method simulate_tick] with this command and no context takes the idle path, so a host can hand the
## posture in as a row ([method simulate_idle_row]) instead of building one; gs-sim's GSSimRigIdle.run takes a whole server's rigs that way.
func would_idle(command: GSWeaponCommand) -> bool:
	return _ready_for_use and arsenal != null and arsenal.is_idle_for(command, _previous_command)


## [method simulate_tick]'s idle tick after [method would_idle] held, the arsenal's idle posture handed in as [param row]
## (gs-weapon's 9-float posture row) and its idle_still answer as [param still]: a native weapon takes it in one call
## (gs-weapon API 44, [code]idle_tick_row[/code]). Same result as the plain idle tick.
func simulate_idle_row(command: GSWeaponCommand, tick: int, row: PackedFloat64Array, still: bool) -> GSWeaponOutcome:
	if _turn == null:
		return GSWeaponOutcome.nothing("gs-sim is not loaded.")
	return _turn.call(&"idle_tick", self, command, tick, row, still, false)  # perf-lint: allow dynamic_call one native call runs the whole step


## The aim facts [method _tag_aimed_shots] put on a shot, for a stat rule: `ads_progress` (-1 when untagged) and `quickscope`.
static func aim_facts(shot: GSShot) -> Dictionary:
	if shot == null:
		return {"ads_progress": -1.0, "quickscope": false}
	return {"ads_progress": float(shot.get_meta(&"ads_progress", -1.0)), "quickscope": bool(shot.get_meta(&"quickscope", false))}


## The walk-speed multiplier of the last simulated command: [member ZeeAdsRules] move speed while it
## held the aim button, else 1. A game multiplies its motor's speed by it on the server and in prediction.
func ads_move_scale() -> float:
	return _ads_move


## How far into the aim-in the last simulated command was (0 at the hip, 1 fully aimed), by ticks.
func ads_progress() -> float:
	return _ads_progress


## Marks the start of a reconciliation replay.
## Everything still simulates; the drawing stops, or the view model would rebuild its meshes and the recoil spring re-punch on every correction.
func begin_replay() -> void:
	_replaying = true
	arsenal.begin_replay()


func end_replay() -> void:
	_replaying = false
	arsenal.end_replay()


func is_replaying() -> bool:
	return _replaying


## Everything the player sees, from state the simulation has already settled.
## Skipped during a replay: the simulation re-runs after a correction, a model rebuild, punch and sound must not.
func _update_presentation(tick: int) -> void:
	if _replaying or role == Role.SERVER:
		return

	var def := arsenal.current_def()
	var id := def.id if def != null else &""

	if id != _shown:
		_shown = id
		var art: ZeeWeaponArt = ZeeWeaponArtTable.table().get(id, null)
		# A profile's `extra: art:` overrides the table's art, as a figure's held gun does.
		if art != null and def != null and def.params.get("art") is Dictionary:
			art = art.with_overrides(def.params["art"])

		if def != null and ads_rules != null:
			ads_rules.set_def_row(def.id, def.params.get("ads"))

		if _view != null:
			_view.equip(art)
			_view.set_kick_params(def.params if def != null else {})

		if _world != null:
			_world.equip(art)

		_shown_fit = ""
		_shown_fit_known = false
		equipped.emit(id)
		if _fx != null and _fx_origin_known and id != &"":
			_fx.play_equip(_listen_at(), def != null and ZeeWeaponIds.TAG_THROWN in def.tags, id)

	_show_fitting()
	_fx_origin_known = true
	_per_round_sound()

	if _view != null:
		_view.on_deploy(_deploy_fraction(tick))
		_view.on_reload(_reload_fraction(tick))
		charge_shown = _charge_fraction(tick, def)
		_view.on_charge(charge_shown)

	if _world != null:
		_world.on_switching(arsenal.is_switching())
		_world.on_reloading(arsenal.is_reloading())


## Tells both models what is fitted to the weapon in hand, when that changes.
func _show_fitting() -> void:
	if _world != null:
		_world.attachments = arsenal.attachments
	# The slot's fitting is replaced, never edited, when it changes: the same slot and object means nothing to show.
	var slot := arsenal.current_slot()
	var held := arsenal.fitting_ref(slot)
	if _shown_fit_known and slot == _shown_fit_slot and held == _shown_fit_ref:
		return
	_shown_fit_known = true
	_shown_fit_slot = slot
	_shown_fit_ref = held
	var fitting := arsenal.fitting_at(slot)
	var key := fitting.key()
	if key == _shown_fit:
		return
	_shown_fit = key
	if _view != null:
		_view.set_fitting(fitting)
	if _world != null:
		_world.set_fitting(fitting)


## Drives the view model's sway and bob from the carrier's motion.
## Called on a render frame, not a tick, so sway is not quantised to the tick rate.
## [param strafe] is sideways speed in m/s, positive right; left out, the view model measures it.
func drive_view(look: Vector2, speed: float, on_floor: bool, crouched: bool, strafe: float = NAN) -> void:
	if not is_nan(strafe):
		_drive_strafe = strafe
	if _view != null:
		_view.drive(look, speed, on_floor, crouched, strafe)


## The amounts for the view model's motion, and the `mp_vm_*` cvars: `feel_rules().bind_cvars(
## add_cvar, flags)` on a server, `follow_cvars(link)` on a client. A fresh set when there is no
## view model (a server rig), so a module can bind before anything is built.
func feel_rules() -> ZeeViewFeel:
	if _view != null:
		return _view.feel_rules
	if _standalone_feel == null:
		_standalone_feel = ZeeViewFeel.new()
	return _standalone_feel


## A landing, for the view model's dip.
func on_landed(impact: float) -> void:
	if _view != null:
		_view.on_landed(impact)


## Everything back to rest: a respawn, a teleport, a correction that moved the carrier.
func on_reset() -> void:
	if _fx != null:
		_fx.stop_flashes()
	if _view != null:
		_view.on_reset()


## Hangs the world model off the carrier's character, if they have one.
## Duck-typed; false is not an error (a server has no model).
func attach_world_model(character: Object = null) -> bool:
	if _world == null:
		return false

	var target := character if character != null else _player
	return _world.attach_to(target)


func view_model() -> ZeeViewModel:
	return _view


## The shot effects, or null on a server, without a view model, or with [member effects]
## off. For a game that wants to set the bus or turn the sound down.
func shot_fx() -> ZeeShotFx:
	return _fx


## How far recoil should turn the camera this frame, in degrees: x pitch up, y yaw.
## Presentation, added after the controller writes the camera and never to the command's angles; see [method ZeeViewModel.view_punch].
func view_punch() -> Vector2:
	return _view.view_punch() if _view != null else Vector2.ZERO


func world_model() -> ZeeWorldModel:
	return _world


## Where the muzzle is, for an effect. Never for a shot — see
## [method ZeeViewModel.muzzle_transform].
func muzzle_transform() -> Transform3D:
	if _view != null:
		return _view.muzzle_transform()

	if _world != null:
		return _world.muzzle_transform()

	return Transform3D.IDENTITY


# Counted here, not read off the arsenal: it keeps reload progress private, and exposing a fraction would tie
# the simulation's interface to one animation. The rig listens to the signals and counts ticks itself.

func _deploy_fraction(tick: int) -> float:
	if _switch_started < 0 or _switch_ticks <= 0:
		return 1.0

	var through := clampf(
		float(tick - _switch_started) / float(_switch_ticks), 0.0, 1.0
	)

	# A holster runs the animation down and a deploy runs it back up. One number for
	# both is why this is a fraction rather than a flag.
	return through if _switch_deploying else 1.0 - through


## The motion-only context an idle tick hands the arsenal (see [member GSWeaponArsenal.idle_posture]).
func _posture_now() -> GSWeaponContext:
	var ctx := GSWeaponPlayerBridge.posture_for(_player, _last_tick)
	ctx.authority = authority
	return ctx


func _context_for(tick: int) -> GSWeaponContext:
	if _player != null:
		var ctx := GSWeaponPlayerBridge.context_for(_player, tick)
		ctx.authority = authority
		return ctx

	var made := GSWeaponContext.new()
	made.tick = tick
	made.authority = authority
	return made


func _record_use(outcome: GSWeaponOutcome) -> void:
	fire_seq += 1
	fire_kind = ZeeWeaponNet.kind_number(outcome.kind)

	if not _replaying:
		used.emit(outcome)

		if _view != null:
			var shot_def := arsenal.current_def()
			if shot_def != null and shot_def.use_interval_ticks > 0:
				_view.fire_interval = float(arsenal.ticks_for(shot_def, shot_def.use_interval_ticks)) / float(tick_rate)
			_view.on_used(outcome)

		if _fx != null:
			var def := arsenal.current_def()
			var weapon_id: StringName = def.id if def != null else &""
			_fx.first_person_flash_scale = _view.flash_scale()
			_fx.rail_charge = charge_shown
			_view.note_fired()
			_fx.play_use(outcome, _view.muzzle_transform(), weapon_id)
			if outcome.kind == GSWeaponOutcome.KIND_SHOT and _view.has_method(&"ejects") and _view.ejects():
				_fx.play_eject(_view.eject_transform(), weapon_id, _view.eject_speed() if _view.has_method(&"eject_speed") else 1.0)

		if _world != null:
			# The world model draws the shot itself only when nothing here did.
			_world.on_fired(
				outcome.recoil, ZeeWeaponNet.kind_number(outcome.kind), effects and _fx == null
			)


## Everything that has to travel and everything a rollback has to restore.
## The arsenal's snapshot plus the rig's own: the bash cooldown and charge live here, and omitting them hands a free bash on correction.
func snapshot() -> Dictionary:
	return {
		"arsenal": arsenal.snapshot() if arsenal != null else {},
		"bash_ready": _bash_ready_tick,
		"charge_started": _charge_started,
		"fire_seq": fire_seq,
		"fire_kind": fire_kind,
		# The previous command's buttons are simulation state: the bash, reload and semi-automatic weapons are edge-triggered against them,
		# so a snapshot without them refuses the next press once. The arsenal is handed the previous command; the rig keeps one, so it saves it.
		"prev_buttons": _previous_command.buttons if _previous_command != null else 0,
		"prev_slot": _previous_command.slot if _previous_command != null else 0,
		"aim_ticks": _aim_ticks,
	}


func restore(state: Dictionary) -> GSResult:
	if not _ready_for_use:
		return GSResult.fail(GSError.CODE_STATE, "setup() has not been called.")

	var res := arsenal.restore(state.get("arsenal", {}))

	if not res.ok:
		return res

	_bash_ready_tick = int(state.get("bash_ready", 0))
	_charge_started = int(state.get("charge_started", -1))
	fire_seq = int(state.get("fire_seq", fire_seq))
	fire_kind = int(state.get("fire_kind", ZeeWeaponNet.KIND_NONE))

	_aim_ticks = int(state.get("aim_ticks", 0))
	_previous_command = GSWeaponCommand.new()
	_previous_command.buttons = int(state.get("prev_buttons", 0))
	_previous_command.slot = int(state.get("prev_slot", 0))

	# The switch bookkeeping is presentation only, but it is derived from ticks that have
	# just moved backwards. Left alone it animates a switch that already finished.
	_was_switching = arsenal.is_switching()
	_switch_started = -1
	# A correction mid-reload must not end the reload motion while the arsenal is still reloading.
	var kept := _reload_started
	_reload_started = (kept if kept >= 0 else _last_tick) if arsenal.is_reloading() else -1

	return GSResult.success(null)


## Copies this rig's state onto a replicating object. See [ZeeWeaponNet].
func pull_net(target: Object) -> void:
	ZeeWeaponNet.pull(self, target)


func describe() -> Dictionary:
	return {
		"ready": _ready_for_use,
		"role": Role.keys()[role],
		"authority": authority,
		"showing": String(_shown),
		"fire_seq": fire_seq,
		"bash_ready": _bash_ready_tick,
		"arsenal": arsenal.describe() if arsenal != null else {},
		"view": _view.describe() if _view != null else {},
		"fx": _fx.describe() if _fx != null else {},
		"world": _world.describe() if _world != null else {},
	}


func describe_lines() -> PackedStringArray:
	var out := PackedStringArray()
	out.append("rig: %s%s, showing %s" % [
		Role.keys()[role],
		" (authority)" if authority else "",
		String(_shown) if _shown != &"" else "(nothing)",
	])

	if arsenal != null:
		out.append_array(arsenal.describe_lines())

	if _view != null:
		out.append_array(_view.describe_lines())

	return out
