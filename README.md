# Bulletproof PC (50 Cent: Bulletproof, PS2) - launcher

A small Windows launcher that builds your own copy of the PS2 game into a PC program, using
[ps2-native-recomp](https://github.com/exoteric33/ps2-native-recomp) (MIT).

## Use
1. Extract this folder to a short path, e.g. `C:\Bulletproof`.
2. Double-click `Launcher.bat`.
3. **Load .iso** (US `SLUS-21315` or Europe `SLES-53734`), or drag it onto the window.
4. **Build**. The first time needs internet (about 312 MB of tools plus the recompiler) and takes a while.
5. **Play**. F5 / F8 quick save and load.

## Controls
Press **Controls...** to change keys, mouse speed, dead zone and to invert either mouse direction.
Changes apply when you click back into the game. F1 in the game opens the recompiler's menu.

### Default keys (from the game's manual)
| Action | PS2 button | Key |
|---|---|---|
| Move | left stick | W A S D |
| Camera / manual aim | right stick | mouse (turns the camera directly) |
| Fire weapons | R1 | Left Mouse |
| Jump | Cross | Space |
| Crouch | L1 | Left Ctrl, C, Mouse X1 |
| Hostage, execute, grab mobile cover | Circle | F |
| Action, reload, counter-kill, take cover, swap weapon, steal | Square | E, R |
| Evade, dive, dual-wield, interrogate | Triangle | Left Shift, Mouse X2 |
| Heal (needs Painkiller Pills) | L2 | H |
| Weapon inventory (hold, cycle, release) | R2 | Q, Middle Mouse; the mouse wheel cycles the weapons |
| Center the camera | L3 + R3 | V |
| Pause, G-Unit Mobile | Start | Esc, P |
| Name of the music track | Select | Tab |
| Change music track | D-pad left, right | Left, Right arrow |

F1 -> **Show keys** lists the same in the game. The mouse wheel weapon switch (`weapon_wheel`, `wheel_open`, `wheel_push`,
`wheel_gap`, `wheel_close` in keys.ini) holds R2 and nudges the left stick once per notch; if one notch closes the menu, raise
`wheel_open`; if a long spin runs too fast, raise `wheel_gap`.

## Picture
- **Widescreen** (US): 16:9, from PCSX2's patch. Built into the game, so each setting is built once.
- **Full screen**: or press F11 in the game.

## Frame rate and lag
- US disc: choose **60 FPS** or **30 FPS**. Memory card saves are shared by all versions.
- If the game and sound slow down in busy scenes, your PC is not keeping up. Try, one at a time: 30 FPS;
  the other **Graphics** option; resolution 1x (F1 menu); **Optimize** after playing a fight (close the game first).
- **Logs** opens the folder to send from when something is wrong.
- Europe disc: PAL, 50 Hz at most; the 60 FPS and widescreen options are US only.

## Camera
The mouse turns and tilts the camera directly (v0.6: it changes the game's own camera angles, so it follows the mouse 1:1 like a
PC shooter). F1 has *Mouse camera (direct)* on/off, *Mouse speed*, dead zone and both inverts. With the camera switched off the
mouse acts as the right stick again.

## Status
- The game is not in the recompiler's list of tried games, so it may crash,
  show a black screen or have graphics and sound faults.
- The US disc has built successfully on Windows; gameplay is not confirmed yet.
- If it fails, keep `build.log` and `build-errors.log`. In-game problems are logged in `engine\games\<name>\logs`.

## Legal
No game files are included. Use a dump of a disc you own, and do not share the built program:
it contains translated game code.

## Versions
- **0.9.2**: **Settings** button in the launcher (picture look, resolution, text and menus, mouse pointer, weapon wheel, mouse camera, save
  wording; Controls and Optimize are smaller). New `cursor = auto / show / hide` in keys.ini: auto = the pointer is free in a window and held
  in full screen, show = always free, hide = always held and hidden. Weapon wheel: the walk keys no longer keep the inventory scrolling, and
  the inventory stays open for a shorter time after the last notch (`wheel_close` 450, was 700; the game is paused while it is open). Needs a Build.
- **0.9.1**: the game window's own icon (the recompiler's crab was still showing): the build now replaces the old icon resource.
- **0.9**: the memory card messages talk about save data and the PC ("Checking save data in PC SAVE slot 1. Do not close the game or turn
  off the PC."); `pc_text = off` in keys.ini brings the console wording back. In a window the mouse pointer is free (it can leave the window
  and reach the title bar); only in full screen (F11) the game holds and hides it. Needs a Build (game code changed). Known limit: in a
  window the mouse camera follows the pointer only inside the window and stops at its edge; use full screen for long turns.
- **0.8.1**: new icon and logo. (Launcher only: no Build needed. The icon of the game's own window changes at the next Build.)
- **0.8**: weapon wheel slower and steadier: waits longer for the inventory to open (a single notch now makes a step instead of
  closing it), paces long spins, keeps the inventory open while you keep turning; timings are `wheel_open`, `wheel_push`, `wheel_gap`,
  `wheel_close` in keys.ini (the game reads the file again when you click back into its window, no rebuild needed).
- **0.7**: key layout follows the game's manual (fire R1, crouch L1, weapon inventory R2, heal L2 ...); put in once for existing
  installs, mouse settings kept; F1 key list and *Change keys* use the game's action names; **mouse wheel cycles the weapons**.
- **0.6**: direct mouse camera (tilt and turn written straight to the game's camera angles, tilt limited to the game's own
  range); F1 menu entry *Mouse camera (direct)*; mouse speed now means 0.0008 rad per count x speed. Changes the game's code,
  so every build is made again once (press Build). Not yet done: easing fix after jumps, in-game controls list, PC settings in the pause menu.
- **0.5**: renamed Bulletproof PC; logo and icon (plus a `Bulletproof PC.lnk` shortcut with the icon); **Move .iso** button;
  fixed Logs and keys.ini being looked for in the wrong folder (the mouse and invert settings of the 30 FPS and
  widescreen builds never reached the game); F1 menu now has mouse speed, dead zone and both inverts, live;
  quicker mouse response; hides the pointer again when the window regains focus; key card no longer uses God of War wording.
  Changes the game's own code, so every build is made again once (press Build).
- **0.4**: widescreen, full screen, graphics API choice, Logs button.
- **0.3.1**: fixed v0.3 not opening. Startup errors now show a message and are saved to `launcher-error.log`.
- **0.3**: 30/60 FPS choice, Controls window (keys, mouse speed, invert), Optimize button; turned off the
  recompiler's God of War roll shortcut, which pushed the camera stick.
- **0.2**: fixed the game being built into the wrong folder (`games\PUBLIC`), which showed as a failed build.
  Version number added to the window title.
- **0.1**: first version: load .iso, build, play, 60 FPS patch for the US disc, mouse aiming.
