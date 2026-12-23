extends "zee_shot_fx_audio.gd"

## The live effects, wall marks and spent cases of [ZeeShotFx], and the gs-sim classes that age and draw them when the
## library is installed: `GSSimShotEffects` and `GSSimShells`, row for row with the lists here. Without them, with
## [member native_effects] off, or for a subclass that overrides a drawing step, the script steps the lists.

const ShotFxPool := preload("zee_shot_fx_pool.gd")

const HOOKS_PATH := "res://addons/gs_core/core/gs_native_hooks.gd"

## How long a mark on the world shows, in seconds.
const MARK_LIFE := 8.0

## `GSSimShotEffects`'s number for each kind; an older library hands a number it does not know back to the script.
const NATIVE_KINDS: Dictionary[StringName, int] = {
	&"tracer": 8, &"beam": 1, &"petal": 1, &"flashlight": 2, &"flash": 9, &"spark": 4, &"puff": 5, &"hit": 6, &"mist": 7,
}

## Whether gs-sim steps the lists. A shooter follows a change once a list is empty.
static var native_effects: bool = true

## Keep finished effect nodes hidden for the next shot (zee_shot_fx_pool.gd), at most
## [member pool_max_idle] per pool (0 = unlimited; MAX_LIVE and MAX_MARKS bound it anyway).
@export var pool_effects: bool = true
@export_range(0, 512) var pool_max_idle: int = 0

## What each effect still alive is: {node, age, life, kind, ...}. The age stands still while gs-sim steps it.
var _live: Array[Dictionary] = []

## The marks on the world still showing: {node, age}. See [constant ZeeShotFx.MAX_MARKS].
var _marks: Array[Dictionary] = []

## Spent cases in the air: {node, pos, vel, spin, basis, age, delay}. Finished nodes wait,
## hidden, in [member _shell_pool] and are never freed until the carrier is.
var _shells: Array[Dictionary] = []
var _shell_pool: Array[MeshInstance3D] = []
var _pool := ShotFxPool.new(self)  # finished effect meshes and flash lights, see pool_effects

## The gs-sim halves, or null while the script steps that list.
var _native_fx: RefCounted
var _native_shells: RefCounted


## Whether a subclass draws for itself, so gs-sim must not. [ZeeShotFx] answers.
func _draws_itself() -> bool:
	return true


## Picks who steps the effects and marks. Called before a row is added; only empty lists change hands.
func _pick_native_fx() -> void:
	if not (_live.is_empty() and _marks.is_empty()):
		return
	var want := native_effects and ClassDB.class_exists(&"GSSimShotEffects") and not _draws_itself()
	if want != (_native_fx != null):
		_native_fx = ClassDB.instantiate(&"GSSimShotEffects") if want else null


func _push_native_fx(node: Node3D, fx: Dictionary) -> void:
	if _native_fx == null:
		return
	var kind: int = NATIVE_KINDS.get(fx["kind"], -1)
	var a := Vector3.ZERO
	var b := Vector3.ZERO
	var p: float = fx.get("energy", 0.0)
	var q := 0.0
	match kind:
		8:
			a = fx["from"]
			b = fx["to"]
			p = fx["length"]
			q = fx["width"]
		7:
			a = fx["origin"]
			b = fx["drift"]
	var held: Variant = fx.get("light")
	var light: OmniLight3D = held as OmniLight3D if is_instance_valid(held) else null
	_native_fx.call(&"push", node, kind, float(fx["life"]), float(fx.get("size", 0.0)), a, b, p, q, light)  # perf-lint: allow dynamic_call GSSimShotEffects is made through ClassDB (optional library)


## Tells the native half that the script dropped the oldest effect ([code]pop_front[/code]) or mark ([code]pop_mark[/code]).
func _tell_native_fx(what: StringName) -> void:
	if _native_fx != null:
		_native_fx.call(what)  # perf-lint: allow dynamic_call GSSimShotEffects is made through ClassDB (optional library)


