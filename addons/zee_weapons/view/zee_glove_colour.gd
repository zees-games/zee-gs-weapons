extends RefCounted

## Which glove a gun wants: the base colour, or the light one when the gun's surfaces would swallow it.

## Picks the glove for a gun whose surfaces are [param surfaces]: [param base] unless the mean or a third of the surfaces merge with it, then [param light].
static func glove_for(surfaces: Array[Color], base: Color, light: Color, gap: float) -> Color:
	return GSSimRigHooks.glove_choose(surfaces, base, light, gap)


static func mean_of(colors: Array[Color]) -> Color:
	return GSSimRigHooks.glove_average(colors)


## The albedo of each mesh surface under [param root]: material colour times a 4x4 downsample of its texture where readable.
static func surface_albedos(root: Node) -> Array[Color]:
	return GSSimRigHooks.glove_surfaces(root, true)


