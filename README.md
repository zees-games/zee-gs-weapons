![Zee Weapons banner](https://raw.githubusercontent.com/zees-games/zee-gs-weapons/main/docs/banner.png)

Twenty-seven low-poly weapons for GameSpice games, in a bright toy-blaster style: seven melee weapons, four sidearms, nine primaries, five heavies and two grenades. Each one has a first-person view model with arms, a world model, sounds and a tuned profile, and every number below is a default read straight from the pack's data that a game or server can change without touching the pack.

<!-- gen_readme:toc -->
**Contents**

- [Weapons](#weapons)
- [Download / Getting started](#download--getting-started)
- [What's in it](#whats-in-it)
- [What it adds to gs-weapon](#what-it-adds-to-gs-weapon)
- [Using it](#using-it)
- [Requirements](#requirements)
- [Running it](#running-it)
- [Quality and ongoing improvement](#quality-and-ongoing-improvement)
- [Documentation](#documentation)
- [Status](#status)
- [Credits](#credits)
- Weapon pages: [Fists](docs/weapons/fists.md), [Knife](docs/weapons/knife.md), [Shiv](docs/weapons/shiv.md), [Hatchet](docs/weapons/hatchet.md), [Mallet](docs/weapons/mallet.md), [Pickaxe](docs/weapons/pickaxe.md), [Spade](docs/weapons/spade.md), [Dart Pistol](docs/weapons/pistol.md), [Revolver](docs/weapons/revolver.md), [Machine Pistol](docs/weapons/machine_pistol.md), [Derringer](docs/weapons/derringer.md), [SMG](docs/weapons/smg.md), [Carbine](docs/weapons/carbine.md), [Assault Rifle](docs/weapons/rifle.md), [Bullpup](docs/weapons/bullpup.md), [Battle Rifle](docs/weapons/battle_rifle.md), [Burst Rifle](docs/weapons/burst_rifle.md), [Shotgun](docs/weapons/shotgun.md), [Drum Shotgun](docs/weapons/drum_shotgun.md), [Marksman Rifle](docs/weapons/marksman.md), [Sniper Rifle](docs/weapons/sniper.md), [Minigun](docs/weapons/minigun.md), [Launcher](docs/weapons/launcher.md), [Beamer](docs/weapons/beamer.md), [Charge Rifle](docs/weapons/charge_rifle.md), [Frag Grenade](docs/weapons/frag.md), [Sticky Charge](docs/weapons/sticky.md)
- [zee-gs-weapons docs](docs/README.md)
- [Design: what the pack is, and the seams it uses](docs/design.md)
- [History: bugs worth recognising again](docs/history.md)
- [Model candidates for distinct silhouettes](docs/model-candidates.md)
- [What a shot looks and sounds like](docs/shot-fx.md)
- [Testing](docs/testing.md)
- [The view model: placement, orientation, motion and the arms](docs/view-model.md)
<!-- /gen_readme:toc -->

### In GameSpice and Fatal Contact

- **GameSpice:** the pack is published to the Workshop as `gamemann/zee-gs-weapons`. Playlot needs it, and a server lists it in its pack overlay, so players get it with the game or the server and there is nothing to install. Its weapons appear in the spawn menu under Melee, Sidearms, Primary, Heavy and Thrown.
- **Fatal Contact:** FC's own weapons are [fc-weapons](https://github.com/zees-games/fc-weapons). An FC server can add this pack to its overlay for extra weapons, and [zed-gs-weapons](https://github.com/zees-games/zed-gs-weapons) builds on it.
- **Your own Godot game:** link or copy `addons/zee_weapons/` and `assets/` beside gs-weapon and use the code in [Using it](#using-it). Server owners retune any weapon in `cfg/addon/zee_weapons/weapon/<id>.yml`.

The weapons plug into [gs-weapon](https://github.com/gamespice-platform/weapon) (blasters, melee weapons, grenades and fists), with everything a player sees and hears: first-person view models with arms, third-person world models, animation, tracers, sounds and recoil. Games in the [**GameSpice collection**](https://gamespice.net), such as Playlot and [Fatal Contact](https://github.com/zees-games/game-fatal-contact) servers, use it.

The pack has its own headless test suite, but little of it has been in front of real players. Please report anything you run into.

![Studio renders of the pack's weapons](https://raw.githubusercontent.com/zees-games/zee-gs-weapons/main/docs/img/pack.webp)

| Slot | Weapons |
| --- | --- |
| 1 Melee | Fists, Knife, Shiv, Hatchet, Mallet, Pickaxe, Spade |
| 2 Sidearm | Dart Pistol, Revolver, Machine Pistol, Derringer |
| 3 Primary | SMG, Carbine, Assault Rifle, Bullpup, Battle Rifle, Burst Rifle, Shotgun, Drum Shotgun, Marksman Rifle |
| 4 Heavy | Sniper Rifle, Minigun, Launcher, Beamer, Charge Rifle |
| 5 Thrown | Frag Grenade, Sticky Charge |

Every blaster can also bash with the alt-fire button. Weapons differ in how they play, not just in numbers: the knife is the fastest, the mallet hits hardest, the bullpup stays accurate while you move, the beamer rewards keeping aim on a target, and the minigun has no magazine. Seven ammunition types are shared between them.

<!-- gen_readme:summary -->
## Weapons

Each weapon has its own page with full specifications, screenshots and animations.

| | Weapon | Class | Damage | Fire rate |
| --- | --- | --- | --- | --- |
| <a href="docs/weapons/fists.md"><img src="https://raw.githubusercontent.com/zees-games/zee-gs-weapons/main/docs/media/fists/idle.webp" width="160" alt="Fists"></a> | [Fists](docs/weapons/fists.md) | Melee | 22 | one swing every 0.5 s |
| <a href="docs/weapons/knife.md"><img src="https://raw.githubusercontent.com/zees-games/zee-gs-weapons/main/docs/img/knife_thumb.webp" width="160" alt="Knife"></a> | [Knife](docs/weapons/knife.md) | Melee | 45 | one swing every 0.41 s |
| <a href="docs/weapons/shiv.md"><img src="https://raw.githubusercontent.com/zees-games/zee-gs-weapons/main/docs/img/shiv_thumb.webp" width="160" alt="Shiv"></a> | [Shiv](docs/weapons/shiv.md) | Melee | 34 | one swing every 0.31 s |
|  | [Hatchet](docs/weapons/hatchet.md) | Melee | 62 | one swing every 0.75 s |
|  | [Mallet](docs/weapons/mallet.md) | Melee | 85 | one swing every 1.09 s |
|  | [Pickaxe](docs/weapons/pickaxe.md) | Melee | 68 | one swing every 0.86 s |
|  | [Spade](docs/weapons/spade.md) | Melee | 56 | one swing every 0.7 s |
| <a href="docs/weapons/pistol.md"><img src="https://raw.githubusercontent.com/zees-games/zee-gs-weapons/main/docs/img/pistol_thumb.webp" width="160" alt="Dart Pistol"></a> | [Dart Pistol](docs/weapons/pistol.md) | Pistol | 20 | one shot every 0.16 s |
| <a href="docs/weapons/revolver.md"><img src="https://raw.githubusercontent.com/zees-games/zee-gs-weapons/main/docs/img/revolver_thumb.webp" width="160" alt="Revolver"></a> | [Revolver](docs/weapons/revolver.md) | Pistol | 46 | one shot every 0.42 s |
| <a href="docs/weapons/machine_pistol.md"><img src="https://raw.githubusercontent.com/zees-games/zee-gs-weapons/main/docs/img/machine_pistol_thumb.webp" width="160" alt="Machine Pistol"></a> | [Machine Pistol](docs/weapons/machine_pistol.md) | Pistol | 13 | 960 rpm |
| <a href="docs/weapons/derringer.md"><img src="https://raw.githubusercontent.com/zees-games/zee-gs-weapons/main/docs/img/derringer_thumb.webp" width="160" alt="Derringer"></a> | [Derringer](docs/weapons/derringer.md) | Pistol | 62 | one shot every 0.67 s |
| <a href="docs/weapons/smg.md"><img src="https://raw.githubusercontent.com/zees-games/zee-gs-weapons/main/docs/img/smg_thumb.webp" width="160" alt="SMG"></a> | [SMG](docs/weapons/smg.md) | SMG | 16 | 768 rpm |
| <a href="docs/weapons/carbine.md"><img src="https://raw.githubusercontent.com/zees-games/zee-gs-weapons/main/docs/img/carbine_thumb.webp" width="160" alt="Carbine"></a> | [Carbine](docs/weapons/carbine.md) | Assault rifle | 21 | 640 rpm |
| <a href="docs/weapons/rifle.md"><img src="https://raw.githubusercontent.com/zees-games/zee-gs-weapons/main/docs/img/rifle_thumb.webp" width="160" alt="Assault Rifle"></a> | [Assault Rifle](docs/weapons/rifle.md) | Assault rifle | 23 | 640 rpm |
| <a href="docs/weapons/bullpup.md"><img src="https://raw.githubusercontent.com/zees-games/zee-gs-weapons/main/docs/img/bullpup_thumb.webp" width="160" alt="Bullpup"></a> | [Bullpup](docs/weapons/bullpup.md) | Assault rifle | 20 | 768 rpm |
| <a href="docs/weapons/battle_rifle.md"><img src="https://raw.githubusercontent.com/zees-games/zee-gs-weapons/main/docs/img/battle_rifle_thumb.webp" width="160" alt="Battle Rifle"></a> | [Battle Rifle](docs/weapons/battle_rifle.md) | Battle rifle | 36 | one shot every 0.2 s |
| <a href="docs/weapons/burst_rifle.md"><img src="https://raw.githubusercontent.com/zees-games/zee-gs-weapons/main/docs/img/burst_rifle_thumb.webp" width="160" alt="Burst Rifle"></a> | [Burst Rifle](docs/weapons/burst_rifle.md) | Assault rifle | 24 | one shot every 0.25 s |
| <a href="docs/weapons/shotgun.md"><img src="https://raw.githubusercontent.com/zees-games/zee-gs-weapons/main/docs/img/shotgun_thumb.webp" width="160" alt="Shotgun"></a> | [Shotgun](docs/weapons/shotgun.md) | Shotgun | 12 x 9 | one shot every 0.8 s |
| <a href="docs/weapons/drum_shotgun.md"><img src="https://raw.githubusercontent.com/zees-games/zee-gs-weapons/main/docs/img/drum_shotgun_thumb.webp" width="160" alt="Drum Shotgun"></a> | [Drum Shotgun](docs/weapons/drum_shotgun.md) | Shotgun | 8 x 7 | one shot every 0.31 s |
| <a href="docs/weapons/marksman.md"><img src="https://raw.githubusercontent.com/zees-games/zee-gs-weapons/main/docs/img/marksman_thumb.webp" width="160" alt="Marksman Rifle"></a> | [Marksman Rifle](docs/weapons/marksman.md) | Marksman rifle | 58 | one shot every 0.33 s |
| <a href="docs/weapons/sniper.md"><img src="https://raw.githubusercontent.com/zees-games/zee-gs-weapons/main/docs/img/sniper_thumb.webp" width="160" alt="Sniper Rifle"></a> | [Sniper Rifle](docs/weapons/sniper.md) | Sniper rifle | 118 | one shot every 1.33 s |
| <a href="docs/weapons/minigun.md"><img src="https://raw.githubusercontent.com/zees-games/zee-gs-weapons/main/docs/img/minigun_thumb.webp" width="160" alt="Minigun"></a> | [Minigun](docs/weapons/minigun.md) | Heavy | 11 | 1280 rpm |
| <a href="docs/weapons/launcher.md"><img src="https://raw.githubusercontent.com/zees-games/zee-gs-weapons/main/docs/img/launcher_thumb.webp" width="160" alt="Launcher"></a> | [Launcher](docs/weapons/launcher.md) | Launcher | 32 | one shot every 0.86 s |
| <a href="docs/weapons/beamer.md"><img src="https://raw.githubusercontent.com/zees-games/zee-gs-weapons/main/docs/img/beamer_thumb.webp" width="160" alt="Beamer"></a> | [Beamer](docs/weapons/beamer.md) | Energy | 9 | 960 rpm |
|  | [Charge Rifle](docs/weapons/charge_rifle.md) | Energy | 105 | one shot every 0.67 s |
| <a href="docs/weapons/frag.md"><img src="https://raw.githubusercontent.com/zees-games/zee-gs-weapons/main/docs/img/frag_thumb.webp" width="160" alt="Frag Grenade"></a> | [Frag Grenade](docs/weapons/frag.md) | Grenade | 115 splash | one throw every 1 s |
| <a href="docs/weapons/sticky.md"><img src="https://raw.githubusercontent.com/zees-games/zee-gs-weapons/main/docs/img/sticky_thumb.webp" width="160" alt="Sticky Charge"></a> | [Sticky Charge](docs/weapons/sticky.md) | Grenade | 135 splash | one throw every 1 s |

*Rates are the time between shots and ignore reloading; rpm is the cyclic rate of an automatic weapon.*
<!-- /gen_readme:summary -->

## Download / Getting started

This is a content pack for a GameSpice game, not a standalone download. Install [Godot 4.7+](https://godotengine.org/download), then let [gs-bootstrap](https://github.com/gamespice-platform/bootstrap) clone the game and link this pack into it:

```bash
git clone https://github.com/gamespice-platform/bootstrap.git
cd bootstrap
./bootstrap.sh
```

A ready-to-play bundle is not available yet; it is planned with the games' next release.

## What's in it

| What | Count | Which |
| --- | --- | --- |
| Weapons (`provides.json`) | 27 |  |

## What it adds to gs-weapon

gs-weapon decides when a weapon fires, reloads and switches, but draws nothing. This pack is the part you see and hear.

| Class | What it does |
| --- | --- |
| `ZeeWeaponPack` | The twenty-seven weapons, tuned in ticks. A dedicated server can validate them at boot with no art installed. |
| `ZeeWeaponArtTable` | The only file that knows a filename. Weapons are named by role, so swapping art means editing this one table. |
| `ZeeViewModel` | The weapon in your own hands: gloved hands round the grip, sway, bob, recoil, draw and reload animations. `aim(held)` brings it up to the eye along an iron sight, and reports a zoom for the camera. The sniper, marksman rifle, bullpup and charge rifle use a scope overlay (`ZeeScopeOverlay`). Aiming is set per weapon in the art table. See [docs/view-model.md](docs/view-model.md). |
| `ZeeWorldModel` | The weapon in somebody else's hands. |
| `ZeeWeaponPose` | The animation maths, with no nodes, so tests can check it. |
| `ZeeShotFx` | Tracer, muzzle flash, impact effects and the shot sound. Never built on a server. |
| `ZeeWeaponSound` | A sound for each kind of weapon, generated on first use. The pack ships no audio files; `ZeeWeaponSound.set_stream(id, stream)` replaces any of them with a recording. |
| `ZeeWeaponNet` | Four small replicated fields on top of gs-weapon's, so other players see your gun fire and reload. |
| `ZeeWeaponRig` | The one node a game adds per player. It sets up everything above. |

## Using it

Copy `addons/zee_weapons/` and `assets/` into your project, next to `gs_core`, `gs_combat` and `gs_weapon`, and enable the plugin.

```gdscript
var rig := ZeeWeaponRig.new()
rig.role = ZeeWeaponRig.Role.LOCAL
rig.authority = true                       # false on a client that only predicts
rig.view_model_ref = GSNodeRef.of_path(view_model.get_path())
player.add_child(rig)
rig.setup()

rig.give(ZeeWeaponIds.RIFLE)
rig.give(ZeeWeaponIds.KNIFE)
```

Once per simulation tick:

```gdscript
var outcome := rig.simulate_tick(command, tick)

for shot in outcome.shots:
    combat.resolve(shot)                   # gs-combat, on the authority only
```

Once per rendered frame, for sway, bob and the camera's share of the recoil:

```gdscript
rig.drive_view(Vector2(yaw, pitch), speed, on_floor, crouched)

var punch := rig.view_punch()              # degrees: pitch up, and yaw
fps_view.external_angles = Vector3(punch.x, punch.y, 0.0)
```

Add the punch to the camera after your controller has positioned it. Do not add it to the command's angles: the shot has already gone where the command pointed.

Tracers, flashes, impacts and sounds come with the rig. Set `rig.effects = false` if your game draws its own from the `used` signal. The rig finds the player through `GSWeaponPlayerBridge`, which names no player or netcode class, so it works with gs-player or your own.

### Networking

```gdscript
# On the carrier's replicated object, once:
var specs := ZeeWeaponNet.all_specs()      # gs-weapon's three fields, plus this pack's four

# On the authority, every tick after simulating:
rig.pull_net(replicated)

# On a watcher, every snapshot:
_seen = ZeeWeaponNet.apply(replicated, world_model, _seen)["seq"]
```

A watcher's world model plays the flash, tracer and sound each time the shot counter moves. It stays quiet if the carrier's first-person rig is on the same machine. Ammunition is sent only to the weapon's owner; that a shot happened is sent to everybody.

### Rollback

`rig.snapshot()` and `rig.restore()` save and restore the arsenal, the bash cooldown, the charge and the previous command's buttons. Wrap a reconciliation replay in `rig.begin_replay()` and `rig.end_replay()` so nothing is drawn twice.

### Adding a second weapon pack

Another pack adds its weapons to this one, so every rig, world model and loot table in a game gets them with no change to the game:

```gdscript
ZeeWeaponPack.add_source(&"my_pack", Callable(MyPack, &"weapons"))
ZeeWeaponArtTable.add_source(&"my_pack", Callable(MyPack, &"art"))
ZeeWeaponSound.set_class(&"my_rifle", ZeeWeaponSound.RIFLE)
```

Pass static methods as above, not lambdas: a lambda kept by zee outlives its script and the game crashes at quit. An id this pack already has stays this pack's (the other is skipped with a warning). `remove_source(&"my_pack")` takes a pack out. [zed-gs-weapons](https://github.com/zees-games/zed-gs-weapons) does this.

## Requirements

Godot 4.7+, plus [gs-core](https://github.com/gamespice-platform/core), [gs-combat](https://github.com/gamespice-platform/combat) and [gs-weapon](https://github.com/gamespice-platform/weapon). gs-net, gs-player and gs-player-controller are used if present; `ZeeHeldFigure` (somebody else's person holding the weapon) extends gs-player-char's `GSPlayerFigure`, so a game that uses it needs gs-player-char API 53. It runs on desktop, mobile and the browser from one build.

## Running it

The easiest way to get the pack and its addons is [gs-bootstrap](https://github.com/gamespice-platform/bootstrap) (`./bootstrap.sh`, then `cd projects/zee-gs-weapons`).

| Command | What it does |
| --- | --- |
| `./game.sh` | A firing range you can walk around, holding every weapon |
| `./game.sh play -- --weapon smg --fire --capture /tmp/smg` | The range firing on its own, saving six frames from the first shot |
| `./game.sh test` | Check every script and run the test suite |
| `./game.sh shot --rack` | Every weapon at once, with a marker on each muzzle |
| `./game.sh help` | All options |

In the range: WASD to move, mouse to look, left click to fire, right click to bash, R to reload, 1 to 5 for slots, Q for the last weapon, the wheel to cycle, F1 to print the rig's state, N to cycle fire modes on guns that declare `fire_modes`.

<!-- gen_readme:quality -->
## Quality and ongoing improvement

The models, textures, animations, sounds and maps in this pack are improved automatically and recursively by AI agents. [Nightly](https://github.com/gamemann/nightly) keeps a board of improvement items. Agents pick up an item, make the change, render fresh frames and check them with a visual judge. Judge findings become new items, and the loop repeats until the result is production quality. Improvements ship as new pack versions, and the screenshots in this README are re-shot each time. Some assets are still low quality today.
<!-- /gen_readme:quality -->

## Documentation

- [`docs/design.md`](docs/design.md): touching the split between documents and art, ids and roles, tick durations, the bash, the rig's counting and snapshot, the carrier, replication,...
- [`docs/history.md`](docs/history.md): a bug that "cannot be happening"; what this pack found and how it looked.
- [`docs/model-candidates.md`](docs/model-candidates.md): Researched 2026-10-15 for nightly item fgr-weapons-unique-1.
- [`docs/shot-fx.md`](docs/shot-fx.md): touching tracers, flashes, impacts, the baked sounds, reload sounds, or the range's capture.
- [`docs/testing.md`](docs/testing.md): adding a check, believing a green run, or rendering the pack.
- [`docs/view-model.md`](docs/view-model.md): touching anything drawn in first person: the muzzle, orientation, the pose and recoil, aiming and the scope, the hands' lens, hip poses, the arms,...

## Status

- This pack is still a big work in progress and in development. A lot of it works, but it is not ready for general release or use yet.
- [GameSpice](https://gamespice.net) and the games together are now over 1.5 million lines of code as a whole. There is a lot to it, and that is a big part of why things take time.
- It is developed by one person right now, [gamemann](https://github.com/gamemann).
- Expect rough edges, crashes and breaking changes.
- Report problems on the [issue tracker](https://github.com/zees-games/zee-gs-weapons/issues).

## Credits

The twelve real-world guns are rebuilt by `blender -b --python art-src/guns/build.py` (one recipe per gun in `guns.py`). Parts are cut, reshaped and joined with modelled handguards, barrels, sights and magazines, so no gun is any one source model. Which parts each gun takes is in `assets/low-poly-guns/LICENSE.txt`. Each kit's licence is next to its files in `assets/`.

| Asset | Author / source | Licence |
| --- | --- | --- |
| Twelve real-world guns (parts) | [Quaternius](https://quaternius.com), [Ultimate Low Poly Guns Pack](https://opengameart.org/content/low-poly-guns-pack) | CC0 1.0 |
| Gun attachments (clips, scopes, silencers), foam darts, range targets | [Kenney](https://kenney.nl/assets/blaster-kit), Blaster Kit | CC0 1.0 |
| Melee weapons, ammunition | [Kenney](https://kenney.nl), Weapon Pack and Survival Kit | CC0 1.0 |
| Blocky arms (third style) | [Kenney](https://kenney.nl), Blocky Characters | CC0 1.0 |
| First-person arm (`assets/arms/arms-rigged.glb`) | para, [fps arms (rigged only)](https://opengameart.org/content/fps-arms-rigged-only), reshaped by `art-src/arms/build_arms.py`; changes in `assets/arms/LICENSE-fps-arms-para.txt` | CC0 1.0 |
| Fire-mode selector clicks | TMC: synthesised in `zee_weapon_sound.gd` | MIT |
| Code | TMC | MIT, see [LICENSE](LICENSE) |
