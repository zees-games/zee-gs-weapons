extends Node3D
## The energy ball a charging weapon builds at its muzzle: grows with the draw, pulses at 100%,
## collapses on release, fizzles on an early one. One node per model, built on first charge.

const SWIRL := 6
## The ball's look, in the order `GSSimChargeFx.set_look` reads it.
const LOOK: Array[float] = [0.22, 0.0, 0.008, 0.075, 2.2, 1.0, 0.15, 0.4, 0.2, 3.5, 0.8, 2.4, 2.4, 0.6, 0.22]

## Where the ball sits, in world space; read every frame.
var follow: Callable = Callable()
## False for a watcher's copy, which gets no light of its own.
var with_light := true

## The ball itself (`GSSimChargeFx`), or null without the library, and then no ball is shown.
var _drawn: RefCounted = GSNativeHooks.make(&"GSSimChargeFx", "a charging weapon shows no energy ball")
var _ball: MeshInstance3D = null

signal became_ready
signal fizzled


func _init() -> void:
	top_level = true
	visible = false


## The weapon's draw, 0 to 1. Called every frame while the weapon is held.
func set_charge(fraction: float) -> void:
	if _drawn == null:
		return
	if fraction > 0.0:
		_build()
	if bool(_drawn.call(&"charge_to", self, fraction, follow)):  # perf-lint: allow dynamic_call optional native class, one call per charging gun
		fizzled.emit()


## Everything off, for a respawn or a switch.
func reset() -> void:
	visible = false
	if _drawn != null:
		_drawn.call(&"reset")  # perf-lint: allow dynamic_call optional native class, on a weapon change


## The weapon fired: a collapse already under way is a shot, not a fizzle.
func note_fired() -> void:
	if _drawn != null:
		_drawn.call(&"note_fired")  # perf-lint: allow dynamic_call optional native class, once per shot


## 0 to 1 as the ball is drawn now, for a suite.
func shown() -> float:
	return float(_drawn.call(&"shown")) if _drawn != null else 0.0  # perf-lint: allow dynamic_call optional native class, read by tests


func is_ready() -> bool:
	return _drawn != null and bool(_drawn.call(&"is_ready"))  # perf-lint: allow dynamic_call optional native class, read on an event


func is_fizzling() -> bool:
	return _drawn != null and bool(_drawn.call(&"is_fizzling"))  # perf-lint: allow dynamic_call optional native class, read on an event


func _process(delta: float) -> void:
	advance(delta)


func advance(delta: float) -> void:
	if _drawn == null:
		return
	var said := int(_drawn.call(&"step", self, delta, follow, with_light, Callable()))  # perf-lint: allow dynamic_call optional native class, one call per ball a frame
	if said & 1 != 0:
		became_ready.emit()


func _build() -> void:
	if _ball != null:
		return
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 12
	sphere.rings = 6
	_ball = _glow_mesh(sphere, Color(0.6, 0.9, 1.0), false)
	var halo := _glow_mesh(sphere, Color(0.25, 0.65, 1.0, 0.3), true)
	var motes: Array[MeshInstance3D] = []
	for i in SWIRL:
		var mote := _glow_mesh(sphere, Color(0.8, 0.95, 1.0), false)
		motes.append(mote)
	var light := OmniLight3D.new()
	light.light_color = Color(0.45, 0.8, 1.0)
	light.shadow_enabled = false
	light.visible = with_light
	add_child(light)
	if _drawn != null:
		_drawn.call(&"set_look", PackedFloat64Array(LOOK))  # perf-lint: allow dynamic_call optional native class, once per ball
		_drawn.call(&"hold", _ball, halo, light, motes, null)  # perf-lint: allow dynamic_call optional native class, once per ball


func _glow_mesh(mesh: Mesh, colour: Color, soft: bool) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = colour
	if soft:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	node.material_override = m
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node
