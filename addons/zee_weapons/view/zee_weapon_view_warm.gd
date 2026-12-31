class_name ZeeWeaponViewWarm
extends Node
## Builds each weapon's first-person view once on a hidden spare view model under the loading cover, a few ms a frame,
## and hands its materials and meshes to the gate's `warm_up` so the Compatibility renderer compiles them under the cover.
## Holds the gate's `weapons` reason until done and reports "N of M" weapons to GSLoadProgress where the core has it. A game calls `ZeeWeaponViewWarm.start_for(gate, camera, ids)`.
## With [method start_split] only the weapons a player holds hold the gate; after it opens the rest have their files read on
## the loader's threads into ZeeModelCache and are built at first equip ([member play_build] true: built in play instead,
## one every few frames, each drawn once by a small [GSRenderWarmup]; a weapon the player equips first is skipped).
## `--cl_weapon_views_deferred=0` or [member deferred] false: everything before the gate, as before.

const SightFit := preload("zee_sight_fit.gd")
const DEFER_ARG := "--cl_weapon_views_deferred="
## The console var a game binds to [member deferred].
const DEFER_CVAR := &"cl_weapon_views_deferred"
## True: [method start_split] holds the gate for the held weapons only. Read from the command line once.
static var deferred: bool = _deferred_from_cmdline()
## Per-frame budget in play for a sight-measure step and each built view's GSRenderWarmup.
static var play_slice_msec: float = 2.0
## Frames left between two builds in play, so their cost is never stacked into one frame.
static var play_gap_frames: int = 2
## Frames after the gate opens before the first build in play (the gate's own warm-up goes first).
static var play_delay_frames: int = 60
## True: the views left after the gate are built in play, each one a single 300-740 ms frame (staging02, 2026-12-01: 27 of them
## in the first 15 s). False (default): play only reads their files on the loader's threads into ZeeModelCache, and the
## first equip builds the view, so only weapons actually used cost a frame, and none of them a file read.
static var play_build: bool = false
const SLICE_MSEC := 8
const HOLD := &"weapons"
## GameSpice Core's [code]GSLoadProgress[/code] (API 57), loaded by path so this pack still runs on an older core.
const PROGRESS_SCRIPT := "res://addons/gs_core/loading/gs_load_progress.gd"
## Its stage for this warm (GSLoadProgress.WEAPONS: "Preparing weapons").
const PROGRESS_STAGE := &"weapons"

## GameSpice Sim's `GSSimZeeWarm`: the start of a warm.
static var _native_warm: RefCounted = GSNativeHooks.make(&"GSSimZeeWarm", "weapon views are not warmed")

var _spare: ZeeViewModel = null
var _arts: Array[ZeeWeaponArt] = []
var _next: int = 0
var _gate: Object = null
var _began_msec: int = 0
var _slice_msec: int = SLICE_MSEC

## Frames the spare spent building weapons (a probe reads this).
var frames: int = 0
## Weapons built so far.
var built: int = 0
## Milliseconds spent in the builds themselves, and the slowest one, for the log line.
var build_msec: int = 0
var _worst_msec: int = 0
var _worst_id: StringName = &""
## Resolved model paths asked of the loader's threads at [method begin], so the files are read and
## parsed beside the map and world loads rather than one per frame on the main thread.
var _pending: Dictionary = {}
## Scenes taken from the loader, held so the cache keeps them until each equip has used them.
var _held: Array[Resource] = []
## Frames spent waiting on a thread load rather than building.
var waits: int = 0
## Materials and meshes handed to the gate's `warm_up`, counted across weapons.
var handed: int = 0
## True when the gate takes `warm_up(items)`: asked once at [method begin], not per weapon.
var _gate_warms: bool = false
## GSLoadProgress when the core has it, else null: the busy bar shows "N of M" weapons.
var _progress: Script = null
## Sight measures the builds left as stepped jobs (zee_sight_fit.gd [code]defer_measure[/code]): `[key, job, arts]`,
## stepped in the frame's remaining budget; once stored, each of `arts` is built again so its sight is warmed too.
var _jobs: Array = []
var _redo: Array[ZeeWeaponArt] = []
## Measure jobs stepped to their end, and the slowest single step in microseconds, for the log line.
var measured: int = 0
var _worst_step_usec: int = 0
## Weapons built after the gate opened (the rest of a [method start_split]).
var _later: Array[ZeeWeaponArt] = []
## True while the gate's `weapons` reason is held for this warm.
var _holding: bool = false
## Frames left before the next build in play.
var _wait_frames: int = 0
## The live view model whose equips skip a later build, and the model paths it has equipped.
var _live: ZeeViewModel = null
var _equipped: Dictionary = {}
## The camera the spare sits under, and the GSRenderWarmup drawing the last view built in play.
var _camera: Camera3D = null
var _play_warm: GSRenderWarmup = null
## Weapons the gate was held for, weapons built in play, and later ones skipped because the player equipped them first.
var held_built: int = 0
var later_built: int = 0
## Views left after the gate whose files were read and cached in play, not built ([member play_build] off).
var later_cached: int = 0
var promoted: int = 0
var _held_msec: int = 0
## True when [method begin] was asked to read the files on the loader's threads.
var _threaded: bool = false


static func _deferred_from_cmdline() -> bool:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with(DEFER_ARG):
			return a.substr(DEFER_ARG.length()) != "0"
	return true


