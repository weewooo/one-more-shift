# One More Shift — AI Prototype (Playtest)

> [!IMPORTANT]
> **This is an AI-made prototype, built for playtesting.**
> The whole game — code, scenes, levels, menus and the installer — was vibe-coded with the AI model **Astra 6.3**. It was not written or designed by hand.
> It is not a finished or commercial game. Expect bugs, rough edges, placeholder content and big changes between builds.

Single-player, offline first-person shooter for Windows. Swing up to the factory gallery, take the alley through the city, chain skillshots for your multiplier — and pull an enemy in with the hook to kick them into the press at just the right moment.

**[⬇ Download OneMoreShift-Setup.exe (v0.3.3, Windows 10/11 x64)](https://github.com/weewooo/one-more-shift/releases/download/v0.3.3/OneMoreShift-Setup.exe)**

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

1. Download `OneMoreShift-Setup.exe` from the [release](https://github.com/weewooo/one-more-shift/releases/tag/v0.3.3).
2. Run it and follow the installer. Windows SmartScreen may warn because the installer is not code-signed: click **More info → Run anyway**.
3. Start **One More Shift** from the Start menu.

Requirements: Windows 10 or 11 (64-bit) and a graphics card with Vulkan or DirectX 12 support.

## Is it safe? Virus check and source code

- **Read the code yourself.** The full game code of v0.3.3 is in [`source/`](source/): all GDScript, scenes, shaders and tests, plus the C# source of the installer in [`source/tools/installer/`](source/tools/installer/). Nothing in the game talks to the internet.
- **VirusTotal scan** of the exact installer: **62 of 63 engines report it clean.** The single hit (SecureAge) is a common false positive for unsigned game installers. [Full VirusTotal report](https://www.virustotal.com/gui/file/97363c8513f01564ae9eb10a037a13c1772a847decaa1fb11c36dabaacbcff1c?nocache=1)
- **SHA-256** of `OneMoreShift-Setup.exe` v0.3.3:
  `97363c8513f01564ae9eb10a037a13c1772a847decaa1fb11c36dabaacbcff1c`

Check your download in PowerShell; the output must match the hash above:

```powershell
(Get-FileHash .\OneMoreShift-Setup.exe -Algorithm SHA256).Hash
```

![VirusTotal result for OneMoreShift-Setup.exe v0.3.3: 1 of 63 engines](images/virustotal.png)

## About the source

- Engine: **Godot 4.8** (GDScript). Open [`source/project.godot`](source/project.godot) to look around.
- Models, textures, audio and fonts are **not** included here, so the project will not run straight from this folder. Some of these assets come from third parties whose licenses do not allow sharing the raw files. Credits are in [`source/ASSET_LICENSES.md`](source/ASSET_LICENSES.md) and are also installed with the game.
- The code is published so you can read and check it. No license for reuse is granted.

## Notes

- Screenshots come from current development footage.
