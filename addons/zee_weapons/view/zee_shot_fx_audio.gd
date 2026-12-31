extends "zee_shot_fx_materials.gd"

## Sound half of ZeeShotFx, split out for file size.
## A sound was handed to a voice. For a suite that asserts which stream played, and a HUD.
signal heard(stream: AudioStream)

## Most reports playing at once, per carrier. A minigun cuts its own oldest report off
## rather than stacking forty.
const MAX_VOICES := 6

## A report from further than this plays the stock's distant recording, when there is one.
const FAR_METRES := 60.0

## Shortest gap between two dry clicks and two case landings, in ms: a held trigger on an
## empty gun and a minigun would otherwise use every voice on them.
const DRY_GAP_MSEC := 250

const CASING_GAP_MSEC := 90

## Replaces the stock report and tail: `func(id: StringName, kind: StringName, at: Vector3, indoors: bool) -> bool`, e.g. wrapping a GSShotPlayer's `fire`. Return true when it played the shot; false falls back to the stock sound. Unset keeps the stock sound.
var shot_sound: Callable = Callable()

var _layers: ZeeShotLayers = null

## Play reports.
@export var sounds: bool = true

## The game's roof probe ([code]GSAmbienceRoof[/code], which the game steps); roofed means indoors, so a shot is followed by a room tail.
var roof: RefCounted = null

var _voices: Array[AudioStreamPlayer3D] = []

var _last_dry_msec: int = -100000

var _last_casing_msec: int = -100000

## The audio bus reports are played on.
@export var bus: StringName = &"Master"

## Play guns as gs-audio's layered, room-aware shot when it is linked and the class has a stock shot; off, or missing, plays the single sound.
@export var layered_shots: bool = true

## Decibels added to every report. A game's mixer is the better place for this; this is
## for the game that has none.
@export_range(-40.0, 12.0, 0.5) var volume_db: float = 0.0


## A reload's sound at [param at]: [param stage] is [constant ZeeWeaponSound.RELOAD_OUT] or
## [constant ZeeWeaponSound.RELOAD_IN]. The rig decides when; this only plays it. [param weapon_id] picks the class's own reload.
func play_reload(stage: StringName, at: Vector3, weapon_id: StringName = &"") -> void:
	GSSimRigHooks.zee_sound(self, weapon_id, at, stage, false)


## The selector switch of weapon [param weapon_id] at [param at]; the click differs per gun class.
func play_mode_click(at: Vector3, weapon_id: StringName) -> void:
	GSSimRigHooks.zee_sound(self, weapon_id, at, &"mode", false)


## The hammer falling on nothing. Throttled, because a held trigger asks every tick.
func play_dry(at: Vector3, weapon_id: StringName = &"") -> void:
	GSSimRigHooks.zee_sound(self, weapon_id, at, &"dry", false)


## A weapon coming up in the hands; a grenade ([param thrown]) is heard as its pin coming out.
func play_equip(at: Vector3, thrown: bool = false, weapon_id: StringName = &"") -> void:
	GSSimRigHooks.zee_sound(self, weapon_id, at, &"equip", thrown)


## One shell going into a tube magazine: a per-round reload plays this once per round.
func play_reload_shell(at: Vector3) -> void:
	GSSimRigHooks.zee_sound(self, &"", at, &"shell", false)


## The case landing, a little after it left the port.
func _schedule_casing(at: Vector3, delay: float) -> void:
	ClassDB.class_call_static(&"GSSimRigHooks", &"zee_schedule_case", self, at, delay)


func _play_casing(at: Vector3) -> void:
	ClassDB.class_call_static(&"GSSimRigHooks", &"zee_case", self, at)


func _report(id: StringName, kind: StringName, at: Vector3) -> void:
	ClassDB.class_call_static(&"GSSimRigHooks", &"zee_report", self, id, kind, at)


## Plays the layered shot for a gun class that has one; false leaves the single sound to the caller.
func _layered(id: StringName, kind: StringName, at: Vector3) -> bool:
	return ClassDB.class_call_static(&"GSSimRigHooks", &"zee_layered", self, id, kind, at)


## Indoors the class's distant recording follows the report, [constant GSWeaponSound.TAIL_DELAY] late.
func _play_tail(id: StringName, kind: StringName, at: Vector3) -> void:
	ClassDB.class_call_static(&"GSSimRigHooks", &"zee_tail", self, id, kind, at)


## Builds one report voice, idle and parked. Also what [method prewarm_voices] calls.
func _make_voice() -> AudioStreamPlayer3D:
	var voice := AudioStreamPlayer3D.new()
	voice.name = "Voice%d" % _voices.size()
	voice.top_level = true
	# Heard across a map rather than across a room, and falling off gently: a shot is
	# the loudest thing in the game, and the default attenuation makes one at forty
	# metres inaudible.
	voice.unit_size = 12.0
	voice.max_distance = 260.0
	voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	add_child(voice)
	_voices.append(voice)
	return voice


## Builds [param count] voices now (default: all of them), so the first shots and impacts create no AudioStreamPlayer3D.
## Opt-in: call under a loading cover. Nothing calls it for you, so [method describe]'s voice count is unchanged until you do.
func prewarm_voices(count: int = -1) -> void:
	var want := MAX_VOICES if count < 0 else mini(count, MAX_VOICES)

	while _voices.size() < want:
		var _made := _make_voice()


func _play(stream: AudioStream, at: Vector3, extra_db: float) -> void:
	GSSimRigHooks.zee_voice(self, stream, at, extra_db)


