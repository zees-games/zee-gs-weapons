extends RefCounted

## zee-gs-weapons' API level. The rule for bumping it is on [GSAddonApi].
##
## LEVEL rises by one for anything a game could call that did not exist before. OLDEST is
## raised to LEVEL when something a game could have called is removed or changes meaning,
## because every pack built before that no longer compiles against this addon.
##
## 2: [method ZeeModelCache.set_asset_root] and [method ZeeModelCache.resolve], which a
## delivered game calls to find its own vendored art. A client shell built before them
## would mount such a pack and then fail to compile its client script.

## 3: [ZeeWeaponCards] (card, stats, BLURB, KIND): what a loadout screen says about a weapon.

## 4: [method ZeeShotFx.play_body_hit] (a confirmed hit drawn on a body the client's physics
## cannot see), [method ZeeShotFx.play_impact], the
## [constant ZeeShotFx.BODY_GROUP] / [constant ZeeShotFx.NOT_BODY_GROUP] groups, and
## [method ZeeViewModel.on_swing], and the `box_magazine` reload part. A game calls them through `has_method` until its shell has them.

## 5: [method ZeeWorldModel.advance], [method ZeeWorldModel.swing], [method ZeeWorldModel.throw],
## [method ZeeWorldModel.action_fraction] and its SWING_KEYS / THROW_KEYS: somebody else's swing
## and throw drawn on their world model.

## 6: [method ZeeWeaponArtTable.model_paths] (the one list of art files a game vendors),
## [constant ZeeWeaponArtTable.ARMS_MODEL], and `validate_models(with_arms)` resolving through
## [method ZeeModelCache.resolve]. The sync tool is `tools/sync-art.sh`.

## 7: [ZeeWeaponViewWarm] (`arts_for(ids)`, `begin(gate, camera, live, arts, threaded, slice_msec)`):
## every game's weapon views built under the loading cover, moved out of Zombie Zone.

## 8: [method ZeeWeaponViewWarm.start_for] (the whole warm in one call when a game builds its
## camera) and [method ZeeViewModel.prewarm_items]; the warm hands each built view's materials to
## the gate's `warm_up`, so their shaders compile under the cover.

## 9: [method ZeeWeaponsStatics.release] (a quitting process or a suite drops the views' static caches).

## 10: [method ZeeWallSlam.release_statics] (the sweep shapes, released through [ZeeWeaponsStatics]).
## 11: [ZeeHeldFigure] (`hold`, `fired`, `pose_of` and the game hooks): somebody else's person with the weapon
## they hold in the right hand, moved out of five games. It extends gs-player-char's [GSPlayerFigure] (API 53).
## 12: ZeeWeaponViewWarm steps the iron-sight measure as gs-weapon 62's `IronSight.measure_job` in the frame's leftover
## budget instead of one 13-85 ms walk inside a build (zee_sight_fit.gd `defer_measure`, `take_deferred`, `store`;
## `cl_sight_job`, default on, `--cl_sight_job=0` keeps the one-call walk). Older gs-weapon keeps the walk.
## 13: [method ZeeWeaponViewWarm.start_split] and [method ZeeWeaponViewWarm.split]: only the held weapons hold the gate,
## the rest are built after it opens (one every few frames, each drawn once by a GSRenderWarmup) and skipped once
## equipped; [member ZeeWeaponViewWarm.deferred] (`cl_weapon_views_deferred`, `--cl_weapon_views_deferred=0`) keeps the old warm.

## 14: [method ZeeWeaponRig.would_idle], [method ZeeWeaponRig.simulate_idle_row] (the idle tick with the posture as a
## packed row, no context built), a server's idle rigs stepped in one call by
## gs-sim's `GSSimRigIdle.run`. Same bits as [method ZeeWeaponRig.simulate_tick].
## 15: [ZeeShotFx] keeps finished tracers, flashes, impacts, marks and flash lights hidden for reuse
## ([member ZeeShotFx.pool_effects], default on; [member ZeeShotFx.pool_max_idle], 0 = unlimited) instead of a
## MeshInstance3D/OmniLight3D built and freed per shot; its describe()["pooled"].
## 16: [ZeeWorldModel] skips its wall probe for a hand past [member ZeeWorldModel.wall_probe_range] (25 m,
## 0 = any distance) of the viewport's camera or outside its view ([member ZeeWorldModel.wall_probe_offscreen]);
## ZeeWorldModel.WallRay.wanted.
## 17: [method ZeeWallSlam.probe_from] takes `sides_if_blocked` (no side rays when nothing obstructs); [method ZeeWallSlam.barrel_turn],
## the per-tick wall shot aim, uses it and casts two rays instead of six on a clear view. Same result.
## 18: [ZeeWeaponRig] extends gs-weapon's [GSWeaponRig] (needs gs-weapon API 75), so a host holds a typed rig and calls
## [method ZeeWeaponRig.simulate_tick], [method ZeeWeaponRig.would_idle] and [method ZeeWeaponRig.current_def] directly; the kept
## previous command is copied in place (no command allocated per tick) and the wall shot reads the def once. Same behaviour.
## 19: [method ZeeWeaponViewWarm.warm_play]: the first shot's flash, shot fx and the play light variants (gs-core 62
## `warm_lights`) for the loading cover's warm-up, one call for every zee weapon game (was a copy in Prop Hunt and Zombie Zone).
## 20: groups.json and `zee_weapon_groups.gd` (`groups_for(ids)`): a web client fetches the models of the weapons its game
## hands out instead of all of them. A model whose group was not fetched fails quietly in [ZeeModelCache]; while
## [method ZeeModelCache.late_pending] the views equip it again once it has come, and the view warm-up waits.
## 21: the triangle loops of zee_own_sight.gd and zee_sight_cut.gd run in gs-sim's `GSSimSightMesh`, with no script loop.
## 22: `view/zee_shot_fx_native.gd` (`native_effects`, default on): gs-sim's `GSSimShotEffects` and `GSSimShells` age and
## draw the shot effects, marks and spent cases where the build has them; a subclass that draws for itself keeps the script.
## 23: [method ZeeViewModel.register_reload_part]: a pack's own magazine (or other reload part), named by an art's
## `reload.part`, in the holder's hand and a watcher's.
## 24: [method ZeeWeaponFinish.reflectance], [method ZeeWeaponFinish.black_surfaces] and [method ZeeWeaponFinish.lift_black]; [ZeeModelCache]
## lifts a model's black surfaces (near-black albedo on full metal) as it first hands it out.
## 25: Gone with the move into GameSpice Sim (needs 1129): zee_sight_native and zee_view_lights; the per-gun lookups of
## ZeeAdsRules, ZeeAttachmentArt.socket_name, ZeeShotFx.impact_kind and takes_marks, ZeeShotLayers.probe,
## ZeeWeaponPose.set_reload_release, ZeeWeaponSound.far_stream, far_for and mode_click_for, ZeeWorldModel.swing, throw
## and muzzle_direction.
const LEVEL := 25
const OLDEST := 25
