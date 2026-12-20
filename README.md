# One More Shift — AI Prototype (Playtest)

**[Download the Windows installer · v0.3.5.2](https://github.com/weewooo/one-more-shift/releases/download/v0.3.5.2/OneMoreShift-Setup.exe)**

> [!NOTE]
> Choose **OneMoreShift-Setup.exe** on the [v0.3.5.2 release page](https://github.com/weewooo/one-more-shift/releases/tag/v0.3.5.2) to play. GitHub’s source archives omit game assets and cannot run on their own.

> [!IMPORTANT]
> **This is an AI-made prototype for playtesting.** Earlier builds credited **Astra 6.3**. Expect bugs and changes between versions.

Swing onto a factory gallery, slide through a firefight or pull an enemy into range and kick them into a press. Play solo offline or invite a friend. This patch expands Kiln 09, opens new routes through town and woodland, and changes recoil, enemy engagement and duel boundaries.

_The screenshots below show earlier builds. The menus and levels have changed._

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

- **Push** mixes industrial halls and outdoor routes. Chain skillshots for a higher multiplier. **Daily Push** uses a seed based on your local date.
- **Training** lets you practise weapons, slides, wall runs and grappling. Reach hall 5 in Push and finish the run to unlock **Arena**, where you pick upgrades between waves.
- **Zombie** starts you with the Gale P9. Repair damaged windows, watch the floor hatches and look for wall weapons and the random weapon box in Security. Look behind the Foundry furnaces to upgrade your equipped weapon. Upgrades boost payouts. Perk drops expire after 30 seconds. Max Ammo is an instant refill.
- **Kiln 09** has ten unlockable areas. Follow the Foundry through Casting, Smelter, Tool Loft and Quench Works, or take Security through Dispatch, Freight Scale, Switch Room and Kiln Crown. Unlock both rooms on opposite sides to buy a shortcut between them.
- **Route editor** lets you arrange a solo run. Open **Map builder** to connect floor tiles, targets, ramps and raised decks in a local practice course.

## Play online with one friend

1. Install **v0.3.5.2** on both PCs. Both players need an internet connection for the online lobby. Earlier previews may show the same version but use an incompatible protocol. Compare both installers against the checksum below.
2. Choose **Play → Private multiplayer**. The **Nametag** panel saves your display name, callsign, badge and accent colour on this PC. Choose a name you are comfortable sharing. The host chooses a mode. The map selector applies to Training and 1v1.
3. The host selects **Copy code** and shares the six-character invitation privately. The guest selects **Paste**, then **Join**. If guest approval is enabled, the host must accept the request.

**Training** is for movement only. **1v1 Deathmatch** is a revolver duel to five points. **Co-op** pits you against three waves in Training Hall. **Endless Co-op** includes new city and forest routes and adds moving guards, rotating weapon offers and shared supplies. After clearing a hall, meet at the same exit to choose the next route.

**Zombie co-op** gives each player a Gale P9 and a separate wallet. Opened doors and repaired windows help both of you. To revive a downed partner, get within 2.5 metres with a clear line of sight and hold the pickup control for 2.5 seconds. They return with 45 HP. If both players go down, the run ends.

Use **Host co-op** for **Push**, **Daily Push**, **Arena**, **Saved route** or **Saved map**. Push uses a team score and Daily Push follows the host’s calendar. Solo rankings stay separate. The host must unlock Arena in solo Push first. For an editor game, save three eligible halls or a practice course on the host PC. On a shared course, shoot the targets and reach the green finish together.

The menu leaves an online match running. Losing the host ends the session. Restricted networks can block connections. Your partner can see your display name and may see your IP address. Share invites only with people you trust.

For an optional **LAN duel**, a separate host runs the [Windows launcher](source/tools/friends_server.ps1) with the installed game. Follow the installed guide and check the [launcher checksum](source/tools/friends_server.ps1.sha256) first. Use a trusted private network. The direct connection authenticates gameplay data but does not encrypt it.

## Offline play and updates

Solo modes work without an account or an internet connection. Once per session, the title screen checks GitHub for a newer Windows installer. You can also choose **Patch notes → Check releases**. GitHub receives your IP address during the check. Starting with 0.3.5.2, choose **Update** to download a newer installer, check its size and SHA-256 against GitHub, close the game, install the update and restart. Windows may ask for confirmation. On 0.3.5.1 or earlier, run the setup below once to enable this feature. The game never installs updates merely because a check ran.

## Install

Use Windows 10 or 11 x64 with Vulkan-capable graphics. The Laptop preset reduces rendering costs. Performance depends on your hardware.

1. Close the game and download `OneMoreShift-Setup.exe` from the [release page](https://github.com/weewooo/one-more-shift/releases/tag/v0.3.5.2).
2. Compare the SHA-256 below before running the installer. Stop if it differs or Windows reports a threat. Keep Windows security protections enabled.
3. Choose **Install**, then open **One More Shift** from the Start menu. This version shares local saves with earlier builds.

## Verify the installer and inspect the source

The v0.3.5.2 installer is **408,302,837 bytes**. Its SHA-256 is

```text
03c5d77d56ab340a939f9dc123cc5aae4ad875ed842e78b1a88f5defe4b422f5
```

In the download folder, run this PowerShell command and compare the result with the value above. It checks the downloaded file against the published hash. It cannot verify the publisher.

```powershell
(Get-FileHash -LiteralPath .\OneMoreShift-Setup.exe -Algorithm SHA256).Hash
```

Inspect the [game scripts and scenes](source/game/), [test sources](source/tests/) and [C# installer](source/tools/installer/).

### WebRTC source code

The Windows package includes [Godot webrtc-native 1.2.2](https://github.com/godotengine/webrtc-native/tree/1.2.2-stable). Its [dependency list](https://github.com/godotengine/webrtc-native/blob/1.2.2-stable/thirdparty/README.md) identifies these MPL 2.0 components. To obtain the corresponding source, open each pinned revision and choose **Code** then **Download ZIP**.

- [libdatachannel 0.24.6](https://github.com/paullouisageneau/libdatachannel/tree/6b1e2e620f1e37f0eafeee702eaea0043cb305fd)
- [libjuice 1.7.4](https://github.com/paullouisageneau/libjuice/tree/b89c792e3612faf2f12cf35bcc56857313a06be3)

The [Mozilla Public License 2.0](https://www.mozilla.org/MPL/2.0/) applies to these components. See the [third-party notices](source/addons/webrtc/) or the installed licenses folder.

## About the source

- The game uses **Godot 4.8** and GDScript. Start with [project.godot](source/project.godot). The multiplayer [game protocol](source/game/net/wire.gd) is version 7. The lobby service uses a separate compatibility version.
- The source is available for inspection. Models, textures, fonts, audio, compiled libraries, private services and internal test helpers are omitted. Some tests depend on those files or on development-only features.
- See the [asset inventory](source/ASSET_LICENSES.md) and [distribution notices](source/tools/installer/licenses/ASSET_LICENSES.md). Third-party licenses remain in effect. No additional reuse license is granted for the project code.
