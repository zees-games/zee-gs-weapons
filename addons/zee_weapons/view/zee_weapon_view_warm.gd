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
static func wanted(gate: Object) -> bool:
	return gate != null and not GSPlatform.is_headless() and not bool(gate.call(&"is_open"))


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
	elif look == live:
		warm._follow_equips(live)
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
func begin(gate: Object, camera: Camera3D, live: ZeeViewModel, arts: Array[ZeeWeaponArt], threaded: bool = true, slice_msec: int = SLICE_MSEC,
		later: Array[ZeeWeaponArt] = []) -> bool:
	if not wanted(gate) or camera == null or live == null or (arts.is_empty() and later.is_empty()):
		return false
	if not is_inside_tree():
		camera.add_child(self)
	_camera = camera
	_arts = arts
	_later = later
	_attach(gate)
	_slice_msec = maxi(1, slice_msec)
	_spare = ZeeViewModel.new()
	_spare.name = "WeaponViewWarm"
	_spare.feel_rules = live.feel_rules
	_spare.ads_rules = live.ads_rules
	_spare.feel = live.feel
	_spare.view_layer = live.view_layer
	_spare.finish_materials = live.finish_materials
	_spare.finish_metal = live.finish_metal
	_spare.finish_metal_roughness = live.finish_metal_roughness
	_spare.finish_polymer_roughness = live.finish_polymer_roughness
	_spare.finish_wood_roughness = live.finish_wood_roughness
	_spare.finish_lift = live.finish_lift
	_spare.finish_grain = live.finish_grain
	_spare.finish_grain_scale = live.finish_grain_scale
	_spare.finish_detail = live.finish_detail
	_spare.finish_detail_scale = live.finish_detail_scale
	_spare.visible = false
	camera.add_child(_spare)
	_threaded = threaded
	if threaded:
		_request_models(_arts)
	_began_msec = Time.get_ticks_msec()
	if _arts.is_empty():
		_to_play()
	else:
		_holding = true
		gate.call(&"hold", HOLD, "Preparing weapons")
		_report()
	get_tree().process_frame.connect(_tick)
	return true


## Skips a later build once [param live] has equipped that model itself.
func _follow_equips(live: ZeeViewModel) -> void:
	if _later.is_empty() and _holding:
		return
	_live = live
	var _c := live.model_ready.connect(_on_live_equipped)


func _on_live_equipped(id: StringName, _weapon: Node3D) -> void:
	var art := ZeeWeaponArtTable.get_art(id)
	if art != null and art.model_path != "":
		_equipped[art.model_path] = true


## The held weapons are built: lets the gate go and turns to [member _later], built in play.
func _to_play() -> void:
	if _holding:
		_let_gate_go()
		GSLog.info("zee_view_warm", "held weapon views built; the rest follow in play", {"weapons": built, "later": _later.size(),
			"msec": _held_msec, "build_msec": build_msec, "worst_msec": _worst_msec, "worst": _worst_id})
	# The later files are asked for only now, so they never take the loader's threads from the map's own loads.
	if _threaded and not ZeeModelCache.late_pending():
		_request_models(_later)
	_arts = _later
	_later = []
	_next = 0
	_wait_frames = play_delay_frames


## Releases the gate's `weapons` reason and finishes the busy bar's stage, once.
func _let_gate_go() -> void:
	if not _holding:
		return
	_holding = false
	held_built = built
	_held_msec = Time.get_ticks_msec() - _began_msec
	if _progress != null:
		_progress.call(&"finish", PROGRESS_STAGE)
	if _gate != null and is_instance_valid(_gate):
		_gate.call(&"release", HOLD)


## Asks the loader's threads for every model and magazine not cached yet. A path the loader
## refuses is left to the equip, which loads it in place.
func _request_models(arts: Array[ZeeWeaponArt]) -> void:
	for art: ZeeWeaponArt in arts:
		for path: String in _paths(art):
			var real := ZeeModelCache.resolve(path)
			if _pending.has(real) or ResourceLoader.has_cached(real) or not ResourceLoader.exists(real):
				continue
			if ResourceLoader.load_threaded_request(real, "", true) == OK:
				_pending[real] = true


static func _paths(art: ZeeWeaponArt) -> Array[String]:
	var out: Array[String] = []
	if art.model_path != "":
		out.append(art.model_path)
	if art.magazine_path != "":
		out.append(art.magazine_path)
	return out


## True once every file [param art] needs is off the loader's threads (loaded or failed).
func _ready_to_build(art: ZeeWeaponArt) -> bool:
	if _pending.is_empty():
		return true
	for path: String in _paths(art):
		var real := ZeeModelCache.resolve(path)
		if not _pending.has(real):
			continue
		var status := ResourceLoader.load_threaded_get_status(real)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return false
		_take(real, status)
	return true


func _take(real: String, status: int) -> void:
	_pending.erase(real)
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		_held.append(ResourceLoader.load_threaded_get(real))
	else:
		# The equip loads it in place and logs whatever is wrong with it.
		GSLog.warn("zee_view_warm", "thread load failed; loading in place", {"path": real, "status": status})


func _tick() -> void:
	frames += 1
	if not is_instance_valid(_spare) or _gate == null or not is_instance_valid(_gate):
		_end()
		return
	if not _holding:
		_play_tick()
		return
	var until := Time.get_ticks_usec() + int(_gate.call(&"slice_msec", _slice_msec)) * 1000
	var first := _next
	while Time.get_ticks_usec() < until:
		if not _jobs.is_empty():
			_step_job(until)
			continue
		if not _redo.is_empty():
			_timed_build(_redo.pop_back())
			continue
		if _next >= _arts.size():
			break
		var art: ZeeWeaponArt = _arts[_next]
		if not _ready_to_build(art):
			waits += 1
			break
		_timed_build(art)
		_next += 1
		built += 1
	if _next >= _arts.size() and _jobs.is_empty() and _redo.is_empty():
		_to_play()
		if _arts.is_empty():
			_end()
	elif _next != first:
		_report()


