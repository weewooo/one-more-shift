# One More Shift — AI Prototype (Playtest)

**[Download the latest Windows installer · v0.3.4.1 · 405 MB](https://github.com/weewooo/one-more-shift/releases/download/v0.3.4.1/OneMoreShift-Setup.exe)**

> [!NOTE]
> To play, download **OneMoreShift-Setup.exe** from the [multiplayer playtest release](https://github.com/weewooo/one-more-shift/releases/tag/v0.3.4.1). GitHub’s **Source code** ZIP and tar.gz archives contain code only. The README inside the v0.3.4.1 archives still links to the older offline installer. Use the [current README on main](https://github.com/weewooo/one-more-shift/blob/main/README.md) for the correct download and checksum.

> [!IMPORTANT]
> **This is an AI-made prototype, built for playtesting.**
> The whole game — code, scenes, levels, menus and the installer — was vibe-coded with the AI model **Astra 6.3**. It was not written or designed by hand.
> It is not a finished or commercial game. Expect bugs, rough edges, placeholder content and big changes between builds.

**This build focuses on the private multiplayer preview.** Play this Windows FPS solo offline or invite a friend for a private online match. Swing up to the factory gallery, take the alley through the city, chain skillshots for your multiplier — and pull an enemy in with the hook to kick them into the press at just the right moment.

![Hook and kick: an enemy gets pulled in and kicked into the barrels](images/hook-kick.jpg)

| Title screen | Firefight in the hall |
|---|---|
| ![Title screen in the warehouse](images/title.jpg) | ![Assault rifle against enemies between the vans](images/firefight.jpg) |
| **Weapon bench** | **Loadout** |
| ![Weapon bench with the Harrow AR-7 and muzzle attachments](images/weapon-bench.jpg) | ![Loadout screen with the Wasp S9](images/loadout.jpg) |
| **Training: wall run** | **City side gallery** |
| ![Training hall with the wall-run wall and targets](images/training.jpg) | ![Stairs up to the gallery with the city behind](images/courtyard.jpg) |

## Why this exists: playtest

This build is here so people can play it and say what works and what does not. Feedback is welcome in [Issues](https://github.com/weewooo/one-more-shift/issues): bugs, crashes, performance, what felt good, what felt bad.

## Features

- Modes: **Push**, **Daily Push** (same layout for everyone all day), **Arena** and **Training**
- Eight weapons, including a burst carbine, a marksman rifle and a heavy automatic
- Movement: slide, wall run and a grappling hook
- Skillshots and combo chains feed a score multiplier
- **Survival** is an early solo test. You start with your solo loadout in one warehouse with two side areas, Foundry and Security. Weapons bought from the wall come with one loaded magazine. There is no Max Ammo pickup yet. More fixes are in development.
- **Route editor** lets you arrange rooms for a solo run.

## Play online with one friend

1. Install **v0.3.4.1** on both PCs. Both players need internet and matching game versions.
2. On both PCs, choose **Play › Private multiplayer**.
3. The host chooses **Training** for movement only, **1v1 Deathmatch**, **Co-op** for three waves in Training Hall, or **Endless Co-op**. The map selector applies to Training and 1v1.
4. The host selects **Copy code** and sends the six-character code privately. The other player enters it or selects **Paste**, then **Join**.

The session starts when the second player joins. Online combat uses revolvers. The first player to five points wins a duel. Enemies in co-op defend fixed positions. Opening the menu leaves the online match running. If the host leaves, the match ends. To play again, host a new session and share the new code. This is a playtest. Restricted networks can block peer or relay connections. Game states may fall out of sync.

## Offline play and updates

Solo modes work without an internet connection or an account. Once per session, the title screen silently checks this repository’s public GitHub releases. If a newer installer is available, the update button opens its release page. You choose whether to download and install it. A failed check leaves solo play available.

## Install

1. Download `OneMoreShift-Setup.exe` from the [release](https://github.com/weewooo/one-more-shift/releases/tag/v0.3.4.1).
2. Verify the SHA-256 below before running the installer. This build is unsigned. Stop if the hash differs or Windows reports a threat. Keep Windows security protections enabled.
3. Follow the installer and start **One More Shift** from the Start menu. Avoid shortcuts or launch arguments from other people. This playtest includes diagnostic options that can write files.

Requirements: Windows 10 or 11 (64-bit) and a graphics card with Vulkan or DirectX 12 support.

## Verify the installer and inspect the source

- **Read the code yourself.** Inspect the v0.3.4.1 game scripts, scenes, shaders and tests under [`source/`](source/). The C# installer code is in [`source/tools/installer/`](source/tools/installer/). The installer includes WebRTC for private multiplayer.
- **SHA-256** of `OneMoreShift-Setup.exe` v0.3.4.1 (404,835,048 bytes) is
  `ac36de4805bf66573ce217dd53d786991071acc6bb5c1c8a7fd15e26c266703c`

In the download folder, run this PowerShell command and compare the result with the hash above. A match confirms file integrity only.

```powershell
(Get-FileHash .\OneMoreShift-Setup.exe -Algorithm SHA256).Hash
```


### WebRTC source code

The Windows package includes [Godot webrtc-native 1.2.2](https://github.com/godotengine/webrtc-native/tree/1.2.2-stable). Its [dependency list](https://github.com/godotengine/webrtc-native/blob/1.2.2-stable/thirdparty/README.md) identifies these MPL 2.0 components. To obtain the corresponding source, open each pinned revision and choose **Code** then **Download ZIP**.

- [libdatachannel 0.24.6](https://github.com/paullouisageneau/libdatachannel/tree/6b1e2e620f1e37f0eafeee702eaea0043cb305fd)
- [libjuice 1.7.4](https://github.com/paullouisageneau/libjuice/tree/b89c792e3612faf2f12cf35bcc56857313a06be3)

The [Mozilla Public License 2.0](https://www.mozilla.org/MPL/2.0/) applies to these components. See the installed licenses folder for the individual notices.

## About the source

- Engine: **Godot 4.8** (GDScript). Open [`source/project.godot`](source/project.godot) to look around.
- Models, textures, audio and fonts are **not** included here, so the project will not run straight from this folder. Some of these assets come from third parties whose licenses do not allow sharing the raw files. Credits are in [`source/ASSET_LICENSES.md`](source/ASSET_LICENSES.md) and are also installed with the game.
- The code is published so you can read and check it. No license for reuse is granted.

## Notes

- Screenshots show earlier playtest builds. Menus and levels may differ in this release.
