extends RefCounted

## Puts a fitting's models on a gun's sockets, in the view model and the world model alike. No `class_name`: both preload it by path.
## The state it returns is a Dictionary: `parts` and `hidden` (nodes to undo), `reach` (the muzzle's end along the gun's forward),
## `scoped` and `zoom` (an optic's), and `line` (`rear` and `front` through an optic's glass, in the gun's space).


## Draws [param art]'s own extra models (its `attachments` rows) on [param parent].
static func art_parts(art: ZeeWeaponArt, parent: Node3D) -> Array[Node3D]:
	return GSSimRigHooks.art_parts(art, parent, true)


## Adds a `socket_<mount>` node to [param weapon] for each of [param art]'s `sockets` the model does not carry itself.
static func ensure_sockets(weapon: Node3D, art: ZeeWeaponArt) -> void:
	GSSimRigHooks.zee_sockets(weapon, art)


## Replaces [param before] with [param fitting]'s models on [param weapon]'s sockets; a mount with no socket or no art draws nothing.
static func apply(weapon: Node3D, fitting: GSWeaponFitting, forward: Vector3, before: Dictionary) -> Dictionary:
	return GSSimRigHooks.zee_dress(weapon, fitting, forward, before)


static var _reach_cache: Dictionary = {}


## The muzzle attachment's reach on [param art] for [param fitting], measured once per model and attachment (a server draws nothing).
static func muzzle_reach(art: ZeeWeaponArt, fitting: GSWeaponFitting) -> float:
	return GSSimRigHooks.zee_reach(art, fitting)


## Frees what [method apply] added and shows what it hid.
static func clear(state: Dictionary) -> void:
	for node: Node in state.get("parts", []):
		if is_instance_valid(node):
			node.queue_free()
	for node: Node3D in state.get("hidden", []):
		if is_instance_valid(node):
			node.visible = true