## Adds a thrown case, newest last: the dictionary [member _shells] describes.
func _add_shell(shell: Dictionary) -> void:
	if _shells.is_empty():
		var want := native_effects and ClassDB.class_exists(&"GSSimShells") and not _draws_itself()
		if want != (_native_shells != null):
			_native_shells = ClassDB.instantiate(&"GSSimShells") if want else null
	_shells.append(shell)
	if _native_shells != null:
		var node: MeshInstance3D = shell["node"]
		_native_shells.call(&"push", node, shell["pos"], shell["vel"], 9.8, shell["spin"], shell["basis"], shell["delay"], 1.0, node.scale)  # perf-lint: allow dynamic_call GSSimShells is made through ClassDB (optional library)


## Takes the oldest case's node for the next one.
func _pop_oldest_shell() -> MeshInstance3D:
	if _native_shells != null:
		_native_shells.call(&"pop_front")  # perf-lint: allow dynamic_call GSSimShells is made through ClassDB (optional library)
	var oldest: Dictionary = _shells.pop_front()
	var held: Variant = oldest["node"]
	return held as MeshInstance3D if is_instance_valid(held) else null


## Flies the cases in gs-sim; one past [param life] seconds is hidden and kept for the next.
func _fly_shells_native(delta: float, life: float) -> void:
	var ended: PackedInt32Array = _native_shells.call(&"advance", delta, life, 0.0, 1.0)  # perf-lint: allow dynamic_call GSSimShells is made through ClassDB (optional library)
	for gone: int in ended.size():
		var at := ended[gone] - gone
		var held: Variant = _shells[at]["node"]
		_shells.remove_at(at)
		if is_instance_valid(held):
			var node := held as MeshInstance3D
			node.visible = false
			_shell_pool.append(node)


## The other half of [method _pick_native_fx] for a mark.
func _tell_native_mark(node: Node3D) -> void:
	if _native_fx != null:
		_native_fx.call(&"push_mark", node)  # perf-lint: allow dynamic_call GSSimShotEffects is made through ClassDB (optional library)


## Ages the marks, fades them and retires the ones past [constant MARK_LIFE]. A mark holds, then fades over its last
## quarter: one that fades from the start is gone before anybody looks at the wall.
func _advance_marks(delta: float) -> void:
	if _native_fx != null:
		var done: int = _native_fx.call(&"advance_marks", delta, MARK_LIFE)  # perf-lint: allow dynamic_call GSSimShotEffects is made through ClassDB (optional library)
		for i: int in done:
			_pool.retire_fx(_marks.pop_front(), pool_effects, pool_max_idle)
		return
	var kept := 0
	for mark: Dictionary in _marks:
		var held: Variant = mark["node"]
		if not is_instance_valid(held):
			continue
		var node := held as Node3D
		mark["age"] = float(mark["age"]) + delta
		var through := float(mark["age"]) / MARK_LIFE
		if through >= 1.0:
			_pool.retire(node, pool_effects, pool_max_idle)
			continue
		node.transparency = clampf((through - 0.75) / 0.25, 0.0, 1.0)
		_marks[kept] = mark
		kept += 1
	_marks.resize(kept)


## Ages and draws the effects in gs-sim and retires the ended ones. Returns its answer, for the rows left to the
## script: (index in [member _live], share of its life gone) pairs from [code]1 + out[0][/code] on.
func _draw_live_native(delta: float) -> PackedFloat64Array:
	var camera := get_viewport().get_camera_3d() if get_viewport() != null else null
	var eye := camera.global_position if camera != null else Vector3.ZERO
	var out: PackedFloat64Array = _native_fx.call(&"advance", delta, camera != null, eye)  # perf-lint: allow dynamic_call GSSimShotEffects is made through ClassDB (optional library)
	for gone: int in int(out[0]):
		var at := int(out[1 + gone]) - gone
		var fx: Dictionary = _live[at]
		_live.remove_at(at)
		_pool.retire_fx(fx, pool_effects, pool_max_idle)
	return out
