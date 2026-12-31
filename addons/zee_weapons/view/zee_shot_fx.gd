class_name ZeeShotFx
extends "zee_shot_fx_native.gd"

## What a shot looks and sounds like: a tracer to where it landed, a flash at the muzzle,
## a spark where it struck, and the report.
##
## [b]It existed nowhere, and that is why every weapon in the pack "fired nothing".[/b] The
## rig decided the use, the ammunition went down, the server resolved the hit — and the
## only thing a player saw was the gun kick. gs-weapon refuses to draw a shot, correctly;
## this pack is the half that draws, and it drew the gun and stopped there, leaving the
## rest to "a game hanging a muzzle flash off [signal ZeeViewModel.model_ready]". No game
## did. Two games carried the pack and both were silent and tracerless.
##
## [b]Where the tracer ends is a presentation raycast, never the server's answer.[/b] A
## client does not know what the server's lag-compensated hitboxes decided and must not
## wait for it, so the line is drawn to whatever the client's own physics world has along
## the shot's direction. It is right almost always, and on the occasions it is not the
## server's damage is still the server's.
##
## [b]Only ever on a render frame, never on a server, never on a replayed tick.[/b] The rig
## does not build one in [constant ZeeWeaponRig.Role.SERVER] and only calls it from
## [method ZeeWeaponRig._record_use] outside a replay — a reconciliation that replayed
## eight ticks would otherwise play eight reports.
##
## [b]Every node it makes is its own and freed by it.[/b] Effects are top-level so the
## carrier moving does not drag a tracer already in flight, and capped, so a minigun held
## down for a minute does not leave a thousand nodes behind.

# No CHANNEL: this runs per shot per frame, and there is nothing in it an operator acts on.

## Most pellets drawn per use. A shotgun's twelve all land; drawing all twelve tracers is
## a fan of lines that reads as a beam weapon.
const MAX_TRACERS_PER_USE := 6

## Most effects alive at once, per carrier.
const MAX_LIVE := 48

## Most marks left on the world at once, per carrier. A mark outlives every other effect, so
## it has its own budget: sharing [constant MAX_LIVE] let a held minigun evict its own tracers.
const MAX_MARKS := 32

## Put a node in this group to have a shot that lands on it drawn as a hit on a body (a red
## burst, no mark), whatever its class. A character, a ragdoll's bone and this group are bodies.
const BODY_GROUP := &"zee_body"

## Put a node in this group to have it never drawn as a body, even if it is a character: a game
## where what was hit must not be given away by the impact (a disguised player).
const NOT_BODY_GROUP := &"zee_not_body"

## What a presentation ray's collider is, for [method impact_kind].
const IMPACT_WORLD := &"world"
const IMPACT_BODY := &"body"

## What each weapon class's flash and case are, by [ZeeWeaponSound] class: `size` scales the
## flash (1 is a rifle's, 12 cm across at the muzzle), `light` its light, `petals` how many
## crossed streaks leave the muzzle (a shotgun's is a fat four, a sniper's a long two), `length`
## stretches them, and `case` is the spent case's length in metres, `hull` true for a shotgun's
## fat red one, `delay` seconds before it leaves (a bolt or a pump cycles after the shot). A
## class not here is a rifle's. No `case` means nothing is ejected: a revolver keeps its
## cases, and a launcher has none.
const FLASH := {
	ZeeWeaponSound.LIGHT: {"size": 0.7, "light": 0.7, "petals": 2, "length": 0.9, "case": 0.024},
	ZeeWeaponSound.SUPPRESSED: {"size": 0.3, "light": 0.15, "petals": 1, "length": 0.6, "case": 0.024},
	ZeeWeaponSound.SMG: {"size": 0.75, "light": 0.75, "petals": 2, "length": 0.9, "case": 0.026},
	ZeeWeaponSound.MAGNUM: {"size": 1.15, "light": 1.1, "petals": 3, "length": 1.0},
	ZeeWeaponSound.RIFLE: {"size": 1.0, "light": 1.0, "petals": 2, "length": 1.0, "case": 0.038},
	ZeeWeaponSound.HEAVY: {"size": 1.25, "light": 1.25, "petals": 3, "length": 1.1, "case": 0.05},
	ZeeWeaponSound.SNIPER: {"size": 1.5, "light": 1.4, "petals": 2, "length": 2.0, "case": 0.065, "delay": 0.45},
	ZeeWeaponSound.SHOTGUN: {"size": 1.6, "light": 1.5, "petals": 4, "length": 0.9, "case": 0.055, "hull": true, "delay": 0.4},
	ZeeWeaponSound.MINIGUN: {"size": 1.1, "light": 0.9, "petals": 3, "length": 1.2, "case": 0.038},
	ZeeWeaponSound.LAUNCHER: {"size": 2.0, "light": 1.8, "petals": 4, "length": 1.4},
}

