extends SceneTree
## Captures the pack's first-person media in a daylight copy of the Zombie Zone "Chapel Yard" map.
##   sudo -u gamedev heavy -- tools/media_shot.sh [--ids=a,b] [--still]
## Writes screenshots/media/<id>/<clip>/NNNN.png at 10 fps for tools/gen_media.py (--still: the idle clip only, to check
## framing). The scenery is read from media_scenery/ (tools/media_shot.sh copies it from the game and map checkouts).

const SCENERY := "res://media_scenery"
## The capture rate; tools/media_shot.sh passes the same number as --fixed-fps so shot effects age by frames.
const FPS := 10
## Per weapon: [camera fov, view model offset in camera space]. Framing only; the pack's own poses are unchanged.
const FRAMING := {
	# The default lift brings the far end of the throwing arm into view; these keep it off screen.
	"frag": [62.0, Vector3(0.14, 0.0, -0.25)],
	"sticky": [62.0, Vector3(0.14, 0.0, -0.25)],
}
const DEFAULT_FRAMING := [62.0, Vector3(-0.1, 0.085, -0.28)]
## Extra kit props in view, so the frames are not a bare lawn: [prop id, position, yaw].
const DRESSING := [
	["graveyard_crypt-small", [-2.0, 0.0, -25.0], 0.0],
	["graveyard_pine", [-10.0, 0.0, -24.0], 20.0],
	["graveyard_pine-crooked", [-13.0, 0.0, -19.0], 0.0],
	["graveyard_pine", [9.0, 0.0, -26.0], 70.0],
	["graveyard_pine-fall", [13.0, 0.0, -21.0], 0.0],
	["graveyard_lightpost-single", [-5.5, 0.0, -18.0], 0.0],
	["graveyard_lightpost-single", [6.0, 0.0, -19.5], 180.0],
	["graveyard_iron-fence", [-8.0, 0.0, -20.0], 0.0],
	["graveyard_iron-fence", [-5.8, 0.0, -20.0], 0.0],
	["graveyard_iron-fence-damaged", [4.6, 0.0, -20.0], 0.0],
	["graveyard_pumpkin-carved", [3.4, 0.0, -15.6], 200.0],
	["graveyard_rocks", [-4.6, 0.0, -15.2], 0.0],
]
const EYE := Vector3(1.6, 1.62, -11.5)

const TICK_RATE := 64.0

