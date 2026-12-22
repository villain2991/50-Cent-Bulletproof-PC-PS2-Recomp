# 🎮 Bulletproof PC (50 Cent: Bulletproof, PS2)
A Windows launcher that recompiles your own copy of *50 Cent: Bulletproof* (PlayStation 2) into a native PC program.

Built on [ps2-native-recomp](https://github.com/exoteric33/ps2-native-recomp) (MIT), featuring 1:1 direct mouse camera controls, mouse wheel weapon cycling, widescreen support, and a 60 FPS mode.

<img width="561" height="565" alt="bulletprooflauncher" src="https://github.com/user-attachments/assets/d07669c4-3f8f-4784-937f-f2009d5b2359" />

## 🖼️ About
Bulletproof PC is a fan-made Windows launcher designed to make building and playing the PS2 version of *50 Cent: Bulletproof* natively on PC simple and accessible.

Instead of traditional emulation, the launcher uses static recompilation to translate the PS2's main processor code directly into C++ and compile it into a standalone Windows executable. It includes custom game-specific enhancements such as direct mouse aiming, PC-tailored save prompts, and custom controls.

## ✨ Features
🖱️ **1:1 Direct Mouse Camera** – Turns and tilts the camera directly by modifying the game's own camera angles for authentic PC shooter aiming (toggleable in the F1 menu).
🎯 **Mouse Wheel Weapon Cycling** – Scroll the mouse wheel to open, cycle, and select from the weapon inventory smoothly, with customizable timings in `keys.ini`.
🎞️ **60 FPS & Widescreen** – Built-in 60 FPS and 16:9 widescreen support for the US release, using shared memory card saves across all build configurations.
⌨️ **Full Key & Mouse Customization** – Rebind keys, adjust mouse sensitivity and dead zones, invert axes, and toggle cursor behavior (`auto`, `show`, `hide`) via the launcher or the live F1 in-game menu.
⚙️ **Launcher Settings & Optimization** – Configure picture looks, resolution, graphics APIs (Direct3D 12 / Vulkan), save wording (`pc_text`), and run post-play optimizations.
💾 **Quick Saves & Memory Cards** – Instant quick save/load (`F5` / `F8`) alongside standard memory card saves.

## 🛠️ Getting Started
1. Download or extract this folder to a short path (e.g., `C:\Bulletproof`).
2. Double-click `Launcher.bat`.
3. Click **Load .iso** (supports US `SLUS-21315` or Europe `SLES-53734`), or drag and drop the `.iso` onto the window.
4. Click **Build**. *(Note: The first build requires an internet connection to automatically download ~312 MB of build tools and the recompiler, and will take several minutes.)*
5. Click **Play** once the build finishes.

**Requirements:**
* Windows (with Direct3D 12 or Vulkan support)
* Internet connection on first build
* Your own legal dump of *50 Cent: Bulletproof* (PS2 `.iso`)

## 🎮 Default Controls
Press **Controls...** in the launcher or **F1 -> Show keys** in-game to view and customize bindings.

| Action | PS2 Button | Default Key |
|---|---|---|
| Move | Left Stick | `W` `A` `S` `D` |
| Camera / Manual Aim | Right Stick | Mouse (1:1 direct camera) |
| Fire Weapons | R1 | `Left Mouse` |
| Jump | Cross | `Space` |
| Crouch | L1 | `Left Ctrl`, `C`, `Mouse X1` |
| Hostage, Execute, Grab Mobile Cover | Circle | `F` |
| Action, Reload, Counter-Kill, Take Cover, Swap, Steal | Square | `E`, `R` |
| Evade, Dive, Dual-Wield, Interrogate | Triangle | `Left Shift`, `Mouse X2` |
| Heal (requires Painkiller Pills) | L2 | `H` |
| Weapon Inventory (Hold, Cycle, Release) | R2 | `Q`, `Middle Mouse`, `Mouse Wheel` |
| Center Camera | L3 + R3 | `V` |
| Pause, G-Unit Mobile | Start | `Esc`, `P` |
| Name of Music Track | Select | `Tab` |
| Change Music Track | D-Pad Left / Right | `Left` / `Right Arrow` |
| Recompiler Menu / Quick Save / Quick Load / Full Screen | — | `F1` / `F5` / `F8` / `F11` |

## ⚠️ Important Notes & Troubleshooting
* **Legal:** No game files are included. Use a disc image from a copy you own, and **do not share** the compiled program, as it contains translated game code.
* **Compatibility Status:** *50 Cent: Bulletproof* is not yet on the upstream recompiler's official tested list, so crashes, black screens, or audio/visual glitches may occur. The US disc builds successfully on Windows; European (`PAL`) gameplay is unconfirmed.
* **Regional Differences:** The European (`PAL`) disc runs at 50 Hz maximum; the **60 FPS** and **Widescreen** options apply to the US disc only.
* **Performance & Lag:** If gameplay or audio slows down in busy scenes, try switching to **30 FPS**, changing the **Graphics** API option, lowering resolution to **1x** in the `F1` menu, or closing the game and clicking **Optimize** after playing through a fight.
* **Windowed Mouse Camera:** In windowed mode, the free cursor stops at the window edges during camera turns; press **F11** for full screen if you need uninterrupted 360° turning.
* **Weapon Wheel Tuning:** In `keys.ini`, raise `wheel_open` if a single scroll notch closes the inventory immediately, or raise `wheel_gap` if fast scrolling moves too quickly.
* **Logs:** Use the **Logs** button in the launcher to find `build.log`, `build-errors.log`, or in-game logs located in `engine\games\<name>\logs`.

## 📌 Project Information

| | |
|---|---|
| **Game** | *50 Cent: Bulletproof* |
| **Platform** | PlayStation 2 (recompiled to Windows) |
| **Supported Discs** | US (`SLUS-21315`), Europe (`SLES-53734`) |
| **Current Version** | 0.9.2 |
| **Core Engine** | [ps2-native-recomp](https://github.com/exoteric33/ps2-native-recomp) (MIT) |

## 🚀 Planned / Upcoming
* Easing fix after jumps.
* Updated in-game controls list.
* Integrated PC settings directly inside the in-game pause menu.

## 📜 Version History
* **0.9.2**: Added **Settings** button in the launcher (picture look, resolution, text/menus, mouse pointer, weapon wheel, mouse camera, save wording; condensed Controls and Optimize). Added `cursor = auto / show / hide` in `keys.ini`. Fixed walk keys scrolling the weapon wheel and shortened inventory close delay (`wheel_close` reduced from `700` to `450`). *(Requires Build)*
* **0.9.1**: Fixed the game window icon so the custom icon replaces the default recompiler crab icon during builds.
* **0.9**: Updated memory card prompts to reference PC save data (toggleable via `pc_text = off` in `keys.ini`). Kept cursor free in windowed mode and captured/hidden only in full screen (`F11`). *(Requires Build)*
* **0.8.1**: Updated launcher icon and logo.
* **0.8**: Improved weapon wheel stability and pacing (`wheel_open`, `wheel_push`, `wheel_gap`, `wheel_close` in `keys.ini`, live-reloaded on window focus).
* **0.7**: Matched default key layout to the PS2 manual, added action names to the `F1` menu, and introduced mouse wheel weapon cycling.
* **0.6**: Implemented 1:1 direct mouse camera controls, `F1` toggle, and updated mouse speed scaling. *(Requires Build)*
* **0.5**: Renamed to *Bulletproof PC*, added logo/icon/shortcut, **Move .iso** button, live `F1` mouse/invert settings, focus cursor capture, and fixed `Logs`/`keys.ini` folder paths for 30 FPS and widescreen builds. *(Requires Build)*
* **0.4**: Added widescreen patch support, full screen toggle, graphics API selector, and **Logs** button.
* **0.3.1**: Fixed startup crash in v0.3 and added `launcher-error.log`.
* **0.3**: Added 30/60 FPS toggle, **Controls** window, **Optimize** button, and disabled the upstream *God of War* roll shortcut.
* **0.2**: Fixed output directory bug (`games\PUBLIC`) and added version number to the window title.
* **0.1**: Initial release with `.iso` loading, building, launching, US 60 FPS patch, and basic mouse aiming.

## 💜 Credits & Acknowledgements
* Built on [ps2-native-recomp](https://github.com/exoteric33/ps2-native-recomp) by **exoteric33** (based on [ps2-web-recomp](https://github.com) by **Samir Nuri**, MIT License).
* Widescreen patches sourced from the PCSX2 community.

  recompiler's God of War roll shortcut, which pushed the camera stick.
- **0.2**: fixed the game being built into the wrong folder (`games\PUBLIC`), which showed as a failed build.
  Version number added to the window title.
- **0.1**: first version: load .iso, build, play, 60 FPS patch for the US disc, mouse aiming.