@export_group("Muzzle flash")

## Draw gs-fx's `GSMuzzleFlash` (sized by the profile's `extra.muzzle_flash`, else the weapon class) when gs-fx is linked; off, or without gs-fx, the procedural flash below is drawn.
@export var binbun_flash: bool = true

## The charged weapon's draw when the shot left, for the beam. The rig sets it before play_use.
const CHARGE_READY := 0.98
var rail_charge := 0.0

## Where a weapon's `extra.muzzle_flash` is read from; the rig sets it. Without it the class decides.
var catalogue: GSWeaponCatalogue = null

## Multiplier on every flash's size, on top of the weapon class's own ([constant FLASH]).
@export_range(0.0, 3.0, 0.05) var flash_scale: float = 1.0

## Size of a first-person flash on top of everything else; the rig sets it below 1 while the view is scoped, because the zoom magnifies the flash with the world.
var first_person_flash_scale: float = 1.0

## Multiplier on the flash's light. 0 draws no light at all.
@export_range(0.0, 3.0, 0.05) var flash_light_scale: float = 1.0

## Most flash lights alive at once, per carrier. A held minigun asks for one per shot and each
## lives 0.06 s, so without a cap it is a light per frame; past the cap the flash is drawn
## without its light.
@export_range(0, 8) var max_flash_lights: int = 2

@export_group("Shell ejection")

## Eject spent cases from the gun's port. Presentation only: no physics body; the landing is a stock sound.
@export var eject_shells: bool = true

## Multiplier on a case's size (the base is drawn for a view model, which is smaller than life).
@export_range(0.2, 4.0, 0.05) var shell_scale: float = 1.0

## Most cases in the air at once, per carrier; the pool is this big and no bigger, and the
## oldest is reused. Each is one draw call.
@export_range(0, 32) var max_shells: int = 10

## How long a case is drawn, in seconds.
@export_range(0.1, 3.0, 0.05) var shell_life: float = 0.7

@export_group("Behaviour")

## Draw tracers, flashes and impacts.
@export var visuals: bool = true

## How far a tracer is drawn when nothing is hit, in metres.
@export_range(5.0, 1000.0, 1.0) var miss_distance: float = 120.0

## Physics layers the presentation ray stops on.
@export_flags_3d_physics var collision_mask: int = 0xFFFFFFFF

## Bodies the presentation ray must not stop on: the carrier's own. Filled by whoever
## owns this, see [method exclude_carrier].
var exclude: Array[RID] = []

## Pooled gs-fx flashes by `category/size name/first person`.
var _pack_flashes: Dictionary = {}

## Where and when (msec) the last body was drawn hit, so a confirmation of the same hit
## arriving from the server ([method play_body_hit]) does not draw it twice.
var _last_body_at := Vector3.INF
var _last_body_msec: int = -100000

func _ready() -> void:
	top_level = true
	# Placed at the world origin and never moved: every effect is written in world space.
	global_transform = Transform3D.IDENTITY


