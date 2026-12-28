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

static var _noise_cache := {}


## Takes an instantiated model and finds its parts. False if it is not the arm this expects.
func setup(model: Node3D, glove: Color, sleeve: Color, layer: int) -> bool:
	var found := model.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return false
	skeleton = found[0] as Skeleton3D
	add_child(model)
	# The model's own root transform is the importer's; the skeleton is posed in the arm's frame.
	model.transform = Transform3D.IDENTITY

	if _native == null or not bool(_native.call(&"measure", skeleton)):
		return false
	_glove_mat = _material(glove, 0.8, layer, 28.0)
	_sleeve_mat = _material(sleeve, 0.95, layer, 40.0)
	_paint(model, layer)
	return true


## Recolours the two surfaces, for a game that changes its hands after building.
func set_colors(glove: Color, sleeve: Color) -> void:
	if _glove_mat != null:
		_glove_mat.albedo_color = glove
	if _sleeve_mat != null:
		_sleeve_mat.albedo_color = sleeve


func _material(colour: Color, roughness: float, _layer: int, weave: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = roughness
	if detail:
		# The mesh has no UVs, so the cloth is triplanar in the arm's own space: a fine bump and
		# a faint tone variation, plus a soft rim that gives the flat colour a form.
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * weave
		m.normal_enabled = true
		m.normal_texture = _noise(true, 0.9)
		m.normal_scale = 0.6
		m.albedo_texture = _noise(false, 0.0)
		m.rim_enabled = true
		m.rim = 0.25
		m.rim_tint = 0.4
	# The view model gets no world shadow, for ZeeViewModel's reason.
	m.disable_receive_shadows = true
	return m


## Paints each surface by its material's name, draws on the view layer and on top of the gun.
func _paint(root: Node, layer: int) -> void:
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		mi.sorting_offset = 100.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Skinned, and posed far from the rest pose its bounds were made in: culled whole when
		# the rest pose is off screen, which is where the arm starts.
		mi.custom_aabb = AABB(Vector3(-1.5, -1.5, -1.5), Vector3(3, 3, 3))
		if layer > 0:
			mi.layers = 1 << (layer - 1)
		for s in mi.mesh.get_surface_count():
			var source := mi.mesh.surface_get_material(s)
			var is_sleeve := source != null and source.resource_name == SURFACE_SLEEVE
			mi.set_surface_override_material(s, _sleeve_mat if is_sleeve else _glove_mat)


## A tileable noise, as a normal map or as a tone near white (so the colour stays the material's).
static func _noise(as_normal: bool, bump: float) -> Texture2D:
	var key := "n" if as_normal else "t"
	if _noise_cache.has(key):
		return _noise_cache[key]
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_CELLULAR if as_normal else FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.08 if as_normal else 0.02
	var t := NoiseTexture2D.new()
	t.width = 128
	t.height = 128
	t.seamless = true
	t.noise = n
	if as_normal:
		t.as_normal_map = true
		t.bump_strength = bump * 4.0
	else:
		var g := Gradient.new()
		g.set_color(0, Color(0.82, 0.82, 0.82))
		g.set_color(1, Color(1, 1, 1))
		t.color_ramp = g
	_noise_cache[key] = t
	return t
