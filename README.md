# One More Shift — AI Prototype (Playtest)

> [!IMPORTANT]
> **This is an AI-made prototype, built for playtesting.**
> The whole game — code, scenes, levels, menus and the installer — was vibe-coded with the AI model **Astra 6.3**. It was not written or designed by hand.
> It is not a finished or commercial game. Expect bugs, rough edges, placeholder content and big changes between builds.

Single-player, offline first-person shooter for Windows. Swing up to the factory gallery, take the alley through the city, chain skillshots for your multiplier — and pull an enemy in with the hook to kick them into the press at just the right moment.

**[⬇ Download OneMoreShift-Setup.exe (v0.3.4, Windows 10/11 x64)](https://github.com/weewooo/one-more-shift/releases/download/v0.3.4/OneMoreShift-Setup.exe)**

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
- Five weapons — revolver, SMG, assault rifle, pump shotgun, sniper rifle — with attachments on the weapon bench
- Movement: slide, wall run and a grappling hook
- Skillshots and combo chains feed a score multiplier
- Fully offline, no account needed

## Install

1. Download `OneMoreShift-Setup.exe` from the [release](https://github.com/weewooo/one-more-shift/releases/tag/v0.3.4).
2. Verify the SHA-256 below before running the installer. This build is unsigned. Stop if the hash differs or Windows reports a threat. Keep Windows security protections enabled.
3. Follow the installer and start **One More Shift** from the Start menu. Avoid shortcuts or launch arguments from other people. This playtest includes diagnostic options that can write files.

Requirements: Windows 10 or 11 (64-bit) and a graphics card with Vulkan or DirectX 12 support.

## Verify the installer and inspect the source

- **Read the code yourself.** The full game code of v0.3.4 is in [`source/`](source/): all GDScript, scenes, shaders and tests, plus the C# source of the installer in [`source/tools/installer/`](source/tools/installer/). The installer includes the WebRTC library. Multiplayer movement is under development. The packaged game runs offline and has no online menu.
- **SHA-256** of `OneMoreShift-Setup.exe` v0.3.4:
  `1496b28a961824116d1e07bfbaae3deb1103610d491537e144b3b2e9d9bb7c54`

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

- Screenshots come from current development footage.
