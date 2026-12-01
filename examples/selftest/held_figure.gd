extends RefCounted

## The suite's held-figure section: [ZeeHeldFigure], somebody else's person with the Zee weapon they hold in the
## right hand, as the games' figures extend it. Reports through `_begin`/`_check`/`_end`.

const CHECKS := 17


## A game's extension: its own arms and art, and counts of what the hooks were asked.
class Hooked extends ZeeHeldFigure:
	var forced: int = HOLD_FROM_WEAPON
	var shown: bool = true
	var arts: int = 0
	var updates: int = 0
	var kicks: int = 0

	func _art_for(_id: StringName, art: ZeeWeaponArt) -> ZeeWeaponArt:
		arts += 1
		return art

	func _held_shown() -> bool:
		return shown

	func _held_updated(_switching: bool) -> void:
		updates += 1

	func _forced_hold() -> int:
		return forced

	func _kicked(_kind: int) -> void:
		kicks += 1


var suite: Node


func _init(host: Node) -> void:
	suite = host


func run() -> void:
	suite._begin("held figure: the weapon in somebody else's hand")
	var figure := ZeeHeldFigure.new()
	suite.add_child(figure)
	figure.build(1.8, "")
	_arms(figure)
	_rebuilt(figure)
	figure.queue_free()

	var hooked := Hooked.new()
	suite.add_child(hooked)
	hooked.build(1.8, "")
	_hooks(hooked)
	hooked.queue_free()
	await suite.get_tree().process_frame
	suite._end()


## A gun, a melee weapon, a thrown one and empty hands each set the person's arms; a swing is the slash.
func _arms(figure: ZeeHeldFigure) -> void:
	figure.hold(ZeeWeaponIds.RIFLE, false)
	suite._check("holding a rifle builds the gun in the hand and equips it",
			figure.held != null and figure.held.visible and figure.held.equipped() == ZeeWeaponIds.RIFLE)
	suite._check("a rifle is held with the gun arms", figure.person.hold == GSHumanoidFigure.Hold.GUN)
	figure.hold(ZeeWeaponIds.KNIFE, false)
	suite._check("a knife is held with the melee arms and re-equipped",
			figure.person.hold == GSHumanoidFigure.Hold.MELEE and figure.held.equipped() == ZeeWeaponIds.KNIFE)
	figure.fired(1, ZeeWeaponNet.KIND_SWING)
	suite._check("a watched swing plays the person's slash", bool(figure.describe()["swinging"]))
	figure.hold(ZeeWeaponIds.FRAG, false, true)
	suite._check("a grenade is held with empty-handed arms", figure.person.hold == GSHumanoidFigure.Hold.NONE)
	suite._check("the reloading flag is kept for the game", figure.reloading_now)
	figure.hold(&"", false, true)
	suite._check("empty hands hide the gun, drop the arms and are never reloading",
			not figure.held.visible and figure.person.hold == GSHumanoidFigure.Hold.NONE and not figure.reloading_now)
	suite._check("describe names what is held", figure.describe().get("holding") == "")
	suite._check("an id the table lacks poses as a rifle and is not remembered",
			ZeeHeldFigure.pose_of(&"no_such_weapon") == ZeeWeaponArtTable.POSE_RIFLE
			and not ZeeHeldFigure._poses.has(&"no_such_weapon"))
	suite._check("a known id's pose is remembered", ZeeHeldFigure._poses.has(ZeeWeaponIds.RIFLE))


## A rebuilt person drops the gun that hung off the old one's hand; the next hold builds it again.
func _rebuilt(figure: ZeeHeldFigure) -> void:
	figure.hold(ZeeWeaponIds.RIFLE, false)
	var before := figure.held
	figure.build(1.8, "")
	suite._check("a rebuild forgets the old gun", figure.held == null and figure.holding == ZeeWeaponIds.RIFLE)
	figure.hold(figure.holding, false)
	suite._check("the next hold builds a new gun on the new person",
			figure.held != null and figure.held != before and figure.person.hold == GSHumanoidFigure.Hold.GUN)


## A game's hooks: the art it lays over the table's, the arms it forces, a hand that holds something else.
func _hooks(hooked: Hooked) -> void:
	hooked.hold(ZeeWeaponIds.RIFLE, false)
	hooked.hold(ZeeWeaponIds.RIFLE, false)
	suite._check("the art hook is asked once per equip, the update hook every hold (%d, %d)" % [hooked.arts, hooked.updates],
			hooked.arts == 1 and hooked.updates == 2)
	hooked.fired(2, ZeeWeaponNet.KIND_SHOT)
	suite._check("a shot kicks the game's hook once however many", hooked.kicks == 1)
	hooked.forced = GSHumanoidFigure.Hold.GUN
	hooked.hold(ZeeWeaponIds.KNIFE, false)
	suite._check("forced arms overrule the weapon's", hooked.person.hold == GSHumanoidFigure.Hold.GUN)
	hooked.forced = ZeeHeldFigure.HOLD_FROM_WEAPON
	hooked.shown = false
	# Mid-switch hiding owns visibility after the hook (zombie-zone's order): with it on, a finished switch shows the
	# gun again, so the hook is checked alone.
	hooked.held.hide_while_switching = false
	hooked.hold(ZeeWeaponIds.RIFLE, false)
	suite._check("a hand holding something else hides the gun and drops the arms",
			not hooked.held.visible and hooked.person.hold == GSHumanoidFigure.Hold.NONE)
	hooked.fired(1, ZeeWeaponNet.KIND_SWING)
	suite._check("a hidden gun neither kicks nor swings", hooked.kicks == 1 and hooked.person.overlay == &"")
