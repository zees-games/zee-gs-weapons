extends RefCounted

## The suite's idle-lane section: a server rig's idle tick taken three ways, [method ZeeWeaponRig.simulate_tick] with no
## context, [method ZeeWeaponRig.simulate_idle_row] with the posture as a row, and [method ZeeWeaponRig.idle_batch] joined
## to gs-sim's `GSSimWeaponIdleBatch` (the row lane where the library is missing), on one seeded stream of commands and
## postures: the three must agree to the bit. Reports through `_begin`/`_check`/`_end`.

const CHECKS := 4
const ROW := 10
const BATCH := &"GSSimWeaponIdleBatch"


## A carrier that answers `component` and `motion` the way gs-weapon's player bridge asks, with a posture set per tick.
class Carrier extends Node3D:
	var posture: Dictionary = {}

	func component(_type: StringName) -> Object:
		return self

	func motion() -> Dictionary:
		return posture

	func still() -> bool:
		return GSWeaponPlayerBridge.still_for(self)


var suite: Node


func _init(host: Node) -> void:
	suite = host


func _posture_at(tick: int, rng: RandomNumberGenerator) -> Dictionary:
	match (tick / 30) % 6:
		1: return {"speed": rng.randf_range(0.5, 4.0), "on_floor": true}
		2: return {"speed": 7.0, "on_floor": true, "sprinting": true}
		3: return {"speed": 0.0, "on_floor": true, "crouched": true}
		4: return {"speed": 3.0, "on_floor": false}
		5: return {"speed": 2.0, "on_floor": true, "sliding": rng.randf() < 0.5}
	return {"speed": 0.0, "on_floor": true}


## gs-weapon's posture row for [param p] at [param tick] (what [method GSWeaponPlayerBridge.posture_for] makes of it),
## then the still flag, into [param into] at [param at].
static func _fill(into: PackedFloat64Array, at: int, p: Dictionary, tick: int, still: bool) -> void:
	into[at] = float(p.get("speed", 0.0))
	into[at + 1] = 0.0 if bool(p.get("on_floor", true)) else 1.0
	into[at + 2] = 1.0 if bool(p.get("crouched", false)) else 0.0
	into[at + 3] = 0.0
	into[at + 4] = 1.0 if bool(p.get("sliding", false)) else 0.0
	into[at + 5] = 1.0 if bool(p.get("sprinting", false)) else 0.0
	into[at + 6] = 1.0 if bool(p.get("wall_running", false)) else 0.0
	into[at + 7] = tick
	into[at + 8] = -1.0
	into[at + 9] = 1.0 if still else 0.0


func _make() -> Array:
	var carrier := Carrier.new()
	suite.add_child(carrier)
	var rig := ZeeWeaponRig.new()
	rig.role = ZeeWeaponRig.Role.SERVER
	rig.authority = true
	rig.tick_rate = ZeeWeaponPack.TICK_RATE
	rig.player_ref = GSNodeRef.of_path(^"..")
	carrier.add_child(rig)
	var _setup: GSResult = rig.setup()
	var _given: Variant = rig.give_everything()
	rig.arsenal.select(ZeeWeaponIds.SLOT_PRIMARY, 0)
	rig.arsenal.spread_rules = GSWeaponSpreadRules.new()
	rig.arsenal.spread_rules.enabled = true
	rig.arsenal.spread_rules.recovery = 40.0
	rig.arsenal.crosshair_cone = false
	rig.arsenal.idle_still = carrier.still
	return [carrier, rig]


static func _same(a: ZeeWeaponRig, b: ZeeWeaponRig, want: GSWeaponOutcome, got: GSWeaponOutcome) -> bool:
	return want.used == got.used and want.kind == got.kind and want.shots.size() == got.shots.size() \
		and var_to_str(a.snapshot()) == var_to_str(b.snapshot()) and a.arsenal.spread_now() == b.arsenal.spread_now()


func run() -> void:
	suite._begin("a server rig's idle tick: plain, as a row and batched agree")
	var plain := _make()
	var row := _make()
	var batched := _make()
	var plain_rig: ZeeWeaponRig = plain[1]
	var row_rig: ZeeWeaponRig = row[1]
	var batch_rig: ZeeWeaponRig = batched[1]
	var native: Object = ClassDB.instantiate(BATCH) if ClassDB.class_exists(BATCH) else null

	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var rows := PackedFloat64Array()
	rows.resize(ROW)
	var one := PackedFloat64Array()
	one.resize(ROW - 1)
	var entries: Array = []
	var row_same := true
	var batch_same := true
	var idle := 0
	var joined := 0

	for tick in range(1200):
		var command := GSWeaponCommand.new()
		if (tick / 45) % 3 == 0:
			command.set_button(GSWeaponCommand.BUTTON_ATTACK, rng.randf() < 0.7)
			command.set_button(GSWeaponCommand.BUTTON_RELOAD, rng.randf() < 0.03)
			command.slot = rng.randi_range(1, 4) if rng.randf() < 0.04 else 0
		var p := _posture_at(tick, rng)
		for c: Array in [plain, row, batched]:
			(c[0] as Carrier).posture = p
		var still := (plain[0] as Carrier).still()

		var want := plain_rig.simulate_tick(command, tick)
		var by_row: GSWeaponOutcome
		var by_batch: GSWeaponOutcome
		if row_rig.would_idle(command):
			idle += 1
			_fill(rows, 0, p, tick, still)
			for i in range(ROW - 1):
				one[i] = rows[i]
			by_row = row_rig.simulate_idle_row(command.duplicate_command(), tick, one, still)
		else:
			by_row = row_rig.simulate_tick(command.duplicate_command(), tick)

		if batch_rig.would_idle(command):
			entries.clear()
			by_batch = batch_rig.idle_batch(command.duplicate_command(), tick, entries, 0) if native != null else null
			if by_batch != null:
				joined += 1
				var declined: PackedInt32Array = native.call(&"run", entries, rows, ROW)  # perf-lint: allow dynamic_call a native class reached by name, in a suite
				if not declined.is_empty():
					batch_rig.idle_batch_declined()
			else:
				by_batch = batch_rig.simulate_idle_row(command.duplicate_command(), tick, one, still)
		else:
			by_batch = batch_rig.simulate_tick(command.duplicate_command(), tick)

		if row_same and not _same(plain_rig, row_rig, want, by_row):
			row_same = false
			print("   row lane differs at tick %d: %s vs %s" % [tick, plain_rig.snapshot(), row_rig.snapshot()])
		if batch_same and not _same(plain_rig, batch_rig, want, by_batch):
			batch_same = false
			print("   batch lane differs at tick %d: %s vs %s" % [tick, plain_rig.snapshot(), batch_rig.snapshot()])

	suite._check("the row lane agrees with the plain idle tick on every tick", row_same)
	suite._check("the batch lane agrees with the plain idle tick on every tick", batch_same)
	suite._check("and the idle path ran for much of the stream (%d ticks)" % idle, idle > 300)
	if native != null:
		suite._check("with the library the batch joined most idle ticks (%d of %d)" % [joined, idle], joined * 2 > idle)
	else:
		suite._check("without the library nothing joined a batch", joined == 0)

	suite._cleanup(plain[0])
	suite._cleanup(row[0])
	suite._cleanup(batched[0])
	suite._end()
