extends RefCounted

## The built gloved hand, the sleeve stretch and the flat material of [ZeeViewArms]. No `class_name`: it preloads this by path.

## The radius of the cylinder a fist closes round.
const GRIP_RADIUS := 0.017


## A gloved fist closed round a cylinder of [constant GRIP_RADIUS] along +Y, forearm leaving along +Z.
## Twelve merged boxes in the world's blocky style: no model to license, one draw.
static func mesh() -> ArrayMesh:
	return GSSimRigHooks.glove_mesh()


static func flat(colour: Color, roughness: float) -> StandardMaterial3D:
	return GSSimRigHooks.glove_flat(colour, roughness)


