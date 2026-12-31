@tool
extends "zee_view_model_wall.gd"

## View-layer materials and lights of ZeeViewModel, split out for file size.

const ViewLights := preload("zee_view_lights.gd")
const VIEW_LIGHT_GROUP := &"zee_view_light"
## Keeps each mesh on its finest level of detail: it is drawn a hand's length from the eye.
const VIEW_LOD_BIAS := 128.0

## The render layer (1 to 20) every mesh of the view model and its arms is drawn on, and the
## only one [member view_light_energy]'s light reaches. 0 leaves the meshes on the default
## layer and builds no light. A game whose camera culls this layer does not see its hands.
@export_range(0, 20) var view_layer: int = 20

## Gives each surface of a real-world gun its own metal, polymer, wood or glass shading (see
## [ZeeWeaponFinish]); off leaves the imported materials as they came.
@export var finish_materials: bool = true

## Metallic factor of bare metal. Kept modest: metal with no reflections to show is black.
@export_range(0.0, 1.0, 0.05) var finish_metal: float = 0.4

## Roughness of metal (low is shiny), polymer and wood.
@export_range(0.0, 1.0, 0.05) var finish_metal_roughness: float = 0.38

@export_range(0.0, 1.0, 0.05) var finish_polymer_roughness: float = 0.6

@export_range(0.0, 1.0, 0.05) var finish_wood_roughness: float = 0.85

## Multiplier on the albedo of finished surfaces (1 as authored).
@export_range(0.5, 4.0, 0.05) var finish_lift: float = 1.4

## Fine grain on the metal, polymer and wood of a surface with no textures of its own: how strong (0 = none) and its repeats a metre.
@export_range(0.0, 1.0, 0.05) var finish_grain: float = 0.35

@export_range(0.5, 64.0, 0.5) var finish_grain_scale: float = 6.0

## Grime and edge-bright wear over the same surfaces (0 = none), and its repeats a metre.
@export_range(0.0, 1.0, 0.05) var finish_detail: float = 0.35

@export_range(1.0, 128.0, 1.0) var finish_detail_scale: float = 14.0

@export_group("Light")

## The energy of the view model's own key light, which turns with the camera and lights only the view model. 0 builds neither light.
## The world's sun is fixed, so turning round leaves the gun lit by ambient alone; a key light keeps its side lit the same way.
@export_range(0.0, 4.0, 0.05) var view_light_energy: float = 1.0

## Where that light comes from, as Euler degrees of the light's own rotation in the camera's space: above, behind and to the left.
@export var view_light_rotation: Vector3 = Vector3(-38.0, -32.0, 0.0)

## A weaker second light from the other side, so the shaded faces keep their shape (0 = none).
@export_range(0.0, 2.0, 0.05) var view_fill_energy: float = 0.4

@export var view_fill_rotation: Vector3 = Vector3(-12.0, 14.0, 0.0)

## Takes the world's sun off the view layer (the two lights above stand in for it) and shows the map's lamps to the wall-free pass.
@export var keep_world_lights_off: bool = true

static var _view_materials: Dictionary = {}

static var _view_sources: Array = []

## The view model's own key and fill lights, on [member view_layer] alone. See [member view_light_energy].
func _build_light() -> void:
	if view_light_energy <= 0.0 or view_layer <= 0:
		return

	_light = DirectionalLight3D.new()
	_light.name = "ViewLight"
	_light.light_energy = view_light_energy
	_light.light_cull_mask = 1 << (view_layer - 1)
	# Visible to the wall-free pass's camera, which sees this layer alone.
	_light.layers = _light.light_cull_mask
	# A light for one object a metre from the eye casts nothing worth a shadow map, and it
	# must not draw a second sun in the sky.
	_light.shadow_enabled = false
	_light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	_light.rotation_degrees = view_light_rotation
	_light.add_to_group(VIEW_LIGHT_GROUP)
	add_child(_light)
	if view_fill_energy > 0.0:
		var fill := _light.duplicate() as DirectionalLight3D
		fill.name = "ViewFill"
		fill.light_energy = view_fill_energy
		fill.light_specular = 0.2
		fill.rotation_degrees = view_fill_rotation
		add_child(fill)
	if keep_world_lights_off:
		var sweeper := ViewLights.new()
		sweeper.name = "ViewLights"
		sweeper.layer = view_layer
		sweeper.view_group = VIEW_LIGHT_GROUP
		add_child(sweeper)

## Draws a part so it reads as a view model without breaking its own depth.
## Depth testing stays ON: `no_depth_test` stops a wall clipping but lets the arms and gun paint over each other. A sorting offset biases the order instead.
## It can still clip a wall the player is pressed against; ZeeViewOverlay draws the layer again, wall-free, while the wall response is active.
func _set_on_top(root: Node) -> void:
	ClassDB.class_call_static(&"GSSimRigHooks", &"model_top", self, root, true)


## The view copy of [param source], made once per source and finish and kept for good.
## Kept for good: when the last copy dies the engine drops its shader, and recompiling it stalled 60 ms per switch.
func _view_material(source: Material) -> Material:
	return ClassDB.class_call_static(&"GSSimRigHooks", &"model_material", self, source, true)


## Every view material made so far, for a loading cover to draw once so their shaders compile
## under it.
static func prepared_materials() -> Array:
	return _view_materials.values()
