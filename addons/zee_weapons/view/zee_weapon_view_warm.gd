class_name ZeeWeaponViewWarm
extends Node
## Builds each weapon's first-person view once on a hidden spare view model under the loading cover, a few ms a frame,
## and hands its materials and meshes to the gate's `warm_up` so the Compatibility renderer compiles them under the cover.
## Holds the gate's `weapons` reason until done and reports "N of M" weapons to GSLoadProgress where the core has it. A game calls `ZeeWeaponViewWarm.start_for(gate, camera, ids)`.

const SightFit := preload("zee_sight_fit.gd")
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
## the cover is down. False when there is nothing to do; the node is then still the caller's to free.
func begin(gate: Object, camera: Camera3D, live: ZeeViewModel, arts: Array[ZeeWeaponArt], threaded: bool = true, slice_msec: int = SLICE_MSEC) -> bool:
	if not wanted(gate) or camera == null or live == null or arts.is_empty():
		return false
	if not is_inside_tree():
		camera.add_child(self)
	_arts = arts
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
	_spare.visible = false
	camera.add_child(_spare)
	gate.call(&"hold", HOLD, "Preparing weapons")
	if threaded:
		_request_models()
	_began_msec = Time.get_ticks_msec()
	_report()
	get_tree().process_frame.connect(_tick)
	return true


## Asks the loader's threads for every model and magazine not cached yet. A path the loader
## refuses is left to the equip, which loads it in place.
func _request_models() -> void:
	for art: ZeeWeaponArt in _arts:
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
		_end()
	elif _next != first:
		_report()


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
	if not _gate_warms:
		_spare.prewarm(art)
	else:
		var items: Array = _spare.prewarm_items(art)
		if not items.is_empty():
			handed += items.size()
			_gate.call(&"warm_up", items)
	SightFit.defer_measure = false
	for pair: Array in SightFit.take_deferred():
		_queue_job(pair[0], pair[1], art)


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
	if _progress != null:
		_progress.call(&"finish", PROGRESS_STAGE)
	if _gate != null and is_instance_valid(_gate):
		_gate.call(&"release", HOLD)
	GSLog.info("zee_view_warm", "weapon views built", {"weapons": built, "frames": frames, "waits": waits, "handed": handed, "msec": Time.get_ticks_msec() - _began_msec,
		"build_msec": build_msec, "worst_msec": _worst_msec, "worst": _worst_id,
		"measured": measured, "worst_step_usec": _worst_step_usec})
	queue_free()
