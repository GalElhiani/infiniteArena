# Installation guide

Repo: https://github.com/GalElhiani/infiniteArena

Tested on the **Epic Games** version of Sifu (Windows). **Steam is not tested yet** (it should work; please report back).
Linux: see the notes at the end.

`<Sifu>` = your Sifu folder. Defaults (yours may be elsewhere, e.g. another drive or Steam library; look for `Sifu-Win64-Shipping.exe`):
- Epic: `C:\Program Files\Epic Games\Sifu`
- Steam: `C:\Program Files (x86)\Steam\steamapps\common\Sifu` (Linux: `~/.steam/steam/steamapps/common/Sifu`)

> **Admin rights:** folders under `C:\Program Files` need administrator rights to write to. Run your terminal / file manager
> as administrator, or Windows will block the copy steps. (AI assistants: ask the user to start the terminal as administrator.)

## Windows

1. Close Sifu.
2. Download **UE4SS v4.0.0** (`UE4SS_v4.0.0.zip`) from https://github.com/UE4SS-RE/RE-UE4SS/releases
3. Unzip it into `<Sifu>\Sifu\Binaries\Win64\` (you get `dwmapi.dll` and a `ue4ss` folder next to `Sifu-Win64-Shipping.exe`).
4. Open `Win64\ue4ss\UE4SS-settings.ini` and set `HookLoadMap = 0` (required: with 1 the game crashes at startup).
5. Download this repo (green **Code** button → Download ZIP, or `git clone`) and copy its `mod\InfiniteArena` folder into
   `Win64\ue4ss\Mods\` (result: `Win64\ue4ss\Mods\InfiniteArena\Scripts\main.lua` and `...\InfiniteArena\tools\customlevel.ps1`).
   The repo itself can then be deleted or kept anywhere.
6. Download `CustomLevel_P.pak` from this repo's **Releases** page, and put it in `<Sifu>\Sifu\Content\Paks\~mods\` (create `~mods`).
7. In the same `~mods` folder, put a copy of `<Sifu>\Sifu\Content\Paks\pakchunk0-WindowsNoEditor.sig` renamed to `CustomLevel_P.sig`.
8. Start Sifu → Arenas → first Dragon card → slot 1 = **Custom Level**. Press **F6** for the settings window
   (or run `Win64\ue4ss\Mods\InfiniteArena\tools\customlevel.bat`).

### Updating from an older version
Close Sifu, then replace **both** the `mod\InfiniteArena` folder (your `customlevel.lua` settings file can stay) and `CustomLevel_P.pak`.
v1.4.0 has a new pak: bosses and The Rain don't work with an older one. The Adv / mini-boss boxes need at least the v1.3.0 pak. The `.sig` file stays the same.

### Check that it worked
- After the game reaches the main menu, `Win64\ue4ss\UE4SS.log` contains the line `[InfiniteArena] Loaded.`
- The files `dwmapi.dll`, `ue4ss\Mods\InfiniteArena\enabled.txt`, `Content\Paks\~mods\CustomLevel_P.pak` and
  `Content\Paks\~mods\CustomLevel_P.sig` all exist.
- In game: the Custom Level slot shows on the first Dragon card.

## Linux (Steam / Proton)

`<Sifu>` is usually `~/.local/share/Steam/steamapps/common/Sifu` (or `~/.steam/steam/steamapps/common/Sifu`, the same folder),
or `<library>/steamapps/common/Sifu` on an extra Steam library drive. No admin rights needed. Paths below use `/` instead of `\`.

0. Install tkinter (for the settings window; not installed by default on Linux Mint / Ubuntu): `sudo apt install python3-tk`
1. Close Sifu.
2. Do Windows steps 2–7 in `<Sifu>`: UE4SS into `<Sifu>/Sifu/Binaries/Win64/`, `HookLoadMap = 0`, the repo's `mod/InfiniteArena`
   into `Win64/ue4ss/Mods/`, the pak + your own `.sig` copy into `<Sifu>/Sifu/Content/Paks/~mods/`.
3. Steam → Sifu → Properties → Launch options (this also starts the settings window, minimised, together with the game;
   replace `<Sifu>` with your real Sifu folder):
   ```
   python3 "<Sifu>/Sifu/Binaries/Win64/ue4ss/Mods/InfiniteArena/tools/customlevel_linux.py" --minimized & WINEDLLOVERRIDES="dwmapi=n,b" %command%
   ```
   The required part is `WINEDLLOVERRIDES="dwmapi=n,b" %command%` (it makes Proton load UE4SS); the part before `&` is the
   settings window. (Epic via Heroic: add the environment variable `WINEDLLOVERRIDES` = `dwmapi=n,b` in the game's settings.)
   This has to be done by the player in Steam (an AI assistant can't click in Steam).
4. Start Sifu → Arenas → first Dragon card → slot 1 = **Custom Level**. It works with default settings right away
   (endless, 8 at once, weapons on), including the game's timer.
5. **Settings window on Linux** (same sliders and Apply button as on Windows). The game itself can't start a Linux program,
   so the window runs next to the game:
   - With the launch option from step 3 it starts minimised with Sifu. **F6** in game (or selecting the Custom Level card)
     brings it to the front. It closes by itself about 20 s after Sifu exits (and after 5 min if Sifu never starts).
   - **Minimise** it to get it out of the way. Closing it (X / Alt+F4 / Quit) really closes it, and F6 can't reopen it.
     Then start it again from the app menu. To add it there once:
     ```sh
     python3 "<Sifu>/Sifu/Binaries/Win64/ue4ss/Mods/InfiniteArena/tools/customlevel_linux.py" --install-launcher
     ```
     (adds **"Sifu Custom Level settings"**; remove: delete `~/.local/share/applications/sifu-customlevel.desktop`).
   - If F6 does nothing, the window isn't running: the UE4SS console / `UE4SS.log` says "Settings window NOT RUNNING" a few
     seconds later, and shows the exact command with your path.
   - If the window doesn't come up over the game in fullscreen: Alt+Tab to it, or set Sifu's display mode to **windowed**
     (or borderless windowed).
6. Check that it worked: `Win64/ue4ss/UE4SS.log` contains `[InfiniteArena] Loaded.` and
   `Linux (Proton/Wine) detected`.

**Known harmless messages / issues (Linux and Windows):**
- `UE4SS.log` shows an error from **BPModLoaderMod** ("UE4SS does not support loading mods for this game") with a stack
  traceback at every start. That's UE4SS's own built-in mod, not InfiniteArena, and it's harmless. To silence it, set
  `BPModLoaderMod : 0` in `Win64/ue4ss/Mods/mods.txt`.
- If the game crashes at startup after installing UE4SS: set `GuiConsoleEnabled = 0` in `UE4SS-settings.ini`.

**Map (v1.4.0):** choose the Club or The Rain in the MAP list at the top of the settings window and press Apply. The Custom Level slot then opens
that map. If you change it during a fight, it switches once you're back in the Arenas menu.

**Bosses (v1.4.0):** on the "Bosses" tab, set how many of each boss you want and press Apply. "Join in" adds the regular enemies from the
"Enemies" tab. At most 5 special kinds (bosses + Adv + mini-boss) at once.

**Stronger enemies (v1.3.0):** the Adv / Mini-boss boxes set how many of a type are stronger versions (not for the Servant, at most 5 stronger
kinds at once). "Switch to exact numbers" changes the enemy mix from percentages to numbers.

Or, without the window, write `Win64/ue4ss/Mods/InfiniteArena/customlevel.lua` by hand (the mod re-reads it every 2 s), for example:
   ```lua
   return {
       Infinite = true, Count = 50, MaxAtOnce = 8, Weapons = true, KeepBodies = false,
       Mix = { Servant = 40, Grunt = 25, Flashkick = 15, BigGuy = 10, Bodyguard = 10, Firedisciple = 0 },
       WeaponMix = { Bottle = 15, WoodenStick = 15, WoodBat = 15, BoStaff = 15, MetalBat = 15, Knife = 15, Machete = 10 },
   }
   ```

## Uninstall

- Everything: delete `Win64\dwmapi.dll`, `Win64\ue4ss\` and `Content\Paks\~mods\`.
- Linux: also remove the launch option.