## Stops every report on the way out.
##
## [b]A report still playing when its player is freed is held by the audio server[/b], and
## a process that quits in the same frame — a suite, a shell unloading a game — reports
## the playback and its stream as leaked at exit.
func _exit_tree() -> void:
	stop_flashes()
	for voice in _voices:
		if is_instance_valid(voice):
			voice.stop()


## Hides every pooled muzzle flash: a weapon switch, death, a respawn.
func stop_flashes() -> void:
	for flash: Variant in _pack_flashes.values():
		if flash != null and is_instance_valid(flash) and (flash as Node).has_method("stop"):
			(flash as Node).call("stop")


# --- Being told what happened -----------------------------------------------

## Collects every physics body under [param carrier] into [member exclude], so a shot from
## the eye does not stop on the shooter's own capsule.
func exclude_carrier(carrier: Node) -> void:
	exclude.clear()
	if carrier != null:
		_collect_bodies(carrier, 0)


## A use this machine simulated, with its shots in hand.
##
## [param muzzle] is where the effect leaves from — the view model's muzzle in first
## person — and [param id] is the weapon, for its sound.
func play_use(outcome: GSWeaponOutcome, muzzle: Transform3D, id: StringName) -> void:
	GSSimRigHooks.zee_shot(self, outcome, muzzle, id)


## A use somebody else made, known only by its kind: a watcher's view, from the world
## model's muzzle along its barrel.
func play_remote(
	kind: int, muzzle: Transform3D, direction: Vector3, id: StringName, charge: float = 0.0
) -> void:
	GSSimRigHooks.zee_seen(self, kind, muzzle, direction, id, charge)


## How many effects are alive. For a suite, and for [method describe].
func live_count() -> int:
	return _live.size()


## How many tracers are alive.
func tracer_count() -> int:
	var count := 0
	for fx in _live:
		if fx["kind"] == &"tracer":
			count += 1
	return count


## How many marks are on the world.
func mark_count() -> int:
	return _marks.size()


## How many live effects are of [param kind] (`&"spark"`, `&"puff"`, `&"hit"`, `&"mist"`, ...).
func count_of(kind: StringName) -> int:
	var count := 0
	for fx in _live:
		if fx["kind"] == kind:
			count += 1
	return count


## How many flash lights are alive, against [member max_flash_lights].
func _lights_live() -> int:
	var count := 0
	for fx in _live:
		if fx.get("has_light", false):
			count += 1
	return count


## Spent cases in the air, for a suite and [method describe].
func shell_count() -> int:
	return _shells.size()


## A spent case leaves [param port] (the gun's ejection port: its origin on the receiver's
## right, its +X out of the gun, +Y up, as [method ZeeViewModel.eject_transform] hands it).
##
## [b]Pooled, and no physics body.[/b] A case lives 0.7 s and is a ballistic arc written by
## hand (a velocity, gravity, a tumble): a rigid body per case is a body per shot on a
## machine that, on the web, has no threads to spend on it. The pool is [member max_shells]
## nodes made on first use and reused oldest first, so a held minigun cannot grow the scene.
func play_eject(port: Transform3D, id: StringName, speed_scale: float = 1.0) -> void:
	GSSimRigHooks.zee_eject(self, port, id, speed_scale)


## A body the server says this machine's shot hit, at [param at], the shot travelling along
## [param direction].
##
## [b]For bodies the presentation ray cannot see.[/b] A game whose targets have no physics body
## on the client (a horde drawn as figures, hit through the server's hitboxes) gets a world
## impact behind its target from the ray, and the hit on the body only from this. Called from
## the same confirmation that flashes the hit marker. A body the ray already drew within a
## fifth of a second and half a metre of [param at] is not drawn again.
func play_body_hit(at: Vector3, direction: Vector3 = Vector3.ZERO) -> void:
	GSSimRigHooks.zee_body_hit(self, at, direction)


