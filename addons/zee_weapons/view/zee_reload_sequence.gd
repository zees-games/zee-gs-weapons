extends RefCounted

## A reload as phases from an art's `reload` row and the rounds left: hand targets, gun turn and what is in sight, 0 to 1.
## Row keys: `style`, `eject`, `part`, `round`, `case`, `clip`, `loader`, `weights`, `hands`, `anchors`, `prop_scale`, `gun_scale`.
## Preloaded by path (no class_name), like zee_reload_parts.gd. Positions are in Aim space.

const STYLES: Array[StringName] = [&"magazine", &"pistol", &"revolver", &"tube", &"bolt", &"belt", &"launcher", &"cell", &"generic"]

## Gun offsets per pose, [position, rotation degrees], turned about the grip as ZeeWeaponPose's reload keys are.
const GUN := {
	&"rest": [Vector3.ZERO, Vector3.ZERO],
	&"tilt": [Vector3(-0.07, 0.055, 0.015), Vector3(12.0, 14.0, -42.0)],
	&"lift": [Vector3(-0.065, 0.08, 0.0), Vector3(32.0, 18.0, -22.0)],
	&"cant": [Vector3(-0.03, 0.025, 0.0), Vector3(4.0, 10.0, -16.0)],
	&"open": [Vector3(-0.075, 0.085, 0.0), Vector3(30.0, 20.0, -48.0)],
	&"dump": [Vector3(-0.05, 0.10, 0.02), Vector3(62.0, 12.0, -26.0)],
	&"roll": [Vector3(-0.08, 0.07, 0.015), Vector3(14.0, 15.0, -62.0)],
	&"port": [Vector3(-0.10, 0.095, 0.05), Vector3(10.0, 21.0, -6.0)],
	&"heavy": [Vector3(-0.10, 0.09, 0.03), Vector3(11.0, 16.0, -32.0)],
	&"break": [Vector3(-0.09, 0.09, 0.02), Vector3(-26.0, 28.0, -18.0)],
	&"settle": [Vector3(0.0, -0.004, 0.02), Vector3(-2.0, 2.0, 0.0)],
}

## GameSpice Sim's number for each segment mode (gs-sim `gs_sim_hold::reload_seq`).
const MODES := {"hand": 1.0, "rhand": 2.0, "at": 3.0, "fall": 8.0, "eject": 10.0}
## Where `GSSimReloadSequence.frame` puts the hands and the gun's own magazine.
const LEFT := 0
const RIGHT := 3
const OWN_OUT := 10
const ANSWER := 13
## Gun length per style the parts are sized for; a model drawn at another size scales them with it.
const REAL_LENGTH := {&"pistol": 0.22, &"revolver": 0.28, &"magazine": 0.85, &"cell": 0.8, &"tube": 1.0, &"bolt": 1.1, &"belt": 1.1, &"launcher": 0.75}
## Which part each style reloads with.
const PART := {&"magazine": &"box_magazine", &"pistol": &"box_magazine", &"cell": &"cell", &"belt": &"ammo_box", &"tube": &"shell", &"launcher": &"grenade", &"bolt": &"clip", &"revolver": &"speedloader"}

var style: StringName = &"generic"
var empty := false
var ejected := 0
var loaded := 0
var prop_scale := 1.0
## [{name, t0, t1, gun, left: Vector3, right: Vector3 offset from the grip}]
var phases: Array = []
var left_keys: Array = []
var right_keys: Array = []
var gun_keys: Array = []
## [{part, segments: [[t0, t1, mode, a: Vector3, i]]}]; mode "hand" (follows the left hand), "rhand", "at" (fixed), "fall", "eject".
var props: Array = []
## While the gun's own magazine is out of it: [t0, t1], or empty.
var own_out: Array = []

var _anchors: Dictionary = {}
var _grip := Vector3.ZERO
var _spec: Dictionary = {}

## The composed reload in GameSpice Sim (`GSSimReloadSequence`), which answers every frame of it; null before `compose`.
var _native: RefCounted = null


## The style a row names, else the one its art implies; "generic" only for an art with nothing to say.
static func style_of(art: ZeeWeaponArt) -> StringName:
	return GSSimRigHooks.reload_style(art, true)


## Where the hands go, from the grip and fore-end (30% and 62% along the gun, under the bore), in Aim space;
## [param overrides] are model-space points through [param to_aim].
static func anchors_for(grip: Vector3, fore: Vector3, muzzle: Vector3, well: Variant, overrides: Dictionary, to_aim: Transform3D) -> Dictionary:
	return GSSimRigHooks.reload_anchors(grip, fore, muzzle, well, overrides, to_aim, true)


## Builds the sequence for [param art] with [param left] of [param magazine] rounds in it. [param start_share] is the part
## of the reload before the first round arrives, for a reload by the round (the arsenal's own timing); 0 otherwise.
func compose(art: ZeeWeaponArt, anchors: Dictionary, magazine: int, left: int, start_share: float = 0.0) -> void:
	GSSimRigHooks.reload_compose(self, art, anchors, magazine, left, start_share, 0.0, true)


