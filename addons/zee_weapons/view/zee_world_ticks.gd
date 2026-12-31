extends GSSimZeeWorldTicksNode

## The one node every held gun is run from, hung at the root on main-loop metadata.
## GameSpice Sim's `GSSimWorldAwake` poses and probes them all in one call a frame, and calls a model back
## ([method ZeeWorldModel.on_awake_shown], [method ZeeWorldModel.on_awake_lost]) only when its gun shows, hides or has
## lost its person. Without the library a held gun stands in its rest pose.

const META := &"zee_weapons_world_ticks"

## A watcher's reload, in the hand's frame like the swing: the gun dipped and rolled so its well faces the support
## hand, which goes from the fore-end to the well, down to the belt and back once per cycle (one reload, or one round).
const RELOAD_SUPPORT_KEYS := [
	[0.0, Vector3(0.0, 0.0, 0.0), Vector3.ZERO],
	[0.25, Vector3(1.0, 0.0, 0.0), Vector3.ZERO],
	[0.5, Vector3(1.0, 1.0, 0.0), Vector3.ZERO],
	[0.75, Vector3(1.0, 0.0, 0.0), Vector3.ZERO],
	[0.9, Vector3(1.0, 0.0, 0.0), Vector3.ZERO],
	[1.0, Vector3(0.0, 0.0, 0.0), Vector3.ZERO],
]

## `GSSimWorldAwake`, null without the library.
var awake: Object = null


## The game's ticker, made on the first call.
static func make_shared() -> Node:
	var loop := Engine.get_main_loop() as SceneTree
	if loop == null:
		return null
	if loop.has_meta(META):
		var held: Variant = loop.get_meta(META)
		if is_instance_valid(held):
			return held
	var made: Node = (load("res://addons/zee_weapons/view/zee_world_ticks.gd") as GDScript).new()
	made.name = "ZeeWorldTicks"
	made.process_mode = Node.PROCESS_MODE_ALWAYS
	loop.set_meta(META, made)
	loop.root.add_child.call_deferred(made)
	return made


## A `GSSimWorldAwake` with [constant RELOAD_SUPPORT_KEYS] as every gun's reload hand, null without the library.
static func make_awake() -> Object:
	if not ClassDB.class_exists(&"GSSimWorldAwake"):
		return null
	var made: Object = ClassDB.instantiate(&"GSSimWorldAwake")
	made.call(&"set_shared_keys", make_key_rows(RELOAD_SUPPORT_KEYS), PackedFloat64Array())  # perf-lint: allow dynamic_call optional native class, once
	return made


## Keys of [time, position, degrees] as the library reads them, seven numbers each.
static func make_key_rows(keys: Array) -> PackedFloat64Array:
	var rows := PackedFloat64Array()
	for key: Array in keys:
		var at: Vector3 = key[1]
		var turn: Vector3 = key[2]
		rows.append_array([key[0], at.x, at.y, at.z, turn.x, turn.y, turn.z])
	return rows


func _ready() -> void:
	set_process(awake != null)
