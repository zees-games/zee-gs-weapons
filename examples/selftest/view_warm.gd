extends RefCounted

## The suite's view-warm checks: [ZeeWeaponViewWarm] building views under the load gate, and start_split
## holding the gate for the held weapons only. Reports through the suite's `_check`, inside its section.


var suite: Node


func _init(host: Node) -> void:
	suite = host


## A load gate's hold, release and open state, recording what is released.
class HoldGate:
	extends RefCounted
	var open: bool = false
	var released: Array[StringName] = []

	func hold(_reason: StringName, _text: String = "") -> void:
		pass

	func release(reason: StringName) -> void:
		released.append(reason)

	func is_open() -> bool:
		return open


## A load gate's `warm_up`, recording what it is handed.
class WarmGate:
	extends RefCounted
	var items: Array = []
	var warm_lights: int = 0

	func warm_up(more: Array) -> void:
		items.append_array(more)


## Gives [param warm] its gate the way gs-sim's `begin` does.
func _attach(warm: ZeeWeaponViewWarm, gate: Object) -> void:
	warm._gate = gate
	warm._gate_warms = gate.has_method(&"warm_up")
	if ResourceLoader.exists(ZeeWeaponViewWarm.PROGRESS_SCRIPT):
		warm._progress = load(ZeeWeaponViewWarm.PROGRESS_SCRIPT)


## ZeeWeaponViewWarm picks each distinct model once and never starts where it would draw nothing.
func run() -> void:
	var ids: Array = []
	for art: ZeeWeaponArt in ZeeWeaponArtTable.all():
		ids.append(art.id)
	ids.append(&"no_such_weapon")
	var arts := ZeeWeaponViewWarm.arts_for(ids + ids)
	var models := {}
	var distinct := true
	for art: ZeeWeaponArt in arts:
		distinct = distinct and art.has_model() and not models.has(art.model_path)
		models[art.model_path] = true
	suite._check("the view warm builds each distinct model once (%d of %d weapons)" % [arts.size(), ids.size() - 1], distinct and not arts.is_empty())
	var warm := ZeeWeaponViewWarm.new()
	var cam := Camera3D.new()
	var live := ZeeViewModel.new()
	suite._check("and does not start headless or without a gate", not warm.begin(null, cam, live, arts) and not ZeeWeaponViewWarm.wanted(null))
	warm.free()
	suite._check("and the one-call start leaves nothing under the camera where it does not start",
		not ZeeWeaponViewWarm.start_for(null, cam, ids) and cam.get_child_count() == 0)
	var spare := ZeeViewModel.new()
	spare.show_arms = false
	suite.add_child(spare)
	var gate := WarmGate.new()
	var built := ZeeWeaponViewWarm.new()
	built._spare = spare
	_attach(built, gate)
	GSSimZeeWarm.build_view(built, arts[0])
	var materials := 0
	for item: Variant in gate.items:
		if item is Material:
			materials += 1
	suite._check("each built view hands its materials to the gate's warm_up (%d items, %d materials)" % [built.handed, materials],
		materials > 0 and built.handed == gate.items.size() and spare.equipped() == &"")
	var plain := ZeeWeaponViewWarm.new()
	plain._spare = spare
	_attach(plain, RefCounted.new())
	GSSimZeeWarm.build_view(plain, arts[0])
	suite._check("and a gate without warm_up is handed nothing", plain.handed == 0)
	built._arts = arts
	built._next = 1
	GSSimZeeWarm.report(built)
	var progress: Script = built._progress
	var reported := progress == null or (int(progress.call(&"done", ZeeWeaponViewWarm.PROGRESS_STAGE)) == 1
		and int(progress.call(&"total", ZeeWeaponViewWarm.PROGRESS_STAGE)) == arts.size())
	if progress != null:
		progress.call(&"finish", ZeeWeaponViewWarm.PROGRESS_STAGE)
	suite._check("the warm reports weapons built to GSLoadProgress where the core has it (%s)" % ("core 57+" if progress != null else "older core"), reported)
	built.free()
	plain.free()
	spare.free()
	cam.free()
	live.free()
	_play()
	_split(ids)


## warm_play: the shot fx, the flash and a game's own items go to the gate with the play light variants asked for.
func _play() -> void:
	var gate := WarmGate.new()
	var own := StandardMaterial3D.new()
	ZeeWeaponViewWarm.warm_play(gate, [own])
	var fx := ZeeShotFx.warm().size()
	suite._check("warm_play hands the shot fx and the game's own items to the gate (%d items, %d fx)" % [gate.items.size(), fx],
		gate.items.size() >= fx + 1 and gate.items.has(own))
	suite._check("and asks for the omni, spot and shadowed light variants", gate.warm_lights == ZeeWeaponViewWarm.PLAY_LIGHTS)
	ZeeWeaponViewWarm.warm_play(null)
	suite._check("and a null gate is a no-op", true)


## start_split: the held weapons hold the gate, the rest wait for it to open, and a weapon equipped first is skipped.
func _split(ids: Array) -> void:
	var drawn := ZeeWeaponViewWarm.arts_for(ids)
	if drawn.is_empty():
		suite._check("the split warm has weapons with models to split", false)
		return
	var lists := ZeeWeaponViewWarm.split([drawn[0].id], ids)
	var held: Array[ZeeWeaponArt] = lists[0]
	var later: Array[ZeeWeaponArt] = lists[1]
	var apart := held.size() == 1 and held.size() + later.size() == drawn.size()
	for art: ZeeWeaponArt in later:
		apart = apart and art.model_path != held[0].model_path
	suite._check("the split warm holds the gate for the held weapon only (%d held, %d later)" % [held.size(), later.size()],
		apart and later.size() >= 1 and ZeeWeaponViewWarm.deferred)
	var gate := HoldGate.new()
	var warm := ZeeWeaponViewWarm.new()
	suite.add_child(warm)
	_attach(warm, gate)
	warm._holding = true
	warm._arts = held
	warm._later = later
	GSSimZeeWarm.to_play(warm)
	suite._check("once the held views are built the gate is let go and the rest wait for play",
		gate.released.has(ZeeWeaponViewWarm.HOLD) and not warm._holding and warm._arts == later
		and warm._wait_frames == ZeeWeaponViewWarm.play_delay_frames)
	warm._wait_frames = 0
	ZeeWeaponViewWarm._native_warm.play(warm)
	suite._check("a closed gate pauses the builds in play", warm._next == 0 and warm._wait_frames == ZeeWeaponViewWarm.play_delay_frames)
	gate.open = true
	warm._wait_frames = 0
	var one: Array[ZeeWeaponArt] = [later[0]]
	warm._arts = one
	ZeeWeaponViewWarm._native_warm.equipped(later[0].id, null, warm)
	ZeeWeaponViewWarm._native_warm.play(warm)
	suite._check("a weapon the player equipped first is not built again (promoted %d, built %d)" % [warm.promoted, warm.later_built],
		warm.promoted == 1 and warm.later_built == 0 and warm.is_queued_for_deletion())
	var reader := ZeeWeaponViewWarm.new()
	suite.add_child(reader)
	_attach(reader, gate)
	reader._arts = one
	ZeeWeaponViewWarm._native_warm.play(reader)
	suite._check("with play_build off a view left for play is only read into the model cache (cached %d, built %d)" % [reader.later_cached, reader.later_built],
		not ZeeWeaponViewWarm.play_build and reader.later_cached >= 1 and reader.later_built == 0
		and ZeeModelCache._scenes.has(later[0].model_path))
	reader.queue_free()