func _magazine(part: StringName, pistol: bool) -> void:
	GSSimRigHooks.reload_magazine(self, part, pistol, true)


func _revolver(eject: int, missing: int) -> void:
	GSSimRigHooks.reload_revolver(self, eject, missing, true)


func _launcher(eject: int, count: int) -> void:
	GSSimRigHooks.reload_launcher(self, eject, count, true)


func _tube(count: int, start_share: float) -> void:
	GSSimRigHooks.reload_tube(self, count, start_share, true)


func _bolt(clips: int) -> void:
	GSSimRigHooks.reload_bolt(self, clips, &"clip", true)


func _belt(stub: bool) -> void:
	GSSimRigHooks.reload_belt(self, stub, true)


## [param count] cases thrown from [param from] through phase [param phase], each a little after the last.
func _eject_cases(part: StringName, count: int, phase: StringName, from: StringName) -> void:
	var t0 := _t0(phase)
	var span := maxf(_t1(phase) - t0, 0.02)
	for i in count:
		var start := t0 + span * 0.6 * float(i) / float(maxi(count, 1))
		props.append({"part": part, "segments": [[start, minf(start + 0.10, 1.0), "eject", _anchors.get(from, _grip), i]]})


func _add(name: StringName, weight: float, gun: StringName, left_at: StringName, left_off := Vector3.ZERO, right_at: StringName = &"grip", right_off := Vector3.ZERO) -> void:
	GSSimRigHooks.reload_add(self, name, weight, gun, left_at, left_off, right_at, right_off)


func _point(row: Variant, anchor: StringName, offset: Vector3) -> Vector3:
	if row is Array and (row as Array).size() == 2 and row[1] is Array and (row[1] as Array).size() == 3:
		anchor = StringName(str(row[0]))
		offset = Vector3(float(row[1][0]), float(row[1][1]), float(row[1][2]))
	return (_anchors.get(anchor, _anchors.get(&"fore", Vector3.ZERO)) as Vector3) + offset


## Weights to times, then the keys. Props were written against the cumulative weights, so they are rescaled too.
func _finish() -> void:
	GSSimRigHooks.reload_finish(self, true)


func _send() -> void:
	GSSimRigHooks.reload_send(self, true)


## Hand keys as GameSpice Sim reads them: seven floats each, the time, the place and the turn.
static func key_rows(keys: Array) -> PackedFloat64Array:
	var rows := PackedFloat64Array()
	for key: Array in keys:
		var at: Vector3 = key[1]
		var turn: Vector3 = key[2]
		rows.append_array([float(key[0]), at.x, at.y, at.z, turn.x, turn.y, turn.z])
	return rows


## Everything the reload answers at [param f], by the offsets above; zeros without a composed reload.
func answer(f: float) -> PackedFloat64Array:
	if _native != null:
		return _native.frame(f)
	var zeros := PackedFloat64Array()
	zeros.resize(ANSWER)
	return zeros


## GameSpice Sim's composed reload, which the view model draws in one call a frame.
func native_sequence() -> RefCounted:
	return _native


func _phase(name: StringName) -> Dictionary:
	for p: Dictionary in phases:
		if p.name == name:
			return p
	return {}


## Phase times in cumulative weight, before _finish turns them into fractions.
func _t0(name: StringName) -> float:
	var t := 0.0
	for p: Dictionary in phases:
		if p.name == name:
			return t
		t += float(p.w)
	return t


func _t1(name: StringName) -> float:
	return _t0(name) + float(_phase(name).get("w", 0.0))


func _mid(name: StringName) -> float:
	return (_t0(name) + _t1(name)) * 0.5


## The support hand at [param f], in Aim space.
func left_hand(f: float) -> Vector3:
	var a := answer(f)
	return Vector3(a[LEFT], a[LEFT + 1], a[LEFT + 2])


## The firing hand's offset from its grip at [param f].
func right_offset(f: float) -> Vector3:
	var a := answer(f)
	return Vector3(a[RIGHT], a[RIGHT + 1], a[RIGHT + 2])


## The phase playing at [param f], or an empty name outside the reload.
func phase_at(f: float) -> StringName:
	for p: Dictionary in phases:
		if f >= float(p.t0) and f < float(p.t1):
			return p.name
	return &""


## Every prop at [param f]: [{part, index, shown, at (Aim space)}], one entry per track.
func props_at(f: float) -> Array:
	var out: Array = []
	if _native == null:
		return out
	var placed: Array = _native.place(f, Transform3D.IDENTITY, 1.0, false, Transform3D.IDENTITY)
	for k in placed.size():
		var shown := placed[k] is Transform3D
		var at: Vector3 = (placed[k] as Transform3D).origin if shown else Vector3.ZERO
		out.append({"part": props[k].part, "index": k, "shown": shown, "at": at})
	return out


## True while the gun's own magazine is out of it.
func own_magazine_out(f: float) -> bool:
	return answer(f)[OWN_OUT] != 0.0


func describe() -> Dictionary:
	var names: Array = []
	for p: Dictionary in phases:
		names.append(String(p.name))
	return {"style": style, "empty": empty, "ejected": ejected, "loaded": loaded, "phases": names, "props": props.size()}