## One step in play while the gate is open: a sight-measure step in [member play_slice_msec], or one weapon built and
## drawn by its own GSRenderWarmup, then [member play_gap_frames] frames off. A closed gate (a new map) pauses it.
func _play_tick() -> void:
	if not bool(_gate.call(&"is_open")) or ZeeModelCache.late_pending():
		_wait_frames = play_delay_frames
		return
	if _wait_frames > 0:
		_wait_frames -= 1
		return
	if _play_warm != null and is_instance_valid(_play_warm) and _play_warm.is_running():
		return
	if not _jobs.is_empty():
		_step_job(Time.get_ticks_usec() + int(play_slice_msec * 1000.0))
		return
	var art: ZeeWeaponArt = null
	if not _redo.is_empty():
		art = _redo.pop_back()
	else:
		while _next < _arts.size() and _equipped.has(_arts[_next].model_path):
			_next += 1
			promoted += 1
		if _next >= _arts.size():
			_end()
			return
		art = _arts[_next]
		if not _ready_to_build(art):
			waits += 1
			return
		_next += 1
		if not play_build:
			later_cached += ZeeModelCache.warm(_paths(art))
			return
		built += 1
		later_built += 1
	_timed_build(art)
	_wait_frames = play_gap_frames


func _timed_build(art: ZeeWeaponArt) -> void:
	var t0 := Time.get_ticks_msec()
	_build(art)
	var took := Time.get_ticks_msec() - t0
	build_msec += took
	if took > _worst_msec:
		_worst_msec = took
		_worst_id = art.id


## Steps the first measure job until [param until_usec]; a finished one is stored and its arts are built again.
func _step_job(until_usec: int) -> void:
	var entry: Array = _jobs.front()
	var job: RefCounted = entry[1]
	var t0 := Time.get_ticks_usec()
	var done: bool = job.call(&"step", maxi(1, until_usec - t0))
	_worst_step_usec = maxi(_worst_step_usec, Time.get_ticks_usec() - t0)
	if not done:
		return
	_jobs.pop_front()
	SightFit.store(entry[0], job)
	measured += 1
	for art: ZeeWeaponArt in entry[2]:
		_redo.append(art)


## Tells GSLoadProgress how many weapons are built (nothing without it).
func _report() -> void:
	if _progress != null:
		_progress.call(&"report", PROGRESS_STAGE, _next, _arts.size())


func _attach(gate: Object) -> void:
	_gate = gate
	_gate_warms = gate != null and gate.has_method(&"warm_up")
	_progress = load(PROGRESS_SCRIPT) as Script if ResourceLoader.exists(PROGRESS_SCRIPT) else null


## Builds [param art] on the spare and, where the gate draws extra items under its cover, hands it
## what the built view draws, so those shaders compile there rather than on the first draw in play.
func _build(art: ZeeWeaponArt) -> void:
	SightFit.defer_measure = SightFit.job_ready()
	if not _holding and _camera != null and is_instance_valid(_camera):
		_draw_in_play(_spare.prewarm_items(art))
	elif not _gate_warms:
		_spare.prewarm(art)
	else:
		var items: Array = _spare.prewarm_items(art)
		if not items.is_empty():
			handed += items.size()
			_gate.call(&"warm_up", items)
	SightFit.defer_measure = false
	for pair: Array in SightFit.take_deferred():
		_queue_job(pair[0], pair[1], art)


## Draws [param items] once in front of the camera in play, [member play_slice_msec] a frame, so a built view's
## shaders compile now rather than on its first equip.
func _draw_in_play(items: Array) -> void:
	if items.is_empty():
		return
	handed += items.size()
	var warm := GSRenderWarmup.new()
	warm.name = "WeaponViewPlayWarm"
	warm.follow_camera = true
	warm.budget_msec = play_slice_msec
	warm.dear_decay = 1.0
	warm.add_items(items)
	_camera.add_child(warm)
	warm.start()
	_play_warm = warm


## Queues [param job] for [param key], or adds [param art] to the job already measuring that key.
func _queue_job(key: Array, job: RefCounted, art: ZeeWeaponArt) -> void:
	for entry: Array in _jobs:
		if entry[0] == key:
			(entry[2] as Array).append(art)
			return
	_jobs.append([key, job, [art]])


func _end() -> void:
	# A request left on the loader keeps its scene there; take each one so none is left behind.
	for real: String in _pending.keys():
		var _r := ResourceLoader.load_threaded_get(real)
	_pending.clear()
	_held.clear()
	_jobs.clear()
	_redo.clear()
	if get_tree().process_frame.is_connected(_tick):
		get_tree().process_frame.disconnect(_tick)
	if is_instance_valid(_spare):
		_spare.queue_free()
	_spare = null
	if _live != null and is_instance_valid(_live) and _live.model_ready.is_connected(_on_live_equipped):
		_live.model_ready.disconnect(_on_live_equipped)
	_live = null
	_let_gate_go()
	GSLog.info("zee_view_warm", "weapon views built", {"weapons": built, "frames": frames, "waits": waits, "handed": handed, "msec": Time.get_ticks_msec() - _began_msec,
		"build_msec": build_msec, "worst_msec": _worst_msec, "worst": _worst_id,
		"measured": measured, "worst_step_usec": _worst_step_usec,
		"held": held_built, "held_msec": _held_msec, "later": later_built, "cached": later_cached, "promoted": promoted})
	queue_free()
