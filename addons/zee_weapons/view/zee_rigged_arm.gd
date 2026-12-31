class_name ZeeRiggedArm
extends Node3D

## One first-person arm drawn from the rigged arm mesh (assets/arms/arms-rigged.glb): found, painted and coloured here,
## posed by gs-sim (two-bone reach from the shoulder to the wrist, the hand turned onto its grip, every finger curled).
##
## [b]The file is one right arm and a mirror makes the left.[/b] A negative-determinant basis
## draws a left hand, which is what [ZeeViewArms]' gloves already do. The file has no animation
## and no constraints: its author's IK and copy-rotation controls are dropped by
## art-src/arms/build_arms.py, because a game posing bones itself needs neither.
##
## [b]Grip types are one number, the radius the fingers wrap.[/b] Each finger segment bends by
## its own length over that radius, so a pistol grip, a rifle fore-end, a knife handle, a
## grenade (open, a ball is wide) and an empty fist (tight) are the same code, and a weapon with
## a fatter handle gets a looser hand. Nothing is authored per weapon.

## Where the file's two surfaces are named, so a game's colours land on the right one.
const SURFACE_GLOVE := "Glove"
const SURFACE_SLEEVE := "Sleeve"

var skeleton: Skeleton3D = null

## The arm's rest measured, and its pose each frame (gs-sim, called by `GSSimZeeArms`); without it no arm is set up.
var _native: RefCounted = GSNativeHooks.make(&"GSSimZeeArm", "the rigged first-person arms are not drawn")
var _glove_mat: StandardMaterial3D = null
var _sleeve_mat: StandardMaterial3D = null
## Cloth and leather detail (a triplanar bump, tone variation, a rim); false is the flat colour. Set before [method setup].
var detail := true



## Takes an instantiated model and finds its parts. False if it is not the arm this expects.
func setup(model: Node3D, glove: Color, sleeve: Color, layer: int) -> bool:
	return GSSimRigHooks.rigged_setup(self, model, glove, sleeve, layer, true)


## Recolours the two surfaces, for a game that changes its hands after building.
func set_colors(glove: Color, sleeve: Color) -> void:
	if _glove_mat != null:
		_glove_mat.albedo_color = glove
	if _sleeve_mat != null:
		_sleeve_mat.albedo_color = sleeve


func _material(colour: Color, roughness: float, _layer: int, weave: float = 0.0) -> StandardMaterial3D:
	return GSSimRigHooks.rigged_material(self, colour, roughness, weave, true, null)


## Paints each surface by its material's name, draws on the view layer and on top of the gun.
func _paint(root: Node, layer: int) -> void:
	GSSimRigHooks.rigged_paint(self, root, layer)


## A tileable noise, as a normal map or as a tone near white (so the colour stays the material's).
static func _noise(as_normal: bool, bump: float) -> Texture2D:
	return GSSimRigHooks.rigged_noise(as_normal, bump, true)