var _camera: Camera3D
var _player: Node3D
var _materials := {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var ids: PackedStringArray = []
	var still := false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--ids="):
			ids = a.trim_prefix("--ids=").split(",")
		elif a == "--still":
			still = true
	if ids.is_empty():
		for file: String in DirAccess.get_files_at("res://weapons"):
			if file.ends_with(".tres"):
				ids.append(file.trim_suffix(".tres"))
	_build_scene()
	for i in 20:
		await process_frame
	var failed := 0
	for id: String in ids:
		failed += 0 if await _shoot(StringName(id), still) else 1
	print("media_shot: %d weapons, %d failed" % [ids.size(), failed])
	quit(1 if failed else 0)


## The clips of one weapon as {name: {"seconds": s, "rig": ticks the sim, ops}}, timed from its own def (64 ticks a second).
## Ops: "attack" = held spans [from, to], "reload" / "inspect" = start time; "draw" = the weapon coming up.
func _clips(def: Resource) -> Dictionary:
	var tags: Array = Array(def.get("tags"))
	var melee: bool = tags.has(&"melee")
	var thrown: bool = tags.has(&"thrown")
	var mode: int = def.get("fire_mode")
	var interval := float(def.get("use_interval_ticks")) / TICK_RATE
	var charge := float(def.get("charge_ticks")) / TICK_RATE
	var spans := []
	if thrown:
		spans = [[0.4, 1.0]]
	elif mode == 3:
		spans = [[0.3, 0.45 + charge], [1.2 + charge + interval, 1.35 + charge * 2.0 + interval]]
	elif mode == 1 or mode == 4:
		spans = [[0.3, 1.6]]
	else:
		var gap := maxf(interval, 0.6 if melee else 0.45)
		for k in 3 if gap < 1.0 else 2:
			spans.append([0.3 + gap * k, 0.36 + gap * k])
	var clips := {"idle": {"seconds": 0.5}}
	clips["attack" if melee or thrown else "fire"] = {"seconds": float(spans[-1][1]) + 0.8, "attack": spans}
	if int(def.get("magazine")) > 0 and int(def.get("reload_ticks")) > 0:
		var ticks := float(def.get("reload_ticks"))
		if def.get("reload_per_round"):
			# A few rounds show the motion; a whole tube would be a very long loop.
			ticks = float(def.get("reload_start_ticks")) + ticks * mini(int(def.get("magazine")), 4)
		clips["reload"] = {"seconds": ticks / TICK_RATE + 0.7, "reload": 0.2}
	clips["inspect"] = {"seconds": 2.8, "inspect": 0.2}
	if not clips.has("reload"):
		clips["draw"] = {"seconds": 1.4, "draw": 0.3}
	return clips


## A fresh view model and rig holding [param def], settled. The rig is the pack's own, so fire, reload, charge and
## muzzle flash are what a player sees.
func _hold(def: Resource, offset: Vector3) -> Array:
	var mount := Node3D.new()
	mount.position = offset
	_camera.add_child(mount)
	var view: Node3D = load("res://addons/zee_weapons/view/zee_view_model.gd").new()
	view.name = "ViewModel"
	view.set("arm_skin", "res://assets/arms/Textures/texture-c.png")
	mount.add_child(view)
	var rig: Node = load("res://addons/zee_weapons/runtime/zee_weapon_rig.gd").new()
	rig.set("authority", true)
	rig.set("tick_rate", int(TICK_RATE))
	rig.set("view_model_ref", GSNodeRef.of_path(view.get_path()))
	_player.add_child(rig)
	var res: GSResult = rig.call("setup")
	if not res.ok:
		push_error("media_shot: rig setup: %s" % res.error.message)
		return []
	var arsenal: Object = rig.get("arsenal")
	arsenal.call("give", def.get("id"))
	arsenal.call("select", def.get("slot"), 0)
	view.set_process(false)
	for i in 200:
		_tick(rig, view, i, 0)
	return [mount, view, rig]


func _tick(rig: Node, view: Node3D, tick: int, buttons: int) -> void:
	var command := GSWeaponCommand.new()
	for button: int in [GSWeaponCommand.BUTTON_ATTACK, GSWeaponCommand.BUTTON_RELOAD]:
		command.set_button(button, buttons & button != 0)
	var eye := _camera.global_transform
	rig.call("simulate_tick", command, tick, GSWeaponContext.make(1, tick, eye.origin, -eye.basis.z))
	view.call("advance", 1.0 / TICK_RATE)


func _shoot(id: StringName, still: bool) -> bool:
	var def: Resource = load("res://weapons/%s.tres" % id)
	var framing: Array = FRAMING.get(String(id), DEFAULT_FRAMING)
	_camera.fov = framing[0]
	var clips := _clips(def)
	for clip: String in clips:
		if still and clip != "idle":
			continue
		var spec: Dictionary = clips[clip]
		var held := _hold(def, framing[1])
		if held.is_empty():
			return false
		var view: Node3D = held[1]
		var rig: Node = held[2]
		if id != &"fists" and view.call("weapon_node") == null:
			push_error("media_shot: no model for %s" % id)
			return false
		var tick := 200
		if spec.has("reload"):
			# Spend about half the magazine first, or there is nothing to reload.
			var arsenal: Object = rig.get("arsenal")
			var interval := int(def.get("use_interval_ticks")) + 8
			var mode: int = def.get("fire_mode")
			var rounds := maxi(1, mini(int(def.get("magazine")) / 2, 6))
			var held_ticks := int(def.get("charge_ticks")) + 4 if mode == 3 else 4
			for k in rounds:
				for i in held_ticks:
					_tick(rig, view, tick, GSWeaponCommand.BUTTON_ATTACK)
					tick += 1
				for i in interval:
					_tick(rig, view, tick, 0)
					tick += 1
		# Draw and inspect are the view model's own motion: the sim is left alone so it cannot override them.
		var sim := not spec.has("draw") and not spec.has("inspect")
		if spec.has("draw"):
			view.call("on_deploy", 0.0)
		var deploy := maxf(float(def.get("deploy_ticks")) / TICK_RATE, 0.3)
		var dir := "res://screenshots/media/%s/%s" % [id, clip]
		DirAccess.make_dir_recursive_absolute(dir)
		var done := 0
		var inspected := false
		for frame in int(round(float(spec["seconds"]) * FPS)):
			while done < int(round((frame + 1) * TICK_RATE / FPS)):
				var t := done / TICK_RATE
				if sim:
					var buttons := 0
					for span: Array in spec.get("attack", []):
						if t >= span[0] and t < span[1]:
							buttons |= GSWeaponCommand.BUTTON_ATTACK
					if spec.has("reload") and t >= spec["reload"] and t < spec["reload"] + 0.1:
						buttons |= GSWeaponCommand.BUTTON_RELOAD
					_tick(rig, view, tick + done, buttons)
				else:
					if spec.has("draw"):
						view.call("on_deploy", clampf((t - spec["draw"]) / deploy, 0.0, 1.0))
					elif not inspected and t >= spec["inspect"]:
						inspected = true
						if not view.call("inspect"):
							push_warning("media_shot: %s would not inspect" % id)
					view.call("advance", 1.0 / TICK_RATE)
				done += 1
			await process_frame
			await RenderingServer.frame_post_draw
			var shot := root.get_texture().get_image()
			if shot == null or shot.save_png("%s/%04d.png" % [dir, frame]) != OK:
				push_error("media_shot: no frame for %s %s" % [id, clip])
				return false
		rig.queue_free()
		held[0].queue_free()
		await process_frame
		await process_frame
	print("media_shot: %s ok" % id)
	return true


func _build_scene() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var environment := Environment.new()
	var sky := Sky.new()
	var panorama := PanoramaSkyMaterial.new()
	panorama.panorama = _texture(SCENERY + "/sky/cloudy.jpg")
	sky.sky_material = panorama
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.9
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.ssao_enabled = true
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.62, 0.68, 0.74)
	environment.fog_density = 0.006
	environment.fog_sky_affect = 0.0
	var holder := WorldEnvironment.new()
	holder.environment = environment
	world.add_child(holder)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, -32.0, 0.0)
	sun.light_energy = 1.15
	sun.light_color = Color(1.0, 0.94, 0.84)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	world.add_child(sun)
	var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SCENERY + "/zz_chapel.json"))
	for box: Dictionary in map["boxes"]:
		# The chapel's roof and furnishings around the origin would hang in front of the camera without its walls.
		if absf(box["at"][0]) <= 7.0 and absf(box["at"][2]) <= 9.0 and box["size"][0] < 20.0:
			continue
		var mesh := MeshInstance3D.new()
		var shape := BoxMesh.new()
		shape.size = Vector3(box["size"][0], box["size"][1], box["size"][2])
		mesh.mesh = shape
		mesh.position = Vector3(box["at"][0], box["at"][1], box["at"][2])
		var tint: Array = box.get("tint", [1.0, 1.0, 1.0])
		mesh.material_override = _material(String(box["mat"]), Color(tint[0], tint[1], tint[2]))
		world.add_child(mesh)
	var props: Array = map["props"].duplicate()
	for extra: Array in DRESSING:
		props.append({"id": extra[0], "at": extra[1], "yaw": extra[2]})
	for prop: Dictionary in props:
		var parts := String(prop["id"]).split("_", true, 1)
		var path := "%s/props/%s/%s.glb" % [SCENERY, parts[0], parts[1]]
		var document := GLTFDocument.new()
		var state := GLTFState.new()
		if not FileAccess.file_exists(path) or document.append_from_file(ProjectSettings.globalize_path(path), state) != OK:
			continue
		var node := document.generate_scene(state) as Node3D
		node.position = Vector3(prop["at"][0], prop["at"][1], prop["at"][2])
		node.rotation_degrees.y = float(prop.get("yaw", 0.0))
		# The kit is modelled at toy size; this gives gravestones and trees their height beside a person.
		node.scale = Vector3.ONE * 2.2
		world.add_child(node)
	_camera = Camera3D.new()
	_camera.position = EYE
	_camera.rotation_degrees = Vector3(-3.0, 8.0, 0.0)
	_camera.near = 0.01
	world.add_child(_camera)
	_camera.make_current()
	_player = Node3D.new()
	root.add_child(_player)


func _material(mat: String, tint: Color) -> StandardMaterial3D:
	var key := "%s %s" % [mat, tint]
	if _materials.has(key):
		return _materials[key]
	var folder := {"stone": "stone_block", "wood": "wood_planks"}.get(mat, mat) as String
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.albedo_texture = _texture("%s/surfaces/%s/albedo.jpg" % [SCENERY, folder])
	var normal := _texture("%s/surfaces/%s/normal.jpg" % [SCENERY, folder])
	if normal != null:
		material.normal_enabled = true
		material.normal_texture = normal
	material.roughness = 0.95
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3.ONE * 0.4
	_materials[key] = material
	return material


func _texture(path: String) -> Texture2D:
	if not FileAccess.file_exists(path):
		return null
	var image := Image.load_from_file(ProjectSettings.globalize_path(path))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