## What a shot landing on [param collider] is drawn as: [constant IMPACT_BODY] for a character,
## a ragdoll's bone or a node in [constant BODY_GROUP]; otherwise [constant IMPACT_WORLD].
static func impact_kind(collider: Object) -> StringName:
	var node := collider as Node
	if node == null:
		return IMPACT_WORLD
	if node.is_in_group(NOT_BODY_GROUP):
		return IMPACT_WORLD
	if node is CharacterBody3D or node is PhysicalBone3D or node.is_in_group(BODY_GROUP):
		return IMPACT_BODY
	return IMPACT_WORLD


## Whether a shot landing on [param collider] may leave a mark: only on what never moves. A mark
## is placed in world space and would hang in the air where a crate or a door used to be.
static func takes_marks(collider: Object) -> bool:
	if collider == null:
		return false
	if collider is RigidBody3D or collider is CharacterBody3D or collider is AnimatableBody3D \
			or collider is PhysicalBone3D:
		return false
	# By class name, not by type: a build without the CSG or GridMap module must still parse this.
	return collider is StaticBody3D or collider.is_class("CSGShape3D") or collider.is_class("GridMap")


## The effects of a shot landing at [param at] on [param collider], facing [param normal]: what a
## presentation ray would draw. Public for a suite and for a game that traces its own shots.
func play_impact(at: Vector3, normal: Vector3, collider: Object) -> void:
	GSSimRigHooks.zee_impact(self, at, normal, collider)


# --- The frame --------------------------------------------------------------

## Moves every effect on by [param delta] seconds. [method _process] calls it; a capture that
## steps time by hand (the range's contact sheet) calls it instead.
func advance(delta: float) -> void:
	GSSimRigHooks.zee_effects(self, delta)


# --- Building effects -------------------------------------------------------

func _trace(
	muzzle: Vector3, eye: Vector3, direction: Vector3, reach: float, beam: bool,
	rail: bool = false
) -> void:
	GSSimRigHooks.zee_trace(self, muzzle, eye, direction, reach, beam, rail)


func _tracer(from: Vector3, to: Vector3) -> void:
	GSSimRigHooks.zee_streak(self, from, to, false, false)


func _beam(from: Vector3, to: Vector3) -> void:
	GSSimRigHooks.zee_streak(self, from, to, true, false)


## A fully charged shot: a wide blue glow round a white core, both fading over a third of a
## second, so the line stays on screen long enough to read as a beam and not a tracer.
func _rail_beam(from: Vector3, to: Vector3) -> void:
	GSSimRigHooks.zee_streak(self, from, to, false, true)


func _flash(muzzle: Transform3D, size: float, weapon_class: StringName = ZeeWeaponSound.RIFLE,
		id: StringName = &"", first_person: bool = false) -> void:
	GSSimRigHooks.zee_flash(self, muzzle, size, weapon_class, id, first_person)


## The dynamic muzzle light: short, shadowless, capped by [member max_flash_lights]. Null when off or at the cap.
func _flash_light(muzzle: Transform3D, size: float, profile: Dictionary) -> OmniLight3D:
	if flash_light_scale <= 0.0 or _lights_live() >= max_flash_lights:
		return null
	var light := _pool.light()
	light.light_color = Color(1.0, 0.72, 0.38)
	light.omni_range = 4.5 * size
	light.light_energy = 2.2 * size * float(profile["light"]) / maxf(0.01, float(profile["size"])) \
		* flash_light_scale
	light.shadow_enabled = false
	light.global_position = muzzle.origin - (-muzzle.basis.z.normalized()) * 0.05
	return light


## Pack flashes draw no light of their own: ours is the one that is capped and cvar-controlled.
func _pack_flash_light(muzzle: Transform3D, size: float, weapon_class: StringName, flash: Node3D) -> void:
	for child in flash.get_children():
		if child.get("light_enable") == true:
			child.set("light_enable", false)
	var profile: Dictionary = FLASH.get(weapon_class, FLASH[ZeeWeaponSound.RIFLE])
	var light := _flash_light(muzzle, size * float(profile["size"]) * flash_scale, profile)
	if light != null:
		_add(light, {"kind": &"flashlight", "life": 0.05, "light": light,
			"energy": light.light_energy, "has_light": true})


