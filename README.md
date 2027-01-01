# One More Shift — AI Prototype (Playtest)

**[Download the Windows installer · v0.4.5](https://github.com/weewooo/one-more-shift/releases/download/v0.4.5/OneMoreShift-Setup.exe)**

> [!NOTE]
> Choose **OneMoreShift-Setup.exe** on the [v0.4.5 release page](https://github.com/weewooo/one-more-shift/releases/tag/v0.4.5) to play. GitHub’s source archives omit game assets and cannot run on their own.

> [!IMPORTANT]
> **This is an AI-made prototype for playtesting.** Earlier builds credited **Astra 6.3**. Expect bugs and changes between versions.

Swing onto a factory gallery, slide through a firefight or pull an enemy into range and kick them into a press. Play solo offline or invite a friend.

## Push in 0.4.5

Follow the yellow line past the ship in the dry dock. In the garage, take the stairs on the left or run up the ramp on the right. The game now prepares the hook marker before combat and spends less time updating inactive enemy physics.

| Dry dock | Parking garage |
|---|---|
| ![A marked path beside the ship and two gantry cranes](images/045-drydock.jpg) | ![Stairs and a ramp lead to the upper parking deck](images/045-garage.jpg) |

### More screenshots from earlier builds

![Hook and kick in the factory](images/hook-kick.jpg)

| Title screen | Firefight in the hall |
|---|---|
| ![Title screen in the warehouse](images/title.jpg) | ![Assault rifle against enemies between the vans](images/firefight.jpg) |
| **Weapon bench** | **Loadout** |
| ![Weapon bench with the Harrow AR-7 and muzzle attachments](images/weapon-bench.jpg) | ![Loadout screen with the Wasp S9](images/loadout.jpg) |
| **Training wall run** | **City gallery** |
| ![Training hall with a wall-run surface and targets](images/training.jpg) | ![Stairs to the city gallery](images/courtyard.jpg) |

## Why this playtest exists

Tell us where you got stuck, what felt satisfying and what you would change. For bugs, include the version, mode and steps to reproduce in [Issues](https://github.com/weewooo/one-more-shift/issues). Remove names, invite codes and network addresses from screenshots and logs.

## Features

- **Push** is an endless run straight through halls and yards, with hunters, gun lockers and scarce ammunition. The way leads through factories, rooftops, an old town, a desert and a canyon. **Roaming** drops you into a first open world. Chain skillshots for a higher multiplier. **Daily Push** uses a seed based on your local date.
- **Training** lets you practise weapons, slides, wall runs and grappling. Reach hall 5 in Push and finish the run to unlock **Arena**, where you pick upgrades between waves.
- **Zombie** takes place at Calder Freight. Open doors, switch on the power, buy up to four perks, try the supply crate, refit weapons, ride a zip line and lure the horde through traps. Some rounds bring a job for extra points, a blackout or gas that a grenade sets on fire. Every round brings more and faster infected, and every tenth brings the Bloom Tyrant.
- **The hook.** Tap to pull an enemy in. Hold to lift and steer him, let go to throw him. There is no hook in Zombie.
- **Loadout** is one screen for two guns with sights, parts and skins. Some guns and all skins are unlocked with wages from your runs or with challenges.
- **Route editor** lets you arrange a solo run. Open **Map builder** to connect floor tiles, targets, ramps and raised decks in a local practice course.

## Play with a friend

1. Install **v0.4.5** on both PCs. Players on 0.4.4 and earlier cannot join. Both need an internet connection.
2. The host opens **Play**, chooses a mode and then **With a friend**, or **1 v 1**, and sends the invitation with the six-character code.
3. The friend selects **Join a friend**, pastes or types the code and presses **Join**. In the room the friend presses **I am ready** and the host **Start**.

For two, it is the same game as alone: Push, Daily Push, Zombie, Arena and the route or map the host has saved. **1 v 1** is a revolver duel, the first to five kills wins. Roaming and Training are only alone.

If the line breaks, your place is kept for 60 seconds. If the host leaves, the match ends. Restricted networks can block connections. Your friend can see your display name and may see your IP address. Share codes only with people you trust.

## Offline play and updates

Solo modes work without an account or an internet connection. Once per session, the title screen checks GitHub for a newer Windows installer. You can also choose **Patch notes → Check releases**. GitHub receives your IP address during the check. Starting with 0.3.5.2, choose **Update** to download a newer installer, check its size and SHA-256 against GitHub, close the game, install the update and restart. Windows may ask for confirmation. On 0.3.5.1 or earlier, run the setup below once to enable this feature. The game never installs updates merely because a check ran.

## Install

Use Windows 10 or 11 x64 with Vulkan-capable graphics. The Laptop preset reduces rendering costs. Performance depends on your hardware.

1. Close the game and download `OneMoreShift-Setup.exe` from the [release page](https://github.com/weewooo/one-more-shift/releases/tag/v0.4.5).
2. Compare the SHA-256 below before running the installer. Stop if it differs or Windows reports a threat. Keep Windows security protections enabled.
3. Choose **Install**, then open **One More Shift** from the Start menu. This version shares local saves with earlier builds.

## Verify the installer and inspect the source

The v0.4.5 installer is **465,268,998 bytes**. Its SHA-256 is

```text
b340a17d7bec6a2f4d456481306897cd2ace87858610eaaa780c3d1fe2e52b36
```

In the download folder, run this PowerShell command and compare the result with the value above. It checks the downloaded file against the published hash. It cannot verify the publisher.

```powershell
(Get-FileHash -LiteralPath .\OneMoreShift-Setup.exe -Algorithm SHA256).Hash
```

The main branch shows work in progress. For the code that matches the Windows installer, see the [v0.4.5 source snapshot](https://github.com/weewooo/one-more-shift/tree/v0.4.5/source).

Inspect the [game scripts and scenes](source/game/), [test sources](source/tests/) and [C# installer](source/tools/installer/).

### WebRTC source code

The Windows package includes [Godot webrtc-native 1.2.2](https://github.com/godotengine/webrtc-native/tree/1.2.2-stable). Its [dependency list](https://github.com/godotengine/webrtc-native/blob/1.2.2-stable/thirdparty/README.md) identifies these MPL 2.0 components. To obtain the corresponding source, open each pinned revision and choose **Code** then **Download ZIP**.

- [libdatachannel 0.24.6](https://github.com/paullouisageneau/libdatachannel/tree/6b1e2e620f1e37f0eafeee702eaea0043cb305fd)
- [libjuice 1.7.4](https://github.com/paullouisageneau/libjuice/tree/b89c792e3612faf2f12cf35bcc56857313a06be3)

The [Mozilla Public License 2.0](https://www.mozilla.org/MPL/2.0/) applies to these components. See the [third-party notices](source/addons/webrtc/) or the installed licenses folder.

## About the source

- The game uses **Godot 4.8** and GDScript. Start with [project.godot](source/project.godot). The multiplayer [game protocol](source/game/net/wire.gd) is version 16. The lobby service uses a separate compatibility version.
- The source is available for inspection. Models, textures, fonts, audio, compiled libraries, private services and internal test helpers are omitted. Some tests depend on those files or on development-only features.
- See the [asset inventory](source/ASSET_LICENSES.md) and [distribution notices](source/tools/installer/licenses/ASSET_LICENSES.md). Third-party licenses remain in effect. No additional reuse license is granted for the project code.