## gs-core's GSLoadGate.warm_lights bits for play: omni, spot and shadowed (gs-core 62). Set by name, so an older core still runs.
const PLAY_LIGHTS := 7
## gs-weapon's API level with GSWeaponMuzzle.warm_items.
const MUZZLE_WARM_LEVEL := 73


## What play first draws, warmed under the cover: the shot's flash, [ZeeShotFx]' marks and [param extra],
## each also lit by an omni, a spot and a shadowed light (a first lamp compiled 22-28 programs in one frame).
static func warm_play(gate: Object, extra: Array = []) -> void:  # perf-lint: allow untyped_array warm_up takes mixed Material/Mesh items
	if gate == null:
		return
	gate.set(&"warm_lights", PLAY_LIGHTS)  # perf-lint: allow dynamic_call once at load, older gs-core
	var items: Array = ZeeShotFx.warm()  # perf-lint: allow untyped_array once at load
	if GSAddonApi.build_level("gs_weapon") >= MUZZLE_WARM_LEVEL:
		items.append_array((GSWeaponMuzzle as Script).call(&"warm_items"))  # perf-lint: allow dynamic_call once at load, older gs-weapon
	items.append_array(extra)
	if gate.has_method(&"warm_up"):  # perf-lint: allow has_method once at load
		gate.call(&"warm_up", items)  # perf-lint: allow dynamic_call once at load


## True where a warm is worth the frames: it draws nothing headless, and an open gate has no cover.
# native-twin: GSSimZeeWarm.wanted
static func wanted(gate: Object) -> bool:
	return _native_warm != null and bool(_native_warm.call(&"wanted", gate, GSPlatform.is_headless()))  # perf-lint: allow dynamic_call optional native class


## The whole start once a game has built its camera: warms [param ids]' views under [param camera] on a spare copying
## [param live]'s look (a fresh [ZeeViewModel] when null), threaded when the loader's threads are usable. False when it
## did not start (headless, no cover, nothing to build); nothing is then left under the camera.
static func start_for(gate: Object, camera: Camera3D, ids: Array, live: ZeeViewModel = null) -> bool:
	if not wanted(gate) or camera == null:
		return false
	var look := live if live != null and is_instance_valid(live) else ZeeViewModel.new()
	var warm := ZeeWeaponViewWarm.new()
	warm.name = "WeaponViewWarm"
	var begun := warm.begin(gate, camera, look, arts_for(ids), GSLoadBudget.loader_threads_usable())
	if not begun:
		warm.free()
	if look != live:
		look.free()
	return begun


## Like [method start_for], but only [param held_ids] (what the player holds or carries) hold the gate; the rest of
## [param all_ids] are built after it opens, a weapon every few frames, and skipped once [param live] has equipped them.
## With [member deferred] false it is [method start_for] over both lists.
static func start_split(gate: Object, camera: Camera3D, held_ids: Array, all_ids: Array, live: ZeeViewModel = null) -> bool:
	if not deferred:
		return start_for(gate, camera, held_ids + all_ids, live)
	if not wanted(gate) or camera == null:
		return false
	var lists := split(held_ids, all_ids)
	var look := live if live != null and is_instance_valid(live) else ZeeViewModel.new()
	var warm := ZeeWeaponViewWarm.new()
	warm.name = "WeaponViewWarm"
	var begun := warm.begin(gate, camera, look, lists[0], GSLoadBudget.loader_threads_usable(), SLICE_MSEC, lists[1])
	if not begun:
		warm.free()
	if look != live:
		look.free()
	return begun


## `[held, later]`: the arts of [param held_ids], then those of [param all_ids] whose model is not among them.
static func split(held_ids: Array, all_ids: Array) -> Array:
	var held := arts_for(held_ids)
	var seen := {}
	for art: ZeeWeaponArt in held:
		seen[art.model_path] = true
	var later: Array[ZeeWeaponArt] = []
	for art: ZeeWeaponArt in arts_for(all_ids):
		if not seen.has(art.model_path):
			later.append(art)
	return [held, later]


## One art for each weapon id that has a model, each distinct model once.
static func arts_for(ids: Array) -> Array[ZeeWeaponArt]:
	var out: Array[ZeeWeaponArt] = []
	var seen := {}
	for id: Variant in ids:
		var art := ZeeWeaponArtTable.get_art(StringName(str(id)))
		if art != null and art.has_model() and not seen.has(art.model_path):
			seen[art.model_path] = true
			out.append(art)
	return out


## Starts on [param camera] with a spare like [param live], building [param arts]; [param threaded] reads the models on
## the loader's threads first (`GSLoadBudget.loader_threads_usable()`). [param slice_msec] is the per-frame budget while
## the cover is down. [param later] are built after the gate opens, without holding it (see [method start_split]).
## False when there is nothing to do; the node is then still the caller's to free.
# native-twin: GSSimZeeWarm.begin
func begin(gate: Object, camera: Camera3D, live: ZeeViewModel, arts: Array[ZeeWeaponArt], threaded: bool = true, slice_msec: int = SLICE_MSEC,
		later: Array[ZeeWeaponArt] = []) -> bool:
	if not wanted(gate) or camera == null or live == null:
		return false
	return _native_warm.call(&"begin", self, gate, camera, live, arts, threaded, slice_msec, later)  # perf-lint: allow dynamic_call optional native class
