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

## Textures made so far, by what they are; every gun shares them.
static var _textures: Dictionary = {}


## A fine grain in the roughness and normals of a bare metal, polymer or wood surface, mapped from the mesh's own space, so it needs
## no UVs. A surface with textures of its own is left alone. True when it changed anything.
static func grain(material: BaseMaterial3D, amount: float, scale: float) -> bool:
	var kind := kind_of(material.resource_name)
	if amount <= 0.0 or kind == &"" or kind == GLASS:
		return false
	if material.albedo_texture != null or material.roughness_texture != null or material.normal_enabled:
		return false
	var drawn := amount * (POLYMER_GRAIN if kind == POLYMER else 1.0)
	material.roughness_texture = _grain_roughness(amount)
	material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	material.normal_enabled = true
	material.normal_texture = _noise_texture("grain_normal", GRAIN_SIZE, 2213, 0.06, FastNoiseLite.FRACTAL_FBM, null, 4.0)
	material.normal_scale = clampf(drawn, 0.0, 1.0)
	material.uv1_triplanar = true
	material.uv1_world_triplanar = false
	material.uv1_scale = Vector3.ONE * maxf(scale, 0.01)
	material.uv1_triplanar_sharpness = 4.0
	return true


## Grime in the low noise and bright wear on its ridges, over the finish's own colour, in the material's detail layer.
static func detail(material: BaseMaterial3D, amount: float, scale: float) -> bool:
	var kind := kind_of(material.resource_name)
	if amount <= 0.0 or kind == &"" or kind == GLASS or material.detail_enabled:
		return false
	material.detail_enabled = true
	material.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	material.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
	material.detail_albedo = _wear_albedo(amount)
	material.detail_normal = _noise_texture("wear_normal", DETAIL_SIZE, 9151, 0.035, FastNoiseLite.FRACTAL_RIDGED, null, 8.0)
	material.uv2_triplanar = true
	material.uv2_scale = Vector3.ONE * maxf(scale, 0.01)
	material.uv2_triplanar_sharpness = 4.0
	return true


static func _grain_roughness(amount: float) -> Texture2D:
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0 - amount, 1.0 - amount, 1.0 - amount))
	ramp.set_color(1, Color.WHITE)
	return _noise_texture("grain_%d" % roundi(amount * 1000.0), GRAIN_SIZE, 2213, 0.06, FastNoiseLite.FRACTAL_FBM, ramp, 0.0)


static func _wear_albedo(amount: float) -> Texture2D:
	var ramp := Gradient.new()
	var clear_grime := Color(DETAIL_GRIME, DETAIL_GRIME, DETAIL_GRIME, 0.0)
	var clear_wear := Color(DETAIL_WEAR, 0.0)
	ramp.set_color(0, Color(clear_grime, amount * 0.6))
	ramp.set_color(1, Color(DETAIL_WEAR, minf(1.0, amount * 2.4)))
	ramp.add_point(0.4, clear_grime)
	ramp.add_point(0.8, clear_wear)
	return _noise_texture("wear_%d" % roundi(amount * 1000.0), DETAIL_SIZE, 4127, 0.035 * 0.7, FastNoiseLite.FRACTAL_RIDGED, ramp, 0.0)


## A seamless noise texture, coloured by [param ramp], or a normal map of strength [param bump] when that is over 0.
static func _noise_texture(
	key: String, size: int, noise_seed: int, frequency: float, fractal: FastNoiseLite.FractalType, ramp: Gradient, bump: float
) -> Texture2D:
	if _textures.has(key):
		return _textures[key]
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = noise_seed
	noise.frequency = frequency
	noise.fractal_type = fractal
	noise.fractal_octaves = 3
	var texture := NoiseTexture2D.new()
	texture.width = size
	texture.height = size
	texture.seamless = true
	texture.noise = noise
	texture.color_ramp = ramp
	if bump > 0.0:
		texture.as_normal_map = true
		texture.bump_strength = bump
	_textures[key] = texture
	return texture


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
	var kind := kind_of(material.resource_name)
	if kind == &"":
		return false

	match kind:
		METAL:
			material.metallic = clampf(metal_amount, 0.0, 1.0)
			material.roughness = clampf(metal_rough, 0.0, 1.0)
			material.metallic_specular = 0.7
		POLYMER:
			material.metallic = 0.0
			material.roughness = clampf(polymer_rough, 0.0, 1.0)
		WOOD:
			material.metallic = 0.0
			material.roughness = clampf(wood_rough, 0.0, 1.0)
		GLASS:
			material.metallic = 0.2
			material.roughness = 0.08

	if kind != GLASS and lift != 1.0:
		var c := material.albedo_color
		material.albedo_color = Color(
			minf(1.0, c.r * lift), minf(1.0, c.g * lift), minf(1.0, c.b * lift), c.a)
	return true