## Weapon class to the gs-fx category `GSMuzzleFlash.size_for` sizes by.
const CLASS_CATEGORY := {
	ZeeWeaponSound.LIGHT: "pistol", ZeeWeaponSound.MAGNUM: "magnum", ZeeWeaponSound.SMG: "smg",
	ZeeWeaponSound.RIFLE: "rifle", ZeeWeaponSound.HEAVY: "dmr", ZeeWeaponSound.SNIPER: "sniper",
	ZeeWeaponSound.SHOTGUN: "shotgun", ZeeWeaponSound.MINIGUN: "lmg", ZeeWeaponSound.LAUNCHER: "shotgun",
	ZeeWeaponSound.CHARGE: "rifle",
}

## One pooled flash per size and view, moved to the muzzle for each shot. False only when gs-fx is not linked; size none, quality off and a headless server draw nothing and count as handled.
func _pack_flash(muzzle: Transform3D, size: float, weapon_class: StringName, id: StringName, first_person: bool) -> bool:
	if not ResourceLoader.exists(GSWeaponMuzzle.SCRIPT_PATH):
		return false
	var def: GSWeaponDef = catalogue.get_def(id) if catalogue != null and catalogue.has(id) else null
	var category: String = CLASS_CATEGORY.get(weapon_class, "rifle")
	var key := "%s/%s/%s" % [category, GSWeaponMuzzle.flash_name(def), first_person]
	if not _pack_flashes.has(key) or (_pack_flashes[key] != null and not is_instance_valid(_pack_flashes[key])):
		var made := GSWeaponMuzzle.attach(self, category, def, first_person, weapon_class == ZeeWeaponSound.SUPPRESSED)
		if made != null:
			made.top_level = true
		_pack_flashes[key] = made
	var flash: Node3D = _pack_flashes[key]
	if flash == null:
		return true
	flash.global_transform = muzzle
	flash.scale = Vector3.ONE * (first_person_flash_scale if first_person else 1.0)
	GSWeaponMuzzle.fire(flash)
	_pack_flash_light(muzzle, size, weapon_class, flash)
	return true


func _impact(at: Vector3, normal: Vector3, kind: StringName, mark: bool) -> void:
	GSSimRigHooks.zee_burst(self, at, normal, kind == IMPACT_BODY, mark)


## A dark scorch on the wall where a shot landed, flat on the surface, held for
## [constant MARK_LIFE]. [b]The one effect that says where the shots went after they went[/b]:
## a spark and a puff are gone in a third of a second, and a player correcting their aim reads
## the group on the wall.
func _mark(at: Vector3, facing: Vector3) -> void:
	GSSimRigHooks.zee_mark(self, at, facing)


func _add(node: Node3D, fx: Dictionary) -> void:
	fx["node"] = node
	if not _pick_native_fx():
		_pool.retire_fx(fx, pool_effects, pool_max_idle)
		return
	if _live.size() >= MAX_LIVE:
		_tell_native_fx(&"pop_front")
		_pool.retire_fx(_live.pop_front(), pool_effects, pool_max_idle)

	_live.append(fx)
	_push_native_fx(node, fx)


func _mesh(mesh: Mesh, material: Material) -> MeshInstance3D:
	return _pool.mesh(mesh, material)


func _collect_bodies(node: Node, depth: int) -> void:
	if node is CollisionObject3D:
		exclude.append((node as CollisionObject3D).get_rid())

	# Deep enough for a body under a character under a player; shallow enough that a
	# carrier parented under a whole level does not walk the level.
	if depth >= 4:
		return

	for child in node.get_children():
		_collect_bodies(child, depth + 1)


func describe() -> Dictionary:
	return {
		"live": _live.size(),
		"tracers": tracer_count(),
		"marks": _marks.size(),
		"shells": _shells.size(),
		"pooled": _pool.count(),
		"voices": _voices.size(),
		"excluded": exclude.size(),
		"visuals": visuals,
		"sounds": sounds,
		"layered": _layers != null and _layers.is_ready(),
	}
