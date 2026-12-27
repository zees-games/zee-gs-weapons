extends "zee_shot_fx_audio.gd"

## The live effects, wall marks and spent cases of [ZeeShotFx], and the gs-sim classes that age, draw and end them:
## `GSSimShotEffects` and `GSSimShells`, row for row with the lists here. There is no script version: without the
## library a shot leaves no effect, mark or case, and everything else about it is unchanged.

const ShotFxPool := preload("zee_shot_fx_pool.gd")

## How long a mark on the world shows, in seconds.
const MARK_LIFE := 8.0

## `GSSimShotEffects`'s number for each kind.
const NATIVE_KINDS: Dictionary[StringName, int] = {
	&"tracer": 8, &"beam": 1, &"petal": 1, &"flashlight": 2, &"flash": 9, &"spark": 4, &"puff": 5, &"hit": 6, &"mist": 7,
}

## Keep finished effect nodes hidden for the next shot (zee_shot_fx_pool.gd), at most
## [member pool_max_idle] per pool (0 = unlimited; MAX_LIVE and MAX_MARKS bound it anyway).
@export var pool_effects: bool = true
@export_range(0, 512) var pool_max_idle: int = 0

## What each effect still alive is: {node, life, kind, ...}. gs-sim holds the age.
var _live: Array[Dictionary] = []

## The marks on the world still showing: {node}. See [constant ZeeShotFx.MAX_MARKS].
var _marks: Array[Dictionary] = []

## Spent cases in the air: {node, pos, vel, spin, basis, delay}, as they were thrown. Finished nodes wait,
## hidden, in [member _shell_pool] and are never freed until the carrier is.
var _shells: Array[Dictionary] = []
var _shell_pool: Array[MeshInstance3D] = []
var _pool := ShotFxPool.new(self)  # finished effect meshes and flash lights, see pool_effects

## The gs-sim halves, or null without the library.
var _native_fx: RefCounted
var _native_shells: RefCounted


## Makes the gs-sim half on first use. False without the library: the caller then drops its node.
func _pick_native_fx() -> bool:
	if _native_fx == null and ClassDB.class_exists(&"GSSimShotEffects"):
		_native_fx = ClassDB.instantiate(&"GSSimShotEffects")
	return _native_fx != null


func _push_native_fx(node: Node3D, fx: Dictionary) -> void:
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
	var node: MeshInstance3D = shell["node"]
	if _native_shells == null and ClassDB.class_exists(&"GSSimShells"):
		_native_shells = ClassDB.instantiate(&"GSSimShells")
	if _native_shells == null:
		_shell_pool.append(node)
		return
	_shells.append(shell)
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


## Ages the marks, fades them and retires the ones past [constant MARK_LIFE]. A mark holds, then fades over its last
## quarter: one that fades from the start is gone before anybody looks at the wall.
# native-twin: GSSimShotEffects.advance_marks
func _advance_marks(delta: float) -> void:
	var done: int = _native_fx.call(&"advance_marks", delta, MARK_LIFE)  # perf-lint: allow dynamic_call GSSimShotEffects is made through ClassDB (optional library)
	for i: int in done:
		_pool.retire_fx(_marks.pop_front(), pool_effects, pool_max_idle)


## Ages and draws the effects in gs-sim, which answers the indices in [member _live] that ended, ascending.
func _draw_live_native(delta: float) -> void:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var eye := camera.global_position if camera != null else Vector3.ZERO
	var ended: PackedInt32Array = _native_fx.call(&"advance", delta, camera != null, eye)  # perf-lint: allow dynamic_call GSSimShotEffects is made through ClassDB (optional library)
	for gone: int in ended.size():
		_pool.retire_fx(_live.pop_at(ended[gone] - gone), pool_effects, pool_max_idle)
