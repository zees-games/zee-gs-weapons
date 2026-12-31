class_name ZeeWeaponFinish
extends RefCounted

## What a gun's surfaces are made of, told apart: bare metal, polymer, wood and glass shade
## differently under the same light, which is most of what keeps a low-poly gun from reading as
## a box. The imported materials carry only a flat colour and a roughness of 0.75, so every
## surface of every gun was one dull plastic; this sets metallic and roughness per material
## name ("Metal", "DarkMetal", "Black", "Wood", "Glass", "Green"...), and leaves a material it
## does not recognise (a Kenney colormap, a launcher's texture) exactly as imported.
##
## [method grain] and [method detail] add noise textures made at run time, so nothing here needs to survive pack delivery.
## Every amount is an exported field on [ZeeViewModel] (`finish_*`), handed in as arguments.

const METAL := &"metal"
const POLYMER := &"polymer"
const WOOD := &"wood"
const GLASS := &"glass"

## Polymer takes this share of the grain: moulded, not machined.
const POLYMER_GRAIN := 0.6
const GRAIN_SIZE := 128
const DETAIL_SIZE := 256
const DETAIL_GRIME := 0.03
const DETAIL_WEAR := Color(0.46, 0.45, 0.42)

## A surface that gives back less light than this (linear) draws black under any lamp: see [method reflectance].
const BLACK_BELOW := 0.02
## The albedo (linear) and metallic factor [method lift_black] brings such a surface to.
const LIFT_ALBEDO := 0.03
const LIFT_METAL := 0.3
## Texels read across and down a texture to find its mean.
const MEAN_SAMPLES := 32

## Texture mean by texture, colour-space and channel.
static var _means: Dictionary = {}

## Textures made so far, by what they are; every gun shares them.
static var _textures: Dictionary = {}


## A fine grain in the roughness and normals of a bare metal, polymer or wood surface, mapped from the mesh's own space, so it needs
## no UVs. A surface with textures of its own is left alone. True when it changed anything.
static func grain(material: BaseMaterial3D, amount: float, scale: float) -> bool:
	return ClassDB.class_call_static(&"GSSimRigHooks", &"finish_grain", material, amount, scale, true)


## Grime in the low noise and bright wear on its ridges, over the finish's own colour, in the material's detail layer.
static func detail(material: BaseMaterial3D, amount: float, scale: float) -> bool:
	return ClassDB.class_call_static(&"GSSimRigHooks", &"finish_detail", material, amount, scale, true)


static func _grain_roughness(amount: float) -> Texture2D:
	return GSSimRigHooks.finish_map("grain", amount, true)


static func _wear_albedo(amount: float) -> Texture2D:
	return GSSimRigHooks.finish_map("wear", amount, true)


## A seamless noise texture, coloured by [param ramp], or a normal map of strength [param bump] when that is over 0.
static func _noise_texture(
	key: String, size: int, noise_seed: int, frequency: float, fractal: FastNoiseLite.FractalType, ramp: Gradient, bump: float
) -> Texture2D:
	return GSSimRigHooks.finish_noise(key, size, noise_seed, frequency, fractal, ramp, bump)


## Which kind a material name is, or an empty name when it is not one of these.
static func kind_of(material_name: String) -> StringName:
	var n := material_name.to_lower()
	if n.contains("glass"):
		return GLASS
	if n.contains("wood"):
		return WOOD
	if n.contains("metal"):
		return METAL
	# Main, MainDark and MainLight are the carbine family's receiver (painted steel); Grey is the
	# SMG's slide; Black and Green are moulded polymer.
	if n.begins_with("main") or n == "grey":
		return METAL
	if n == "black" or n == "green":
		return POLYMER
	return &""


## Sets [param material] up for its kind. True when it changed anything.
##
## [param metal_amount] is the metallic factor of bare metal, and the three roughnesses are
## each kind's. A metal with no environment to reflect looks black, so the metallic factor is
## kept modest and the albedo lifted a little ([param lift], 1 = as authored).
static func apply(
	material: BaseMaterial3D, metal_amount: float, metal_rough: float,
	polymer_rough: float, wood_rough: float, lift: float
) -> bool:
	return ClassDB.class_call_static(&"GSSimRigHooks", &"finish_apply", material, metal_amount, metal_rough, polymer_rough, wood_rough, lift, true)


## Roughly the light [param material] gives back, linear: its albedo (colour times texture mean), plus what a non-metal
## mirrors (0.04). A fully metallic surface has only its albedo, so a near-black one (an imported glb with metallic 1 and a
## dark base colour, Zombie Zone's MP5) renders solid black. 1 when it cannot be told (emissive, vertex colours).
static func reflectance(material: BaseMaterial3D) -> float:
	return GSSimRigHooks.finish_reflectance(material)


## The names of the surfaces under [param model] that would draw black; empty is a good model.
static func black_surfaces(model: Node) -> PackedStringArray:
	var out := PackedStringArray()
	for material in _materials(model):
		if reflectance(material) < BLACK_BELOW:
			out.append(material.resource_name)
	return out


## Makes every black surface under [param model] readable, in place (the imported material, so every copy of the model
## gets it): less metallic, and its own colour raised to [constant LIFT_ALBEDO]. Returns how many it changed.
static func lift_black(model: Node) -> int:
	return GSSimRigHooks.lift_black(model)


static func _materials(model: Node) -> Array[BaseMaterial3D]:
	return GSSimRigHooks.finish_materials(model)


static func _albedo(material: BaseMaterial3D) -> float:
	return GSSimRigHooks.finish_albedo(material)


## The mean of a texture: linear luminance for a colour one, else the mean of [param channel]. 1 when it cannot be read.
static func _mean(texture: Texture2D, colour: bool, channel: int) -> float:
	return GSSimRigHooks.finish_mean(texture, colour, channel)


