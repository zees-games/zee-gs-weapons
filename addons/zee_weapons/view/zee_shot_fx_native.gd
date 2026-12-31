extends "zee_shot_fx_audio.gd"

## The live effects, wall marks and spent cases of [ZeeShotFx], and the gs-sim classes that age, draw and end them:
## `GSSimShotEffects` and `GSSimShells`, row for row with the lists here. There is no script version: without the
## library a shot leaves no effect, mark or case, and everything else about it is unchanged.

const ShotFxPool := preload("zee_shot_fx_pool.gd")

## How long a mark on the world shows, in seconds.
const MARK_LIFE := 8.0

## Keep finished effect nodes hidden for the next shot (zee_shot_fx_pool.gd), at most
## [member pool_max_idle] per pool (0 = unlimited; MAX_LIVE and MAX_MARKS bound it anyway).
@export var pool_effects: bool = true
@export_range(0, 512) var pool_max_idle: int = 0

## What each effect still alive is: {node, life, kind, ...}. gs-sim holds the age.
var _live: Array[Dictionary] = []

## The marks on the world still showing: {node}. See [constant ZeeShotFx.MAX_MARKS].
var _marks: Array[Dictionary] = []

## Spent cases in the air: {node, pos, vel, spin, basis, delay}, as they were thrown. Finished nodes wait,
## hidden, in [member _shell_pool] and are never freed until the carrier is.
var _shells: Array[Dictionary] = []
var _shell_pool: Array[MeshInstance3D] = []
var _pool := ShotFxPool.new(self)  # finished effect meshes and flash lights, see pool_effects

## The gs-sim halves, or null without the library.
var _native_fx: RefCounted
var _native_shells: RefCounted
