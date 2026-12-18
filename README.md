# One More Shift — Prototype

> **Prototype.** One More Shift is an early, playable prototype. Expect rough edges, placeholder content and balance changes.

Single-player, offline first-person shooter for Windows. Swing up to the factory gallery, take the alley through the city, chain skillshots for your multiplier — and pull an enemy in with the hook to kick them into the press at just the right moment.

**[⬇ Download OneMoreShift-Setup.exe (v0.3.1, Windows 10/11 x64)](https://github.com/weewooo/one-more-shift/releases/download/v0.3.1/OneMoreShift-Setup.exe)**

![Hook and kick: an enemy gets pulled in and kicked into the barrels](images/hook-kick.jpg)

| Title screen | Firefight in the hall |
|---|---|
| ![Title screen in the warehouse](images/title.jpg) | ![Assault rifle against enemies between the vans](images/firefight.jpg) |
| **Weapon bench** | **Loadout** |
| ![Weapon bench with the Harrow AR-7 and muzzle attachments](images/weapon-bench.jpg) | ![Loadout screen with the Wasp S9](images/loadout.jpg) |
| **Training: wall run** | **City side gallery** |
| ![Training hall with the wall-run wall and targets](images/training.jpg) | ![Stairs up to the gallery with the city behind](images/courtyard.jpg) |

## Features

- Modes: **Push**, **Daily Push** (same layout for everyone all day), **Arena** and **Training**
- Five weapons — revolver, SMG, assault rifle, pump shotgun, sniper rifle — with attachments on the weapon bench
- Movement: slide, wall run and a grappling hook
- Skillshots and combo chains feed a score multiplier
- Fully offline, no account needed

## Install

1. Download `OneMoreShift-Setup.exe` from the [release](https://github.com/weewooo/one-more-shift/releases/tag/v0.3.1).
2. Run it and follow the installer. Windows SmartScreen may warn because the installer is not code-signed: click **More info → Run anyway**.
3. Start **One More Shift** from the Start menu.

Requirements: Windows 10 or 11 (64-bit) and a graphics card with Vulkan or DirectX 12 support.

## Virus-free check

The exact installer in the release was scanned on VirusTotal: **62 of 63 engines report it clean.** The single hit (SecureAge) is a common false positive for unsigned game installers.

- Full report: [VirusTotal scan](https://www.virustotal.com/gui/file/43726d50d072fc0bfcae56d30dffb7f826e0a8cde023d9877ac5ea1660830520?nocache=1)
- SHA-256 of `OneMoreShift-Setup.exe`:
  `43726d50d072fc0bfcae56d30dffb7f826e0a8cde023d9877ac5ea1660830520`

Check your download in PowerShell; the output must match the hash above:

```powershell
(Get-FileHash .\OneMoreShift-Setup.exe -Algorithm SHA256).Hash
```

![VirusTotal result for OneMoreShift-Setup.exe](images/virustotal.png)

## Notes

- This repository contains only the game download and screenshots, not the source code.
- Screenshots come from current development footage and can show a slightly newer build than the download.
- Third-party asset credits and licenses are installed with the game.
